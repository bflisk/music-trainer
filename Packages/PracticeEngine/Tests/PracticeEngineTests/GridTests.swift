import XCTest
import MusicCore
import PracticeModel
@testable import PracticeEngine

final class GridTests: XCTestCase {
    func testStraightGrid() {
        let g = RhythmGrid(tempo: 120, swingPercent: 50, swingPairBeats: 1, offsetMs: 0)
        XCTAssertEqual(g.timeMs(beat: 1), 500, accuracy: 1e-6)
        XCTAssertEqual(g.timeMs(beat: 0.5), 250, accuracy: 1e-6)
        XCTAssertEqual(RhythmGrid(tempo: 120, swingPercent: 50, swingPairBeats: 1, offsetMs: -10).timeMs(beat: 1), 490, accuracy: 1e-6)
        XCTAssertEqual(RhythmGrid(tempo: 0, swingPercent: 50, swingPairBeats: 1, offsetMs: 7).timeMs(beat: 3), 7, accuracy: 1e-6)
    }

    func testEighthSwing() {
        let g = RhythmGrid(tempo: 120, swingPercent: 66, swingPairBeats: 1, offsetMs: 0)
        XCTAssertEqual(g.timeMs(beat: 0.5), 330, accuracy: 1e-6)
        XCTAssertEqual(g.timeMs(beat: 0.25), 165, accuracy: 1e-6)
        XCTAssertEqual(g.timeMs(beat: 1.0), 500, accuracy: 1e-6)
        XCTAssertEqual(g.timeMs(beat: 1.5), 830, accuracy: 1e-6)
    }

    func testSixteenthSwing() {
        let g = RhythmGrid(tempo: 120, swingPercent: 60, swingPairBeats: 0.5, offsetMs: 0)
        XCTAssertEqual(g.timeMs(beat: 0.25), 150, accuracy: 1e-6)
        XCTAssertEqual(g.timeMs(beat: 0.5), 250, accuracy: 1e-6)
        XCTAssertEqual(g.timeMs(beat: 0.75), 400, accuracy: 1e-6)
    }

    func testGridFromATimeBase() {
        let options = Settings(values: ["swingPercent": .number(66), "swingUnit": .text("sixteenth"), "timingOffsetMs": .number(5)])
        XCTAssertEqual(RhythmGrid(timeBase: .metered(tempo: 90, beatsPerBar: 4, beatUnit: 4, options: options)),
                       RhythmGrid(tempo: 90, swingPercent: 66, swingPairBeats: 0.5, offsetMs: 5))
        XCTAssertEqual(RhythmGrid(timeBase: .clip(speed: 0.5, bpm: 100, beatOffsetSeconds: 0, countInSeconds: 2)).tempo, 50)
        XCTAssertEqual(RhythmGrid(timeBase: .standard(.free)).tempo, 60)
    }

    func testPhraseTimes() {
        func n(_ beat: Double) -> PhraseNote { PhraseNote(pitch: Pitch(midi: 60), startBeat: beat, lengthBeats: 0.5, position: nil, pinned: false) }
        let p = Phrase(notes: [n(0), n(1), n(1.5)])
        XCTAssertEqual(RhythmGrid(tempo: 120, swingPercent: 50, swingPairBeats: 1, offsetMs: 0).targetTimesMs(p), [0, 500, 750])
        XCTAssertEqual(RhythmGrid.lengthBeats(p), 2)
        XCTAssertEqual(RhythmGrid.lengthBeats(Phrase(notes: [])), 0)
    }
}
