import XCTest
@testable import DetectorKit

final class TestListTests: XCTestCase {

    private func notes(_ names: [String]) -> [Note] {
        return names.map { Note(name: $0)! }
    }

    func testItemCounts() {
        XCTAssertEqual(TestList.items.count, 79)
        XCTAssertEqual(TestList.items.filter { $0.testNumber == 1 }.count, 54)
        XCTAssertEqual(TestList.items.filter { $0.testNumber == 2 }.count, 6)
        XCTAssertEqual(TestList.items.filter { $0.testNumber == 3 }.count, 9)
        XCTAssertEqual(TestList.items.filter { $0.testNumber == 4 }.count, 10)
    }

    func testFirstAndLastTest1Items() {
        XCTAssertEqual(TestList.items[0].kind, .single(Note(name: "E2")!))
        XCTAssertEqual(TestList.items[0].stringIndex, 0)
        XCTAssertEqual(TestList.items[0].prompt, "Low E string, fret 0 (E2)")
        XCTAssertEqual(TestList.items[53].kind, .single(Note(name: "E5")!))
        XCTAssertEqual(TestList.items[53].stringIndex, 5)
        XCTAssertEqual(TestList.items[53].prompt, "High E string, fret 12 (E5)")
    }

    func testTest1PromptExample() {
        XCTAssertEqual(TestList.items[3].prompt, "Low E string, fret 5 (A2)")
        XCTAssertEqual(TestList.items[3].kind, .single(Note(name: "A2")!))
        XCTAssertEqual(TestList.items[3].stringIndex, 0)
    }

    func testTest1PitchTable() {
        // Rows are strings from low E to high E. Columns are fret 0, 5, 12.
        let table: [[String]] = [
            ["E2", "A2", "E3"],
            ["A2", "D3", "A3"],
            ["D3", "G3", "D4"],
            ["G3", "C4", "G4"],
            ["B3", "E4", "B4"],
            ["E4", "A4", "E5"],
        ]
        let test1 = TestList.items.filter { $0.testNumber == 1 }
        XCTAssertEqual(test1.count, 54)
        for stringIndex in 0..<6 {
            for fretIndex in 0..<3 {
                for repeatIndex in 0..<3 {
                    let item = test1[stringIndex * 9 + fretIndex * 3 + repeatIndex]
                    XCTAssertEqual(item.kind, .single(Note(name: table[stringIndex][fretIndex])!))
                    XCTAssertEqual(item.stringIndex, stringIndex)
                }
            }
        }
    }

    func testTest2LowRunAndHighRun() {
        let lowRun = notes(["G2", "A2", "B2", "C3", "D3", "E3", "F#3", "G3",
                            "F#3", "E3", "D3", "C3", "B2", "A2", "G2"])
        let highRun = notes(["G4", "A4", "B4", "C5", "D5", "E5", "F#5", "G5",
                             "F#5", "E5", "D5", "C5", "B4", "A4", "G4"])

        XCTAssertEqual(TestList.items[54].kind, .speedRun(lowRun, bpm: 120))
        XCTAssertEqual(TestList.items[54].prompt, "G major, low, sixteenth notes, 120 bpm")
        XCTAssertEqual(TestList.items[55].kind, .speedRun(lowRun, bpm: 150))
        XCTAssertEqual(TestList.items[55].prompt, "G major, low, sixteenth notes, 150 bpm")
        XCTAssertEqual(TestList.items[56].kind, .speedRun(lowRun, bpm: 180))
        XCTAssertEqual(TestList.items[56].prompt, "G major, low, sixteenth notes, 180 bpm")
        XCTAssertEqual(TestList.items[57].kind, .speedRun(highRun, bpm: 120))
        XCTAssertEqual(TestList.items[57].prompt, "G major, high, sixteenth notes, 120 bpm")
        XCTAssertEqual(TestList.items[58].kind, .speedRun(highRun, bpm: 150))
        XCTAssertEqual(TestList.items[58].prompt, "G major, high, sixteenth notes, 150 bpm")
        XCTAssertEqual(TestList.items[59].kind, .speedRun(highRun, bpm: 180))
        XCTAssertEqual(TestList.items[59].prompt, "G major, high, sixteenth notes, 180 bpm")

        for index in 54..<60 {
            XCTAssertEqual(TestList.items[index].testNumber, 2)
            XCTAssertNil(TestList.items[index].stringIndex)
        }
    }

    func testTest3DyadsInSpecOrder() {
        let expected: [(String, [String])] = [
            ("A2 + C#3 (major third)", ["A2", "C#3"]),
            ("A2 + E3 (perfect fifth)", ["A2", "E3"]),
            ("A2 + A3 (octave)", ["A2", "A3"]),
            ("G3 + B3 (major third)", ["G3", "B3"]),
            ("G3 + D4 (perfect fifth)", ["G3", "D4"]),
            ("G3 + G4 (octave)", ["G3", "G4"]),
            ("E4 + G#4 (major third)", ["E4", "G#4"]),
            ("E4 + B4 (perfect fifth)", ["E4", "B4"]),
            ("E4 + E5 (octave)", ["E4", "E5"]),
        ]
        for (offset, entry) in expected.enumerated() {
            let item = TestList.items[60 + offset]
            XCTAssertEqual(item.testNumber, 3)
            XCTAssertEqual(item.prompt, entry.0)
            XCTAssertEqual(item.kind, .poly(notes(entry.1)))
            XCTAssertNil(item.stringIndex)
        }
    }

    func testTest4ChordsInSpecOrder() {
        let expected: [(String, [String])] = [
            ("E major, open", ["E2", "B2", "E3", "G#3", "B3", "E4"]),
            ("A major, open", ["A2", "E3", "A3", "C#4", "E4"]),
            ("D major, open", ["D3", "A3", "D4", "F#4"]),
            ("G major, open", ["G2", "B2", "D3", "G3", "B3", "G4"]),
            ("C major, open", ["C3", "E3", "G3", "C4", "E4"]),
            ("A minor, open", ["A2", "E3", "A3", "C4", "E4"]),
            ("E minor, open", ["E2", "B2", "E3", "G3", "B3", "E4"]),
            ("D minor, open", ["D3", "A3", "D4", "F4"]),
            ("F major, barre fret 1", ["F2", "C3", "F3", "A3", "C4", "F4"]),
            ("B minor, barre fret 2", ["B2", "F#3", "B3", "D4", "F#4"]),
        ]
        for (offset, entry) in expected.enumerated() {
            let item = TestList.items[69 + offset]
            XCTAssertEqual(item.testNumber, 4)
            XCTAssertEqual(item.prompt, entry.0)
            XCTAssertEqual(item.kind, .poly(notes(entry.1)))
            XCTAssertNil(item.stringIndex)
        }
    }

    func testEveryTest4ItemNamesItsChord() {
        for item in TestList.items where item.testNumber == 4 {
            guard case let .poly(chordNotes) = item.kind else {
                XCTFail("Test 4 item is not a poly item: \(item.prompt)")
                continue
            }
            let chordName = String(item.prompt.prefix(while: { $0 != "," }))
            XCTAssertEqual(Naming.describe(chordNotes).name, chordName, item.prompt)
        }
    }
}
