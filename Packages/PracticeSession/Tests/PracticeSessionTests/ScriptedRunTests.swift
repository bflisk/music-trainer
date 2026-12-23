import XCTest
import Foundation
import PracticeModel
import PracticeEngine
import PracticeStore
@testable import PracticeSession

final class ScriptedRunTests: XCTestCase {
    private func play(_ id: UUID) throws -> (Fixture, Routine, [PracticeModel.Motif]) {
        let routine = try XCTUnwrap(SampleRoutines.routines().first { $0.id == id })
        let motifs = try SessionSetup.effectiveMotifs(routine: routine, library: SampleRoutines.library(), registry: .engine)
        let f = Fixture(motifs, defaults: .standard)
        ScriptedPlayer(f).run()
        return (f, routine, motifs)
    }

    private func attempts(_ f: Fixture, slot: Int) -> [AttemptEvent] {
        f.runner.attempts.filter { $0.plan.slotIndex == slot }
    }

    func testFretboardAndEarRunsToTheEnd() throws {
        let (f, _, _) = try play(SampleIDs.fretboardAndEar)
        let summary = f.runner.summary()
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(summary.status, .finished)
        XCTAssertTrue(summary.streakEligible)
        XCTAssertEqual((0..<3).map { attempts(f, slot: $0).count }, [8, 6, 8])
        XCTAssertTrue(f.runner.attempts.allSatisfy { $0.result.verdict == .pass })
    }

    func testTimeAndTechniqueRunsToTheEnd() throws {
        let (f, _, _) = try play(SampleIDs.timeAndTechnique)
        let summary = f.runner.summary()
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(summary.status, .finished)
        XCTAssertTrue(summary.streakEligible)
        XCTAssertEqual(attempts(f, slot: 0).count, 4)
        XCTAssertEqual(attempts(f, slot: 1).map { $0.plan.value }, [72, 80, 88])
        XCTAssertGreaterThanOrEqual(attempts(f, slot: 2).count, 3)
        XCTAssertTrue((attempts(f, slot: 0) + attempts(f, slot: 1)).allSatisfy { $0.result.verdict == .pass })
    }

    func testSongWorkRunsToTheEnd() throws {
        let (f, _, _) = try play(SampleIDs.songWork)
        let summary = f.runner.summary()
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(summary.status, .finished)
        XCTAssertTrue(summary.streakEligible)
        XCTAssertEqual(attempts(f, slot: 0).count, 8)
        XCTAssertEqual(attempts(f, slot: 1).count, 4)
        XCTAssertTrue([7, 8].contains(attempts(f, slot: 2).count), "slot 2: \(attempts(f, slot: 2).count)")
    }

    func testEachRunSavesAndCountsForTheStreak() throws {
        let day = LocalDay(year: 2026, month: 12, day: 23)
        for id in [SampleIDs.fretboardAndEar, SampleIDs.timeAndTechnique, SampleIDs.songWork] {
            let (f, routine, motifs) = try play(id)
            let record = RecordBuilder.record(
                id: UUID(), routineID: routine.id, motifs: motifs, startedAt: Date(timeIntervalSince1970: 0), day: day,
                summary: f.runner.summary(), attempts: f.runner.attempts, laps: f.runner.laps, skips: f.runner.skips)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).json")
            defer { try? FileManager.default.removeItem(at: url) }
            let store = try PracticeHistoryStore(url: url)
            try store.add(record)
            let reopened = try PracticeHistoryStore(url: url)
            XCTAssertEqual(reopened.runs(routineID: routine.id).count, 1, routine.name)
            XCTAssertEqual(reopened.streak(routineID: routine.id, today: day), 1, routine.name)
        }
    }
}
