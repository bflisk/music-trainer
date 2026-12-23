import Foundation
import PracticeModel
import PracticeEngine
import PracticeStore

/// Turns runner events into a `RunRecord`. `PracticeStore` and `PracticeEngine` do not depend on each other, so the host converts.
public enum RecordBuilder {
    /// `motifs` are the effective motifs by slot index. The outcome is `.finished` for a finished run, else `.quit`.
    public static func record(id: UUID, routineID: UUID, motifs: [PracticeModel.Motif], startedAt: Date, day: LocalDay,
                              summary: RunSummary, attempts: [AttemptEvent], laps: [LapEvent], skips: [SkipEvent]) -> RunRecord {
        RunRecord(
            id: id, routineID: routineID, day: day, startedAt: startedAt,
            outcome: summary.status == .finished ? .finished : .quit,
            wasPaused: summary.wasPaused, streakEligible: summary.streakEligible,
            score: summary.score, slotScores: summary.slotScores,
            attempts: attempts.map { attemptRecord($0, motif: motifs[$0.plan.slotIndex]) },
            laps: laps.map {
                LapRecord(slotIndex: $0.slotIndex, motifID: motifs[$0.slotIndex].id, routineLap: $0.routineLap,
                          motifLap: $0.motifLap, attempts: $0.attempts, highestClean: $0.highestClean,
                          succeeded: $0.succeeded, isExtra: $0.isExtra)
            },
            skips: skips.map {
                SkipRecord(slotIndex: $0.slotIndex, routineLap: $0.routineLap, motifID: $0.motifID,
                           reason: RecordedSkipReason(rawValue: $0.reason.rawValue) ?? .missingMedia)
            })
    }

    public static func attemptRecord(_ event: AttemptEvent, motif: PracticeModel.Motif) -> AttemptRecord {
        let plan = event.plan
        let box = motif.evaluator.box
        return AttemptRecord(
            slotIndex: plan.slotIndex, motifID: plan.motifID, contentVersion: plan.contentVersion,
            routineLap: plan.routineLap, motifLap: plan.motifLap, itemID: plan.itemID,
            label: motif.response.provides.contains(.choicePerformance) ? plan.target.answerLabel : nil,
            value: plan.value, base: plan.base, unit: unit(motif.timeBase.kind),
            pass: RecordedPass(rawValue: plan.passKind.rawValue) ?? .normal,
            isExtra: plan.isExtra, counted: event.counted, micClosedByRule: event.micClosedByRule,
            seconds: plan.promptSeconds + plan.listenSeconds, gapDriftBpm: event.gapDriftBpm,
            evaluatorKind: box.kind, scoreSettings: box.settings, result: event.result)
    }

    public static func unit(_ kind: TimeBaseKind) -> ValueUnit {
        switch kind {
        case .metered: return .tempo
        case .clip: return .speed
        case .free: return .timeout
        }
    }
}
