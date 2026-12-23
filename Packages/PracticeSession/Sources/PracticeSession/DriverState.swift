import Foundation
import PracticeModel
import PracticeEngine

public enum VisitProgress: Equatable, Sendable {
    case laps(current: Int, total: Int)                  // LapCount: plan.motifLap of laps + extra laps
    case time(startedAt: Double, limitSeconds: Double)   // Duration: the first window start of the visit; seconds + extra
}

public struct AttemptFeedback: Equatable, Sendable {
    public let plan: AttemptPlan
    public let result: AttemptResult?              // nil while a self-grade waits
    public let selfGrade: Verdict?

    public init(plan: AttemptPlan, result: AttemptResult?, selfGrade: Verdict?) {
        self.plan = plan
        self.result = result
        self.selfGrade = selfGrade
    }
}

public enum DriverPhase: Equatable, Sendable {
    case ready
    case countIn(start: Double, end: Double)
    case prompt(start: Double, end: Double)        // the prompt sound plays, the window has not opened
    case window(start: Double, end: Double)        // the end moves earlier after a tap or an early end
    case rest(start: Double, end: Double)
    case paused
    case finalGrade(until: Double)                 // the last self-grade stays open
    case finished
}

public struct ClickRun: Equatable, Sendable {
    public let startTime: Double
    public let cues: [Cue]
    public let beatsPerBar: Int                    // 1 for a time base that is not metered

    public init(startTime: Double, cues: [Cue], beatsPerBar: Int) {
        self.startTime = startTime
        self.cues = cues
        self.beatsPerBar = beatsPerBar
    }
}

public struct DriverState: Equatable, Sendable {
    public var phase: DriverPhase
    public var plan: AttemptPlan?                  // the attempt that the screen shows
    public var progress: VisitProgress?
    public var click: ClickRun?
    public var feedback: AttemptFeedback?
    public var selfGradeOpen: Bool
    public var summary: RunSummary?

    public init(phase: DriverPhase, plan: AttemptPlan?, progress: VisitProgress?, click: ClickRun?,
                feedback: AttemptFeedback?, selfGradeOpen: Bool, summary: RunSummary?) {
        self.phase = phase
        self.plan = plan
        self.progress = progress
        self.click = click
        self.feedback = feedback
        self.selfGradeOpen = selfGradeOpen
        self.summary = summary
    }

    public static let initial = DriverState(phase: .ready, plan: nil, progress: nil, click: nil,
                                            feedback: nil, selfGradeOpen: false, summary: nil)
}
