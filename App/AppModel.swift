import Foundation
import Combine
import UIKit
import DetectorKit

/// The observable state of the app and the wiring between the mic input, DetectorKit, and the views.
///
/// Thread rule, by convention (the class has no actor annotation):
/// - Every @Published property, the history store, the event map, and the speed run results
///   are read and written on the main queue only.
/// - The engine, the calibration session, the test runner, the WAV buffer, and the other
///   "queue state" below are touched only on `audioInput.queue`.
/// - Values (not objects) travel between the two queues.
final class AppModel: ObservableObject {
    enum Phase: Equatable { case needsPermission, permissionDenied, calibrating, running }
    enum Mode: Equatable { case free, test }

    // MARK: - Published state (main queue only)

    @Published private(set) var phase: Phase = .needsPermission
    @Published private(set) var mode: Mode = .free
    @Published private(set) var calibrationStringIndex: Int? = nil
    @Published private(set) var calibrationCaptures: [StringCapture] = []
    @Published private(set) var hasStoredCalibration: Bool = false
    @Published private(set) var displayed: Detection? = nil
    @Published private(set) var displayedAlgorithmMs: Double? = nil
    @Published private(set) var displayedTotalMs: Double? = nil
    @Published private(set) var entries: [HistoryEntry] = []
    @Published private(set) var session: SessionInfo? = nil
    @Published private(set) var pendingChunks: Int = 0
    @Published private(set) var currentTestItem: TestItem? = nil
    @Published private(set) var waitingForCountIn: Bool = false
    @Published private(set) var countInBeat: Int? = nil
    @Published private(set) var summary: TestSummary? = nil
    @Published private(set) var isRecordingWAV: Bool = false

    // MARK: - Shared constants

    let parameters = Parameters()
    private let audioInput = AudioInput()
    private static let calibrationKey = "calibration"
    private static let wavMaxSeconds = 300.0

    // MARK: - Main queue state

    private var history: HistoryStore
    private var eventToEntry: [Int: Int] = [:]
    private var speedRuns: [SpeedRunResult] = []
    private var calibration: Calibration? = nil
    private var activeEventID: Int? = nil
    private var countInTimer: Timer? = nil
    private var didAppear = false
    /// The main queue copy of the generation. Messages from the queue with another generation are stale.
    private var mainGeneration = 0

    // MARK: - Audio queue state (touch only on audioInput.queue)

    private var engine: DetectionEngine? = nil
    private var calibrationSession: CalibrationSession? = nil
    private var runner: TestRunner? = nil
    private var queueCalibration: Calibration? = nil
    private var queueGeneration = 0
    private var queueSampleRate = 48000.0
    /// The count of samples that the engine received since its creation.
    private var engineFedSamples = 0
    private var lastPendingPostHostSeconds = 0.0
    private var isRecordingOnQueue = false
    private var wavBuffer: [Float] = []
    private var wavSampleRate = 48000.0

    init() {
        history = HistoryStore(limit: Parameters().historyLimit)
    }

    // MARK: - Start

