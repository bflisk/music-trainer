import XCTest
import Foundation
import MusicCore
import PracticeModel
import PracticeEngine
@testable import PracticeSession

/// Returns the values in order, then repeats the last. Empty returns 0.
struct ScriptRandom: RandomSource {
    private let values: [Double]
    private var index = 0

    init(_ values: [Double]) {
        self.values = values
    }

    mutating func nextUnit() -> Double {
        guard !values.isEmpty else { return 0 }
        let value = values[min(index, values.count - 1)]
        index += 1
        return value
    }
}

struct AllSource: MediaSource {
    var capabilities: Set<MediaCapability> { Set(MediaCapability.allCases) }
}

/// Resolves every ref not in `missing` to a source with every capability.
struct AllMedia: MediaLibrary {
    let missing: Set<UUID>

    init(missing: Set<UUID> = []) {
        self.missing = missing
    }

    func resolve(_ ref: MediaRef) -> (any MediaSource)? {
        missing.contains(ref.id) ? nil : AllSource()
    }
}

/// Fixtures that the session tests share.
enum T {
    static let m120 = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)
    static let free5 = TimeBase.free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: false)

    /// The preset motif from `PartRegistry.engine` with a new UUID. `timeBase` replaces the default. `LapCount` with `laps`.
    static func motif(_ presetID: String, pool: Pool, timeBase: TimeBase? = nil, laps: Int = 1) -> PracticeModel.Motif {
        guard let preset = Preset.all.first(where: { $0.id == presetID }),
              var motif = try? preset.makeMotif(id: UUID(), pool: pool, registry: .engine) else {
            preconditionFailure("Unknown preset \(presetID)")
        }
        if let timeBase = timeBase { motif.timeBase = timeBase }
        motif.endCondition = LapCount(settings: Settings(values: ["laps": .number(Double(laps))]))
        return motif
    }

    /// Note targets with no octave.
    static func notes(_ pitchClasses: [Int]) -> Pool {
        Pool(targets: pitchClasses.map { Target.note(pitchClass: $0, octave: nil) }, transposition: [], inversions: false)
    }

    /// One phrase: one note at beat 0, length 1.
    static func onePhrase(_ midi: Int = 60) -> Pool {
        let note = PhraseNote(pitch: Pitch(midi: midi), startBeat: 0, lengthBeats: 1, position: nil, pinned: false)
        return Pool(targets: [.phrase(Phrase(notes: [note]))], transposition: [], inversions: false)
    }

    /// The same phrase twice: 2 items.
    static func twoPhrases() -> Pool {
        let one = onePhrase()
        return Pool(targets: one.targets + one.targets, transposition: [], inversions: false)
    }

    static func q(_ id: String) -> ChordQuality { BuiltInCatalogs.chordQualities.row(id: id)! }

    static func chords(_ qualityIDs: [String], root: Int = 0) -> Pool {
        Pool(targets: qualityIDs.map { Target.chord(Chord(root: root, quality: q($0), inversion: 0)) },
             transposition: [], inversions: false)
    }

    /// One slot per motif with no override, `.guitar6`, `RunSettings.standard`, `FixedRoute`, `AllMedia`, `ScriptRandom`.
    static func runner(_ motifs: [PracticeModel.Motif], laps: Int = 1, headphones: Bool = false,
                       random: [Double] = [0], clock: any RunClock = ManualClock(),
                       missing: Set<UUID> = []) -> RoutineRunner {
        var table: [UUID: PracticeModel.Motif] = [:]
        var slots: [Slot] = []
        for motif in motifs {
            table[motif.id] = motif
            slots.append(Slot(id: UUID(), motifID: motif.id, baseValue: nil, progression: nil, endCondition: nil))
        }
        let routine = Routine(id: UUID(), name: "routine", instrument: .guitar6, laps: laps, slots: slots)
        do {
            return try RoutineRunner(
                routine: routine, library: MotifLibrary(motifs: table), registry: .engine, settings: .standard,
                clock: clock, route: FixedRoute(headphones: headphones), media: AllMedia(missing: missing),
                stats: [:], random: ScriptRandom(random))
        } catch {
            preconditionFailure("The test routine is invalid: \(error)")
        }
    }
}

final class ManualTimeLine: PracticeTimeLine {
    private(set) var now: Double = 0
    var lateBy: Double = 0                                  // each wake fires this much after its time
    private var pending: (time: Double, action: () -> Void)?
    var hasPendingWake: Bool { pending != nil }

    func wake(at time: Double, _ action: @escaping () -> Void) {
        pending = (time, action)
    }

    func cancelWake() {
        pending = nil
    }

    /// Fires each wake whose time is at or before `t`, in order. Then moves to `t`. Time never goes back.
    func advance(to t: Double) {
        while let p = pending, p.time <= t {
            pending = nil
            now = max(now, p.time + lateBy)
            p.action()
        }
        now = max(now, t)
    }
}

final class RecordingOutput: SoundOutput {
    private let timeLine: ManualTimeLine
    private(set) var requests: [SoundRequest] = []
    private(set) var calledAt: [Double] = []                // timeLine.now at each play
    private(set) var stopCount = 0

    init(timeLine: ManualTimeLine) {
        self.timeLine = timeLine
    }

    func play(_ request: SoundRequest) {
        requests.append(request)
        calledAt.append(timeLine.now)
    }

    func stopAll() {
        stopCount += 1
    }
}

struct NoteQuery: Equatable {
    let from: Double
    let to: Double
    let zero: Double
}

final class ScriptedNotes: NoteSource {
    var onNote: (() -> Void)?
    private(set) var queries: [NoteQuery] = []
    private var played: [(midi: Int, time: Double)] = []

