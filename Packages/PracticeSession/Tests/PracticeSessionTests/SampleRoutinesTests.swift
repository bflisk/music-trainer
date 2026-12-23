import XCTest
import MusicCore
import PracticeModel
import PracticeEngine
@testable import PracticeSession

final class SampleRoutinesTests: XCTestCase {
    private func allMotifs() throws -> [PracticeModel.Motif] {
        let library = SampleRoutines.library()
        return try SampleRoutines.routines().flatMap {
            try SessionSetup.effectiveMotifs(routine: $0, library: library, registry: .engine)
        }
    }

    private func motif(_ id: UUID) -> PracticeModel.Motif { SampleRoutines.library().motifs[id]! }

    func testThereAreThreeRoutinesWithFixedIDs() {
        XCTAssertEqual(SampleRoutines.routines().map { $0.id },
                       [SampleIDs.fretboardAndEar, SampleIDs.timeAndTechnique, SampleIDs.songWork])
        XCTAssertEqual(SampleRoutines.routines().map { $0.name }, ["Fretboard and ear", "Time and technique", "Song work"])
        XCTAssertEqual(SampleRoutines.routines(), SampleRoutines.routines())
        XCTAssertEqual(SampleRoutines.routines().flatMap { $0.slots.map { $0.id } }, (1...9).map { SampleIDs.slot($0) })
        XCTAssertEqual(SampleIDs.sampleClip.uuidString, "00000000-0000-4000-8000-000000000401")
        XCTAssertEqual(SampleIDs.slot(9).uuidString, "00000000-0000-4000-8000-000000000309")
    }

    func testEverySampleMotifPassesTheValidator() throws {
        for motif in try allMotifs() {
            XCTAssertEqual(MotifValidator.validate(motif, instrument: .guitar6, media: Set(MediaCapability.allCases)),
                           [], motif.name)
        }
    }

    func testEachOfTheNinePresetsIsUsedOnce() throws {
        let motifs = try allMotifs()
        XCTAssertEqual(motifs.count, 9)
        XCTAssertEqual(Set(motifs.map { $0.name }), Set(Preset.all.map { $0.name }))
        for motif in motifs {
            let preset = Preset.all.first { $0.name == motif.name }!
            XCTAssertEqual(motif.prompt.box.kind, preset.prompt.kind, motif.name)
            XCTAssertEqual(motif.response.box.kind, preset.response.kind, motif.name)
            XCTAssertEqual(motif.evaluator.box.kind, preset.evaluator.kind, motif.name)
        }
    }

    func testTheRoutinesCoverEveryKind() throws {
        let motifs = try allMotifs()
        XCTAssertEqual(Set(motifs.map { $0.timeBase.kind }), [.metered, .clip, .free])
        XCTAssertEqual(Set(motifs.map { $0.progression.box.kind }), ["fixed", "scheduledRamp", "checkedRamp"])
        XCTAssertEqual(Set(motifs.map { $0.endCondition.box.kind }), ["lapCount", "duration"])
        XCTAssertEqual(Set(motifs.map { $0.selector.box.kind }), ["random", "ordered", "weighted"])
        XCTAssertEqual(Set(motifs.map { $0.evaluator.box.kind }),
                       ["detector", "choice", "self", "improv", "noEvaluator"])
    }

    private func phrase(_ motif: PracticeModel.Motif) -> Phrase {
        guard case .phrase(let phrase)? = motif.pool.targets.first else { preconditionFailure("not a phrase") }
        return phrase
    }

