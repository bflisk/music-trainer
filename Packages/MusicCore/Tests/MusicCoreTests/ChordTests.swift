import XCTest
@testable import MusicCore

final class ChordTests: XCTestCase {
    private func q(_ id: String) -> ChordQuality {
        return BuiltInCatalogs.chordQualities.row(id: id)!
    }

    func testInversionGivesSameNotesAsSixthChord() {
        let am7 = Chord(root: 9, quality: q("m7"), inversion: 1)
        let c6 = Chord(root: 0, quality: q("6"), inversion: 0)
        XCTAssertEqual(am7.pitchClasses, [0, 4, 7, 9])
        XCTAssertEqual(c6.pitchClasses, [0, 4, 7, 9])
        XCTAssertEqual(am7.symbol, "Am7/C")
        XCTAssertEqual(c6.symbol, "C6")
    }

    func testInversionWraps() {
        XCTAssertEqual(Chord(root: 0, quality: q("maj"), inversion: 3).pitchClasses, [0, 4, 7])
    }

    func testMatcherAcceptsBothNames() {
        XCTAssertEqual(ChordMatcher.matches(sounding: [0, 4, 7, 9], among: [q("6"), q("m7"), q("maj7")]).map { $0.id }, ["6", "m7"])
        XCTAssertEqual(ChordMatcher.matches(sounding: [0, 2, 7], among: [q("sus2"), q("sus4")]).map { $0.id }, ["sus2", "sus4"])
    }

    func testMatcherSymmetricChordMatchesOnce() {
        XCTAssertEqual(ChordMatcher.matches(sounding: [0, 3, 6, 9], among: [q("dim7"), q("m7b5")]).map { $0.id }, ["dim7"])
    }

    func testMatcherNoMatch() {
        XCTAssertTrue(ChordMatcher.matches(sounding: [0, 1, 2], among: [q("maj")]).isEmpty)
        XCTAssertTrue(ChordMatcher.matches(sounding: [], among: [q("maj")]).isEmpty)
    }

    func testTransposeWraps() {
        XCTAssertEqual(Chord(root: 11, quality: q("maj"), inversion: 0).transposed(by: 2).root, 1)
        XCTAssertEqual(Chord(root: 0, quality: q("maj"), inversion: 0).transposed(by: -1).root, 11)
    }
}
