import XCTest
import MusicCore
@testable import PracticeModel

final class PoolTests: XCTestCase {
    private func q(_ id: String) -> ChordQuality {
        return BuiltInCatalogs.chordQualities.row(id: id)!
    }

    func testChordPoolSize() {
        let pool = Pool(targets: [.chord(Chord(root: 0, quality: q("maj"), inversion: 0)),
                                  .chord(Chord(root: 0, quality: q("min"), inversion: 0))],
                        transposition: Pool.allTwelveKeys, inversions: true)
        let e = pool.expanded(for: .guitar6)
        XCTAssertEqual(e.items.count, 72)                 // 2 qualities x 12 roots x 3 inversions
        XCTAssertEqual(e.labels, ["maj", "m"])
        XCTAssertEqual(e.items[0].id, "0/0/0")
        XCTAssertEqual(e.items[3].id, "0/1/0")
        XCTAssertEqual(e.items[36].sourceIndex, 1)
    }

    func testNoTranspositionMeansOneKey() {
        let pool = Pool(targets: [.note(pitchClass: 2, octave: nil)], transposition: [], inversions: false)
        XCTAssertEqual(pool.expanded(for: .guitar6).items.map { $0.id }, ["0/0/0"])
    }

    func testPhraseMovesByAnOctaveToStayInRange() {
        let low = Phrase(notes: [PhraseNote(pitch: Pitch(midi: 40), startBeat: 0, lengthBeats: 1, position: nil, pinned: false)])
        let e = Pool(targets: [.phrase(low)], transposition: [-2], inversions: false).expanded(for: .guitar6)
        XCTAssertTrue(e.skipped.isEmpty)
        guard case .phrase(let p)? = e.items.first?.target else { return XCTFail() }
        XCTAssertEqual(p.notes[0].pitch.midi, 50)         // 38 is too low, so 38 + 12
    }

    func testNoteWithOctaveTransposesAcrossTheOctave() {
        let pool = Pool(targets: [.note(pitchClass: 11, octave: 3)], transposition: [0, 1], inversions: false)
        let e = pool.expanded(for: .guitar6)
        XCTAssertEqual(e.items.map { $0.target },
                       [.note(pitchClass: 11, octave: 3), .note(pitchClass: 0, octave: 4)])
        XCTAssertTrue(e.skipped.isEmpty)
    }

    func testPhraseThatFitsNowhereIsSkipped() {
        let wide = Phrase(notes: [40, 88].map { PhraseNote(pitch: Pitch(midi: $0), startBeat: 0, lengthBeats: 1, position: nil, pinned: false) })
        let e = Pool(targets: [.phrase(wide)], transposition: [1], inversions: false).expanded(for: .guitar6)
        XCTAssertTrue(e.items.isEmpty)
        XCTAssertEqual(e.skipped, [SkippedKey(sourceIndex: 0, semitones: 1)])
    }
}
