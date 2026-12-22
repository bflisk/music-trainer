import XCTest
import MusicCore
@testable import PracticeModel

final class MotifValidatorTests: XCTestCase {
    private func v(_ m: Motif) -> [ValidationIssue] {
        MotifValidator.validate(m, instrument: .guitar6, media: [])
    }

    func testValidNoteQuiz() { XCTAssertEqual(v(Fixtures.noteQuiz()), []) }

    func testCheckedRampNeedsAVerdict() {
        var m = Fixtures.noteQuiz(); m.timeBase = .standard(.metered)
        m.evaluator = NoEvaluator(settings: .empty); m.progression = CheckedRamp(settings: .empty)
        XCTAssertEqual(v(m), [.missing(.verdict, neededBy: "checkedRamp")])
        m.evaluator = SelfEvaluator(settings: .empty)
        XCTAssertEqual(v(m), [])
    }

    func testRampOnAFreeTimeBase() {
        var m = Fixtures.noteQuiz(); m.progression = ScheduledRamp(settings: .empty)      // the fixture is free
        XCTAssertEqual(v(m), [.missing(.rampableTimeBase, neededBy: "scheduledRamp")])
    }

    func testDetectorRefusesChordsAndTaps() {
        var m = Fixtures.noteQuiz()
        m.pool = Pool(targets: [.chord(Chord(root: 0, quality: BuiltInCatalogs.chordQualities.row(id: "maj")!, inversion: 0)),
                                .chord(Chord(root: 0, quality: BuiltInCatalogs.chordQualities.row(id: "min")!, inversion: 0))],
                      transposition: [], inversions: false)
        XCTAssertEqual(v(m), [.missing(.singleNoteTargets, neededBy: "fakeDetector")])
        m = Fixtures.noteQuiz(); m.response = TapResponse(settings: .empty)
        XCTAssertEqual(v(m), [.missing(.notesPerformance, neededBy: "fakeDetector")])
    }

    func testTapQuizNeedsTwoLabels() {
        var m = Fixtures.noteQuiz(); m.response = TapResponse(settings: .empty); m.evaluator = NoEvaluator(settings: .empty)
        m.pool = Pool(targets: [.note(pitchClass: 0, octave: nil)], transposition: Pool.allTwelveKeys, inversions: false)
        XCTAssertEqual(v(m), [])                                   // 12 roots give 12 labels
        m.pool = Pool(targets: [.interval(semitones: 4, ascending: true)], transposition: [], inversions: false)
        XCTAssertEqual(v(m), [.missing(.twoOrMoreLabels, neededBy: "tap")])
    }

    func testEmptyPoolAfterSkips() {                               // Review Focus 5
        var m = Fixtures.noteQuiz()
        let wide = Phrase(notes: [40, 88].map { PhraseNote(pitch: Pitch(midi: $0), startBeat: 0, lengthBeats: 1, position: nil, pinned: false) })
        m.pool = Pool(targets: [.phrase(wide)], transposition: [1], inversions: false)
        XCTAssertEqual(v(m), [.emptyPool])
    }

    func testClipRules() {
        let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "Solo", durationSeconds: 30, youTubeID: nil), start: 2, end: 8)
        var m = Fixtures.noteQuiz(); m.pool = Pool(targets: [.clip(clip)], transposition: [], inversions: false)
        m.prompt = ClipPrompt(settings: .empty); m.response = NoResponse(settings: .empty); m.evaluator = NoEvaluator(settings: .empty)
        XCTAssertEqual(v(m), [.timeBaseMismatch])                  // still a free time base
        m.timeBase = .clip(speed: 1, bpm: 120, beatOffsetSeconds: 0, countInSeconds: 2)
        XCTAssertEqual(v(m), [.missing(.beatSync, neededBy: "clip")])
        XCTAssertEqual(MotifValidator.validate(m, instrument: .guitar6, media: [.beatSync]), [])
    }

    private func clipMotif(span: Double) -> Motif {
        let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "Solo", durationSeconds: 30, youTubeID: nil), start: 2, end: 8)
        var m = Fixtures.noteQuiz(); m.pool = Pool(targets: [.clip(clip)], transposition: [], inversions: false)
        m.prompt = ClipPrompt(settings: .empty); m.response = NoResponse(settings: .empty); m.evaluator = NoEvaluator(settings: .empty)
        m.timeBase = .clip(speed: 0.5, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2)
        m.progression = ScheduledRamp(settings: Settings(values: ["span": .number(span), "step": .number(0.05)]))
        return m
    }

    func testClipRampAboveFullSpeed() {
        XCTAssertFalse(v(clipMotif(span: 0.25)).contains(where: { if case .rampAboveLimit = $0 { return true }; return false }))
        XCTAssertTrue(v(clipMotif(span: 40)).contains(.rampAboveLimit(40.5)))
    }

    func testTimeBaseValuesAreChecked() {
        var m = Fixtures.noteQuiz(); m.timeBase = .metered(tempo: 0, beatsPerBar: 4, beatUnit: 4)
        XCTAssertEqual(v(m), [.settingOutOfRange(kind: "timeBase", key: "tempo")])
    }

    func testRampLimitAndSettingRange() {
        var m = Fixtures.noteQuiz(); m.timeBase = .metered(tempo: 160, beatsPerBar: 4, beatUnit: 4)
        m.evaluator = SelfEvaluator(settings: .empty); m.progression = CheckedRamp(settings: .empty)     // 160 + 40
        XCTAssertEqual(v(m), [.rampAboveLimit(200)])
        m.timeBase = .standard(.metered); m.endCondition = LapCount(settings: Settings(values: ["laps": .number(100)]))
        XCTAssertEqual(v(m), [.settingOutOfRange(kind: "lapCount", key: "laps")])
    }

    func testMeteredOptionsAreChecked() {
        var m = Fixtures.noteQuiz()
        m.timeBase = .metered(tempo: 100, beatsPerBar: 4, beatUnit: 4,
                              options: Settings(values: ["swingPercent": .number(90)]))
        XCTAssertEqual(MotifValidator.validate(m, instrument: .guitar6, media: []),
                       [.settingOutOfRange(kind: "timeBase", key: "swingPercent")])
    }
}
