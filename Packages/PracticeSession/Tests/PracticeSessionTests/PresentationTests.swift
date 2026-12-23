import XCTest
import MusicCore
import PracticeModel
import PracticeEngine
@testable import PracticeSession

final class PresentationTests: XCTestCase {
    private func firstPlan(_ motif: PracticeModel.Motif) -> AttemptPlan {
        let runner = T.runner([motif])
        for _ in 0..<20 {
            if case .attempt(let plan) = runner.next() { return plan }
        }
        preconditionFailure("The routine gave no attempt")
    }

    private func display(_ motif: PracticeModel.Motif) -> PromptDisplay {
        PromptText.display(plan: firstPlan(motif), motif: motif, instrument: .guitar6)
    }

    private func phraseNote(_ midi: Int, beat: Double, _ position: FretPosition?) -> PhraseNote {
        PhraseNote(pitch: Pitch(midi: midi), startBeat: beat, lengthBeats: 1, position: position, pinned: false)
    }

    func testTabPutsEachNoteOnItsString() {
        let phrase = Phrase(notes: [
            PhraseNote(pitch: Pitch(midi: 57), startBeat: 0, lengthBeats: 1, position: FretPosition(string: 2, fret: 7), pinned: false),
            PhraseNote(pitch: Pitch(midi: 60), startBeat: 1, lengthBeats: 1, position: FretPosition(string: 3, fret: 5), pinned: false)])
        XCTAssertEqual(Tab.lines(phrase, instrument: .guitar6),
                       ["e|-----|", "B|-----|", "G|---5-|", "D|-7---|", "A|-----|", "E|-----|"])
    }

    func testTabPadsToTheWidestFret() {
        let phrase = Phrase(notes: [phraseNote(57, beat: 0, FretPosition(string: 2, fret: 7)),
                                    phraseNote(67, beat: 1, FretPosition(string: 3, fret: 12))])
        XCTAssertEqual(Tab.lines(phrase, instrument: .guitar6),
                       ["e|-------|", "B|-------|", "G|----12-|", "D|-7-----|", "A|-------|", "E|-------|"])
    }

    func testTabUsesTheFirstPositionForANoteWithout() {
        let phrase = Phrase(notes: [phraseNote(45, beat: 0, nil)])
        XCTAssertEqual(Tab.lines(phrase, instrument: .guitar6),
                       ["e|---|", "B|---|", "G|---|", "D|---|", "A|---|", "E|-5-|"])
    }

