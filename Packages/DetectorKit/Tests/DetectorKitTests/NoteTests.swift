import XCTest
@testable import DetectorKit

final class NoteTests: XCTestCase {
    func testNameToMidi() {
        XCTAssertEqual(Note(name: "E2")?.midi, 40)
        XCTAssertEqual(Note(name: "G#3")?.midi, 56)
        XCTAssertEqual(Note(name: "C4")?.midi, 60)
        XCTAssertNil(Note(name: "H2"))
        XCTAssertNil(Note(name: "Eb2"))
        XCTAssertNil(Note(name: "E"))
        XCTAssertNil(Note(name: ""))
    }

    func testMidiToName() {
        XCTAssertEqual(Note(midi: 40).name, "E2")
        XCTAssertEqual(Note(midi: 56).pitchClassName, "G#")
        XCTAssertEqual(Note(midi: 56).name, "G#3")
        XCTAssertEqual(Note(midi: 60).pitchClass, 0)
        XCTAssertEqual(Note(midi: 60).octave, 4)
    }

    func testFrequency() {
        XCTAssertEqual(Note(midi: 40).frequency(), 82.407, accuracy: 0.01)
        XCTAssertEqual(Note(midi: 69).frequency(), 440.0, accuracy: 0.001)
    }

    func testNearest() {
        let n = Note.nearest(toFrequency: 440.0)
        XCTAssertEqual(n.note.midi, 69)
        XCTAssertEqual(n.cents, 0, accuracy: 0.01)
        // 445.11 Hz is A4 plus 20 cents. With a +20 cent offset it reads as 0.
        XCTAssertEqual(Note.nearest(toFrequency: 445.11, offsetCents: 20).cents, 0, accuracy: 0.1)
    }

    func testComparable() {
        XCTAssertTrue(Note(midi: 40) < Note(midi: 41))
        XCTAssertEqual([Note(midi: 60), Note(midi: 40)].sorted().first?.midi, 40)
    }

    // MARK: displayedPath rule

    private func path(_ kind: DetectionKind, _ names: [String]) -> PathResult {
        let notes = names.compactMap { Note(name: $0) }
        let d = Detection(notes: notes, kind: kind, name: names.joined(separator: " "), centsOffset: nil)
        return PathResult(detection: d, decisionSample: 0, algorithmTimeMs: 1.0, correctionCount: 0)
    }

    func testDisplayedPathSlowChord() {
        let fast = path(.note, ["A2"])
        let slow = path(.chord, ["A2", "C#3", "E3"])
        let e = DetectionEvent(id: 1, onsetSample: 0, fast: fast, slow: slow)
        XCTAssertEqual(e.displayedPath, slow)
    }

    func testDisplayedPathBothNotesUsesFast() {
        let fast = path(.note, ["A2"])
        let slow = path(.note, ["A2"])
        let e = DetectionEvent(id: 1, onsetSample: 0, fast: fast, slow: slow)
        XCTAssertEqual(e.displayedPath, fast)
    }

    func testDisplayedPathSlowOnly() {
        let slow = path(.note, ["A2"])
        let e = DetectionEvent(id: 1, onsetSample: 0, fast: nil, slow: slow)
        XCTAssertEqual(e.displayedPath, slow)
        XCTAssertEqual(e.displayed?.rawLine, "A2")
    }

    func testDisplayedNoneAndCorrected() {
        let e = DetectionEvent(id: 1, onsetSample: 0)
        XCTAssertNil(e.displayedPath)
        XCTAssertNil(e.displayed)
        XCTAssertFalse(e.corrected)
    }

    func testRawLineAndCalibration() {
        let p = path(.interval, ["E2", "B2"])
        XCTAssertEqual(p.detection.rawLine, "E2 B2")
        XCTAssertEqual(Calibration.uncalibrated.noiseFloorDb, -60.0)
        XCTAssertEqual(Calibration.uncalibrated.stringLevelsDb.count, 6)
    }
}
