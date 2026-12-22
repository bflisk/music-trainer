import XCTest
import MusicCore
import PracticeModel
@testable import PracticeEngine

final class PresetsTests: XCTestCase {
    private func chord(_ root: Int, _ qualityID: String) -> Target {
        let quality = BuiltInCatalogs.chordQualities.row(id: qualityID)!
        return .chord(Chord(root: root, quality: quality, inversion: 0))
    }

    private func samplePool(_ id: String) -> Pool {
        let targets: [Target]
        switch id {
        case "noteQuiz":
            targets = [.note(pitchClass: 0, octave: nil), .note(pitchClass: 4, octave: nil), .note(pitchClass: 7, octave: nil)]
        case "intervalQuiz":
            targets = [.interval(semitones: 3, ascending: true), .interval(semitones: 7, ascending: true)]
        case "phrase", "rhythm", "technique":
            let note = PhraseNote(pitch: Pitch(midi: 60), startBeat: 0, lengthBeats: 1, position: nil, pinned: false)
            targets = [.phrase(Phrase(notes: [note]))]
        case "chordChanges", "improvisation", "earQuiz":
            targets = [chord(0, "maj"), chord(0, "min")]
        default:
            let media = MediaRef(id: UUID(), source: .localFile, displayName: "clip", durationSeconds: 60, youTubeID: nil)
            targets = [.clip(ClipTarget(media: media, start: 10, end: 20))]
        }
        return Pool(targets: targets, transposition: [], inversions: false)
    }

    func testEngineRegistry() {
        XCTAssertEqual(PartRegistry.engine.kinds(on: .evaluator), ["noEvaluator", "self", "detector", "choice", "improv"])
        XCTAssertEqual(PartRegistry.engine.kinds(on: .prompt), PartRegistry.standard.kinds(on: .prompt))
    }

    func testEveryPresetBuildsAValidMotif() throws {
        XCTAssertEqual(Preset.all.map { $0.id }, ["noteQuiz", "intervalQuiz", "phrase", "rhythm", "technique",
                                                  "chordChanges", "improvisation", "earQuiz", "mediaLoop"])
        for preset in Preset.all {
            let motif = try preset.makeMotif(id: UUID(), pool: samplePool(preset.id), registry: .engine)
            XCTAssertEqual(MotifValidator.validate(motif, instrument: .guitar6, media: []), [], preset.id)
            XCTAssertEqual(motif.timeBase.kind, preset.timeBases[0], preset.id)
            XCTAssertEqual(motif.name, preset.name)
            XCTAssertEqual(motif.contentVersion, 1)
        }
    }

    func testRhythmPresetTurnsThePitchPartOff() throws {
        let rhythm = Preset.all.first { $0.id == "rhythm" }!
        XCTAssertEqual(rhythm.evaluator.settings.number("pitchPoints", DetectorEvaluator.descriptors), 0)
    }
}
