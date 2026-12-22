import XCTest
import MusicCore
import PracticeModel
@testable import PracticeEngine

final class ChoiceEvaluatorTests: XCTestCase {
    private func q(_ id: String) -> ChordQuality {
        BuiltInCatalogs.chordQualities.row(id: id)!
    }

    private func ctx(_ ms: Double?) -> GradeContext {
        GradeContext(timeBase: .standard(.free), instrument: .guitar6, selfGrade: nil, responseTimeMs: ms)
    }

    func testCorrectAnswerEarnsPitchAndSpeed() {
        let e = ChoiceEvaluator(settings: .empty)
        let target = Target.chord(Chord(root: 0, quality: q("min"), inversion: 0))          // label "m"
        let fast = e.grade(.choice("m"), target: target, context: ctx(800))
        XCTAssertEqual(fast.verdict, .pass); XCTAssertEqual(fast.score, 20)
        XCTAssertEqual(fast.measurements, [M(targetIndex: 0, correct: true, centsError: nil, timingErrorMs: nil, responseTimeMs: 800)])
        XCTAssertEqual(e.grade(.choice("m"), target: target, context: ctx(3000)).score, 15)   // 10 + 10 x 2000 / 4000
        XCTAssertEqual(e.grade(.choice("m"), target: target, context: ctx(nil)).score, 10)
        let wrong = e.grade(.choice("dim"), target: target, context: ctx(800))
        XCTAssertEqual(wrong.verdict, .fail); XCTAssertEqual(wrong.score, 0)
        let late = e.grade(.none, target: target, context: ctx(nil))
        XCTAssertEqual(late.verdict, .fail)
        XCTAssertEqual(late.measurements, [M(targetIndex: 0, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: nil)])
    }

    func testAcceptedLabels() {
        let c6 = Target.chord(Chord(root: 0, quality: q("6"), inversion: 0))                 // C E G A
        let am7 = Target.chord(Chord(root: 9, quality: q("m7"), inversion: 0))               // A C E G
        let c = Target.chord(Chord(root: 0, quality: q("maj"), inversion: 0))
        XCTAssertEqual(ChoiceEvaluator.acceptedLabels(for: c6, in: [c6, am7, c]), ["6", "m7"])
        XCTAssertEqual(ChoiceEvaluator.acceptedLabels(for: c, in: [c6, am7, c]), ["maj"])
        XCTAssertEqual(ChoiceEvaluator.acceptedLabels(for: .interval(semitones: 4, ascending: true), in: [c]),
                       [Target.interval(semitones: 4, ascending: true).answerLabel])
    }

    func testImprovMarksChordTones() {
        func note(_ midi: Int, _ ms: Double) -> PlayedNote { PlayedNote(pitch: Pitch(midi: midi), centsError: 0, onsetMs: ms, endMs: nil) }
        let chord = Target.chord(Chord(root: 0, quality: q("maj"), inversion: 0))
        let r = ImprovEvaluator(settings: .empty).grade(.notes([note(60, 0), note(64, 500), note(66, 1000), note(67, 1500)]),
                                                        target: chord, context: ctx(nil))
        XCTAssertNil(r.verdict); XCTAssertNil(r.score)
        XCTAssertEqual(r.measurements.map { $0.correct }, [true, true, false, true])
        XCTAssertEqual(r.measurements[2].responseTimeMs, 1000)
        XCTAssertEqual(ImprovEvaluator.adherence(r), 0.75)
        XCTAssertNil(ImprovEvaluator.adherence(.ungraded))
        XCTAssertEqual(ImprovEvaluator(settings: .empty).grade(.none, target: chord, context: ctx(nil)), .ungraded)
    }

    func testButtons() {
        let ten = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"]
        var zero: any RandomSource = ScriptRandom([0])
        XCTAssertEqual(TapQuiz.buttons(labels: ["a", "b"], target: "b", random: &zero), ["a", "b"])
        XCTAssertEqual(TapQuiz.buttons(labels: ten, target: "j", random: &zero), ["a", "b", "c", "d", "e", "f", "g", "j"])
        var high: any RandomSource = ScriptRandom([0.99, 0])
        XCTAssertEqual(TapQuiz.buttons(labels: ten, target: "j", random: &high), ["a", "b", "c", "d", "e", "f", "i", "j"])
    }

    func testDescriptorsObeyTheRules() {
        for d in ChoiceEvaluator.descriptors { XCTAssertEqual(d.problems(), [], d.key) }
    }
}
