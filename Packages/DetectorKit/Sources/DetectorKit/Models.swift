import Foundation

public enum DetectionKind: String, Codable, Sendable { case note, interval, chord }

public struct Detection: Equatable, Sendable {
    public var notes: [Note]           // line 1, sorted low to high
    public var kind: DetectionKind
    public var name: String            // line 2
    public var centsOffset: Double?    // fast path only

    public init(notes: [Note], kind: DetectionKind, name: String, centsOffset: Double?) {
        self.notes = notes
        self.kind = kind
        self.name = name
        self.centsOffset = centsOffset
    }

    public var rawLine: String {
        return notes.map { $0.name }.joined(separator: " ")
    }
}

public struct PathResult: Equatable, Sendable {
    public var detection: Detection
    public var decisionSample: Int     // last sample that the first stable decision needed
    public var algorithmTimeMs: Double
    public var correctionCount: Int

    public init(detection: Detection, decisionSample: Int, algorithmTimeMs: Double, correctionCount: Int) {
        self.detection = detection
        self.decisionSample = decisionSample
        self.algorithmTimeMs = algorithmTimeMs
        self.correctionCount = correctionCount
    }
}

public struct DetectionEvent: Equatable, Identifiable, Sendable {
    public let id: Int
    public let onsetSample: Int
    public var fast: PathResult?
    public var slow: PathResult?
    public var endSample: Int?
    public var holdTimeMs: Double?

    public init(id: Int, onsetSample: Int, fast: PathResult? = nil, slow: PathResult? = nil,
                endSample: Int? = nil, holdTimeMs: Double? = nil) {
        self.id = id
        self.onsetSample = onsetSample
        self.fast = fast
        self.slow = slow
        self.endSample = endSample
        self.holdTimeMs = holdTimeMs
    }

    /// The slow result if its kind is not .note. Otherwise the fast result, or the slow result if there is no fast result.
    public var displayedPath: PathResult? {
        if let s = slow, s.detection.kind != .note {
            return s
        }
        if let f = fast {
            return f
        }
        return slow
    }

    public var displayed: Detection? {
        return displayedPath?.detection
    }

    public var corrected: Bool {
        if let p = displayedPath {
            return p.correctionCount > 0
        }
        return false
    }
}

public enum EngineUpdate: Equatable, Sendable {
    case started(DetectionEvent)   // the event got its first stable label
    case updated(DetectionEvent)   // a path arrived or changed
    case ended(DetectionEvent)     // the dash returned, or a new event replaced it
}

public struct Calibration: Equatable, Codable, Sendable {
    public var tuningOffsetCents: Double
    public var noiseFloorDb: Double
    public var stringLevelsDb: [Double]   // 6 values, low E first

    public init(tuningOffsetCents: Double, noiseFloorDb: Double, stringLevelsDb: [Double]) {
        self.tuningOffsetCents = tuningOffsetCents
        self.noiseFloorDb = noiseFloorDb
        self.stringLevelsDb = stringLevelsDb
    }

    public static let uncalibrated = Calibration(
        tuningOffsetCents: 0,
        noiseFloorDb: Parameters().defaultNoiseFloorDb,
        stringLevelsDb: [0, 0, 0, 0, 0, 0])
}

public struct SessionInfo: Equatable, Sendable {
    public var sampleRate: Double
    public var bufferFrames: Int
    public var inputDelayMs: Double
    public var inputName: String

    public init(sampleRate: Double, bufferFrames: Int, inputDelayMs: Double, inputName: String) {
        self.sampleRate = sampleRate
        self.bufferFrames = bufferFrames
        self.inputDelayMs = inputDelayMs
        self.inputName = inputName
    }
}

public enum EntryMode: String, Codable, Sendable { case calibration, free, test }

public struct TestResult: Equatable, Sendable {
    public var testNumber: Int
    public var itemIndex: Int
    public var expected: String
    public var nameCorrect: Bool
    public var notesCorrect: Bool?
    public var redoCount: Int
    public var superseded: Bool

    public init(testNumber: Int, itemIndex: Int, expected: String, nameCorrect: Bool,
                notesCorrect: Bool?, redoCount: Int, superseded: Bool) {
        self.testNumber = testNumber
        self.itemIndex = itemIndex
        self.expected = expected
        self.nameCorrect = nameCorrect
        self.notesCorrect = notesCorrect
        self.redoCount = redoCount
        self.superseded = superseded
    }
}

public struct SpeedRunResult: Equatable, Sendable {
    public var itemIndex: Int
    public var bpm: Int
    public var expectedCount: Int
    public var matched: Int
    public var extra: Int
    public var missing: Int

    public init(itemIndex: Int, bpm: Int, expectedCount: Int, matched: Int, extra: Int, missing: Int) {
        self.itemIndex = itemIndex
        self.bpm = bpm
        self.expectedCount = expectedCount
        self.matched = matched
        self.extra = extra
        self.missing = missing
    }
}
