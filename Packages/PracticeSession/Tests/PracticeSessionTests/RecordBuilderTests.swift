import XCTest
import MusicCore
import PracticeModel
import PracticeEngine
import PracticeStore
@testable import PracticeSession

final class RecordBuilderTests: XCTestCase {
    private struct Fixture {
        let motifs: [PracticeModel.Motif]
        let runner: RoutineRunner
        let summary: RunSummary
    }

    private let routineID = UUID()
    private let runID = UUID()
    private let started = Date(timeIntervalSince1970: 1_000)
    private let day = LocalDay(year: 2026, month: 12, day: 23)

    private func makeMotifs() -> [PracticeModel.Motif] {
        let ref = MediaRef(id: UUID(), source: .localFile, displayName: "clip", durationSeconds: 30, youTubeID: nil)
        let clipPool = Pool(targets: [.clip(ClipTarget(media: ref, start: 0, end: 10))], transposition: [], inversions: false)
        return [
            T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120),
            T.motif("earQuiz", pool: T.chords(["maj", "min"]), timeBase: T.free5),
            T.motif("mediaLoop", pool: clipPool, timeBase: .clip(speed: 1, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2)),
        ]
    }

    private func clipRef(_ motif: PracticeModel.Motif) -> UUID {
        guard case .clip(let clip)? = motif.pool.targets.first else { preconditionFailure("not a clip") }
        return clip.media.id
    }

    /// Runs the fixture. `quitAfterFirstAttempt` quits after the first attempt.
    private func play(quitAfterFirstAttempt: Bool = false) -> Fixture {
        let motifs = makeMotifs()
        let clock = ManualClock()
        let runner = T.runner(motifs, clock: clock, missing: [clipRef(motifs[2])])
        var steps = 0
        loop: while steps < 500 {
            steps += 1
            switch runner.next() {
            case .countIn(let seconds, _), .rest(let seconds, _):
                clock.advance(seconds)
            case .attempt(let plan):
                clock.advance(plan.promptSeconds + plan.listenSeconds)
                if plan.buttons.isEmpty {
                    let note = PlayedNote(pitch: Pitch(midi: 60), centsError: 0, onsetMs: 0, endMs: nil)
                    runner.finishAttempt(.notes([note]), responseTimeMs: nil)
                } else {
                    runner.finishAttempt(.choice(plan.target.answerLabel), responseTimeMs: 100)
                }
                if quitAfterFirstAttempt {
                    runner.quit()
                    break loop
                }
            case .skipped:
                break
            case .finished:
                break loop
            }
        }
        return Fixture(motifs: motifs, runner: runner, summary: runner.summary())
    }

    private func build(_ f: Fixture) -> RunRecord {
        RecordBuilder.record(id: runID, routineID: routineID, motifs: f.motifs, startedAt: started, day: day,
                             summary: f.summary, attempts: f.runner.attempts, laps: f.runner.laps, skips: f.runner.skips)
    }

    func testAttemptRecordsTakeTheirFieldsFromThePlanAndTheMotif() {
        let f = play()
        let record = build(f)
        XCTAssertEqual(record.attempts.count, 2)
        let first = record.attempts[0]
        XCTAssertEqual(first.unit, .tempo)
        XCTAssertNil(first.label)
        XCTAssertEqual(first.pass, .normal)
        XCTAssertEqual(first.seconds, 2)
        XCTAssertEqual(first.evaluatorKind, "detector")
        XCTAssertEqual(first.scoreSettings, f.motifs[0].evaluator.box.settings)
        let second = record.attempts[1]
        let plan = f.runner.attempts[1].plan
        XCTAssertEqual(second.unit, .timeout)
        XCTAssertEqual(second.label, plan.target.answerLabel)
        XCTAssertEqual(second.seconds, 2 + 5)
        XCTAssertEqual(second.evaluatorKind, "choice")
    }

    func testLapsAndSkipsGetTheirMotifIDs() {
        let f = play()
        let record = build(f)
        XCTAssertEqual(record.laps[0].motifID, f.motifs[0].id)
        XCTAssertEqual(record.skips, [SkipRecord(slotIndex: 2, routineLap: 1, motifID: f.motifs[2].id, reason: .missingMedia)])
    }

    func testTheRunFieldsComeFromTheSummary() {
        let f = play()
        let record = build(f)
        XCTAssertEqual(record.id, runID)
        XCTAssertEqual(record.routineID, routineID)
        XCTAssertEqual(record.day, day)
        XCTAssertEqual(record.startedAt, started)
        XCTAssertEqual(record.outcome, .finished)
        XCTAssertEqual(record.score, f.summary.score)
        XCTAssertEqual(record.slotScores, f.summary.slotScores)
        XCTAssertEqual(record.streakEligible, f.summary.streakEligible)
        XCTAssertEqual(record.wasPaused, f.summary.wasPaused)
    }

    func testAQuitRunHasTheOutcomeQuit() {
        let f = play(quitAfterFirstAttempt: true)
        let record = build(f)
        XCTAssertEqual(record.outcome, .quit)
        XCTAssertNil(record.score)
    }

    func testUnits() {
        XCTAssertEqual(RecordBuilder.unit(.metered), .tempo)
        XCTAssertEqual(RecordBuilder.unit(.clip), .speed)
        XCTAssertEqual(RecordBuilder.unit(.free), .timeout)
    }
}
