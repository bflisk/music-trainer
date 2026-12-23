import Foundation
import MusicCore
import PracticeModel

public enum PassKind: String, Codable, Sendable { case normal, audible, silent }

public struct AttemptPlan: Equatable, Sendable {
    public let slotIndex: Int
    public let motifID: UUID
    public let contentVersion: Int
    public let routineLap: Int                 // from 1
    public let motifLap: Int                   // from 1, inside one visit of the slot
    public let itemID: String
    public let target: Target                  // what the prompt presents
    public let gradedTarget: Target            // what the evaluator receives
    public let referencePitch: Pitch?          // the root of an interval
    public let value: Double                   // the tempo, the speed, or the timeout of this attempt
    public let base: Double                    // the base value of the motif
    public let timeBase: TimeBase              // the time base of the motif with the attempt value applied
    public let passKind: PassKind
    public let micOpen: Bool
    public let isExtra: Bool
    public let promptSeconds: Double
    public let listenSeconds: Double
    public let acceptedLabels: [String]
    public let buttons: [String]

    public init(slotIndex: Int, motifID: UUID, contentVersion: Int, routineLap: Int, motifLap: Int, itemID: String,
                target: Target, gradedTarget: Target, referencePitch: Pitch?, value: Double, base: Double, timeBase: TimeBase,
                passKind: PassKind, micOpen: Bool, isExtra: Bool, promptSeconds: Double, listenSeconds: Double,
                acceptedLabels: [String], buttons: [String]) {
        self.slotIndex = slotIndex
        self.motifID = motifID
        self.contentVersion = contentVersion
        self.routineLap = routineLap
        self.motifLap = motifLap
        self.itemID = itemID
        self.target = target
        self.gradedTarget = gradedTarget
        self.referencePitch = referencePitch
        self.value = value
        self.base = base
        self.timeBase = timeBase
        self.passKind = passKind
        self.micOpen = micOpen
        self.isExtra = isExtra
        self.promptSeconds = promptSeconds
        self.listenSeconds = listenSeconds
        self.acceptedLabels = acceptedLabels
        self.buttons = buttons
    }
}

public enum Segment: Equatable, Sendable {
    case countIn(seconds: Double, timeBase: TimeBase)
    case attempt(AttemptPlan)
    case rest(seconds: Double, timeBase: TimeBase)
    case skipped(slotIndex: Int)
    case finished
}

public struct AttemptEvent: Equatable, Sendable {
    public let plan: AttemptPlan
    public let result: AttemptResult
    public let counted: Bool                   // the attempt counts for the streak
    public let micClosedByRule: Bool
    public let gapDriftBpm: Double?

    public init(plan: AttemptPlan, result: AttemptResult, counted: Bool, micClosedByRule: Bool, gapDriftBpm: Double?) {
        self.plan = plan
        self.result = result
        self.counted = counted
        self.micClosedByRule = micClosedByRule
        self.gapDriftBpm = gapDriftBpm
    }
}

/// One lap of a motif.
/// `highestClean` and `succeeded` do not include the late verdict of the last attempt of the lap.
/// The `AttemptEvent` of that attempt carries its verdict.
/// A lap that the runner records when a time limit ends the motif is partial.
/// For such a lap, `succeeded == false` does not mean that the ramp failed.
public struct LapEvent: Equatable, Sendable {
    public let slotIndex: Int
    public let routineLap: Int
    public let motifLap: Int
    public let attempts: Int
    public let highestClean: Double?
    public let succeeded: Bool
    public let isExtra: Bool

    public init(slotIndex: Int, routineLap: Int, motifLap: Int, attempts: Int, highestClean: Double?,
                succeeded: Bool, isExtra: Bool) {
        self.slotIndex = slotIndex
        self.routineLap = routineLap
        self.motifLap = motifLap
        self.attempts = attempts
        self.highestClean = highestClean
        self.succeeded = succeeded
        self.isExtra = isExtra
    }
}

public enum SkipReason: String, Codable, Sendable { case missingMedia, emptyPool }

public struct SkipEvent: Equatable, Sendable {
    public let slotIndex: Int
    public let routineLap: Int
    public let motifID: UUID
    public let reason: SkipReason

    public init(slotIndex: Int, routineLap: Int, motifID: UUID, reason: SkipReason) {
        self.slotIndex = slotIndex
        self.routineLap = routineLap
        self.motifID = motifID
        self.reason = reason
    }
}

public enum RunStatus: String, Sendable { case ready, running, paused, finished, quit }

public enum RunnerError: Error, Equatable { case invalidRoutine }
