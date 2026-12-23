import XCTest
@testable import PracticeEngine
import PracticeModel
import MusicCore

final class RunSummaryTests: XCTestCase {
    private let m120 = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)
    /// Scores 20 on the one-note phrase.
    private let clean = Make.played(60, at: 0)
    /// Scores 15 on the one-note phrase and fails.
    private let late = Make.played(60, at: 85)

    /// Calls `next()` until `.finished`. Answers each attempt. Returns a short name for each segment.
    private func segments(_ r: RoutineRunner, answer: Performance) -> [String] {
        var names: [String] = []
        while true {
            switch r.next() {
            case .countIn(let seconds, _): names.append("countIn \(seconds)")
            case .attempt:
                names.append("attempt")
                r.finishAttempt(answer, responseTimeMs: nil)
            case .rest(let seconds, _): names.append("rest \(seconds)")
            case .skipped(let index): names.append("skipped \(index)")
            case .finished:
                names.append("finished")
                return names
            }
        }
    }

    func testGoalRampScore() {
        var m = Make.motif("phrase", pool: Make.onePhrase(), timeBase: .metered(tempo: 100, beatsPerBar: 4, beatUnit: 4))
        m.progression = CheckedRamp(settings: Settings(values: ["span": .number(8), "step": .number(4),
                                                                "passesToAdvance": .number(1), "triesPerValue": .number(2)]))
        let r = Make.runner([m])
        let answers = [clean, clean, late, late, clean, late]                 // 100, 104, 108, 108, 104, 108
        var i = 0
        loop: while true {
            switch r.next() {
            case .attempt: r.finishAttempt(answers[i], responseTimeMs: nil); i += 1
            case .finished: break loop
            default: continue
            }
        }
        XCTAssertEqual(r.attempts.map { $0.plan.value }, [100, 104, 108, 108, 104, 108])
        XCTAssertEqual(r.attempts.map { $0.result.score }, [20, 20, 15, 15, 20, 15])
        XCTAssertEqual(r.laps[0].highestClean, 104); XCTAssertFalse(r.laps[0].succeeded)
        let s = r.summary()
        XCTAssertEqual(s.score ?? 0, 20.8, accuracy: 1e-9)                    // 20 x 104 / 100
        XCTAssertEqual(s.slotScores.count, 1); XCTAssertTrue(s.streakEligible)
    }

    func testScheduleScoreUsesTheTempoRatio() {
        var m = Make.motif("phrase", pool: Make.onePhrase(), timeBase: .metered(tempo: 100, beatsPerBar: 4, beatUnit: 4))
        m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(8), "step": .number(4)]))
        let r = Make.runner([m]); _ = segments(r, answer: clean)
        XCTAssertEqual(r.summary().score ?? 0, 62.4, accuracy: 1e-9)          // 20 + 20.8 + 21.6
    }

    func testExtrasAndMotifsWithoutPoints() {
        let quiz = Make.motif("noteQuiz", pool: Make.notes([0]))
        let drill = Make.motif("technique", pool: Make.onePhrase(), timeBase: m120)
        let r = Make.runner([quiz, drill])
        _ = r.next(); r.more(); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
        _ = segments(r, answer: Make.played(48, at: 0))
        let s = r.summary()
        XCTAssertEqual(r.attempts.count, 4)                                   // 3 quiz attempts, 1 drill attempt
        XCTAssertEqual(s.slotScores, [20, nil])                               // the two extra attempts earn nothing
        XCTAssertEqual(s.score, 20); XCTAssertEqual(s.motifsWithoutPoints, 1)
        XCTAssertTrue(s.everyAttemptCounted); XCTAssertTrue(s.streakEligible); XCTAssertEqual(s.status, .finished)
    }

    func testPausedQuitAndUncountedRuns() {
        let paused = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
        _ = paused.next(); paused.pause(); _ = paused.resume(); _ = segments(paused, answer: Make.played(48, at: 0))
        XCTAssertNil(paused.summary().score); XCTAssertTrue(paused.summary().streakEligible); XCTAssertTrue(paused.summary().wasPaused)
        let quit = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
        _ = quit.next(); quit.quit()
        XCTAssertNil(quit.summary().score); XCTAssertFalse(quit.summary().streakEligible)
        let silent = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
        _ = segments(silent, answer: .notes([]))
        XCTAssertFalse(silent.summary().everyAttemptCounted); XCTAssertFalse(silent.summary().streakEligible)
        XCTAssertEqual(silent.summary().score, 0)
    }

    func testGapDrift() {
        let times = (0..<8).map { Double($0) * 500 }
        let errors = times.map { -0.02 * $0 }                                 // the user gets earlier and earlier
        XCTAssertEqual(GapDrift.bpm(errorsMs: errors, timesMs: times, tempo: 120, minimumNotes: 8) ?? 0, 2.44898, accuracy: 1e-4)
        XCTAssertNil(GapDrift.bpm(errorsMs: Array(errors.prefix(7)), timesMs: Array(times.prefix(7)), tempo: 120, minimumNotes: 8))
        XCTAssertNil(GapDrift.bpm(errorsMs: [1, 2], timesMs: [5, 5], tempo: 120, minimumNotes: 2))
        XCTAssertEqual(GapDrift.bpm(errorsMs: [3, 3, 3], timesMs: [0, 500, 1000], tempo: 120, minimumNotes: 3) ?? 9, 0, accuracy: 1e-9)
    }

    func testTheRunnerReportsTheGapDrift() {
        func n(_ beat: Double) -> PhraseNote { PhraseNote(pitch: Pitch(midi: 60), startBeat: beat, lengthBeats: 0.5, position: nil, pinned: false) }
        let pool = Pool(targets: [.phrase(Phrase(notes: (0..<16).map { n(Double($0) * 0.5) }))], transposition: [], inversions: false)   // 2 bars of eighth notes
        let gap = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: ["gapStartBar": .number(2), "gapBars": .number(1)]))
        let r = Make.runner([Make.motif("phrase", pool: pool, timeBase: gap)])
        _ = r.next(); _ = r.next()
        let played = (0..<16).map { i -> PlayedNote in
            let target = Double(i) * 250
            let error = i < 8 ? 0 : -0.02 * (target - 2000)                   // the drift starts at the gap
            return PlayedNote(pitch: Pitch(midi: 60), centsError: 0, onsetMs: target + error, endMs: nil)
        }
        r.finishAttempt(.notes(played), responseTimeMs: nil)
        XCTAssertEqual(r.attempts[0].gapDriftBpm ?? 0, 2.44898, accuracy: 1e-4)
        let plain = Make.runner([Make.motif("phrase", pool: pool, timeBase: m120)])
        _ = plain.next(); _ = plain.next(); plain.finishAttempt(.notes(played), responseTimeMs: nil)
        XCTAssertNil(plain.attempts[0].gapDriftBpm)
    }

    func testADurationVisitScoresItsLastLap() {
        var m = Make.motif("noteQuiz", pool: Make.notes([0]))
        m.endCondition = PracticeModel.Duration(settings: Settings(values: ["seconds": .number(20)]))
        let clock = ManualClock(); let r = Make.runner([m], clock: clock)
        loop: while true {
            switch r.next() {
            case .attempt: clock.advance(5); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
            case .rest(let s, _): clock.advance(s)
            case .finished: break loop
            default: XCTFail(); break loop
            }
        }
        XCTAssertEqual(r.attempts.count, 4)                                   // the attempts start at 0, 5.5, 11, and 16.5 seconds
        XCTAssertEqual(r.laps.count, 4)                                       // the last lap has a lap event from the end condition
        XCTAssertEqual(r.laps.map { $0.attempts }, [1, 1, 1, 1])
        XCTAssertEqual(r.laps.map { $0.isExtra }, [false, false, false, false])
        for attempt in r.attempts {
            let plan = attempt.plan
            XCTAssertTrue(r.laps.contains {
                $0.slotIndex == plan.slotIndex && $0.routineLap == plan.routineLap && $0.motifLap == plan.motifLap
            })
        }
        let sum = r.attempts.compactMap { $0.result.score }.reduce(0, +)
        XCTAssertEqual(sum, 80, accuracy: 1e-9)
        XCTAssertEqual(r.summary().score ?? -1, sum, accuracy: 1e-9)
    }
}
