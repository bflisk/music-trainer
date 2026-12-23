import AVFoundation
import Foundation
import SwiftUI
import MusicCore
import PracticeModel
import PracticeEngine
import PracticeStore
import PracticeSession

struct RoutineRow: Identifiable, Equatable {
    let id: UUID
    let name: String
    let motifCount: Int
    let streak: Int?
}

struct SlotRow: Identifiable, Equatable {
    let id: UUID
    let position: Int
    let name: String
    let value: String
    let end: String
}

struct RoutineDetail: Equatable {
    let rows: [SlotRow]
    let laps: Int
    let problems: [String]
    let canStart: Bool
}

struct SummaryLine: Identifiable, Equatable {
    let id: Int
    let name: String
    let text: String
}

struct FinishedRun: Equatable {
    let routineName: String
    let score: Double?
    let lines: [SummaryLine]
    let withoutPoints: Int
    let streak: Int?
    let streakNote: String?
    let saveFailed: Bool
}

enum StartQuestion: Identifiable, Equatable {
    case micDenied
    case headphones(slots: [Int])

    var id: String {
        switch self {
        case .micDenied: return "micDenied"
        case .headphones(let slots): return "headphones-" + slots.map(String.init).joined(separator: "-")
        }
    }
}

struct CurrentRun: Equatable {
    let routineName: String
    let instrument: Instrument
    let motifs: [PracticeModel.Motif]
}

enum Screen: Hashable {
    case detail(UUID)
    case practice
    case summary
}

@MainActor
final class PracticeViewModel: ObservableObject {
    @Published var path: [Screen] = []
    @Published private(set) var damagedHistory: StoreError?
    @Published private(set) var driverState: DriverState = .initial
    @Published private(set) var finished: FinishedRun?
    @Published var question: StartQuestion?
    @Published private(set) var bluetoothWarning = false
    /// Set when the audio could not start. The user stays on the detail screen.
    @Published private(set) var startError: String?
    @Published private(set) var currentRun: CurrentRun?
    let routines: [Routine]

    private struct Pending {
        let routine: Routine
        let motifs: [PracticeModel.Motif]
        let runner: RoutineRunner
    }

    private let library: MotifLibrary
    private let registry = PartRegistry.engine
    private let timeLine = MainTimeLine()
    private let media: MediaFileLibrary
    private var store: PracticeHistoryStore?
    private var pending: Pending?
    private var host: AudioEngineHost?
    private var feed: MicFeed?
    private var driver: SessionDriver?

    init() {
        routines = SampleRoutines.routines()
        library = SampleRoutines.library(registry: .engine)
        let clipURL = (try? HistoryLocation.mediaFolder()).flatMap { try? SampleClip.ensure(in: $0) }
        media = MediaFileLibrary(sampleClipURL: clipURL)
        openStore()
    }

    private func openStore() {
        guard let url = try? HistoryLocation.historyURL() else { return }
        do {
            store = try PracticeHistoryStore(url: url)
        } catch let error as StoreError {
            damagedHistory = error
        } catch {
            damagedHistory = .unreadable
        }
    }

    // MARK: Launch errors

    /// Sets the damaged file aside, then starts with a new empty store.
    func startNewHistory() {
        guard let url = try? HistoryLocation.historyURL() else { return }
        do {
            _ = try HistoryLocation.setAside(url, now: Date())
            store = try PracticeHistoryStore(url: url)
            damagedHistory = nil
        } catch {
            // The file stays where it is. The question stays open.
        }
    }

    /// No store: no streak, no save.
    func continueWithoutHistory() {
        store = nil
        damagedHistory = nil
    }

    // MARK: Lists

    private var today: LocalDay { LocalDay(date: Date(), calendar: .current) }

    func rows() -> [RoutineRow] {
        let day = today
        return routines.map { routine in
            RoutineRow(id: routine.id, name: routine.name, motifCount: routine.slots.count,
                       streak: store?.streak(routineID: routine.id, today: day))
        }
    }

    func detail(for routineID: UUID) -> RoutineDetail {
        guard let routine = routines.first(where: { $0.id == routineID }) else {
            return RoutineDetail(rows: [], laps: 0, problems: ["The routine was not found."], canStart: false)
        }
        guard let motifs = try? SessionSetup.effectiveMotifs(routine: routine, library: library, registry: registry) else {
            return RoutineDetail(rows: [], laps: routine.laps, problems: ["A motif of this routine is missing."],
                                 canStart: false)
        }
        let rows = zip(routine.slots, motifs).enumerated().map { index, pair in
            SlotRow(id: pair.0.id, position: index + 1, name: pair.1.name,
                    value: SessionText.value(pair.1.timeBase), end: SessionText.end(pair.1))
        }
        let issues = SessionSetup.issues(motifs: motifs, instrument: routine.instrument, media: media)
        var problems: [String] = []
        for index in issues.keys.sorted() {
            for issue in issues[index] ?? [] {
                problems.append("\(motifs[index].name): " + SessionText.issue(issue))
            }
        }
        return RoutineDetail(rows: rows, laps: routine.laps, problems: problems, canStart: problems.isEmpty)
    }

    // MARK: Start

