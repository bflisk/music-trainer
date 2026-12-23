import XCTest
@testable import PracticeEngine
import PracticeModel
import MusicCore

final class RunnerControlTests: XCTestCase {
    private let m120 = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)

    private func q(_ id: String) -> ChordQuality {
        BuiltInCatalogs.chordQualities.row(id: id)!
    }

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

    func testSelfGradeArrivesOneAttemptLate() {
        var m = Make.motif("technique", pool: Make.onePhrase(), timeBase: m120)
        m.progression = CheckedRamp(settings: Settings(values: ["span": .number(4), "step": .number(4), "passesToAdvance": .number(1)]))
        let r = Make.runner([m])
        func play() -> AttemptPlan? {
            while true {
                switch r.next() {
                case .attempt(let p): r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil); return p
                case .finished: return nil
                default: continue
                }
            }
        }
        XCTAssertEqual(play()?.value, 120)
        XCTAssertEqual(r.attempts.count, 0)                                   // attempt 1 waits for a tap
        r.selfGrade(.pass)                                                    // grades attempt 1
        XCTAssertEqual(play()?.value, 120)                                    // the decision comes one attempt late
        r.selfGrade(.pass)                                                    // grades attempt 2, played at 120
        XCTAssertEqual(play()?.value, 124)
        r.selfGrade(.pass)                                                    // grades attempt 3, played at 124
        XCTAssertEqual(play()?.value, 124)
        XCTAssertNil(play())
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass, .pass, .pass, nil])
        XCTAssertEqual(r.attempts.map { $0.plan.value }, [120, 120, 124, 124])
        XCTAssertEqual(r.laps.count, 1); XCTAssertEqual(r.laps[0].attempts, 4)
        XCTAssertEqual(r.laps[0].highestClean, 124); XCTAssertTrue(r.laps[0].succeeded)
    }

    func testATapDuringTheRestGradesTheLastAttempt() {
        let chords = Pool(targets: [.chord(Chord(root: 0, quality: q("maj"), inversion: 0)), .chord(Chord(root: 7, quality: q("maj"), inversion: 0))],
                          transposition: [], inversions: false)
        let r = Make.runner([Make.motif("chordChanges", pool: chords, timeBase: m120, laps: 2)])
        XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))
        guard case .attempt(let first) = r.next() else { return XCTFail() }
        XCTAssertEqual(first.listenSeconds, 4)
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.next(), .rest(seconds: 2, timeBase: m120))
        r.selfGrade(.fail); r.selfGrade(.pass)                                // the second tap replaces the first
        guard case .attempt = r.next() else { return XCTFail() }
        XCTAssertEqual(r.attempts.count, 0)                                   // attempt 1 still waits
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])
        XCTAssertEqual(r.next(), .finished)
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass, nil])
    }

    func testATapDuringTheNextAttemptGradesTheAttemptBefore() {
        let chords = Pool(targets: [.chord(Chord(root: 0, quality: q("maj"), inversion: 0)), .chord(Chord(root: 7, quality: q("maj"), inversion: 0))],
                          transposition: [], inversions: false)
        let r = Make.runner([Make.motif("chordChanges", pool: chords, timeBase: m120, laps: 2)])
        _ = r.next()                                                          // the count-in
        guard case .attempt = r.next() else { return XCTFail() }
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)          // attempt 1 waits
        XCTAssertEqual(r.next(), .rest(seconds: 2, timeBase: m120))
        guard case .attempt = r.next() else { return XCTFail() }              // attempt 2 has begun
        r.selfGrade(.pass)                                                    // the tap grades attempt 1
        XCTAssertEqual(r.attempts.count, 0)
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])
        r.selfGrade(.fail)                                                    // the tap grades attempt 2
        XCTAssertEqual(r.next(), .finished)
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass, .fail])
    }

    func testATapWithNothingWaitingIsIgnored() {                              // Review Focus 5
        let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
        r.selfGrade(.pass)
        _ = r.next(); r.selfGrade(.pass)
        r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
        r.selfGrade(.fail)
        XCTAssertEqual(r.attempts.map { $0.result.verdict }, [.pass])         // the detector verdict stays
    }

    func testPauseVoidsTheAttemptAndResumesWithACountIn() {
        let r = Make.runner([Make.ordered(Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120, laps: 2))])
        _ = r.next()
        guard case .attempt(let plan) = r.next() else { return XCTFail() }
        r.pause()
        XCTAssertEqual(r.status, .paused); XCTAssertTrue(r.wasPaused)
        XCTAssertEqual(r.next(), .rest(seconds: 0, timeBase: m120))
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)          // the attempt is void
        XCTAssertEqual(r.attempts.count, 0)
        XCTAssertTrue(r.resume())
        XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))
        XCTAssertEqual(r.next(), .attempt(plan))
        r.finishAttempt(Make.played(60, at: 0), responseTimeMs: nil)
        XCTAssertEqual(segments(r, answer: Make.played(60, at: 0)), ["attempt", "finished"])
        XCTAssertEqual(r.attempts.count, 2)
    }

    func testAPauseDoesNotCountForADuration() {
        var m = Make.motif("noteQuiz", pool: Make.notes([0]))
        m.endCondition = PracticeModel.Duration(settings: Settings(values: ["seconds": .number(10)]))
        let clock = ManualClock(); let r = Make.runner([m], clock: clock)
        _ = r.next(); clock.advance(5); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.next(), .rest(seconds: 0.5, timeBase: TimeBase.standard(.free)))
        r.pause(); clock.advance(600); XCTAssertTrue(r.resume())
        guard case .attempt = r.next() else { return XCTFail() }               // 5 seconds have passed, not 605
    }

    func testResumeAfterTheLimitEndsAsAQuit() {
        let clock = ManualClock(); let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))], clock: clock)
        _ = r.next(); r.pause(); clock.advance(1801)
        XCTAssertFalse(r.resume())
        XCTAssertEqual(r.status, .quit); XCTAssertEqual(r.next(), .finished)
    }

    func testQuit() {
        let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
        _ = r.next(); r.quit()
        XCTAssertEqual(r.status, .quit); XCTAssertEqual(r.next(), .finished); XCTAssertFalse(r.resume())
    }

    func testAPausedRunnerReturnsARestWithTheTimeBaseOfTheSlot() {
        let r = Make.runner([Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120)])
        _ = r.next()
        guard case .attempt = r.next() else { return XCTFail() }
        r.pause()
        XCTAssertEqual(r.next(), .rest(seconds: 0, timeBase: m120))
        XCTAssertTrue(r.resume())
        XCTAssertEqual(r.next(), .countIn(seconds: 2, timeBase: m120))
    }
}