    /// Stores the note. It does not call `onNote`.
    func play(_ midi: Int, at time: Double) {
        played.append((midi, time))
    }

    func notes(fromTime: Double, toTime: Double, zeroTime: Double) -> [PlayedNote] {
        queries.append(NoteQuery(from: fromTime, to: toTime, zero: zeroTime))
        return played
            .filter { $0.time >= fromTime && $0.time <= toTime }
            .sorted { $0.time < $1.time }
            .map { PlayedNote(pitch: Pitch(midi: $0.midi), centsError: 0, onsetMs: ($0.time - zeroTime) * 1000, endMs: nil) }
    }
}

/// The defaults with a schedule lead of 0, so that the expected times stay round.
let testDefaults = SessionDefaults(gradeDelayMs: 150, leadMs: 100, finalGradeSeconds: 3, scheduleLeadMs: 0,
                                   arpeggioStepSeconds: 0.12)

final class Fixture {
    let timeLine = ManualTimeLine()
    let output: RecordingOutput
    let notes = ScriptedNotes()
    let runner: RoutineRunner
    let driver: SessionDriver
    private(set) var finishCount = 0

    init(_ motifs: [PracticeModel.Motif], laps: Int = 1, headphones: Bool = false, defaults: SessionDefaults = testDefaults,
         random: [Double] = [0], missing: Set<UUID> = []) {
        output = RecordingOutput(timeLine: timeLine)
        runner = T.runner(motifs, laps: laps, headphones: headphones, random: random, clock: timeLine, missing: missing)
        driver = SessionDriver(runner: runner, motifs: motifs, instrument: .guitar6, settings: .standard,
                               route: FixedRoute(headphones: headphones), timeLine: timeLine, output: output,
                               notes: notes, defaults: defaults)
        driver.onFinish = { [unowned self] _ in self.finishCount += 1 }
    }
}

func XCTAssertPhase(_ phase: DriverPhase, _ expected: DriverPhase, accuracy: Double = 1e-9,
                    file: StaticString = #filePath, line: UInt = #line) {
    switch (phase, expected) {
    case (.countIn(let a, let b), .countIn(let c, let d)),
         (.prompt(let a, let b), .prompt(let c, let d)),
         (.window(let a, let b), .window(let c, let d)),
         (.rest(let a, let b), .rest(let c, let d)):
        XCTAssertEqual(a, c, accuracy: accuracy, "start of \(phase)", file: file, line: line)
        XCTAssertEqual(b, d, accuracy: accuracy, "end of \(phase)", file: file, line: line)
    case (.finalGrade(let a), .finalGrade(let b)):
        XCTAssertEqual(a, b, accuracy: accuracy, "until of \(phase)", file: file, line: line)
    default:
        XCTAssertEqual(phase, expected, file: file, line: line)
    }
}

func XCTAssertQuery(_ query: NoteQuery?, from: Double, to: Double, zero: Double,
                    file: StaticString = #filePath, line: UInt = #line) {
    guard let query = query else {
        XCTFail("no note query", file: file, line: line)
        return
    }
    XCTAssertEqual(query.from, from, accuracy: 1e-9, file: file, line: line)
    XCTAssertEqual(query.to, to, accuracy: 1e-9, file: file, line: line)
    XCTAssertEqual(query.zero, zero, accuracy: 1e-9, file: file, line: line)
}

/// Plays a perfect user: the right notes in each mic window, the right button, a pass for each self-grade.
final class ScriptedPlayer {
    private let fixture: Fixture
    private var handledWindow: Double?
    private var tappedWindow: Double?
    private var pendingNoteTimes: [Double] = []

    init(_ fixture: Fixture) {
        self.fixture = fixture
    }

    /// Call after each step of the time line.
    func step() {
        let driver = fixture.driver
        let now = fixture.timeLine.now
        if case .window(let start, _) = driver.state.phase, let plan = driver.state.plan {
            if handledWindow != start {
                handledWindow = start
                if plan.micOpen { playNotes(plan, start: start) }
            }
            if !plan.buttons.isEmpty, tappedWindow != start, now >= start + 0.5 {
                tappedWindow = start
                driver.tap(plan.target.answerLabel)
            }
        }
        let due = pendingNoteTimes.filter { $0 <= now }
        if !due.isEmpty {
            pendingNoteTimes.removeAll { $0 <= now }
            for _ in due { fixture.notes.onNote?() }
        }
        if driver.state.selfGradeOpen, let feedback = driver.state.feedback, feedback.selfGrade == nil {
            driver.selfGrade(.pass)
        }
    }

    private func playNotes(_ plan: AttemptPlan, start: Double) {
        var times: [(midi: Int, time: Double)] = []
        // gradedTarget: for an interval it is the answer note (the brief said plan.target, which plays 57 for an interval and fails)
        switch plan.gradedTarget {
        case .note(let pitchClass, let octave):
            let midi = octave.map { ($0 + 1) * 12 + pitchClass } ?? 48 + pitchClass
            times = [(midi, start + 0.3)]
        case .phrase(let phrase):
            let targets = RhythmGrid(timeBase: plan.timeBase).targetTimesMs(phrase)
            for (note, ms) in zip(phrase.notes, targets) { times.append((note.pitch.midi, start + ms / 1000)) }
        default:
            times = [(57, start + 0.3)]
        }
        for entry in times {
            fixture.notes.play(entry.midi, at: entry.time)
            pendingNoteTimes.append(entry.time)
        }
    }

    /// Steps the time line by 0.05 s until the run is finished or 1000 s have passed.
    func run() {
        fixture.driver.start()
        var t = 0.0
        while fixture.driver.state.phase != .finished, t < 1000 {
            t += 0.05
            fixture.timeLine.advance(to: t)
            step()
        }
    }
}
