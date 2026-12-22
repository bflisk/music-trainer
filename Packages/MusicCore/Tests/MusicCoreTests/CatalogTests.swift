import XCTest
@testable import MusicCore

final class CatalogTests: XCTestCase {
    func testBuiltInCounts() {
        XCTAssertEqual(BuiltInCatalogs.chordQualities.rows.count, 18)
        XCTAssertEqual(BuiltInCatalogs.intervals.rows.count, 12)
        XCTAssertEqual(BuiltInCatalogs.scales.rows.count, 10)
    }

    func testTriadFamily() {
        XCTAssertEqual(BuiltInCatalogs.chordQualities.rows(in: .triad).map { $0.id }, ["maj", "min", "dim", "aug"])
    }

    func testEveryBuiltInChordStartsAtZeroAndAscends() {
        for q in BuiltInCatalogs.chordQualities.rows {
            XCTAssertEqual(q.intervals.first, 0, q.id)
            XCTAssertEqual(q.intervals, q.intervals.sorted(), q.id)
            XCTAssertFalse(q.isCustom, q.id)
        }
    }

    func testSixNineFoldsToPitchClasses() {
        XCTAssertEqual(BuiltInCatalogs.chordQualities.row(id: "6/9")?.pitchClassSet, [0, 2, 4, 7, 9])
    }

    func testAddCustom() throws {
        var c = BuiltInCatalogs.chordQualities
        try c.addCustom(id: "7#9", name: "7#9", intervals: [0, 4, 7, 10, 15])
        XCTAssertEqual(c.row(id: "7#9")?.family, .custom)
        XCTAssertEqual(c.row(id: "7#9")?.isCustom, true)
    }

    func testAddCustomRejectsBadRows() {
        var c = BuiltInCatalogs.chordQualities
        XCTAssertThrowsError(try c.addCustom(id: "maj", name: "x", intervals: [0, 4])) { XCTAssertEqual($0 as? CatalogError, .duplicateID("maj")) }
        XCTAssertThrowsError(try c.addCustom(id: "a", name: "a", intervals: [])) { XCTAssertEqual($0 as? CatalogError, .emptyIntervals) }
        XCTAssertThrowsError(try c.addCustom(id: "b", name: "b", intervals: [4, 7])) { XCTAssertEqual($0 as? CatalogError, .firstIntervalNotZero) }
    }
}
