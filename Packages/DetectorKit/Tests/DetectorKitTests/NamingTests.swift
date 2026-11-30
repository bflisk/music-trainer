import XCTest
@testable import DetectorKit

final class NamingTests: XCTestCase {
    private func notes(_ names: String) -> [Note] {
        return names.split(separator: " ").map { Note(name: String($0))! }
    }

    private func check(_ names: String, _ kind: DetectionKind, _ name: String,
                       file: StaticString = #filePath, line: UInt = #line) {
        let d = Naming.describe(notes(names))
        XCTAssertEqual(d.kind, kind, "kind for \(names)", file: file, line: line)
        XCTAssertEqual(d.name, name, "name for \(names)", file: file, line: line)
    }

    func testTable() {
        check("E2", .note, "E")
        check("E2 E3", .note, "E")
        check("E2 B2", .interval, "E + perfect fifth")
        check("E2 B2 E3", .interval, "E5")
        check("B2 E3", .interval, "B + perfect fourth")
        check("A2 C#3", .interval, "A + major third")
        check("E2 G#2 E3", .interval, "E + major third")
        check("E2 B2 E3 G#3 B3 E4", .chord, "E major")
        check("G2 C3 E3", .chord, "C major / G")
        check("A2 E3 A3 C4 E4", .chord, "A minor")
        check("C3 D3 G3", .chord, "C sus2")
        check("G2 C3 D3", .chord, "G sus4")
        check("G2 B2 D3 F3", .chord, "G dominant 7")
        check("C3 E3 G3 B3", .chord, "C major 7")
        check("A2 C3 E3 G3", .chord, "A minor 7")
        check("C3 C#3 D3", .chord, "unknown")
    }

    func testSortsNotes() {
        let e2 = Note(name: "E2")!
        let e3 = Note(name: "E3")!
        XCTAssertEqual(Naming.describe([e3, e2]).rawLine, "E2 E3")
    }

    func testCentsOffsetPassesThrough() {
        let d = Naming.describe(notes("E2"), centsOffset: 12.5)
        XCTAssertEqual(d.centsOffset, 12.5)
    }

    func testEmptyDoesNotCrash() {
        let d = Naming.describe([])
        XCTAssertEqual(d.notes, [])
        XCTAssertEqual(d.kind, .note)
        XCTAssertEqual(d.name, "—")
    }
}
