import XCTest
@testable import PracticeEngine
import PracticeModel
import MusicCore

final class RunnerCoreTests: XCTestCase {
    private let m120 = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)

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

    func testFreeNoteQuizThreeLaps() {
        let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]), laps: 3)])
        XCTAssertEqual(r.status, .ready)
        guard case .attempt(let first) = r.next() else { return XCTFail() }
        XCTAssertEqual(first.value, 5); XCTAssertEqual(first.base, 5); XCTAssertEqual(first.listenSeconds, 5)
        XCTAssertEqual(first.promptSeconds, 0); XCTAssertEqual(first.routineLap, 1); XCTAssertEqual(first.motifLap, 1)
        XCTAssertEqual(first.itemID, "0/0/0"); XCTAssertTrue(first.micOpen); XCTAssertFalse(first.isExtra)
        XCTAssertEqual(r.next(), .attempt(first))                             // the attempt in progress comes back
        r.finishAttempt(Make.played(48, at: 800), responseTimeMs: nil)
        XCTAssertEqual(segments(r, answer: Make.played(48, at: 800)), ["rest 0.5", "attempt", "rest 0.5", "attempt", "finished"])
        XCTAssertEqual(r.status, .finished)
        XCTAssertEqual(r.attempts.count, 3); XCTAssertEqual(r.laps.count, 3)
        XCTAssertEqual(r.attempts[0].result.verdict, .pass); XCTAssertEqual(r.attempts[0].result.score, 20)
        XCTAssertTrue(r.attempts.allSatisfy { $0.counted })
        XCTAssertEqual(r.laps[2].motifLap, 3); XCTAssertEqual(r.laps[2].attempts, 1)
    }

    func testMeteredCountInAndRoutineLaps() {
        let r = Make.runner([Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120, laps: 2)], laps: 2)
        XCTAssertEqual(segments(r, answer: Make.played(60, at: 0)),
                       ["countIn 2.0", "attempt", "attempt", "countIn 2.0", "attempt", "attempt", "finished"])
        XCTAssertEqual(r.attempts.map { $0.plan.routineLap }, [1, 1, 2, 2])
        XCTAssertEqual(r.attempts.map { $0.plan.motifLap }, [1, 2, 1, 2])
        XCTAssertEqual(r.attempts[0].plan.listenSeconds, 2)
    }

    func testCountInBetweenMotifs() {
        let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0])),
                             Make.motif("phrase", pool: Make.onePhrase(), timeBase: m120)])
        XCTAssertEqual(segments(r, answer: Make.played(60, at: 0)), ["attempt", "countIn 2.0", "attempt", "finished"])
        XCTAssertEqual(r.attempts.map { $0.plan.slotIndex }, [0, 1])
    }

    func testDurationEndsAfterTheAttemptInProgress() {
        var m = Make.motif("noteQuiz", pool: Make.notes([0]))
        m.endCondition = PracticeModel.Duration(settings: Settings(values: ["seconds": .number(20)]))
        let clock = ManualClock(); let r = Make.runner([m], clock: clock)
        var count = 0
        loop: while true {
            switch r.next() {
            case .attempt: clock.advance(5); r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil); count += 1
            case .rest(let s, _): clock.advance(s)
            case .finished: break loop
            default: XCTFail(); break loop
            }
        }
        XCTAssertEqual(count, 4)                                              // the attempts start at 0, 5.5, 11, and 16.5 seconds
    }

    func testMoreAddsLapsAndMarksThemExtra() {
        let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
        r.more()                                                              // no motif is active yet
        _ = r.next(); r.more()
        r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
        XCTAssertEqual(segments(r, answer: Make.played(48, at: 0)), ["rest 0.5", "attempt", "rest 0.5", "attempt", "finished"])
        XCTAssertEqual(r.attempts.map { $0.plan.isExtra }, [false, true, true])
        XCTAssertEqual(r.laps.map { $0.isExtra }, [false, true, true])
    }

    func testOrderedSelectorContinuesAcrossRoutineLaps() {
        let r = Make.runner([Make.ordered(Make.motif("noteQuiz", pool: Make.notes([0, 2, 4]), laps: 2))], laps: 2)
        _ = segments(r, answer: Make.played(48, at: 0))
        XCTAssertEqual(r.attempts.map { $0.plan.itemID }, ["0/0/0", "1/0/0", "2/0/0", "0/0/0"])
    }

    func testFinishAttemptWithNoAttemptIsIgnored() {                          // Review Focus 4
        let r = Make.runner([Make.motif("noteQuiz", pool: Make.notes([0]))])
        r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.attempts.count, 0)
        _ = r.next()
        r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
        r.finishAttempt(Make.played(48, at: 0), responseTimeMs: nil)
        XCTAssertEqual(r.attempts.count, 1)
    }

    func testTheSelectorSeesTheVerdictsOfTheRun() {
        var m = Make.motif("noteQuiz", pool: Make.notes([0, 2]), laps: 4)
        m.selector = WeightedSelector(settings: Settings(values: ["excludePrevious": .bool(false)]))
        let r = Make.runner([m], random: [0, 0.3])
        guard case .attempt(let first) = r.next() else { return XCTFail() }
        XCTAssertEqual(first.itemID, "0/0/0")                                 // weights 3 and 3, and 0 x 6 = 0
        r.finishAttempt(Make.played(48, at: 800), responseTimeMs: nil)
        XCTAssertEqual(r.attempts[0].result.verdict, .pass)
        _ = r.next()                                                          // the rest
        guard case .attempt(let second) = r.next() else { return XCTFail() }
        XCTAssertEqual(second.itemID, "1/0/0")                                // weights 1 and 3, and 0.3 x 4 = 1.2
    }

    func testInvalidRoutines() {
        let m = Make.motif("noteQuiz", pool: Make.notes([0]))
        let library = MotifLibrary(motifs: [m.id: m])
        func make(_ laps: Int, _ slots: [Slot]) throws -> RoutineRunner {
            try RoutineRunner(routine: Routine(id: UUID(), name: "r", instrument: .guitar6, laps: laps, slots: slots),
                              library: library, registry: .engine, settings: .standard, clock: ManualClock(),
                              route: FixedRoute(headphones: false), media: FakeMedia(missing: []), stats: [:], random: ScriptRandom([0]))
        }
        let slot = Slot(id: UUID(), motifID: m.id, baseValue: nil, progression: nil, endCondition: nil)
        XCTAssertThrowsError(try make(0, [slot])) { XCTAssertEqual($0 as? RunnerError, .invalidRoutine) }
        XCTAssertThrowsError(try make(1, [])) { XCTAssertEqual($0 as? RunnerError, .invalidRoutine) }
        XCTAssertThrowsError(try make(Routine.maximumLaps + 1, [slot])) { XCTAssertEqual($0 as? RunnerError, .invalidRoutine) }
        let orphan = Slot(id: UUID(), motifID: UUID(), baseValue: nil, progression: nil, endCondition: nil)
        XCTAssertThrowsError(try make(1, [orphan]))
    }
}
