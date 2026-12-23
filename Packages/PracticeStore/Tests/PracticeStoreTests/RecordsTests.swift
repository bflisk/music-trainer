import XCTest
import Foundation
import PracticeStore
import PracticeModel

private extension RecordedPass {
    static var allRaw: [String] { [RecordedPass.normal, .audible, .silent].map(\.rawValue) }
}

final class RecordsTests: XCTestCase {
    func testARunSurvivesJSON() throws {
        let attempt = Make.attempt(verdict: .pass, score: 87.5, label: "maj7",
                                   measurements: [Make.timing(-12)], gapDrift: 1.5)
        let lap = LapRecord(slotIndex: 0, motifID: Make.motif, routineLap: 1, motifLap: 1, attempts: 1,
                            highestClean: 100, succeeded: true, isExtra: false)
        let skip = SkipRecord(slotIndex: 1, routineLap: 1, motifID: Make.otherMotif, reason: .missingMedia)
        let run = RunRecord(id: UUID(), routineID: Make.routine, day: Make.day(22),
                            startedAt: Date(timeIntervalSince1970: 1_797_900_000.25), outcome: .finished,
                            wasPaused: true, streakEligible: true, score: nil, slotScores: [87.5, nil],
                            attempts: [attempt], laps: [lap], skips: [skip])
        let data = try JSONEncoder().encode(run)
        XCTAssertEqual(try JSONDecoder().decode(RunRecord.self, from: data), run)
    }

    func testRawValuesMatchTheEngine() {
        XCTAssertEqual(RecordedPass.allRaw, ["normal", "audible", "silent"])
        XCTAssertEqual(RecordedSkipReason.missingMedia.rawValue, "missingMedia")
        XCTAssertEqual(RecordedSkipReason.emptyPool.rawValue, "emptyPool")
        XCTAssertEqual(ValueUnit(rawValue: "timeout"), .timeout)
        XCTAssertEqual(RunOutcome(rawValue: "quit"), .quit)
    }
}
