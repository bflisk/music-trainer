import XCTest
@testable import PracticeEngine

final class MatchingTests: XCTestCase {
    func testNearestOnsetWinsAndTheOtherIsExtra() {                           // Review Focus 1
        let m = OnsetMatcher.match(targetsMs: [0, 500, 1000], onsetsMs: [10, 480, 530, 1300], windowMs: 100)
        XCTAssertEqual(m.onsetForTarget, [0, 1, nil])
        XCTAssertEqual(m.extras, [2, 3])
    }

    func testTiesAndEdges() {
        XCTAssertEqual(OnsetMatcher.match(targetsMs: [0, 100], onsetsMs: [50], windowMs: 100).onsetForTarget, [0, nil])
        XCTAssertEqual(OnsetMatcher.match(targetsMs: [0], onsetsMs: [100], windowMs: 100).onsetForTarget, [0])
        XCTAssertEqual(OnsetMatcher.match(targetsMs: [0], onsetsMs: [-30], windowMs: 100).onsetForTarget, [0])
        XCTAssertEqual(OnsetMatcher.match(targetsMs: [], onsetsMs: [5, 9], windowMs: 100).extras, [0, 1])
        XCTAssertEqual(OnsetMatcher.match(targetsMs: [0, 500], onsetsMs: [], windowMs: 100).onsetForTarget, [nil, nil])
        XCTAssertEqual(OnsetMatcher.match(targetsMs: [500], onsetsMs: [460, 540], windowMs: 100),
                       OnsetMatch(onsetForTarget: [0], extras: [1]))
    }

    func testScoreCurve() {
        XCTAssertEqual(ScoreCurve.points(errorMs: 20, fullMs: 20, zeroMs: 120, maximum: 10), 10)
        XCTAssertEqual(ScoreCurve.points(errorMs: -70, fullMs: 20, zeroMs: 120, maximum: 10), 5, accuracy: 1e-9)
        XCTAssertEqual(ScoreCurve.points(errorMs: 120, fullMs: 20, zeroMs: 120, maximum: 10), 0)
        XCTAssertEqual(ScoreCurve.points(errorMs: 200, fullMs: 20, zeroMs: 120, maximum: 10), 0)
        XCTAssertEqual(ScoreCurve.points(errorMs: 30, fullMs: 50, zeroMs: 50, maximum: 10), 10)
        XCTAssertEqual(ScoreCurve.points(errorMs: 60, fullMs: 50, zeroMs: 50, maximum: 10), 0)
    }
}
