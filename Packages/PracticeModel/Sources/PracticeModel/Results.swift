import Foundation
import MusicCore

public enum Verdict: String, Codable, Sendable { case pass, fail }

public struct PlayedNote: Equatable, Codable, Sendable {
    public let pitch: Pitch            // nearest pitch
    public let centsError: Double      // from that pitch
    public let onsetMs: Double         // from the start of the listening window
    public let endMs: Double?

    public init(pitch: Pitch, centsError: Double, onsetMs: Double, endMs: Double?) {
        self.pitch = pitch
        self.centsError = centsError
        self.onsetMs = onsetMs
        self.endMs = endMs
    }
}

public enum Performance: Equatable, Sendable { case notes([PlayedNote]), choice(String), none }   // choice = an answer label

public struct Measurement: Equatable, Codable, Sendable {
    public let targetIndex: Int?       // nil for an extra note
    public let correct: Bool?
    public let centsError: Double?
    public let timingErrorMs: Double?
    public let responseTimeMs: Double?

    public init(targetIndex: Int?, correct: Bool?, centsError: Double?, timingErrorMs: Double?, responseTimeMs: Double?) {
        self.targetIndex = targetIndex
        self.correct = correct
        self.centsError = centsError
        self.timingErrorMs = timingErrorMs
        self.responseTimeMs = responseTimeMs
    }
}

public struct AttemptResult: Equatable, Codable, Sendable {
    public let verdict: Verdict?       // nil = nobody judged
    public let score: Double?          // nil = this evaluator earns no points
    public let measurements: [Measurement]

    public init(verdict: Verdict?, score: Double?, measurements: [Measurement]) {
        self.verdict = verdict
        self.score = score
        self.measurements = measurements
    }

    public static let ungraded = AttemptResult(verdict: nil, score: nil, measurements: [])
}

public struct GradeContext: Equatable, Sendable {
    public let timeBase: TimeBase
    public let instrument: Instrument
    public let selfGrade: Verdict?     // the tap of the user, if one arrived

    public let responseTimeMs: Double? // the time of a tap answer

    public init(timeBase: TimeBase, instrument: Instrument, selfGrade: Verdict?, responseTimeMs: Double? = nil) {
        self.timeBase = timeBase
        self.instrument = instrument
        self.selfGrade = selfGrade
        self.responseTimeMs = responseTimeMs
    }
}
