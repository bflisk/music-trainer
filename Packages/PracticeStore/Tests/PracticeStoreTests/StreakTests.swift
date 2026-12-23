import XCTest
import Foundation
import PracticeStore

final class StreakTests: XCTestCase {
    private func d(_ day: Int) -> LocalDay { LocalDay(year: 2026, month: 12, day: day) }

    let mwf = Schedule(weekdays: [2, 4, 6])

    func testDaysInARow() {
        XCTAssertEqual(Streak.count(completedDays: [d(20), d(21), d(22)], schedule: .everyDay, today: d(22)), 3)
    }
    func testTodayWithNoRunDoesNotBreak() {
        XCTAssertEqual(Streak.count(completedDays: [d(20), d(21)], schedule: .everyDay, today: d(22)), 2)
    }
    func testAMissedDueDayBreaks() {
        XCTAssertEqual(Streak.count(completedDays: [d(19), d(21)], schedule: .everyDay, today: d(21)), 1)
        XCTAssertEqual(Streak.count(completedDays: [d(19)], schedule: .everyDay, today: d(21)), 0)
    }
    func testADayThatIsNotDueDoesNotBreakAndDoesNotExtend() {
        XCTAssertEqual(Streak.count(completedDays: [d(18), d(21)], schedule: mwf, today: d(22)), 2)
        XCTAssertEqual(Streak.count(completedDays: [d(22)], schedule: mwf, today: d(22)), 0)
        XCTAssertEqual(Streak.count(completedDays: [d(18), d(22), d(23)], schedule: mwf, today: d(23)), 1)
    }
    func testNoRuns() {
        XCTAssertEqual(Streak.count(completedDays: [], schedule: .everyDay, today: d(22)), 0)
    }
    func testARunAfterTodayIsIgnored() {
        XCTAssertEqual(Streak.count(completedDays: [d(25)], schedule: .everyDay, today: d(22)), 0)
        XCTAssertEqual(Streak.count(completedDays: [d(21), d(25)], schedule: .everyDay, today: d(22)), 1)
    }
    func testADecodedScheduleWithNoWeekdayGivesZero() throws {
        let empty = try JSONDecoder().decode(Schedule.self, from: Data(#"{"weekdays":[]}"#.utf8))
        XCTAssertEqual(Streak.count(completedDays: [d(21), d(22)], schedule: empty, today: d(22)), 0)
    }
}
