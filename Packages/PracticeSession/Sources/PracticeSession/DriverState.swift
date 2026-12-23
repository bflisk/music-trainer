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
