import XCTest
import MusicCore
import PracticeModel
import PracticeEngine
@testable import PracticeSession

final class DriverControlTests: XCTestCase {
    func testATapInTheWindowEndsItAndGradesTheChoice() {
        let f = Fixture([T.motif("earQuiz", pool: T.chords(["maj", "min"]), timeBase: T.free5)])
        f.driver.start()
        let answer = f.driver.state.plan!.target.answerLabel
        let wrong = f.driver.state.plan!.buttons.first { $0 != answer }!
        XCTAssertPhase(f.driver.state.phase, .prompt(start: 0, end: 2))
        f.timeLine.advance(to: 1); f.driver.tap(answer)                  // before the window: ignored
        f.timeLine.advance(to: 3); f.driver.tap(answer)
        XCTAssertPhase(f.driver.state.phase, .window(start: 2, end: 3))
        f.driver.tap(wrong)                                              // a second tap: ignored
        f.timeLine.advance(to: 3.16)
        XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.pass])
        XCTAssertEqual(f.runner.attempts[0].result.measurements[0].responseTimeMs!, 1000, accuracy: 1e-6)
        f.driver.tap(wrong)                                              // after the report: ignored
        XCTAssertEqual(f.runner.attempts.count, 1)
    }

    func testNoTapGivesNoAnswer() {
        let f = Fixture([T.motif("earQuiz", pool: T.chords(["maj", "min"]), timeBase: T.free5)])
        f.driver.start()
        f.timeLine.advance(to: 7.16)
        XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.fail])
        XCTAssertEqual(f.runner.attempts.map { $0.counted }, [false])
    }

    func testAFreeMicWindowEndsAtTheFirstPassingNote() {
        let f = Fixture([T.motif("noteQuiz", pool: T.notes([9]), timeBase: T.free5)])
        f.notes.play(60, at: 0.5); f.notes.play(57, at: 1.0)
        f.driver.start()
        f.timeLine.advance(to: 0.5); f.notes.onNote?()
        XCTAssertPhase(f.driver.state.phase, .window(start: 0, end: 5))
        f.timeLine.advance(to: 1.0); f.notes.onNote?()
        XCTAssertPhase(f.driver.state.phase, .window(start: 0, end: 1))
        f.timeLine.advance(to: 1.16)
        XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.pass])
    }

    func testStrictEndsAtTheFirstNote() {
        let strict = TimeBase.free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: true)
        let f = Fixture([T.motif("noteQuiz", pool: T.notes([9]), timeBase: strict)])
        f.notes.play(60, at: 0.5)
        f.driver.start()
        f.timeLine.advance(to: 0.5); f.notes.onNote?()
        XCTAssertPhase(f.driver.state.phase, .window(start: 0, end: 0.5))
        f.timeLine.advance(to: 0.66)
        XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.fail])
    }

    func testASelfGradeTapGradesTheLastAttemptAndTheFinalOneWaits() {
        let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: T.m120, laps: 2)])
        f.notes.play(60, at: 2.1); f.notes.play(60, at: 4.1)
        f.driver.start()
        f.timeLine.advance(to: 3.91)
        f.driver.selfGrade(.pass)
        XCTAssertEqual(f.driver.state.feedback?.selfGrade, .pass)
        f.timeLine.advance(to: 5.91)
        XCTAssertPhase(f.driver.state.phase, .finalGrade(until: 8.9))
        XCTAssertTrue(f.driver.state.selfGradeOpen)
        f.driver.selfGrade(.fail)
        f.timeLine.advance(to: 8.91)
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.pass, .fail])
        XCTAssertEqual(f.finishCount, 1)
    }

    func testARunWithNoOpenSelfGradeFinishesAtOnce() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
        f.notes.play(60, at: 2.0)
        f.driver.start()
        f.timeLine.advance(to: 4.16)
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(f.driver.state.summary?.status, .finished)
    }

    func testASelfGradeOutsideTheOpenZoneIsIgnored() {
        let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: T.m120)])
        f.driver.start()
        f.timeLine.advance(to: 2.5)
        let before = f.driver.state
        f.driver.selfGrade(.pass)
        XCTAssertEqual(f.driver.state, before)
        f.timeLine.advance(to: 20)
        f.driver.selfGrade(.pass)
        XCTAssertNil(f.runner.attempts.first?.result.verdict)
    }

    func testMoreAddsLapsToTheShownMotif() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
        f.driver.start()
        f.timeLine.advance(to: 2.5)
        var changes = 0
        f.driver.onChange = { _ in changes += 1 }
        f.driver.more()
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(f.driver.state.progress, .laps(current: 1, total: 3))
        f.timeLine.advance(to: 20)
        XCTAssertEqual(f.runner.attempts.count, 3)
        XCTAssertEqual(f.driver.state.phase, .finished)
    }

    func testMoreIsIgnoredAfterTheRunnerLeftTheShownMotif() {
        let a = T.motif("technique", pool: T.onePhrase(), timeBase: T.m120)
        let b = T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)
        let f = Fixture([a, b])
        f.driver.start()
        f.timeLine.advance(to: 3.95)                                     // A reported at 3.9; the runner is in B; the screen shows A
        XCTAssertEqual(f.driver.state.plan?.slotIndex, 0)
        f.driver.more()
        f.timeLine.advance(to: 30)
        XCTAssertEqual(f.runner.attempts.filter { $0.plan.slotIndex == 1 }.count, 1)
    }

    func testPauseStopsSoundAndResumeRepeatsThePlanAfterACountIn() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
        f.driver.start()
        f.timeLine.advance(to: 2.5)
        let plan = f.driver.state.plan
        f.driver.pause()
        XCTAssertEqual(f.output.stopCount, 1)
        XCTAssertEqual(f.driver.state.phase, .paused)
        XCTAssertEqual(f.runner.status, .paused)
        XCTAssertFalse(f.timeLine.hasPendingWake)
        f.timeLine.advance(to: 10)
        f.driver.resume()
        XCTAssertPhase(f.driver.state.phase, .countIn(start: 10, end: 12))
        XCTAssertEqual(f.output.requests.last, .click(startTime: 10, cues: Transport.countInCues(T.m120)))
        f.timeLine.advance(to: 12.01)
        XCTAssertPhase(f.driver.state.phase, .window(start: 12, end: 14))
        XCTAssertEqual(f.driver.state.plan, plan)
    }

    func testQuitEndsTheRunAsAQuit() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
        f.driver.start()
        f.timeLine.advance(to: 2.5)
        f.driver.quit()
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(f.driver.state.summary?.status, .quit)
        XCTAssertEqual(f.output.stopCount, 1)
        XCTAssertEqual(f.finishCount, 1)
        f.driver.quit()
        XCTAssertEqual(f.output.stopCount, 1)
        XCTAssertEqual(f.finishCount, 1)
    }

    func testAResumeAfterTheLimitEndsTheRun() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
        f.driver.start()
        f.timeLine.advance(to: 2.5)
        f.driver.pause()
        f.timeLine.advance(to: 2.5 + 1801)
        f.driver.resume()
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(f.driver.state.summary?.status, .quit)
    }

    func testQuitDuringTheFinalGradeFinishesAtOnce() {
        let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: T.m120)])
        f.driver.start()
        f.timeLine.advance(to: 3.91)
        XCTAssertPhase(f.driver.state.phase, .finalGrade(until: 6.9))
        f.driver.quit()
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(f.driver.state.summary?.status, .finished)
    }

    func testPauseIsIgnoredWhenNotRunning() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
        f.driver.pause()
        XCTAssertEqual(f.driver.state.phase, .ready)
        f.driver.start()
        f.timeLine.advance(to: 20)
        XCTAssertEqual(f.driver.state.phase, .finished)
        let stops = f.output.stopCount
        f.driver.pause()
        XCTAssertEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(f.output.stopCount, stops)
        XCTAssertEqual(stops, 0)
    }

    func testMoreDuringAGapStaysOnTheScreenWhenTheNextLapOpens() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120, laps: 2)])
        f.driver.start()
        f.timeLine.advance(to: 5)
        XCTAssertPhase(f.driver.state.phase, .rest(start: 4, end: 6))
        f.driver.more()
        f.timeLine.advance(to: 6.01)
        XCTAssertPhase(f.driver.state.phase, .window(start: 6, end: 8))
        XCTAssertEqual(f.driver.state.progress, .laps(current: 2, total: 4))
    }

    func testASecondResumeInsideTheScheduleLeadChangesNothing() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)], defaults: .standard)
        f.driver.start()
        f.timeLine.advance(to: 2.5)
        f.driver.pause()
        f.timeLine.advance(to: 10)
        f.driver.resume()
        f.driver.resume()
        XCTAssertNotEqual(f.driver.state.phase, .finished)
        XCTAssertEqual(f.finishCount, 0)
        f.timeLine.advance(to: 10.06)
        if case .countIn = f.driver.state.phase {} else { XCTFail("expected a count-in, got \(f.driver.state.phase)") }
    }
}
