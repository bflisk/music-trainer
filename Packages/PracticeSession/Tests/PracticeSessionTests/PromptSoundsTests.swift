import XCTest
import MusicCore
import PracticeModel
import PracticeEngine
@testable import PracticeSession

final class PromptSoundsTests: XCTestCase {
    /// The first attempt plan of a one-motif routine.
    private func firstPlan(_ motif: PracticeModel.Motif) -> AttemptPlan {
        let runner = T.runner([motif])
        for _ in 0..<20 {
            if case .attempt(let plan) = runner.next() { return plan }
        }
        preconditionFailure("The routine gave no attempt")
    }

    private func tones(_ motif: PracticeModel.Motif) -> [Tone] {
        PromptSounds.tones(plan: firstPlan(motif), prompt: motif.prompt, settings: .standard, defaults: .standard)
    }

    private func intervalMotif(referenceTone: Bool) -> PracticeModel.Motif {
        var motif = T.motif("intervalQuiz", pool: Pool(targets: [.interval(semitones: 7, ascending: true)],
                                                         transposition: [], inversions: false), timeBase: T.free5)
        motif.prompt = IntervalPrompt(settings: Settings(values: ["referenceTone": .bool(referenceTone)]))
        return motif
    }

    private func chordMotif(playback: String? = nil, timeBase: TimeBase = T.free5) -> PracticeModel.Motif {
        var motif = T.motif("earQuiz", pool: T.chords(["maj"]), timeBase: timeBase)
        var values: [String: SettingValue] = ["audible": .bool(true)]
        if let playback = playback { values["playback"] = .text(playback) }
        motif.prompt = ChordPrompt(settings: Settings(values: values))
        return motif
    }

    func testTheVoicingStacksUpFromTheRoot() {
        XCTAssertEqual(PromptSounds.voicing(Chord(root: 0, quality: T.q("maj"), inversion: 0)).map { $0.midi }, [48, 52, 55])
        XCTAssertEqual(PromptSounds.voicing(Chord(root: 9, quality: T.q("min"), inversion: 0)).map { $0.midi }, [57, 60, 64])
        XCTAssertEqual(PromptSounds.voicing(Chord(root: 2, quality: T.q("7"), inversion: 0)).map { $0.midi }, [50, 54, 57, 60])
    }

    func testAReferenceTonePlaysForOneSecond() {
        let motif = intervalMotif(referenceTone: true)
        let plan = firstPlan(motif)
        let reference = try? XCTUnwrap(plan.referencePitch)
        XCTAssertEqual(PromptSounds.tones(plan: plan, prompt: motif.prompt, settings: .standard, defaults: .standard),
                       [Tone(pitch: reference!, offsetSeconds: 0, seconds: 1)])
        XCTAssertEqual(tones(intervalMotif(referenceTone: false)), [])
    }

    func testAFreeAudibleChordPlaysAsABlock() {
        let result = tones(chordMotif())
        XCTAssertEqual(result.map { $0.pitch.midi }, [48, 52, 55])
        XCTAssertEqual(result.map { $0.offsetSeconds }, [0, 0, 0])
        XCTAssertEqual(result.map { $0.seconds }, [2, 2, 2])
    }

    func testAnArpeggioStartsOneNoteEveryStep() {
        let result = tones(chordMotif(playback: "arpeggio"))
        XCTAssertEqual(result.map { $0.offsetSeconds }, [0, 0.12, 0.24])
        XCTAssertEqual(result.map { $0.seconds }, [2, 1.88, 1.76])
    }

    func testAMeteredChordPlaysNothing() {
        var motif = T.motif("chordChanges", pool: T.chords(["maj"]), timeBase: T.m120)
        motif.prompt = ChordPrompt(settings: Settings(values: ["audible": .bool(true)]))
        XCTAssertEqual(tones(motif), [])
    }

    func testAHeardPhrasePlaysEachCopy() {
        var motif = T.motif("phrase", pool: T.onePhrase(), timeBase: T.m120)
        motif.prompt = NotationPrompt(settings: Settings(values: ["disclosure": .text("heard"), "maxPlays": .number(2)]))
        let result = tones(motif)
        XCTAssertEqual(result.map { $0.offsetSeconds }, [0, 2])
        XCTAssertEqual(result.map { $0.seconds }, [0.5, 0.5])
    }
}