    func start(_ routineID: UUID) {
        guard let routine = routines.first(where: { $0.id == routineID }),
              let motifs = try? SessionSetup.effectiveMotifs(routine: routine, library: library, registry: registry),
              SessionSetup.issues(motifs: motifs, instrument: routine.instrument, media: media).isEmpty
        else { return }
        startError = nil
        pending = nil
        guard SessionSetup.usesMic(motifs) else {
            prepare(routine, motifs)
            return
        }
        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            prepare(routine, motifs)
        case .denied:
            question = .micDenied
        default:
            Task { @MainActor in
                let granted = await AVAudioApplication.requestRecordPermission()
                if granted { prepare(routine, motifs) } else { question = .micDenied }
            }
        }
    }

    private func prepare(_ routine: Routine, _ motifs: [PracticeModel.Motif]) {
        let runs = store?.file.runs ?? []
        guard let runner = try? RoutineRunner(
            routine: routine, library: library, registry: registry, settings: .standard, clock: timeLine,
            route: LiveAudioRoute(), media: media, stats: SessionSetup.stats(runs: runs, motifs: motifs),
            random: SystemRandom()) else {
            startError = "The audio could not start."
            return
        }
        pending = Pending(routine: routine, motifs: motifs, runner: runner)
        let slots = runner.slotsNeedingHeadphones()
        if !slots.isEmpty {
            question = .headphones(slots: slots)
            return
        }
        begin()
    }

    /// The answer to `.headphones`. The runner already closes the mic of those motifs.
    func continueWithoutGrading() {
        question = nil
        begin()
    }

    private func begin() {
        guard let pending = pending else { return }
        self.pending = nil
        let routine = pending.routine
        let motifs = pending.motifs
        let runner = pending.runner

        let media = self.media
        let newHost = AudioEngineHost(clipURL: { media.url(for: $0) })
        do {
            if let folder = try? HistoryLocation.mediaFolder() { _ = try? SampleClip.ensure(in: folder) }
            try newHost.start()
        } catch {
            startError = "The audio could not start."
            return
        }
        // The feed reads the input sample rate of the host, so it comes after start().
        let newFeed = MicFeed(host: newHost)
        let route = LiveAudioRoute()
        let newDriver = SessionDriver(runner: runner, motifs: motifs, instrument: routine.instrument,
                                      settings: .standard, route: route, timeLine: timeLine,
                                      output: newHost, notes: newFeed)
        let startedAt = Date()
        let day = LocalDay(date: startedAt, calendar: .current)
        newHost.onInterruption = { [weak self] in self?.driver?.pause() }
        newDriver.onChange = { [weak self] state in self?.driverState = state }
        newDriver.onFinish = { [weak self] summary in
            self?.finish(summary, routine: routine, motifs: motifs, runner: runner, startedAt: startedAt, day: day)
        }
        host?.stop()
        host = newHost
        feed = newFeed
        driver = newDriver
        finished = nil
        currentRun = CurrentRun(routineName: routine.name, instrument: routine.instrument, motifs: motifs)
        driverState = newDriver.state
        bluetoothWarning = route.bluetooth
        path.append(.practice)
        newDriver.start()
    }

    private func finish(_ summary: RunSummary, routine: Routine, motifs: [PracticeModel.Motif],
                        runner: RoutineRunner, startedAt: Date, day: LocalDay) {
        let record = RecordBuilder.record(id: UUID(), routineID: routine.id, motifs: motifs, startedAt: startedAt,
                                          day: day, summary: summary, attempts: runner.attempts,
                                          laps: runner.laps, skips: runner.skips)
        var saveFailed = false
        do {
            try store?.add(record)
        } catch {
            saveFailed = true
        }
        let lines = motifs.enumerated().map { index, motif -> SummaryLine in
            let score = index < summary.slotScores.count ? summary.slotScores[index] : nil
            let text = score.map { "\(Int($0.rounded())) points" } ?? "no points"
            return SummaryLine(id: index, name: motif.name, text: text)
        }
        finished = FinishedRun(routineName: routine.name, score: summary.score, lines: lines,
                               withoutPoints: summary.motifsWithoutPoints,
                               streak: store?.streak(routineID: routine.id, today: day),
                               streakNote: SessionText.streakNote(summary), saveFailed: saveFailed)
        host?.stop()
        if let index = path.lastIndex(of: .practice) {
            path[index] = .summary
        } else {
            path.append(.summary)
        }
    }

    func dismissStartError() { startError = nil }

    /// The Done button of the summary.
    func done() {
        path = []
        currentRun = nil
        finished = nil
    }

    // MARK: Controls

    func tap(_ label: String) { driver?.tap(label) }
    func selfGrade(_ verdict: Verdict) { driver?.selfGrade(verdict) }
    func more() { driver?.more() }
    func pause() { driver?.pause() }
    func resume() {
        guard let driver = driver else { return }
        do {
            try host?.restart()
        } catch {
            startError = "The audio could not restart."
            driver.quit()
            return
        }
        driver.resume()
    }
    func quit() { driver?.quit() }

    /// The time line, for the click indicator.
    func now() -> Double { timeLine.now }

    func appLeftTheForeground() { driver?.pause() }
}
