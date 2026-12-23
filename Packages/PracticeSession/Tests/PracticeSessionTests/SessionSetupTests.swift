import XCTest
import MusicCore
import PracticeModel
import PracticeEngine
import PracticeStore
@testable import PracticeSession

final class SessionSetupTests: XCTestCase {
    private func sampleMotif(_ id: UUID) -> PracticeModel.Motif {
        SampleRoutines.library().motifs[id]!
    }

    func testEffectiveMotifsApplyTheSlotOverrides() throws {
        let motif = T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)
        let slot = Slot(id: UUID(), motifID: motif.id, baseValue: 100, progression: nil, endCondition: nil)
        let routine = Routine(id: UUID(), name: "r", instrument: .guitar6, laps: 1, slots: [slot])
        let result = try SessionSetup.effectiveMotifs(
            routine: routine, library: MotifLibrary(motifs: [motif.id: motif]), registry: .engine)
        XCTAssertEqual(result.count, 1)
        XCTAssertEqual(result[0].timeBase.baseValue, 100)
        XCTAssertEqual(result[0].id, motif.id)
    }

    func testIssuesListOnlyTheSlotsWithProblems() {
        let good = T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)
        let empty = T.motif("phrase", pool: Pool(targets: [], transposition: [], inversions: false), timeBase: T.m120)
        let issues = SessionSetup.issues(motifs: [good, empty], instrument: .guitar6, media: AllMedia())
        XCTAssertEqual(issues, [1: [.emptyPool]])
    }

    func testTheSampleRoutinesHaveNoIssues() throws {
        let library = SampleRoutines.library()
        for routine in SampleRoutines.routines() {
            let motifs = try SessionSetup.effectiveMotifs(routine: routine, library: library, registry: .engine)
            XCTAssertEqual(SessionSetup.issues(motifs: motifs, instrument: routine.instrument,
                                               media: AllMedia(missing: [])), [:], routine.name)
        }
    }

    func testUsesMic() {
        XCTAssertTrue(SessionSetup.usesMic([sampleMotif(SampleIDs.noteQuiz)]))
        XCTAssertFalse(SessionSetup.usesMic([sampleMotif(SampleIDs.earQuiz), sampleMotif(SampleIDs.mediaLoop)]))
    }

    func testStatsAreKeyedByMotif() {
        let a = T.motif("noteQuiz", pool: T.notes([0]))
        let b = T.motif("noteQuiz", pool: T.notes([0]))
        func attempt(_ motif: PracticeModel.Motif, _ verdict: Verdict) -> AttemptRecord {
            AttemptRecord(
                slotIndex: 0, motifID: motif.id, contentVersion: motif.contentVersion, routineLap: 1, motifLap: 1,
                itemID: "0/0/0", label: nil, value: 5, base: 5, unit: .timeout, pass: .normal, isExtra: false,
                counted: true, micClosedByRule: false, seconds: 1, gapDriftBpm: nil, evaluatorKind: "detector",
                scoreSettings: .empty,
                result: AttemptResult(verdict: verdict, score: nil, measurements: []))
        }
        func run(_ attempts: [AttemptRecord], at seconds: Double) -> RunRecord {
            RunRecord(id: UUID(), routineID: UUID(), day: LocalDay(year: 2026, month: 12, day: 23),
                      startedAt: Date(timeIntervalSince1970: seconds), outcome: .finished, wasPaused: false,
                      streakEligible: true, score: nil, slotScores: [], attempts: attempts, laps: [], skips: [])
        }
        let runs = [run([attempt(a, .fail)], at: 1), run([attempt(b, .pass)], at: 2)]
        let stats = SessionSetup.stats(runs: runs, motifs: [a, b])
        XCTAssertEqual(stats[a.id]!.recentVerdicts(itemID: "0/0/0"), [.fail])
        XCTAssertEqual(stats[b.id]!.recentVerdicts(itemID: "0/0/0"), [.pass])
    }
}