    func onAppear() {
        if didAppear { return }
        didAppear = true
        MainActor.assumeIsolated {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        hasStoredCalibration = loadStoredCalibration() != nil

        audioInput.onChunk = { [weak self] chunk in
            self?.handleChunk(chunk)
        }
        audioInput.onRestart = { [weak self] info in
            self?.handleRestart(info)
        }
        audioInput.requestPermission { [weak self] granted in
            guard let self = self else { return }
            if granted {
                self.startAudio()
            } else {
                self.phase = .permissionDenied
            }
        }
    }

    private func startAudio() {
        do {
            let info = try audioInput.start()
            session = info
            hasStoredCalibration = loadStoredCalibration() != nil
            beginCalibration(sampleRate: info.sampleRate)
        } catch {
            phase = .permissionDenied
        }
    }

    private func loadStoredCalibration() -> Calibration? {
        guard let data = UserDefaults.standard.data(forKey: AppModel.calibrationKey) else { return nil }
        return try? JSONDecoder().decode(Calibration.self, from: data)
    }

    private func storeCalibration(_ value: Calibration) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: AppModel.calibrationKey)
        }
    }

    // MARK: - Calibration control (main queue)

    private func beginCalibration(sampleRate: Double) {
        cancelCountIn()
        phase = .calibrating
        calibrationStringIndex = nil
        calibrationCaptures = []
        resetLiveState()
        mainGeneration += 1
        let generation = mainGeneration
        let parameters = self.parameters
        audioInput.queue.async { [weak self] in
            guard let self = self else { return }
            self.queueGeneration = generation
            self.queueSampleRate = sampleRate
            self.engine = nil
            self.engineFedSamples = 0
            self.calibrationSession = CalibrationSession(sampleRate: sampleRate, parameters: parameters)
        }
    }

    func recalibrate() {
        guard let rate = session?.sampleRate else { return }
        // The test runner needs the engine, so test mode ends here.
        mode = .free
        currentTestItem = nil
        waitingForCountIn = false
        summary = nil
        speedRuns = []
        audioInput.queue.async { [weak self] in
            self?.runner = nil
        }
        beginCalibration(sampleRate: rate)
    }

    func skipCalibration() {
        guard let rate = session?.sampleRate else { return }
        // With no stored calibration, the app uses the uncalibrated value. It is not stored.
        let stored = loadStoredCalibration() ?? Calibration.uncalibrated
        cancelCountIn()
        calibration = stored
        calibrationStringIndex = nil
        phase = .running
        resetLiveState()
        mainGeneration += 1
        let generation = mainGeneration
        let parameters = self.parameters
        audioInput.queue.async { [weak self] in
            guard let self = self else { return }
            self.queueGeneration = generation
            self.queueSampleRate = rate
            self.calibrationSession = nil
            self.queueCalibration = stored
            self.engine = DetectionEngine(sampleRate: rate, parameters: parameters, calibration: stored)
            self.engineFedSamples = 0
        }
    }

    /// Clears the live display state. Main queue.
    private func resetLiveState() {
        eventToEntry = [:]
        activeEventID = nil
        displayed = nil
        displayedAlgorithmMs = nil
        displayedTotalMs = nil
    }

    // MARK: - Route change

    private func handleRestart(_ info: SessionInfo) {
        // Called on the main queue.
        session = info
        cancelCountIn()
        resetLiveState()
        mainGeneration += 1
        let generation = mainGeneration
        let rate = info.sampleRate
        let parameters = self.parameters

        if phase == .calibrating {
            calibrationStringIndex = nil
            calibrationCaptures = []
        }
        // The test runner counts in the sample numbers of the old engine, so a new runner starts at item 0.
        // The old test results are superseded, so that they do not count in the summary.
        if mode == .test {
            for entry in history.entries where entry.test != nil {
                history.update(id: entry.id) { item in
                    item.test?.superseded = true
                }
            }
            entries = history.entries
            speedRuns = []
            summary = nil
        }

        audioInput.queue.async { [weak self] in
            guard let self = self else { return }
            self.queueGeneration = generation
            self.queueSampleRate = rate
            self.engineFedSamples = 0
            self.lastPendingPostHostSeconds = 0
            if self.calibrationSession != nil {
                self.calibrationSession = CalibrationSession(sampleRate: rate, parameters: parameters)
            } else if let stored = self.queueCalibration {
                self.engine = DetectionEngine(sampleRate: rate, parameters: parameters, calibration: stored)
            }
            if self.runner != nil {
                self.runner = TestRunner(sampleRate: rate, parameters: parameters)
                self.postRunnerState()
            }
        }
    }

    // MARK: - Chunks (audio queue)

    private func handleChunk(_ chunk: AudioChunk) {
        // Called on audioInput.queue.
        if isRecordingOnQueue {
            let cap = Int(AppModel.wavMaxSeconds * wavSampleRate)
            let room = cap - wavBuffer.count
            if room > 0 {
                if chunk.samples.count <= room {
                    wavBuffer.append(contentsOf: chunk.samples)
                } else {
                    wavBuffer.append(contentsOf: chunk.samples[0..<room])
                }
            }
        }

        let generation = queueGeneration

        if let calibrationSession = calibrationSession {
            let updates = calibrationSession.process(chunk.samples)
            var finishedCalibration: Calibration? = nil
            for update in updates {
                if case .finished(let value) = update {
                    finishedCalibration = value
                }
            }
            if let value = finishedCalibration {
                // The engine starts with the next chunk.
                queueCalibration = value
                self.engine = DetectionEngine(sampleRate: queueSampleRate, parameters: parameters, calibration: value)
                engineFedSamples = 0
                self.calibrationSession = nil
            }
            if updates.isEmpty {
                postPendingOnly(hostSeconds: chunk.hostSeconds)
                return
            }
            let pending = audioInput.pendingChunks
            lastPendingPostHostSeconds = chunk.hostSeconds
            DispatchQueue.main.async { [weak self] in
                self?.applyCalibrationUpdates(updates, generation: generation, pending: pending)
            }
            return
        }

        guard let engine = engine else { return }
        let anchorSample = engineFedSamples
        engineFedSamples += chunk.samples.count
        let updates = engine.process(chunk.samples)
        let outputs: [TestRunnerOutput]
        if let runner = runner {
            outputs = runner.handle(updates: updates, samplesProcessed: engine.samplesProcessed)
        } else {
            outputs = []
        }
        if updates.isEmpty && outputs.isEmpty {
            postPendingOnly(hostSeconds: chunk.hostSeconds)
            return
        }
        let anchorHost = chunk.hostSeconds
        let item = runner?.currentItem
        let waiting = runner?.waitingForCountIn ?? false
        let pending = audioInput.pendingChunks
        lastPendingPostHostSeconds = chunk.hostSeconds
        DispatchQueue.main.async { [weak self] in
            self?.applyEngineResult(updates: updates, outputs: outputs,
                                    anchorSample: anchorSample, anchorHostSeconds: anchorHost,
                                    item: item, waiting: waiting,
                                    generation: generation, pending: pending)
        }
    }

    /// Sends the pending count at most 10 times per second when a chunk made no updates.
    private func postPendingOnly(hostSeconds: Double) {
        if hostSeconds - lastPendingPostHostSeconds < 0.1 { return }
        lastPendingPostHostSeconds = hostSeconds
        let pending = audioInput.pendingChunks
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.pendingChunks != pending {
                self.pendingChunks = pending
            }
        }
    }

    /// Sends the current item and the count-in flag of the runner to the main queue. Audio queue.
    private func postRunnerState() {
        let item = runner?.currentItem
        let waiting = runner?.waitingForCountIn ?? false
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if self.mode == .test {
                self.currentTestItem = item
                self.waitingForCountIn = waiting
            }
        }
    }

    // MARK: - Applying results (main queue)

    private var entryMode: EntryMode {
        return mode == .test ? EntryMode.test : EntryMode.free
    }

    private func applyCalibrationUpdates(_ updates: [CalibrationUpdate], generation: Int, pending: Int) {
        if pendingChunks != pending { pendingChunks = pending }
        let isStale = generation != mainGeneration
        for update in updates {
            switch update {
            case .noiseFloorMeasured:
                if isStale { continue }
                calibrationStringIndex = 0
            case .stringCaptured(let capture):
                if isStale { continue }
                calibrationCaptures.append(capture)
                // The cents value belongs to the expected note, so a different detected note gets no cents.
                let capturedCents: Double? = capture.detected == capture.expected ? capture.centsFromExpected : nil
                let detection = Naming.describe([capture.detected], centsOffset: capturedCents)
                let path = PathResult(detection: detection,
                                      decisionSample: capture.onsetSample,
                                      algorithmTimeMs: capture.algorithmTimeMs,
                                      correctionCount: 0)
                let event = DetectionEvent(id: -(1 + capture.stringIndex),
                                           onsetSample: capture.onsetSample,
                                           fast: path)
                _ = history.append(mode: .calibration, event: event)
                calibrationStringIndex = capture.stringIndex + 1
            case .finished(let value):
                // Always handled, even if stale. The queue already created the engine with this calibration,
                // and a restart on the queue keeps or re-creates that engine.
                storeCalibration(value)
                calibration = value
                hasStoredCalibration = true
                calibrationStringIndex = nil
                phase = .running
            }
        }
        entries = history.entries
    }

    private func applyEngineResult(updates: [EngineUpdate], outputs: [TestRunnerOutput],
                                   anchorSample: Int, anchorHostSeconds: Double,
                                   item: TestItem?, waiting: Bool,
                                   generation: Int, pending: Int) {
        if pendingChunks != pending { pendingChunks = pending }
        if generation != mainGeneration { return }
        guard let info = session else { return }

        let displayHost = ProcessInfo.processInfo.systemUptime
        let sampleRate = info.sampleRate
        let latencySeconds = info.inputDelayMs / 1000.0
        let newEntryMode = entryMode

        for update in updates {
            switch update {
            case .started(let event):
                let entryID = history.append(mode: newEntryMode, event: event)
                eventToEntry[event.id] = entryID
                if let current = activeEventID {
                    if event.id >= current { activeEventID = event.id }
                } else {
                    activeEventID = event.id
                }
                storeEvent(event, entryID: entryID, anchorSample: anchorSample,
                           anchorHostSeconds: anchorHostSeconds, displayHostSeconds: displayHost,
                           sampleRate: sampleRate, latencySeconds: latencySeconds)
            case .updated(let event):
                guard let entryID = eventToEntry[event.id] else { continue }
                if let current = activeEventID {
                    if event.id >= current { activeEventID = event.id }
                } else {
                    activeEventID = event.id
                }
                storeEvent(event, entryID: entryID, anchorSample: anchorSample,
                           anchorHostSeconds: anchorHostSeconds, displayHostSeconds: displayHost,
                           sampleRate: sampleRate, latencySeconds: latencySeconds)
            case .ended(let event):
                guard let entryID = eventToEntry[event.id] else { continue }
                if activeEventID == event.id { activeEventID = nil }
                storeEvent(event, entryID: entryID, anchorSample: anchorSample,
                           anchorHostSeconds: anchorHostSeconds, displayHostSeconds: displayHost,
                           sampleRate: sampleRate, latencySeconds: latencySeconds)
            }
        }

        for output in outputs {
            switch output {
            case .itemScored(let eventID, let result):
                if let entryID = eventToEntry[eventID] {
                    history.update(id: entryID) { entry in
                        entry.test = result
                    }
                }
            case .speedRunScored(let result, let marks):
                speedRuns.append(result)
                let expectedPrompt: String
                if result.itemIndex >= 0 && result.itemIndex < TestList.items.count {
                    expectedPrompt = TestList.items[result.itemIndex].prompt
                } else {
                    expectedPrompt = ""
                }
                for mark in marks {
                    guard let entryID = eventToEntry[mark.eventID] else { continue }
                    let testResult = TestResult(testNumber: 2, itemIndex: result.itemIndex, expected: expectedPrompt,
                                                nameCorrect: mark.matched, notesCorrect: nil,
                                                redoCount: 0, superseded: false)
                    history.update(id: entryID) { entry in
                        entry.test = testResult
                    }
                }
            case .finished:
                summary = TestSummary.compute(entries: history.entries, speedRuns: speedRuns,
                                              items: TestList.items, parameters: parameters)
            }
        }

        pruneEventMap()
        entries = history.entries
        refreshDisplayed()

        if mode == .test {
            if currentTestItem != item { currentTestItem = item }
            if waitingForCountIn != waiting { waitingForCountIn = waiting }
        }
    }

    /// Replaces the event of an entry. Computes a total time the first time that a path exists.
    private func storeEvent(_ event: DetectionEvent, entryID: Int, anchorSample: Int,
                            anchorHostSeconds: Double, displayHostSeconds: Double,
                            sampleRate: Double, latencySeconds: Double) {
        history.update(id: entryID) { entry in
            entry.event = event
            if event.fast != nil && entry.fastTotalTimeMs == nil {
                entry.fastTotalTimeMs = Timing.totalTimeMs(onsetSample: event.onsetSample,
                                                           anchorSample: anchorSample,
                                                           anchorHostSeconds: anchorHostSeconds,
                                                           displayHostSeconds: displayHostSeconds,
                                                           sampleRate: sampleRate,
                                                           inputLatencySeconds: latencySeconds)
            }
            if event.slow != nil && entry.slowTotalTimeMs == nil {
                entry.slowTotalTimeMs = Timing.totalTimeMs(onsetSample: event.onsetSample,
                                                           anchorSample: anchorSample,
                                                           anchorHostSeconds: anchorHostSeconds,
                                                           displayHostSeconds: displayHostSeconds,
                                                           sampleRate: sampleRate,
                                                           inputLatencySeconds: latencySeconds)
            }
        }
    }

    /// Sets the three displayed values from the newest event that is not ended.
    private func refreshDisplayed() {
        var newDetection: Detection? = nil
        var newAlgorithm: Double? = nil
        var newTotal: Double? = nil
        if let eventID = activeEventID, let entryID = eventToEntry[eventID],
           let entry = history.entries.first(where: { $0.id == entryID }) {
            if let path = entry.event.displayedPath {
                newDetection = path.detection
                newAlgorithm = path.algorithmTimeMs
                if let fast = entry.event.fast, fast == path {
                    newTotal = entry.fastTotalTimeMs
                } else {
                    newTotal = entry.slowTotalTimeMs
                }
            }
        }
        if displayed != newDetection { displayed = newDetection }
        if displayedAlgorithmMs != newAlgorithm { displayedAlgorithmMs = newAlgorithm }
        if displayedTotalMs != newTotal { displayedTotalMs = newTotal }
    }

    /// Keeps the event map small. Runner outputs can name an event after it ended, so the map keeps the newest ids.
    private func pruneEventMap() {
        if eventToEntry.count <= 1000 { return }
        let keep = Set(eventToEntry.keys.sorted().suffix(500))
        var pruned: [Int: Int] = [:]
        for (key, value) in eventToEntry where keep.contains(key) {
            pruned[key] = value
        }
        eventToEntry = pruned
    }

    // MARK: - Modes and test mode

    func setMode(_ newMode: Mode) {
        if newMode == mode { return }
        if newMode == .test && session == nil { return }
        cancelCountIn()
        mode = newMode
        summary = nil
        speedRuns = []
        switch newMode {
        case .test:
            guard let rate = session?.sampleRate else { return }
            let parameters = self.parameters
            audioInput.queue.async { [weak self] in
                guard let self = self else { return }
                self.runner = TestRunner(sampleRate: rate, parameters: parameters)
                self.postRunnerState()
            }
        case .free:
            currentTestItem = nil
            waitingForCountIn = false
            audioInput.queue.async { [weak self] in
                self?.runner = nil
            }
        }
    }

    func redoTestItem() {
        cancelCountIn()
        audioInput.queue.async { [weak self] in
            guard let self = self else { return }
            guard let runner = self.runner else { return }
            let itemIndex = runner.redo()
            let item = runner.currentItem
            let waiting = runner.waitingForCountIn
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if let index = itemIndex {
                    for entry in self.history.entries {
                        if entry.test?.itemIndex == index {
                            self.history.update(id: entry.id) { target in
                                target.test?.superseded = true
                            }
                        }
                    }
                    self.speedRuns.removeAll { $0.itemIndex == index }
                    self.entries = self.history.entries
                }
                self.summary = nil
                if self.mode == .test {
                    self.currentTestItem = item
                    self.waitingForCountIn = waiting
                }
            }
        }
    }

    func startCountIn() {
        guard mode == .test, countInBeat == nil, waitingForCountIn, let item = currentTestItem else { return }
        guard case .speedRun(_, let bpm) = item.kind, bpm > 0 else { return }
        let interval = 60.0 / Double(bpm)
        countInBeat = 1
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] firedTimer in
            guard let self = self else {
                firedTimer.invalidate()
                return
            }
            let next = (self.countInBeat ?? 0) + 1
            if next <= 4 {
                self.countInBeat = next
            } else {
                firedTimer.invalidate()
                self.countInTimer = nil
                self.countInBeat = nil
                self.audioInput.queue.async { [weak self] in
                    guard let self = self else { return }
                    guard let runner = self.runner, let engine = self.engine else { return }
                    runner.armSpeedRun(atSample: engine.samplesProcessed)
                    self.postRunnerState()
                }
            }
        }
        countInTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func cancelCountIn() {
        countInTimer?.invalidate()
        countInTimer = nil
        if countInBeat != nil { countInBeat = nil }
    }

    // MARK: - History and export

    func clearHistory() {
        history.clear()
        eventToEntry = [:]
        speedRuns = []
        activeEventID = nil
        entries = history.entries
        displayed = nil
        displayedAlgorithmMs = nil
        displayedTotalMs = nil
    }

    func exportCSV() -> URL? {
        guard let info = session else { return nil }
        let text = CSVExporter.export(entries: history.entries, session: info,
                                      calibration: calibration ?? Calibration.uncalibrated,
                                      speedRuns: speedRuns, sampleRate: info.sampleRate)
        let name = "probe-\(Int(Date().timeIntervalSince1970)).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    // MARK: - WAV recording

    func toggleWAVRecording() {
        if !isRecordingWAV {
            guard let rate = session?.sampleRate else { return }
            isRecordingWAV = true
            audioInput.queue.async { [weak self] in
                guard let self = self else { return }
                self.wavBuffer = []
                self.wavSampleRate = rate
                self.isRecordingOnQueue = true
            }
        } else {
            isRecordingWAV = false
            audioInput.queue.async { [weak self] in
                guard let self = self else { return }
                self.isRecordingOnQueue = false
                let samples = self.wavBuffer
                let rate = self.wavSampleRate
                self.wavBuffer = []
                if samples.isEmpty { return }
                DispatchQueue.global(qos: .utility).async {
                    let data = WAVFile.encode(samples: samples, sampleRate: Int(rate.rounded()))
                    guard let folder = FileManager.default.urls(for: .documentDirectory,
                                                                in: .userDomainMask).first else { return }
                    let name = "probe-\(Int(Date().timeIntervalSince1970)).wav"
                    let url = folder.appendingPathComponent(name)
                    try? data.write(to: url, options: .atomic)
                }
            }
        }
    }
}
