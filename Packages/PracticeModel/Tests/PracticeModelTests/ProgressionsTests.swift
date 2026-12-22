import XCTest
import MusicCore
@testable import PracticeModel

final class ProgressionsTests: XCTestCase {
    private let pass = AttemptResult(verdict: .pass, score: nil, measurements: [])
    private let fail = AttemptResult(verdict: .fail, score: nil, measurements: [])
    private let none = AttemptResult(verdict: nil, score: nil, measurements: [])

    private func ramp(_ extra: [String: SettingValue] = [:]) -> CheckedRamp {
        var values: [String: SettingValue] = ["span": .number(8), "step": .number(4)]
        for (key, value) in extra { values[key] = value }
        return CheckedRamp(settings: Settings(values: values))
    }

    func testRampValues() {
        XCTAssertEqual(Ramp.values(base: 100, end: 140, step: 4).count, 11)
        XCTAssertEqual(Ramp.values(base: 100, end: 110, step: 4), [100, 104, 108, 110])
        XCTAssertEqual(Ramp.values(base: 100, end: 140, step: 0), [100])      // Review Focus 3
        XCTAssertEqual(Ramp.values(base: 100, end: 90, step: 4), [100])
    }

    func testRampValuesSurviveHugeEnd() {
        XCTAssertEqual(Ramp.values(base: 100, end: 1e30, step: 4), [100])
    }

    func testFixedTempoLapIsOneAttempt() {
        let p = FixedTempo(settings: .empty); var s = p.begin(base: 90, holdAtEnd: false)
        XCTAssertEqual(p.next(&s), .attempt(value: 90))
        p.record(pass, state: &s)
        XCTAssertEqual(p.next(&s), .lapComplete)
    }

    func testScheduledRampStepsByAttemptCount() {
        let p = ScheduledRamp(settings: Settings(values: ["span": .number(8), "step": .number(4), "attemptsPerStep": .number(2)]))
        var s = p.begin(base: 100, holdAtEnd: false); var seen: [Double] = []
        while case .attempt(let v) = p.next(&s) { seen.append(v); p.record(fail, state: &s) }
        XCTAssertEqual(seen, [100, 100, 104, 104, 108, 108])
    }

    func testCheckedRampDesignExample() {
        // 100 to 108, step 4. Three passes, three passes, ten fails, three passes, three passes.
        let p = ramp(); var s = p.begin(base: 100, holdAtEnd: false); var seen: [Double] = []
        let script = [pass, pass, pass, pass, pass, pass] + Array(repeating: fail, count: 10) + [pass, pass, pass, pass, pass, pass]
        for r in script { guard case .attempt(let v) = p.next(&s) else { break }; seen.append(v); p.record(r, state: &s) }
        XCTAssertEqual(Array(seen[0..<7]), [100, 100, 100, 104, 104, 104, 108])
        XCTAssertEqual(seen[16], 104)                 // after the step down
        XCTAssertEqual(seen[19], 108)
        XCTAssertEqual(seen.count, 22)
        XCTAssertEqual(p.next(&s), .lapComplete)
        XCTAssertEqual(s.highestClean, 108)
        XCTAssertTrue(s.succeeded)
    }

    func testLimitEndsALapThatNeverSucceeds() {
        let p = ramp(); var s = p.begin(base: 100, holdAtEnd: false); var count = 0
        XCTAssertEqual(p.attemptLimit(base: 100), 30)                 // 3 values x 10 tries
        while case .attempt(let v) = p.next(&s) { XCTAssertEqual(v, 100); p.record(fail, state: &s); count += 1 }
        XCTAssertEqual(count, 30)
        XCTAssertNil(s.highestClean)
        XCTAssertFalse(s.succeeded)
    }

    func testNoVerdictIsNotATryButCountsForTheLimit() {
        let p = ramp(); var s = p.begin(base: 100, holdAtEnd: false)
        for _ in 0..<5 { p.record(none, state: &s) }
        XCTAssertEqual(s.triesAtValue, 0)
        XCTAssertEqual(s.attemptsInLap, 5)
        var count = 5
        while case .attempt = p.next(&s) { p.record(none, state: &s); count += 1 }
        XCTAssertEqual(count, 30)
    }

    func testStopPolicyEndsTheLap() {
        let p = ramp(["onFail": .text("stop")]); var s = p.begin(base: 100, holdAtEnd: false)
        for _ in 0..<10 { p.record(fail, state: &s) }
        XCTAssertEqual(p.next(&s), .lapComplete)
    }

    func testHoldAtEndKeepsTheEndValue() {
        let p = ramp(); var s = p.begin(base: 100, holdAtEnd: true)
        for _ in 0..<9 { p.record(pass, state: &s) }
        XCTAssertTrue(s.succeeded)
        for _ in 0..<50 { XCTAssertEqual(p.next(&s), .attempt(value: 108)); p.record(fail, state: &s) }
        XCTAssertEqual(s.highestClean, 108)           // a later failure does not reduce it
    }

    func testPassesNeedNotBeInARowWhenTheSettingIsOff() {
        let p = ramp(["inARow": .bool(false)]); var s = p.begin(base: 100, holdAtEnd: false)
        for r in [pass, fail, pass, fail, pass] { p.record(r, state: &s) }
        XCTAssertEqual(p.next(&s), .attempt(value: 104))
    }
}