    func testPromptTextForEachTarget() {
        // note, any octave, register shown
        let note = T.motif("noteQuiz", pool: T.notes([4]), timeBase: T.free5)
        XCTAssertEqual(display(note), PromptDisplay(title: "E", detail: "E2\u{2013}E6", tab: nil))
        // note with an octave, register hidden
        var fixed = T.motif("noteQuiz", pool: Pool(targets: [.note(pitchClass: 4, octave: 3)], transposition: [], inversions: false),
                            timeBase: T.free5)
        fixed.prompt = NoteNamePrompt(settings: Settings(values: ["showRegister": .bool(false)]))
        XCTAssertEqual(display(fixed), PromptDisplay(title: "E3", detail: nil, tab: nil))
        // interval, named
        var interval = T.motif("intervalQuiz", pool: Pool(targets: [.interval(semitones: 7, ascending: false)],
                                                            transposition: [], inversions: false), timeBase: T.free5)
        let named = display(interval)
        let plan = firstPlan(interval)
        XCTAssertEqual(named, PromptDisplay(title: plan.target.answerLabel + " down",
                                            detail: "from " + plan.referencePitch!.name, tab: nil))
        // interval, blind
        interval.prompt = IntervalPrompt(settings: Settings(values: ["disclosure": .text("blind")]))
        XCTAssertEqual(display(interval), PromptDisplay(title: "Listen", detail: nil, tab: nil))
        // phrase, shown
        var phrase = T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)
        phrase.name = "My phrase"
        let shown = display(phrase)
        XCTAssertEqual(shown.title, "My phrase")
        XCTAssertNil(shown.detail)
        XCTAssertEqual(shown.tab, Tab.lines(Phrase(notes: [phraseNote(60, beat: 0, nil)]), instrument: .guitar6))
        // phrase, both
        phrase.prompt = NotationPrompt(settings: Settings(values: ["disclosure": .text("both")]))
        XCTAssertEqual(display(phrase).title, "My phrase")
        XCTAssertNotNil(display(phrase).tab)
        // phrase, heard
        phrase.prompt = NotationPrompt(settings: Settings(values: ["disclosure": .text("heard")]))
        XCTAssertEqual(display(phrase), PromptDisplay(title: "Listen", detail: nil, tab: nil))
        // chord, shown
        let chord = T.motif("chordChanges", pool: T.chords(["min"], root: 9), timeBase: T.m120)
        XCTAssertEqual(display(chord), PromptDisplay(title: "A" + T.q("min").name, detail: nil, tab: nil))
        // chord, tap response
        let ear = T.motif("earQuiz", pool: T.chords(["maj", "min"]), timeBase: T.free5)
        XCTAssertEqual(display(ear), PromptDisplay(title: "Listen", detail: nil, tab: nil))
        // clip
        let ref = MediaRef(id: UUID(), source: .localFile, displayName: "My clip", durationSeconds: 30, youTubeID: nil)
        let clipPool = Pool(targets: [.clip(ClipTarget(media: ref, start: 0, end: 10))], transposition: [], inversions: false)
        let clip = T.motif("mediaLoop", pool: clipPool,
                           timeBase: .clip(speed: 1, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2))
        let clipPlan = firstPlan(clip)
        let expected = clipPlan.passKind == .silent ? "silent pass" : "audible pass"
        XCTAssertEqual(PromptText.display(plan: clipPlan, motif: clip, instrument: .guitar6),
                       PromptDisplay(title: "My clip", detail: expected, tab: nil))
    }

    func testProgressText() {
        XCTAssertEqual(SessionText.progress(.laps(current: 2, total: 4), now: 0), "Lap 2 of 4")
        XCTAssertEqual(SessionText.progress(.time(startedAt: 10, limitSeconds: 60), now: 52), "0:42 of 1:00")
    }

    func testFeedbackText() {
        let pass = AttemptResult(verdict: .pass, score: 132, measurements: [])
        let fail = AttemptResult(verdict: .fail, score: 40, measurements: [])
        let none = AttemptResult(verdict: nil, score: nil, measurements: [])
        let notePlan = firstPlan(T.motif("noteQuiz", pool: T.notes([4]), timeBase: T.free5))
        XCTAssertEqual(SessionText.feedback(AttemptFeedback(plan: notePlan, result: pass, selfGrade: nil)), "pass  132 points")
        XCTAssertEqual(SessionText.feedback(AttemptFeedback(plan: notePlan, result: fail, selfGrade: nil)), "fail  40 points")
        XCTAssertEqual(SessionText.feedback(AttemptFeedback(plan: notePlan, result: none, selfGrade: nil)), "no points")
        XCTAssertEqual(SessionText.feedback(AttemptFeedback(plan: notePlan, result: none, selfGrade: .pass)), "graded good")
        XCTAssertEqual(SessionText.feedback(AttemptFeedback(plan: notePlan, result: none, selfGrade: .fail)), "graded again")
        XCTAssertEqual(SessionText.feedback(AttemptFeedback(plan: notePlan, result: nil, selfGrade: nil)), "tap good or again")
        let quizPlan = firstPlan(T.motif("earQuiz", pool: T.chords(["maj"]), timeBase: T.free5))
        XCTAssertEqual(quizPlan.acceptedLabels, ["maj"])
        XCTAssertEqual(SessionText.feedback(AttemptFeedback(plan: quizPlan, result: pass, selfGrade: nil)),
                       "pass  132 points  answer: maj")
    }

    func testStreakNote() {
        func summary(status: RunStatus, eligible: Bool, everyCounted: Bool) -> RunSummary {
            RunSummary(status: status, wasPaused: false, everyAttemptCounted: everyCounted, streakEligible: eligible,
                       score: nil, slotScores: [], motifsWithoutPoints: 0)
        }
        XCTAssertNil(SessionText.streakNote(summary(status: .finished, eligible: true, everyCounted: true)))
        XCTAssertEqual(SessionText.streakNote(summary(status: .quit, eligible: false, everyCounted: true)),
                       "The run did not finish.")
        XCTAssertEqual(SessionText.streakNote(summary(status: .finished, eligible: false, everyCounted: false)),
                       "An attempt had no note or no answer.")
    }

    func testValueAndEndText() {
        XCTAssertEqual(SessionText.value(T.m120), "120 bpm")
        XCTAssertEqual(SessionText.value(.metered(tempo: 80, beatsPerBar: 4, beatUnit: 4)), "80 bpm")
        XCTAssertEqual(SessionText.value(.clip(speed: 1, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2)), "1.0x")
        XCTAssertEqual(SessionText.value(T.free5), "5 s")

        var motif = T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120, laps: 4)
        XCTAssertEqual(SessionText.end(motif), "4 laps")
        motif.endCondition = PracticeModel.Duration(settings: Settings(values: ["seconds": .number(60)]))
        XCTAssertEqual(SessionText.end(motif), "1:00")
        motif.progression = ScheduledRamp(settings: .empty)
        XCTAssertEqual(SessionText.end(motif), "ramp")
        motif.progression = CheckedRamp(settings: .empty)
        XCTAssertEqual(SessionText.end(motif), "ramp")
    }
}
