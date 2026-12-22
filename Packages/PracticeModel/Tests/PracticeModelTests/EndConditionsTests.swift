import XCTest
@testable import PracticeModel

final class EndConditionsTests: XCTestCase {
    func testLapCountWithExtension() {
        let e = LapCount(settings: Settings(values: ["laps": .number(3)]))
        XCTAssertFalse(e.isComplete(MotifProgress(lapsCompleted: 2, elapsedSeconds: 0, extraLaps: 0, extraSeconds: 0)))
        XCTAssertTrue(e.isComplete(MotifProgress(lapsCompleted: 3, elapsedSeconds: 0, extraLaps: 0, extraSeconds: 0)))
        XCTAssertFalse(e.isComplete(MotifProgress(lapsCompleted: 3, elapsedSeconds: 0, extraLaps: 2, extraSeconds: 0)))
        XCTAssertFalse(e.isTimeBased)
    }

    func testDurationWithExtension() {
        let e = Duration(settings: .empty)                    // 300 seconds
        XCTAssertFalse(e.isComplete(MotifProgress(lapsCompleted: 50, elapsedSeconds: 299, extraLaps: 0, extraSeconds: 0)))
        XCTAssertTrue(e.isComplete(MotifProgress(lapsCompleted: 0, elapsedSeconds: 300, extraLaps: 0, extraSeconds: 0)))
        XCTAssertFalse(e.isComplete(MotifProgress(lapsCompleted: 0, elapsedSeconds: 300, extraLaps: 0, extraSeconds: 60)))
        XCTAssertTrue(e.isTimeBased)
    }
}
