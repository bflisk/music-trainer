import XCTest
import MusicCore
import PracticeModel
@testable import PracticeEngine

final class DetectorEvaluatorTests: XCTestCase {
    private func note(_ midi: Int, _ ms: Double, cents: Double) -> PlayedNote {
        PlayedNote(pitch: Pitch(midi: midi), centsError: cents, onsetMs: ms, endMs: nil)
    }

    private var metered: GradeContext {
        GradeContext(timeBase: .metered(tempo: 120, beatsPerBar: 4, beatUnit: 4), instrument: .guitar6, selfGrade: nil)
    }

    private var free: GradeContext {
        GradeContext(timeBase: .standard(.free), instrument: .guitar6, selfGrade: nil)
    }

    private var phrase: Phrase {
        let pitches = [60, 62, 64, 65]
        return Phrase(notes: pitches.enumerated().map { index, midi in
            PhraseNote(pitch: Pitch(midi: midi), startBeat: Double(index), lengthBeats: 1, position: nil, pinned: false)
        })
    }

    func testFirstCorrectNoteDecides() {
        let e = DetectorEvaluator(settings: .empty)
        let r = e.grade(.notes([note(56, 300, cents: 2), note(57, 1200, cents: -5)]), target: .note(pitchClass: 9, octave: nil), context: free)
        XCTAssertEqual(r.verdict, .pass)
        XCTAssertEqual(r.score ?? 0, 19.5, accuracy: 1e-9)                    // 10 + 10 x 3800 / 4000
        XCTAssertEqual(r.measurements, [M(targetIndex: 0, correct: true, centsError: -5, timingErrorMs: nil, responseTimeMs: 1200),
                                        M(targetIndex: nil, correct: false, centsError: 2, timingErrorMs: nil, responseTimeMs: 300)])
    }

    func testStrictMakesTheFirstNoteDecide() {
        let strict = GradeContext(timeBase: .free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: true), instrument: .guitar6, selfGrade: nil)
        let r = DetectorEvaluator(settings: .empty).grade(.notes([note(56, 300, cents: 2), note(57, 1200, cents: -5)]),
                                                          target: .note(pitchClass: 9, octave: nil), context: strict)
        XCTAssertEqual(r.verdict, .fail); XCTAssertEqual(r.score, 0)
        XCTAssertEqual(r.measurements, [M(targetIndex: 0, correct: false, centsError: 2, timingErrorMs: nil, responseTimeMs: 300)])
    }

    func testNoteRules() {
        let e = DetectorEvaluator(settings: .empty); let a = Target.note(pitchClass: 9, octave: nil)
        XCTAssertEqual(e.grade(.notes([note(57, 100, cents: 30)]), target: a, context: free).verdict, .fail)     // outside 25 cents
        XCTAssertEqual(e.grade(.notes([note(57, 100, cents: 0)]), target: .note(pitchClass: 9, octave: 4), context: free).verdict, .fail)
        XCTAssertEqual(e.grade(.notes([note(69, 100, cents: 0)]), target: .note(pitchClass: 9, octave: 4), context: free).verdict, .pass)
        XCTAssertEqual(e.grade(.notes([note(33, 100, cents: 0)]), target: a, context: free).verdict, .fail)      // A1 is below the guitar
        let none = e.grade(.notes([]), target: a, context: free)
        XCTAssertEqual(none.verdict, .fail)
        XCTAssertEqual(none.measurements, [M(targetIndex: 0, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil)])
        XCTAssertEqual(e.grade(.none, target: a, context: free), .ungraded)
        XCTAssertEqual(e.grade(.notes([note(57, 0, cents: 0)]), target: .interval(semitones: 4, ascending: true), context: free), .ungraded)
    }

    func testPhraseScoreAndPassRule() {
        let e = DetectorEvaluator(settings: .empty)
        let played = [note(60, 10, cents: 3), note(62, 520, cents: -30), note(64, 1085, cents: 0), note(70, 1300, cents: 0)]
        let r = e.grade(.notes(played), target: .phrase(phrase), context: metered)
        XCTAssertEqual(r.score ?? 0, 43, accuracy: 1e-9)                      // 20 + 10 + 15 + 0 - 2
        XCTAssertEqual(r.verdict, .fail)                                      // 1 clean of 4 targets + 1 extra
        XCTAssertEqual(r.measurements, [
            M(targetIndex: 0, correct: true, centsError: 3, timingErrorMs: 10, responseTimeMs: nil),
            M(targetIndex: 1, correct: false, centsError: -30, timingErrorMs: 20, responseTimeMs: nil),
            M(targetIndex: 2, correct: false, centsError: 0, timingErrorMs: 85, responseTimeMs: nil),
            M(targetIndex: 3, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil),
            M(targetIndex: nil, correct: false, centsError: 0, timingErrorMs: nil, responseTimeMs: 1300)])
    }

    func testCleanPhrasePasses() {
        let played = [note(60, 0, cents: 0), note(62, 500, cents: 0), note(64, 1000, cents: 0), note(65, 1500, cents: 0)]
        let r = DetectorEvaluator(settings: .empty).grade(.notes(played), target: .phrase(phrase), context: metered)
        XCTAssertEqual(r.verdict, .pass); XCTAssertEqual(r.score, 80)
    }

    func testAnEarlyOnsetMatchesTheFirstNote() {                              // Review Focus 1
        let one = Phrase(notes: [PhraseNote(pitch: Pitch(midi: 60), startBeat: 0, lengthBeats: 1, position: nil, pinned: false)])
        let r = DetectorEvaluator(settings: .empty).grade(.notes([note(60, -30, cents: 0)]), target: .phrase(one), context: metered)
        XCTAssertEqual(r.measurements[0].timingErrorMs, -30)
        XCTAssertEqual(r.verdict, .pass)
    }

    func testPitchPartOffGradesRhythmOnly() {
        let e = DetectorEvaluator(settings: Settings(values: ["pitchPoints": .number(0)]))
        let played = [note(40, 0, cents: 40), note(41, 500, cents: 40), note(42, 1000, cents: 40), note(43, 1500, cents: 40)]
        let r = e.grade(.notes(played), target: .phrase(phrase), context: metered)
        XCTAssertEqual(r.verdict, .pass); XCTAssertEqual(r.score, 40)
    }

    func testSwingMovesTheTargets() {
        let options = Settings(values: ["swingPercent": .number(66)])
        let swung = GradeContext(timeBase: .metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: options), instrument: .guitar6, selfGrade: nil)
        let pair = Phrase(notes: [PhraseNote(pitch: Pitch(midi: 60), startBeat: 0, lengthBeats: 0.5, position: nil, pinned: false),
                                  PhraseNote(pitch: Pitch(midi: 62), startBeat: 0.5, lengthBeats: 0.5, position: nil, pinned: false)])
        let r = DetectorEvaluator(settings: .empty).grade(.notes([note(60, 0, cents: 0), note(62, 330, cents: 0)]), target: .phrase(pair), context: swung)
        XCTAssertEqual(r.measurements[1].timingErrorMs ?? 99, 0, accuracy: 1e-6)
    }

    func testDescriptorsObeyTheRules() {
        XCTAssertEqual(DetectorEvaluator.descriptors.count, 12)
        for d in DetectorEvaluator.descriptors { XCTAssertEqual(d.problems(), [], d.key); XCTAssertNil(d.basic, d.key) }
    }
}
