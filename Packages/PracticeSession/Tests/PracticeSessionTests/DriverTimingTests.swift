import XCTest
import MusicCore
import PracticeModel
import PracticeEngine
@testable import PracticeSession

final class DriverTimingTests: XCTestCase {
    func testACountInPlaysOnEveryRouteAndTheWindowFollows() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)])
        f.driver.start()
        XCTAssertPhase(f.driver.state.phase, .countIn(start: 0, end: 2))
        XCTAssertEqual(f.output.requests, [.click(startTime: 0, cues: Transport.countInCues(T.m120))])
        XCTAssertEqual(f.driver.state.plan?.slotIndex, 0)
        f.timeLine.advance(to: 2.01)
        XCTAssertPhase(f.driver.state.phase, .window(start: 2, end: 4))
        XCTAssertEqual(f.driver.state.click, ClickRun(startTime: 2, cues: Transport.attemptCues(seconds: 2, timeBase: T.m120, clip: nil),
                                                      beatsPerBar: 4))
        XCTAssertEqual(f.output.requests.count, 1)                       // the window click is visual only on the speaker
    }

    func testAScoringMeteredMotifWaitsForTheGradeDelayAndGapsOneBar() {
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120, laps: 2)])
        f.notes.play(60, at: 2.0)
        f.driver.start()
        f.timeLine.advance(to: 4.1)
        XCTAssertEqual(f.runner.attempts.count, 0)                       // no report before windowEnd + gradeDelay
        f.timeLine.advance(to: 4.16)
        XCTAssertEqual(f.runner.attempts.map { $0.result.verdict }, [.pass])
        XCTAssertQuery(f.notes.queries.last, from: 1.85, to: 4, zero: 2)
        XCTAssertPhase(f.driver.state.phase, .rest(start: 4, end: 6))     // a rest of 0 becomes a gap of 1 bar
        f.timeLine.advance(to: 6.01)
        XCTAssertPhase(f.driver.state.phase, .window(start: 6, end: 8))
    }

    func testARestOfOneBarCostsNoExtraTimeAtTheNextTempo() {
        var m = T.motif("phrase", pool: T.twoPhrases(), timeBase: T.m120)
        m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(4), "step": .number(4)]))
        let f = Fixture([m])
        let m124 = TimeBase.metered(tempo: 124, beatsPerBar: 4, beatUnit: 4)
        f.driver.start()
        f.timeLine.advance(to: 4.16)
        XCTAssertPhase(f.driver.state.phase, .rest(start: 4, end: 4 + 240.0 / 124.0))
        XCTAssertEqual(f.driver.state.click?.cues, Transport.attemptCues(seconds: 240.0 / 124.0, timeBase: m124, clip: nil))
        f.timeLine.advance(to: 6)
        XCTAssertEqual(f.driver.state.plan?.value, 124)
    }

    func testANonScoringMotifReportsBeforeTheWindowEndsAndLoopsWithNoGap() {
        let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: T.m120, laps: 2)])
        f.notes.play(60, at: 2.5)
        f.driver.start()
        f.timeLine.advance(to: 3.89)
        XCTAssertTrue(f.notes.queries.isEmpty)
        f.timeLine.advance(to: 3.91)
        XCTAssertQuery(f.notes.queries.last, from: 1.85, to: 3.9, zero: 2)
        XCTAssertTrue(f.driver.state.selfGradeOpen)
        XCTAssertNil(f.driver.state.feedback?.result)
        XCTAssertPhase(f.driver.state.phase, .window(start: 2, end: 4))
        f.timeLine.advance(to: 4.01)
        XCTAssertPhase(f.driver.state.phase, .window(start: 4, end: 6))
    }

    func testAFreeScoringMotifRestsThePauseAfterTheReport() {
        let f = Fixture([T.motif("noteQuiz", pool: T.notes([9]), timeBase: T.free5, laps: 2)])
        f.driver.start()
        XCTAssertPhase(f.driver.state.phase, .window(start: 0, end: 5))
        f.timeLine.advance(to: 5.16)
        XCTAssertPhase(f.driver.state.phase, .rest(start: 5.15, end: 5.65))
        f.timeLine.advance(to: 5.66)
        XCTAssertPhase(f.driver.state.phase, .window(start: 5.65, end: 10.65))
    }

    func testAPromptSoundPlaysBeforeTheWindowAndTheGuardDropsEarlyNotesOnTheSpeaker() {
        for headphones in [false, true] {
            let pool = Pool(targets: [.interval(semitones: 7, ascending: true)], transposition: [], inversions: false)
            let f = Fixture([T.motif("intervalQuiz", pool: pool, timeBase: T.free5)], headphones: headphones)
            f.driver.start()
            let root = f.driver.state.plan!.referencePitch!
            XCTAssertPhase(f.driver.state.phase, .prompt(start: 0, end: 1))
            XCTAssertEqual(f.output.requests, [.tones(startTime: 0, tones: [Tone(pitch: root, offsetSeconds: 0, seconds: 1)])])
            f.notes.play(root.midi + 7, at: 1.1)                          // 100 ms into the window: inside the 200 ms guard
            f.timeLine.advance(to: 6.16)
            XCTAssertEqual(f.runner.attempts.first?.result.verdict, headphones ? .pass : .fail)
        }
    }

    func testTheMicClosedByRuleSendsNoNotes() {
        var m = T.motif("chordChanges", pool: T.chords(["maj"]), timeBase: T.m120)
        m.prompt = ChordPrompt(settings: Settings(values: ["audible": .bool(true)]))     // app audio during the answer
        let f = Fixture([m])
        f.driver.start()
        f.timeLine.advance(to: 5.91)
        XCTAssertTrue(f.notes.queries.isEmpty)
        XCTAssertEqual(f.output.requests.count, 1)                       // the count-in only: no backing for a metered chord
    }

    func testAnAudibleClickNeedsHeadphonesAndTheOption() {
        let clicked = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: ["audibleClick": .bool(true)]))
        let phones = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: clicked)], headphones: true)
        phones.driver.start()
        XCTAssertEqual(phones.output.requests.last, .click(startTime: 2, cues: Transport.attemptCues(seconds: 2, timeBase: clicked, clip: nil)))
        let speaker = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: clicked)])
        speaker.driver.start()
        XCTAssertEqual(speaker.output.requests.count, 1)
    }

    func testAClipPlaysOnlyInAnAudiblePass() {
        let clip = ClipTarget(media: SampleRoutines.sampleClipRef, start: 0, end: 4)
        var m = T.motif("mediaLoop", pool: Pool(targets: [.clip(clip)], transposition: [], inversions: false),
                        timeBase: .clip(speed: 1, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2), laps: 3)
        m.prompt = ClipPrompt(settings: Settings(values: ["audiblePasses": .number(1), "silentPasses": .number(1)]))
        let f = Fixture([m])
        f.driver.start()
        XCTAssertPhase(f.driver.state.phase, .countIn(start: 0, end: 2))
        XCTAssertEqual(f.output.requests, [.clip(clip, startTime: 2, speed: 1)])     // the clip count-in is silent
        f.timeLine.advance(to: 5.91)                                     // pass 2 is silent
        XCTAssertEqual(f.output.requests.count, 1)
        f.timeLine.advance(to: 9.91)                                     // pass 3 is audible
        XCTAssertEqual(f.output.requests.last, .clip(clip, startTime: 10, speed: 1))
    }

    func testALateWakeNeverSchedulesASoundInThePast() {
        let clicked = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: ["audibleClick": .bool(true)]))
        let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: clicked, laps: 2)], headphones: true, defaults: .standard)
        f.driver.start()                                                 // count-in 0.05...2.05, window 2.05...4.05
        f.timeLine.advance(to: 2.06)
        f.timeLine.lateBy = 3
        f.timeLine.advance(to: 3.96)                                     // the report is due at 3.95 and fires at 6.95
        f.timeLine.lateBy = 0
        for (request, at) in zip(f.output.requests, f.output.calledAt) {
            switch request {
            case .click(let t, _), .tones(let t, _), .clip(_, let t, _): XCTAssertGreaterThanOrEqual(t, at)
            }
        }
        f.timeLine.advance(to: 7.01)
        XCTAssertPhase(f.driver.state.phase, .window(start: 7, end: 9))  // max(4.05, 6.95 + 0.05)
    }

    func testAWindowShorterThanTheLeadReportsAtTheWindowStart() {
        var d = testDefaults; d.leadMs = 3000
        let f = Fixture([T.motif("technique", pool: T.onePhrase(), timeBase: T.m120)], defaults: d)
        f.driver.start()
        f.timeLine.advance(to: 2.01)
        XCTAssertQuery(f.notes.queries.last, from: 1.85, to: 2, zero: 2)
        XCTAssertPhase(f.driver.state.phase, .finalGrade(until: 5))
    }

    func testTheNextAttemptNeverStartsBeforeTheReport() {
        var d = testDefaults; d.gradeDelayMs = 5000
        let f = Fixture([T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120, laps: 2)], defaults: d)
        f.driver.start()
        f.timeLine.advance(to: 9.01)                                     // the report is at 4 + 5
        XCTAssertPhase(f.driver.state.phase, .rest(start: 4, end: 10))    // 3 bars cover 5 s
    }
}
