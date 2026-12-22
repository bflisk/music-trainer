import XCTest
import MusicCore
@testable import PracticeModel

final class TargetTests: XCTestCase {
    private func q(_ id: String) -> ChordQuality {
        return BuiltInCatalogs.chordQualities.row(id: id)!
    }

    func testAnswerLabels() {
        XCTAssertEqual(Target.note(pitchClass: 6, octave: nil).answerLabel, "F#")
        XCTAssertEqual(Target.interval(semitones: 4, ascending: true).answerLabel, "M3")
        XCTAssertEqual(Target.interval(semitones: 15, ascending: true).answerLabel, "15")
        XCTAssertEqual(Target.chord(Chord(root: 0, quality: q("maj"), inversion: 0)).answerLabel, "maj")
        XCTAssertEqual(Target.chord(Chord(root: 0, quality: q("m7"), inversion: 0)).answerLabel, "m7")
    }

    func testPhraseTransposeErasesAutoPositionsAndKeepsPinned() {
        let n1 = PhraseNote(pitch: Pitch(midi: 40), startBeat: 0, lengthBeats: 1, position: FretPosition(string: 0, fret: 0), pinned: false)
        let n2 = PhraseNote(pitch: Pitch(midi: 43), startBeat: 1, lengthBeats: 1, position: FretPosition(string: 0, fret: 3), pinned: true)
        let moved = Phrase(notes: [n1, n2]).transposed(by: 2, in: Instrument.guitar6.range)
        XCTAssertEqual(moved?.notes.map { $0.pitch.midi }, [42, 45])
        XCTAssertNil(moved?.notes[0].position)
        XCTAssertEqual(moved?.notes[1].position, FretPosition(string: 0, fret: 3))
    }
}
