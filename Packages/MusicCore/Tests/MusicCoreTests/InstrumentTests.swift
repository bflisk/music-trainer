import XCTest
@testable import MusicCore

final class InstrumentTests: XCTestCase {
    func testGuitarRangeIsE2ToE6() {
        XCTAssertEqual(Instrument.guitar6.range, PitchRange(low: Pitch(midi: 40), high: Pitch(midi: 88)))
    }

    func testPositionsOfE4() {
        let p = Instrument.guitar6.positions(for: Pitch(midi: 64))
        XCTAssertEqual(p, [FretPosition(string: 0, fret: 24), FretPosition(string: 1, fret: 19),
                           FretPosition(string: 2, fret: 14), FretPosition(string: 3, fret: 9),
                           FretPosition(string: 4, fret: 5), FretPosition(string: 5, fret: 0)])
    }

    func testPitchOutsideRangeHasNoPosition() {
        XCTAssertTrue(Instrument.guitar6.positions(for: Pitch(midi: 39)).isEmpty)
    }

    func testTransposedTuningMovesRange() {
        let g = Instrument.guitar6
        let down = Instrument(name: "Eb", openStrings: g.openStrings, fretCount: 24, transposeSemitones: -1, referenceHz: 440)
        XCTAssertEqual(down.range.low, Pitch(midi: 39))
        XCTAssertEqual(down.positions(for: Pitch(midi: 39)), [FretPosition(string: 0, fret: 0)])
    }

    func testInstrumentWithNoStringsHasEmptyPositions() {
        let none = Instrument(name: "x", openStrings: [], fretCount: 0, transposeSemitones: 0, referenceHz: 440)
        XCTAssertTrue(none.positions(for: Pitch(midi: 60)).isEmpty)
    }

    func testInstrumentWithNoStringsHasZeroRange() {
        let none = Instrument(name: "x", openStrings: [], fretCount: 0, transposeSemitones: 0, referenceHz: 440)
        XCTAssertEqual(none.range, PitchRange(low: Pitch(midi: 0), high: Pitch(midi: 0)))
    }
}
