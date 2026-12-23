import Foundation

public struct SessionDefaults: Equatable, Sendable {
    public var gradeDelayMs: Double          // 150
    public var leadMs: Double                // 100
    public var finalGradeSeconds: Double     // 3
    public var scheduleLeadMs: Double        // 50
    public var arpeggioStepSeconds: Double   // 0.12

    public init(gradeDelayMs: Double, leadMs: Double, finalGradeSeconds: Double, scheduleLeadMs: Double,
                arpeggioStepSeconds: Double) {
        self.gradeDelayMs = gradeDelayMs
        self.leadMs = leadMs
        self.finalGradeSeconds = finalGradeSeconds
        self.scheduleLeadMs = scheduleLeadMs
        self.arpeggioStepSeconds = arpeggioStepSeconds
    }

    public static let standard = SessionDefaults(
        gradeDelayMs: 150, leadMs: 100, finalGradeSeconds: 3, scheduleLeadMs: 50, arpeggioStepSeconds: 0.12)
}
