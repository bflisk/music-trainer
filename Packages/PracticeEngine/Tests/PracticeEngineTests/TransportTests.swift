import XCTest
import Foundation
import MusicCore
import PracticeModel
@testable import PracticeEngine

final class TransportTests: XCTestCase {
    let m120 = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)

    func m120With(_ options: [String: SettingValue]) -> TimeBase {
        .metered(tempo: 120, beatsPerBar: 4, beatUnit: 4, options: Settings(values: options))
    }

    func phrase(beats: Double) -> Phrase {
        Phrase(notes: [PhraseNote(pitch: Pitch(midi: 60), startBeat: 0, lengthBeats: beats, position: nil, pinned: false)])
    }

    func testBarsCountInAndRest() {
        XCTAssertEqual(Transport.barSeconds(m120), 2, accuracy: 1e-6)
        XCTAssertEqual(Transport.countInSeconds(m120), 2, accuracy: 1e-6)
        XCTAssertEqual(Transport.countInSeconds(m120With(["countInBars": .number(2)])), 4, accuracy: 1e-6)
        XCTAssertEqual(Transport.countInSeconds(.standard(.clip)), 2, accuracy: 1e-6)
        XCTAssertEqual(Transport.countInSeconds(.standard(.free)), 0, accuracy: 1e-6)
        XCTAssertEqual(Transport.restSeconds(m120, poolCount: 3), 2, accuracy: 1e-6)
        XCTAssertEqual(Transport.restSeconds(m120, poolCount: 1), 0, accuracy: 1e-6)
        XCTAssertEqual(Transport.restSeconds(m120With(["restBeats": .number(2)]), poolCount: 1), 1, accuracy: 1e-6)
        XCTAssertEqual(Transport.restSeconds(.standard(.free), poolCount: 1), 0.5, accuracy: 1e-6)
        XCTAssertEqual(Transport.restSeconds(.standard(.clip), poolCount: 5), 0, accuracy: 1e-6)
    }

    func testZeroTempoGivesZeroSeconds() {
        let zero = TimeBase.metered(tempo: 0, beatsPerBar: 4, beatUnit: 4)
        XCTAssertEqual(Transport.barSeconds(zero), 0, accuracy: 1e-6)
        XCTAssertEqual(Transport.countInSeconds(zero), 0, accuracy: 1e-6)
        XCTAssertEqual(Transport.restSeconds(zero, poolCount: 2), 0, accuracy: 1e-6)
        XCTAssertEqual(Transport.attemptCues(seconds: 4, timeBase: zero, clip: nil), [])
        let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil), start: 10, end: 20)
        XCTAssertEqual(Transport.listenSeconds(target: .clip(clip), timeBase: .clip(speed: 0, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2),
                                               prompt: ClipPrompt(settings: .empty)), 0, accuracy: 1e-6)
        XCTAssertEqual(Transport.listenSeconds(target: .note(pitchClass: 0, octave: nil),
                                               timeBase: .free(timeoutSeconds: -3, pauseSeconds: 0.5, strict: false),
                                               prompt: NoteNamePrompt(settings: .empty)), 0, accuracy: 1e-6)
    }

    func testListenSeconds() {
        let shown = NotationPrompt(settings: .empty)
        XCTAssertEqual(Transport.listenSeconds(target: .phrase(phrase(beats: 6)), timeBase: m120, prompt: shown), 4, accuracy: 1e-6)
        XCTAssertEqual(Transport.listenSeconds(target: .phrase(phrase(beats: 4)), timeBase: m120, prompt: shown), 2, accuracy: 1e-6)
        XCTAssertEqual(Transport.listenSeconds(target: .note(pitchClass: 0, octave: nil), timeBase: m120, prompt: NoteNamePrompt(settings: .empty)), 2, accuracy: 1e-6)
        let chord = Target.chord(Chord(root: 0, quality: BuiltInCatalogs.chordQualities.row(id: "maj")!, inversion: 0))
        XCTAssertEqual(Transport.listenSeconds(target: chord, timeBase: m120, prompt: ChordPrompt(settings: .empty)), 4, accuracy: 1e-6)
        XCTAssertEqual(Transport.listenSeconds(target: .note(pitchClass: 0, octave: nil), timeBase: .standard(.free), prompt: NoteNamePrompt(settings: .empty)), 5, accuracy: 1e-6)
        let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil), start: 10, end: 20)
        XCTAssertEqual(Transport.listenSeconds(target: .clip(clip), timeBase: .clip(speed: 0.5, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2),
                                               prompt: ClipPrompt(settings: .empty)), 20, accuracy: 1e-6)
    }

    func testAFarPhraseCapsTheListenSeconds() {
        let far = Phrase(notes: [PhraseNote(pitch: Pitch(midi: 60), startBeat: 1e30, lengthBeats: 1, position: nil, pinned: false)])
        XCTAssertEqual(Transport.listenSeconds(target: .phrase(far), timeBase: m120, prompt: NotationPrompt(settings: .empty)),
                       Double(Transport.maximumCues) * 2, accuracy: 1e-6)
    }

    func testAFarClipStartGivesNoCues() {
        let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil), start: 1e30, end: 2e30)
        XCTAssertEqual(Transport.attemptCues(seconds: 4, timeBase: .clip(speed: 1, bpm: 120, beatOffsetSeconds: 0, countInSeconds: 2), clip: clip), [])
    }

    func testABeatsPerBarOfZeroOrLessGivesZeroSeconds() {
        for beats in [0, -4] {
            let bad = TimeBase.metered(tempo: 120, beatsPerBar: beats, beatUnit: 4)
            XCTAssertEqual(Transport.barSeconds(bad), 0, accuracy: 1e-6)
            XCTAssertEqual(Transport.countInSeconds(bad), 0, accuracy: 1e-6)
        }
    }

    func testAHugeBeatsPerBarBoundsTheCountInCues() {
        let huge = TimeBase.metered(tempo: 120, beatsPerBar: Int.max, beatUnit: 4, options: Settings(values: ["countInBars": .number(2)]))
        XCTAssertEqual(Transport.countInCues(huge).count, Transport.maximumCues)
    }

    func testPromptSeconds() {
        let s = RunSettings.standard
        let heard = NotationPrompt(settings: Settings(values: ["disclosure": .text("heard")]))
        XCTAssertEqual(Transport.promptSeconds(target: .phrase(phrase(beats: 6)), timeBase: m120, prompt: heard, settings: s), 10, accuracy: 1e-6)
        XCTAssertEqual(Transport.promptSeconds(target: .phrase(phrase(beats: 6)), timeBase: m120, prompt: NotationPrompt(settings: .empty), settings: s), 0, accuracy: 1e-6)
        XCTAssertEqual(Transport.promptSeconds(target: .interval(semitones: 4, ascending: true), timeBase: .standard(.free),
                                               prompt: IntervalPrompt(settings: .empty), settings: s), 1, accuracy: 1e-6)
        let chord = Target.chord(Chord(root: 0, quality: BuiltInCatalogs.chordQualities.row(id: "maj")!, inversion: 0))
        let audible = ChordPrompt(settings: Settings(values: ["audible": .bool(true)]))
        XCTAssertEqual(Transport.promptSeconds(target: chord, timeBase: .standard(.free), prompt: audible, settings: s), 2, accuracy: 1e-6)
        XCTAssertEqual(Transport.promptSeconds(target: chord, timeBase: m120, prompt: audible, settings: s), 0, accuracy: 1e-6)
    }

    func testCues() {
        XCTAssertEqual(Transport.countInCues(m120), [Cue(timeMs: 0, kind: .accent), Cue(timeMs: 500, kind: .normal),
                                                     Cue(timeMs: 1000, kind: .normal), Cue(timeMs: 1500, kind: .normal)])
        let backbeat = Transport.attemptCues(seconds: 4, timeBase: m120With(["clickPattern": .text("-x-x")]), clip: nil)
        XCTAssertEqual(backbeat.map { $0.timeMs }, [500, 1500, 2500, 3500])
        XCTAssertTrue(backbeat.allSatisfy { $0.kind == .normal })
        let gap = Transport.attemptCues(seconds: 6, timeBase: m120With(["gapStartBar": .number(2), "gapBars": .number(1)]), clip: nil)
        XCTAssertEqual(gap.map { $0.timeMs }, [0, 500, 1000, 1500, 4000, 4500, 5000, 5500])
        XCTAssertEqual(gap[4].kind, .accent)
        XCTAssertEqual(Transport.attemptCues(seconds: 5, timeBase: .standard(.free), clip: nil), [])
    }

    func testClipCues() {
        let clip = ClipTarget(media: MediaRef(id: UUID(), source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil), start: 10, end: 12)
        let cues = Transport.attemptCues(seconds: 4, timeBase: .clip(speed: 0.5, bpm: 120, beatOffsetSeconds: 0.25, countInSeconds: 2), clip: clip)
        XCTAssertEqual(cues.count, 4)
        for (cue, expected) in zip(cues, [500.0, 1500, 2500, 3500]) { XCTAssertEqual(cue.timeMs, expected, accuracy: 1e-6) }
    }
}
