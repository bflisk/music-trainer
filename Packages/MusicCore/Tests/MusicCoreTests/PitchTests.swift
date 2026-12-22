import XCTest
@testable import MusicCore

final class PitchTests: XCTestCase {
    func testNameParsing() {
        XCTAssertEqual(Pitch(name: "E2")?.midi, 40)
        XCTAssertEqual(Pitch(name: "G#3")?.midi, 56)
        XCTAssertNil(Pitch(name: "Eb2"))
        XCTAssertNil(Pitch(name: "H2"))
        XCTAssertNil(Pitch(name: "E"))
    }

    func testNameAndOctave() {
        XCTAssertEqual(Pitch(midi: 88).name, "E6")
        XCTAssertEqual(Pitch(midi: 60).octave, 4)
        XCTAssertEqual(Pitch(midi: -1).pitchClass, 11)
    }

    func testRangeIsInclusive() {
        let r = PitchRange(low: Pitch(midi: 40), high: Pitch(midi: 88))
        XCTAssertTrue(r.contains(Pitch(midi: 40)))
        XCTAssertTrue(r.contains(Pitch(midi: 88)))
        XCTAssertFalse(r.contains(Pitch(midi: 39)))
    }
}
