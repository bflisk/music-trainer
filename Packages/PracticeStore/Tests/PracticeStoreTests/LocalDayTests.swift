import XCTest
import PracticeStore
import Foundation

final class LocalDayTests: XCTestCase {
    func testDayNumberAndWeekday() {
        XCTAssertEqual(LocalDay(year: 1970, month: 1, day: 1).dayNumber, 0)
        XCTAssertEqual(LocalDay(year: 1970, month: 1, day: 1).weekday, 5)          // Thursday
        XCTAssertEqual(LocalDay(year: 2026, month: 12, day: 22).dayNumber, 20809)
        XCTAssertEqual(LocalDay(year: 2026, month: 12, day: 22).weekday, 3)        // Tuesday
        XCTAssertEqual(LocalDay(dayNumber: -1), LocalDay(year: 1969, month: 12, day: 31))
        XCTAssertEqual(LocalDay(dayNumber: -1).weekday, 4)                         // Wednesday
        XCTAssertEqual(LocalDay(dayNumber: 20809), LocalDay(year: 2026, month: 12, day: 22))
    }

    func testAddingCrossesMonthAndYear() {
        XCTAssertEqual(LocalDay(year: 2024, month: 2, day: 28).adding(days: 1), LocalDay(year: 2024, month: 2, day: 29))
        XCTAssertEqual(LocalDay(year: 2024, month: 2, day: 29).adding(days: 1), LocalDay(year: 2024, month: 3, day: 1))
        XCTAssertEqual(LocalDay(year: 2026, month: 12, day: 31).adding(days: 1), LocalDay(year: 2027, month: 1, day: 1))
        XCTAssertEqual(LocalDay(year: 2026, month: 1, day: 1).adding(days: -1), LocalDay(year: 2025, month: 12, day: 31))
    }

    func testOrder() {
        XCTAssertLessThan(LocalDay(year: 2025, month: 12, day: 31), LocalDay(year: 2026, month: 1, day: 1))
    }

    func testTheDayOfADateDependsOnTheTimeZone() {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        var plusOne = Calendar(identifier: .gregorian)
        plusOne.timeZone = TimeZone(secondsFromGMT: 3600)!
        let date = Date(timeIntervalSince1970: 86399)
        XCTAssertEqual(LocalDay(date: date, calendar: utc), LocalDay(year: 1970, month: 1, day: 1))
        XCTAssertEqual(LocalDay(date: date, calendar: plusOne), LocalDay(year: 1970, month: 1, day: 2))
    }

    func testSchedule() {
        XCTAssertEqual(Schedule.everyDay.weekdays, [1, 2, 3, 4, 5, 6, 7])
        XCTAssertEqual(Schedule(weekdays: []), .everyDay)                          // Review Focus 5
        XCTAssertEqual(Schedule(weekdays: [0, 8]), .everyDay)
        XCTAssertEqual(Schedule(weekdays: [2, 9]).weekdays, [2])
        let tuesday = LocalDay(year: 2026, month: 12, day: 22)
        XCTAssertTrue(Schedule(weekdays: [3]).isDue(tuesday))
        XCTAssertFalse(Schedule(weekdays: [2, 4, 6]).isDue(tuesday))
    }
}
