import Foundation

public struct SpeedNoteMark: Equatable, Sendable {
    public var eventID: Int
    public var matched: Bool

    public init(eventID: Int, matched: Bool) {
        self.eventID = eventID
        self.matched = matched
    }
}

public enum TestRunnerOutput: Equatable, Sendable {
    case itemScored(eventID: Int, result: TestResult)
    case speedRunScored(SpeedRunResult, marks: [SpeedNoteMark])
    case finished
}

/// The logic of the prompted test mode. Use it from one thread.
public final class TestRunner {
    private enum Phase {
        case started
        case updated
        case ended
    }

    private let items: [TestItem]
    private let sampleRate: Double
    private let parameters: Parameters

    public private(set) var currentIndex: Int = 0

    private var redoCounts: [Int: Int] = [:]
    /// The highest event id that the runner has seen in any update.
    private var maxSeenID: Int = -1
    /// The highest event id that the runner had seen when the current item became current.
    private var baselineID: Int = -1
    private var tracked: DetectionEvent? = nil
    private var armedSample: Int? = nil
    private var collected: [DetectionEvent] = []

    public init(items: [TestItem] = TestList.items, sampleRate: Double, parameters: Parameters) {
        self.items = items
        self.sampleRate = sampleRate
        self.parameters = parameters
    }

    public var currentItem: TestItem? {
        if currentIndex >= 0 && currentIndex < items.count {
            return items[currentIndex]
        }
        return nil
    }

    public var waitingForCountIn: Bool {
        guard let item = currentItem else { return false }
        if case .speedRun = item.kind {
            return armedSample == nil
        }
        return false
    }

    public func armSpeedRun(atSample: Int) {
        guard let item = currentItem else { return }
        if case .speedRun = item.kind {
            armedSample = atSample
            collected = []
        }
    }

    public func handle(updates: [EngineUpdate], samplesProcessed: Int) -> [TestRunnerOutput] {
        var outputs: [TestRunnerOutput] = []
        for update in updates {
            let event: DetectionEvent
            let phase: Phase
            switch update {
            case .started(let e):
                event = e
                phase = .started
            case .updated(let e):
                event = e
                phase = .updated
            case .ended(let e):
                event = e
                phase = .ended
            }
            if event.id > maxSeenID {
                maxSeenID = event.id
            }
            apply(event: event, phase: phase, outputs: &outputs)
        }
        checkTime(samplesProcessed: samplesProcessed, outputs: &outputs)
        return outputs
    }

    /// Returns the item index whose earlier results are now superseded, or nil.
    public func redo() -> Int? {
        if let item = currentItem, case .speedRun = item.kind, armedSample != nil {
            redoCounts[currentIndex, default: 0] += 1
            resetItemState()
            return currentIndex
        }
        if currentIndex <= 0 {
            return nil
        }
        currentIndex -= 1
        redoCounts[currentIndex, default: 0] += 1
        resetItemState()
        return currentIndex
    }

    // MARK: - Private

    private func resetItemState() {
        tracked = nil
        armedSample = nil
        collected = []
        baselineID = maxSeenID
    }

    private func advance(outputs: inout [TestRunnerOutput]) {
        currentIndex += 1
        resetItemState()
        if currentIndex >= items.count {
            outputs.append(.finished)
        }
    }

    private func apply(event: DetectionEvent, phase: Phase, outputs: inout [TestRunnerOutput]) {
        guard let item = currentItem else { return }
        switch item.kind {
        case .single, .poly:
            if let current = tracked {
                guard current.id == event.id else { return }
                tracked = event
                if phase == .ended {
                    scoreTracked(outputs: &outputs)
                }
            } else if phase == .started && event.id > baselineID {
                tracked = event
            }
        case .speedRun:
            guard let armed = armedSample else { return }
            guard event.id > baselineID && event.onsetSample >= armed else { return }
            if let index = collected.firstIndex(where: { $0.id == event.id }) {
                collected[index] = event
            } else {
                collected.append(event)
            }
        }
    }

    private func checkTime(samplesProcessed: Int, outputs: inout [TestRunnerOutput]) {
        guard let item = currentItem else { return }
        switch item.kind {
        case .single, .poly:
            guard let event = tracked else { return }
            let limit = Int((parameters.evaluationDelayMs * sampleRate / 1000.0).rounded())
            if samplesProcessed - event.onsetSample >= limit {
                scoreTracked(outputs: &outputs)
            }
        case .speedRun(let notes, let bpm):
            guard armedSample != nil else { return }
            guard let lastOnset = collected.map({ $0.onsetSample }).max() else { return }
            let gap = Int((parameters.speedRunEndGapMs * sampleRate / 1000.0).rounded())
            if samplesProcessed - lastOnset >= gap {
                scoreSpeedRun(expected: notes, bpm: bpm, outputs: &outputs)
            }
        }
    }

    private func scoreTracked(outputs: inout [TestRunnerOutput]) {
        guard let item = currentItem, let event = tracked else { return }
        let nameCorrect: Bool
        let notesCorrect: Bool?
        let expected: String
        switch item.kind {
        case .single(let note):
            nameCorrect = (event.fast?.detection.notes == [note])
            notesCorrect = nil
            expected = note.name
        case .poly(let notes):
            let detection = Naming.describe(notes)
            nameCorrect = (event.slow?.detection.name == detection.name)
            notesCorrect = (event.slow?.detection.notes == notes)
            expected = notes.map { $0.name }.joined(separator: " ")
        case .speedRun:
            return
        }
        let result = TestResult(testNumber: item.testNumber, itemIndex: currentIndex,
                                expected: expected, nameCorrect: nameCorrect,
                                notesCorrect: notesCorrect,
                                redoCount: redoCounts[currentIndex] ?? 0, superseded: false)
        outputs.append(.itemScored(eventID: event.id, result: result))
        advance(outputs: &outputs)
    }

    private func scoreSpeedRun(expected: [Note], bpm: Int, outputs: inout [TestRunnerOutput]) {
        var detected: [Note] = []
        var eventIDs: [Int] = []
        for event in collected {
            if let first = event.fast?.detection.notes.first {
                detected.append(first)
                eventIDs.append(event.id)
            }
        }
        let match = SequenceMatcher.match(expected: expected, detected: detected)
        var marks: [SpeedNoteMark] = []
        for k in 0..<detected.count {
            marks.append(SpeedNoteMark(eventID: eventIDs[k], matched: match.detectedMatched[k]))
        }
        let result = SpeedRunResult(itemIndex: currentIndex, bpm: bpm,
                                    expectedCount: expected.count, matched: match.matched,
                                    extra: match.extra, missing: match.missing)
        outputs.append(.speedRunScored(result, marks: marks))
        advance(outputs: &outputs)
    }
}