    func testTheTableValues() {
        let phrasePart = motif(SampleIDs.phrase)
        XCTAssertEqual(phrasePart.timeBase.baseValue, 72)
        XCTAssertEqual(phrasePart.progression.box.kind, "scheduledRamp")
        XCTAssertEqual(phrasePart.progression.settings.number("span", ScheduledRamp.descriptors), 16)
        XCTAssertEqual(phrasePart.progression.settings.number("step", ScheduledRamp.descriptors), 8)

        let technique = motif(SampleIDs.technique)
        XCTAssertEqual(technique.timeBase.baseValue, 80)
        let ramp = technique.progression
        XCTAssertEqual(ramp.box.kind, "checkedRamp")
        XCTAssertEqual(ramp.settings.number("span", CheckedRamp.descriptors), 16)
        XCTAssertEqual(ramp.settings.number("step", CheckedRamp.descriptors), 8)
        XCTAssertEqual(ramp.settings.integer("passesToAdvance", CheckedRamp.descriptors), 1)
        XCTAssertEqual(ramp.settings.integer("triesPerValue", CheckedRamp.descriptors), 3)

        func laps(_ m: PracticeModel.Motif) -> Int { m.endCondition.settings.integer("laps", LapCount.descriptors) }
        func rest(_ m: PracticeModel.Motif) -> Double { m.timeBase.options.number("restBeats", TimeBase.meteredOptions) }

        let chordChanges = motif(SampleIDs.chordChanges)
        XCTAssertEqual(chordChanges.timeBase.baseValue, 80)
        XCTAssertEqual(rest(chordChanges), 0)
        XCTAssertEqual(chordChanges.selector.box.kind, "ordered")
        XCTAssertEqual(laps(chordChanges), 8)
        XCTAssertEqual(chordChanges.pool.targets.count, 4)

        let improv = motif(SampleIDs.improvisation)
        XCTAssertEqual(improv.timeBase.baseValue, 90)
        XCTAssertEqual(rest(improv), 0)
        XCTAssertEqual(improv.prompt.settings.integer("barsPerChord", ChordPrompt.descriptors), 4)
        XCTAssertEqual(laps(improv), 4)

        let loop = motif(SampleIDs.mediaLoop)
        XCTAssertEqual(loop.endCondition.box.kind, "duration")
        XCTAssertEqual(loop.endCondition.settings.number("seconds", Duration.descriptors), 60)
        XCTAssertEqual(loop.prompt.settings.integer("audiblePasses", ClipPrompt.descriptors), 2)
        XCTAssertEqual(loop.prompt.settings.integer("silentPasses", ClipPrompt.descriptors), 1)
        guard case .clip(let clip)? = loop.pool.targets.first else { return XCTFail("not a clip") }
        XCTAssertEqual(clip.end, 8)
        XCTAssertEqual(clip.media, SampleRoutines.sampleClipRef)

        let noteQuiz = motif(SampleIDs.noteQuiz)
        XCTAssertEqual(noteQuiz.selector.box.kind, "weighted")
        XCTAssertEqual(laps(noteQuiz), 8)
        XCTAssertEqual(noteQuiz.timeBase.baseValue, 5)

        let interval = motif(SampleIDs.intervalQuiz)
        XCTAssertEqual(laps(interval), 6)
        let semitones = interval.pool.targets.compactMap { target -> Int? in
            if case .interval(let s, _) = target { return s }
            return nil
        }
        XCTAssertEqual(semitones, [3, 4, 5, 7])

        let ear = motif(SampleIDs.earQuiz)
        XCTAssertEqual(laps(ear), 8)
        XCTAssertEqual(ear.pool.expanded(for: .guitar6).items.count, 48)

        let rhythm = motif(SampleIDs.rhythm)
        XCTAssertEqual(rhythm.timeBase.baseValue, 80)
        XCTAssertEqual(laps(rhythm), 4)
        XCTAssertEqual(phrase(rhythm).notes.count, 5)
        XCTAssertTrue(phrase(rhythm).notes.allSatisfy { $0.pitch.midi == 45 })

        func length(_ p: Phrase) -> Double { p.notes.map { $0.startBeat + $0.lengthBeats }.max() ?? 0 }
        XCTAssertEqual(phrase(phrasePart).notes.count, 8)
        XCTAssertEqual(length(phrase(phrasePart)), 8)
        XCTAssertEqual(phrase(technique).notes.count, 8)
        XCTAssertEqual(length(phrase(technique)), 4)
    }

    func testEachSampleRoutineRunsToTheEndWithThePlainRunner() throws {
        let library = SampleRoutines.library()
        for routine in SampleRoutines.routines() {
            let clock = ManualClock()
            let runner = try RoutineRunner(
                routine: routine, library: library, registry: .engine, settings: .standard,
                clock: clock, route: FixedRoute(headphones: false), media: AllMedia(),
                stats: [:], random: ScriptRandom([0.3, 0.6, 0.9]))
            var steps = 0
            loop: while steps < 5000 {
                steps += 1
                switch runner.next() {
                case .countIn(let seconds, _), .rest(let seconds, _):
                    clock.advance(seconds)
                case .attempt(let plan):
                    clock.advance(plan.promptSeconds + plan.listenSeconds)
                    if let button = plan.buttons.first {
                        runner.finishAttempt(.choice(button), responseTimeMs: 100)
                    } else {
                        runner.finishAttempt(.notes([]), responseTimeMs: nil)
                    }
                case .skipped:
                    break
                case .finished:
                    break loop
                }
            }
            XCTAssertEqual(runner.status, .finished, routine.name)
            XCTAssertLessThan(steps, 5000, routine.name)
        }
    }
}
