import Foundation
import PracticeStore
import PracticeModel

enum Make {
    static let motif = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!
    static let otherMotif = UUID(uuidString: "00000000-0000-0000-0000-0000000000A2")!
    static let routine = UUID(uuidString: "00000000-0000-0000-0000-0000000000B1")!
    static let otherRoutine = UUID(uuidString: "00000000-0000-0000-0000-0000000000B2")!

    static func day(_ d: Int) -> LocalDay {
        LocalDay(year: 2026, month: 12, day: d)
    }

    static func timing(_ ms: Double) -> PracticeModel.Measurement {
        PracticeModel.Measurement(targetIndex: 0, correct: true, centsError: 0,
                                  timingErrorMs: ms, responseTimeMs: nil)
    }

    static func attempt(item: String = "i0", verdict: Verdict? = nil, score: Double? = nil, value: Double = 100,
                        version: Int = 1, motif: UUID = Make.motif, label: String? = nil,
                        measurements: [PracticeModel.Measurement] = [], gapDrift: Double? = nil,
                        seconds: Double = 2, isExtra: Bool = false) -> AttemptRecord {
        AttemptRecord(slotIndex: 0, motifID: motif, contentVersion: version, routineLap: 1, motifLap: 1,
                      itemID: item, label: label, value: value, base: 100, unit: .tempo, pass: .normal,
                      isExtra: isExtra, counted: true, micClosedByRule: false, seconds: seconds,
                      gapDriftBpm: gapDrift, evaluatorKind: "detector", scoreSettings: .empty,
                      result: AttemptResult(verdict: verdict, score: score, measurements: measurements))
    }

    static func run(day: LocalDay, order: Int = 0, routine: UUID = Make.routine, eligible: Bool = true,
                    id: UUID = UUID(), score: Double? = nil, attempts: [AttemptRecord] = []) -> RunRecord {
        RunRecord(id: id, routineID: routine, day: day,
                  startedAt: Date(timeIntervalSince1970: Double(day.dayNumber * 86400 + order)),
                  outcome: .finished, wasPaused: false, streakEligible: eligible, score: score,
                  slotScores: [], attempts: attempts, laps: [], skips: [])
    }
}
