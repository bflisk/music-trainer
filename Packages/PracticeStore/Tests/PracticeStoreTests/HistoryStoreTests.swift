import XCTest
import Foundation
import PracticeStore
import PracticeModel

final class HistoryStoreTests: XCTestCase {
    var url: URL!

    override func setUp() {
        super.setUp()
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("history.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        super.tearDown()
    }

    func testNoFileGivesAnEmptyStoreAndWritesNothing() throws {
        let store = try PracticeHistoryStore(url: url)
        XCTAssertEqual(store.file, .empty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    func testAddedRunsAreReadByANewStore() throws {
        let late = Make.run(day: Make.day(22), attempts: [Make.attempt(verdict: .pass, score: 80)])
        let early = Make.run(day: Make.day(21))
        let other = Make.run(day: Make.day(22), routine: Make.otherRoutine)
        let store = try PracticeHistoryStore(url: url)
        try store.add(late); try store.add(early); try store.add(other)
        let again = try PracticeHistoryStore(url: url)
        XCTAssertEqual(again.runs(routineID: Make.routine), [early, late])
        XCTAssertEqual(again.runs(routineID: Make.otherRoutine), [other])
        XCTAssertEqual(again.file.formatVersion, 1)
    }

    func testARunSavedTwiceIsStoredOnce() throws {
        let id = UUID()
        let store = try PracticeHistoryStore(url: url)
        try store.add(Make.run(day: Make.day(22), id: id, score: 10))
        try store.add(Make.run(day: Make.day(22), id: id, score: 20))
        XCTAssertEqual(store.file.runs.count, 1)
        XCTAssertEqual(store.file.runs[0].score, 20)
    }

    func testABrokenFileThrowsAndStaysAsItIs() throws {
        let bytes = Data("{ not json".utf8)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try bytes.write(to: url)
        XCTAssertThrowsError(try PracticeHistoryStore(url: url)) { XCTAssertEqual($0 as? StoreError, .unreadable) }
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }

    func testAFileOfANewerFormatIsRefused() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"formatVersion":2,"runs":[],"schedules":[],"somethingNew":true}"#.utf8).write(to: url)
        XCTAssertThrowsError(try PracticeHistoryStore(url: url)) { XCTAssertEqual($0 as? StoreError, .newerFormat(2)) }
    }

    func testAScoreThatIsNotFiniteIsSavedAndRead() throws {
        let store = try PracticeHistoryStore(url: url)
        try store.add(Make.run(day: Make.day(22), score: .infinity, attempts: [Make.attempt(score: .nan)]))
        let again = try PracticeHistoryStore(url: url)
        XCTAssertEqual(again.file.runs[0].score, .infinity)
        XCTAssertTrue(again.file.runs[0].attempts[0].result.score!.isNaN)
    }

    func testScheduleAndStreak() throws {
        let store = try PracticeHistoryStore(url: url)
        XCTAssertEqual(store.schedule(routineID: Make.routine), .everyDay)
        try store.add(Make.run(day: Make.day(20)))
        try store.add(Make.run(day: Make.day(21), eligible: false))
        try store.add(Make.run(day: Make.day(22)))
        try store.add(Make.run(day: Make.day(21), routine: Make.otherRoutine))
        XCTAssertEqual(store.streak(routineID: Make.routine, today: Make.day(22)), 1)
        XCTAssertEqual(store.streak(routineID: Make.otherRoutine, today: Make.day(22)), 1)
        try store.setSchedule(Schedule(weekdays: [1, 3]), routineID: Make.routine)   // Sunday and Tuesday
        try store.setSchedule(Schedule(weekdays: [1, 3]), routineID: Make.routine)
        let again = try PracticeHistoryStore(url: url)
        XCTAssertEqual(again.file.schedules.count, 1)
        XCTAssertEqual(again.schedule(routineID: Make.routine), Schedule(weekdays: [1, 3]))
        XCTAssertEqual(again.streak(routineID: Make.routine, today: Make.day(22)), 2)
    }

    func testErase() throws {
        let store = try PracticeHistoryStore(url: url)
        try store.add(Make.run(day: Make.day(22)))
        try store.add(Make.run(day: Make.day(22), routine: Make.otherRoutine))
        try store.setSchedule(Schedule(weekdays: [2]), routineID: Make.routine)
        try store.eraseHistory(routineID: Make.routine)
        XCTAssertEqual(store.runs(routineID: Make.routine), [])
        XCTAssertEqual(store.runs(routineID: Make.otherRoutine).count, 1)
        XCTAssertEqual(store.schedule(routineID: Make.routine), Schedule(weekdays: [2]))
        try store.eraseAll()
        let again = try PracticeHistoryStore(url: url)
        XCTAssertEqual(again.file.runs, [])
        XCTAssertEqual(again.schedule(routineID: Make.routine), Schedule(weekdays: [2]))
    }
}
