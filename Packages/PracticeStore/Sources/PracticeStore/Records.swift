import Foundation
import PracticeModel

public enum ValueUnit: String, Codable, Sendable { case tempo, speed, timeout }
public enum RecordedPass: String, Codable, Sendable { case normal, audible, silent }
public enum RecordedSkipReason: String, Codable, Sendable { case missingMedia, emptyPool }
public enum RunOutcome: String, Codable, Sendable { case finished, quit }

public struct AttemptRecord: Equatable, Codable, Sendable {
    public let slotIndex: Int
    public let motifID: UUID
    public let contentVersion: Int
    public let routineLap: Int
    public let motifLap: Int
    public let itemID: String
    public let label: String?              // the answer label of the intended target, for a tap quiz
    public let value: Double
    public let base: Double
    public let unit: ValueUnit
    public let pass: RecordedPass
    public let isExtra: Bool
    public let counted: Bool               // the attempt counts for the streak
    public let micClosedByRule: Bool
    public let seconds: Double             // the prompt time plus the listening time of the plan
    public let gapDriftBpm: Double?
    public let evaluatorKind: String       // the kind of the PartBox of the evaluator
    public let scoreSettings: Settings     // the settings of the evaluator at the time of the attempt
    public let result: AttemptResult

    public init(slotIndex: Int, motifID: UUID, contentVersion: Int, routineLap: Int, motifLap: Int,
                itemID: String, label: String?, value: Double, base: Double, unit: ValueUnit,
                pass: RecordedPass, isExtra: Bool, counted: Bool, micClosedByRule: Bool,
                seconds: Double, gapDriftBpm: Double?, evaluatorKind: String,
                scoreSettings: Settings, result: AttemptResult) {
        self.slotIndex = slotIndex
        self.motifID = motifID
        self.contentVersion = contentVersion
        self.routineLap = routineLap
        self.motifLap = motifLap
        self.itemID = itemID
        self.label = label
        self.value = value
        self.base = base
        self.unit = unit
        self.pass = pass
        self.isExtra = isExtra
        self.counted = counted
        self.micClosedByRule = micClosedByRule
        self.seconds = seconds
        self.gapDriftBpm = gapDriftBpm
        self.evaluatorKind = evaluatorKind
        self.scoreSettings = scoreSettings
        self.result = result
    }
}

public struct LapRecord: Equatable, Codable, Sendable {
    public let slotIndex: Int
    public let motifID: UUID
    public let routineLap: Int
    public let motifLap: Int
    public let attempts: Int
    public let highestClean: Double?
    public let succeeded: Bool
    public let isExtra: Bool

    public init(slotIndex: Int, motifID: UUID, routineLap: Int, motifLap: Int, attempts: Int,
                highestClean: Double?, succeeded: Bool, isExtra: Bool) {
        self.slotIndex = slotIndex
        self.motifID = motifID
        self.routineLap = routineLap
        self.motifLap = motifLap
        self.attempts = attempts
        self.highestClean = highestClean
        self.succeeded = succeeded
        self.isExtra = isExtra
    }
}

public struct SkipRecord: Equatable, Codable, Sendable {
    public let slotIndex: Int
    public let routineLap: Int
    public let motifID: UUID
    public let reason: RecordedSkipReason

    public init(slotIndex: Int, routineLap: Int, motifID: UUID, reason: RecordedSkipReason) {
        self.slotIndex = slotIndex
        self.routineLap = routineLap
        self.motifID = motifID
        self.reason = reason
    }
}

public struct RunRecord: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public let routineID: UUID
    public let day: LocalDay               // the local calendar day at the start of the run
    public let startedAt: Date
    public let outcome: RunOutcome
    public let wasPaused: Bool
    public let streakEligible: Bool
    public let score: Double?              // nil for a run that paused or did not finish
    public let slotScores: [Double?]
    public let attempts: [AttemptRecord]
    public let laps: [LapRecord]
    public let skips: [SkipRecord]

    public init(id: UUID, routineID: UUID, day: LocalDay, startedAt: Date, outcome: RunOutcome,
                wasPaused: Bool, streakEligible: Bool, score: Double?, slotScores: [Double?],
                attempts: [AttemptRecord], laps: [LapRecord], skips: [SkipRecord]) {
        self.id = id
        self.routineID = routineID
        self.day = day
        self.startedAt = startedAt
        self.outcome = outcome
        self.wasPaused = wasPaused
        self.streakEligible = streakEligible
        self.score = score
        self.slotScores = slotScores
        self.attempts = attempts
        self.laps = laps
        self.skips = skips
    }
}
