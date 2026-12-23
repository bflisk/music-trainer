import Foundation
import MusicCore
import PracticeModel
import PracticeEngine

public enum SampleIDs {
    private static func id(_ suffix: String) -> UUID {
        UUID(uuidString: "00000000-0000-4000-8000-000000000" + suffix)!
    }

    public static let fretboardAndEar = id("101")
    public static let timeAndTechnique = id("102")
    public static let songWork = id("103")
    public static let noteQuiz = id("201")
    public static let intervalQuiz = id("202")
    public static let earQuiz = id("203")
    public static let rhythm = id("204")
    public static let phrase = id("205")
    public static let technique = id("206")
    public static let chordChanges = id("207")
    public static let improvisation = id("208")
    public static let mediaLoop = id("209")
    public static let sampleClip = id("401")

    /// n = 1...9 gives ...0301 to ...0309, in the motif order above.
    public static func slot(_ n: Int) -> UUID { id("30\(n)") }
}

public enum SampleRoutines {
    public static let clipSeconds: Double = 8
    public static let sampleClipRef = MediaRef(
        id: SampleIDs.sampleClip, source: .localFile, displayName: "Sample clip",
        durationSeconds: clipSeconds, youTubeID: nil)

    private static let free = TimeBase.free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: false)

    private static func metered(_ tempo: Double, restBeats: Double? = nil) -> TimeBase {
        let options = restBeats.map { Settings.empty.setting("restBeats", .number($0)) } ?? .empty
        return .metered(tempo: tempo, beatsPerBar: 4, beatUnit: 4, options: options)
    }

    private static func pool(_ targets: [Target], transposition: [Int] = []) -> Pool {
        Pool(targets: targets, transposition: transposition, inversions: false)
    }

    private static func chord(_ root: Int, _ quality: String) -> Target {
        guard let row = BuiltInCatalogs.chordQualities.row(id: quality) else {
            preconditionFailure("Unknown chord quality \(quality)")
        }
        return .chord(Chord(root: root, quality: row, inversion: 0))
    }

    private static func phrase(_ notes: [(Int, Double, Double, Int, Int)]) -> Target {
        .phrase(Phrase(notes: notes.map {
            PhraseNote(pitch: Pitch(midi: $0.0), startBeat: $0.1, lengthBeats: $0.2,
                       position: FretPosition(string: $0.3, fret: $0.4), pinned: false)
        }))
    }

    private static let rhythmPhrase = phrase([
        (45, 0, 1, 1, 0), (45, 1, 0.5, 1, 0), (45, 1.5, 0.5, 1, 0), (45, 2, 1, 1, 0), (45, 3, 1, 1, 0)])
    private static let lick = phrase([
        (57, 0, 1, 2, 7), (60, 1, 1, 3, 5), (62, 2, 1, 3, 7), (64, 3, 1, 4, 5),
        (67, 4, 1, 4, 8), (64, 5, 1, 4, 5), (62, 6, 1, 3, 7), (57, 7, 1, 2, 7)])
    private static let chromatic = phrase([
        (45, 0, 0.5, 0, 5), (46, 0.5, 0.5, 0, 6), (47, 1, 0.5, 0, 7), (48, 1.5, 0.5, 0, 8),
        (50, 2, 0.5, 1, 5), (51, 2.5, 0.5, 1, 6), (52, 3, 0.5, 1, 7), (53, 3.5, 0.5, 1, 8)])

    private static func box(_ kind: String, _ values: [String: SettingValue] = [:]) -> PartBox {
        PartBox(kind: kind, settings: Settings(values: values))
    }

    private static func make(_ presetID: String, id: UUID, pool: Pool, timeBase: TimeBase, registry: PartRegistry,
                             progression: PartBox? = nil, endCondition: PartBox, selector: PartBox? = nil,
                             prompt: PartBox? = nil) -> PracticeModel.Motif {
        guard let preset = Preset.all.first(where: { $0.id == presetID }) else {
            preconditionFailure("Unknown preset \(presetID)")
        }
        do {
            var motif = try preset.makeMotif(id: id, pool: pool, registry: registry)
            motif.timeBase = timeBase
            if let progression = progression { motif.progression = try registry.progression(progression) }
            motif.endCondition = try registry.endCondition(endCondition)
            if let selector = selector { motif.selector = try registry.selector(selector) }
            if let prompt = prompt { motif.prompt = try registry.prompt(prompt) }
            return motif
        } catch {
            preconditionFailure("The sample motif \(presetID) is invalid: \(error)")
        }
    }

    private static func laps(_ n: Int) -> PartBox { box(LapCount.kind, ["laps": .number(Double(n))]) }

    private static func motifs(registry: PartRegistry) -> [PracticeModel.Motif] {
        [
            make("noteQuiz", id: SampleIDs.noteQuiz,
                 pool: pool([0, 2, 4, 5, 7, 9, 11].map { Target.note(pitchClass: $0, octave: nil) }),
                 timeBase: free, registry: registry, endCondition: laps(8), selector: box(WeightedSelector.kind)),
            make("intervalQuiz", id: SampleIDs.intervalQuiz,
                 pool: pool([3, 4, 5, 7].map { Target.interval(semitones: $0, ascending: true) }),
                 timeBase: free, registry: registry, endCondition: laps(6)),
            make("earQuiz", id: SampleIDs.earQuiz,
                 pool: pool(["maj", "min", "dim", "aug"].map { chord(0, $0) }, transposition: Pool.allTwelveKeys),
                 timeBase: free, registry: registry, endCondition: laps(8)),
            make("rhythm", id: SampleIDs.rhythm, pool: pool([rhythmPhrase]),
                 timeBase: metered(80), registry: registry, endCondition: laps(4)),
            make("phrase", id: SampleIDs.phrase, pool: pool([lick]), timeBase: metered(72), registry: registry,
                 progression: box(ScheduledRamp.kind, ["span": .number(16), "step": .number(8)]),
                 endCondition: laps(1)),
            make("technique", id: SampleIDs.technique, pool: pool([chromatic]), timeBase: metered(80),
                 registry: registry,
                 progression: box(CheckedRamp.kind, ["span": .number(16), "step": .number(8),
                                                     "passesToAdvance": .number(1), "triesPerValue": .number(3)]),
                 endCondition: laps(1)),
            make("chordChanges", id: SampleIDs.chordChanges,
                 pool: pool([chord(9, "min"), chord(0, "maj"), chord(7, "maj"), chord(2, "maj")]),
                 timeBase: metered(80, restBeats: 0), registry: registry, endCondition: laps(8),
                 selector: box(OrderedSelector.kind)),
            make("improvisation", id: SampleIDs.improvisation,
                 pool: pool([chord(9, "m7"), chord(2, "7")]),
                 timeBase: metered(90, restBeats: 0), registry: registry, endCondition: laps(4),
                 selector: box(OrderedSelector.kind), prompt: box(ChordPrompt.kind, ["barsPerChord": .number(4)])),
            make("mediaLoop", id: SampleIDs.mediaLoop,
                 pool: pool([.clip(ClipTarget(media: sampleClipRef, start: 0, end: clipSeconds))]),
                 timeBase: .clip(speed: 1, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2), registry: registry,
                 endCondition: box(Duration.kind, ["seconds": .number(60)]),
                 prompt: box(ClipPrompt.kind, ["audiblePasses": .number(2), "silentPasses": .number(1)]))
        ]
    }

    public static func routines() -> [Routine] {
        func routine(_ id: UUID, _ name: String, _ first: Int, _ motifIDs: [UUID]) -> Routine {
            Routine(id: id, name: name, instrument: .guitar6, laps: 1,
                    slots: motifIDs.enumerated().map {
                        Slot(id: SampleIDs.slot(first + $0.offset), motifID: $0.element,
                             baseValue: nil, progression: nil, endCondition: nil)
                    })
        }
        return [
            routine(SampleIDs.fretboardAndEar, "Fretboard and ear", 1,
                    [SampleIDs.noteQuiz, SampleIDs.intervalQuiz, SampleIDs.earQuiz]),
            routine(SampleIDs.timeAndTechnique, "Time and technique", 4,
                    [SampleIDs.rhythm, SampleIDs.phrase, SampleIDs.technique]),
            routine(SampleIDs.songWork, "Song work", 7,
                    [SampleIDs.chordChanges, SampleIDs.improvisation, SampleIDs.mediaLoop])
        ]
    }

    public static func library(registry: PartRegistry = .engine) -> MotifLibrary {
        var table: [UUID: PracticeModel.Motif] = [:]
        for motif in motifs(registry: registry) { table[motif.id] = motif }
        return MotifLibrary(motifs: table)
    }
}
