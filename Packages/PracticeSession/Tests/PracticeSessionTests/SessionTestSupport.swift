import Foundation
import MusicCore
import PracticeModel
import PracticeEngine

/// Returns the values in order, then repeats the last. Empty returns 0.
struct ScriptRandom: RandomSource {
    private let values: [Double]
    private var index = 0

    init(_ values: [Double]) {
        self.values = values
    }

    mutating func nextUnit() -> Double {
        guard !values.isEmpty else { return 0 }
        let value = values[min(index, values.count - 1)]
        index += 1
        return value
    }
}

struct AllSource: MediaSource {
    var capabilities: Set<MediaCapability> { Set(MediaCapability.allCases) }
}

/// Resolves every ref not in `missing` to a source with every capability.
struct AllMedia: MediaLibrary {
    let missing: Set<UUID>

    init(missing: Set<UUID> = []) {
        self.missing = missing
    }

    func resolve(_ ref: MediaRef) -> (any MediaSource)? {
        missing.contains(ref.id) ? nil : AllSource()
    }
}

/// Fixtures that the session tests share.
enum T {
    static let m120 = TimeBase.metered(tempo: 120, beatsPerBar: 4, beatUnit: 4)
    static let free5 = TimeBase.free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: false)

    /// The preset motif from `PartRegistry.engine` with a new UUID. `timeBase` replaces the default. `LapCount` with `laps`.
    static func motif(_ presetID: String, pool: Pool, timeBase: TimeBase? = nil, laps: Int = 1) -> PracticeModel.Motif {
        guard let preset = Preset.all.first(where: { $0.id == presetID }),
              var motif = try? preset.makeMotif(id: UUID(), pool: pool, registry: .engine) else {
            preconditionFailure("Unknown preset \(presetID)")
        }
        if let timeBase = timeBase { motif.timeBase = timeBase }
        motif.endCondition = LapCount(settings: Settings(values: ["laps": .number(Double(laps))]))
        return motif
    }

    /// Note targets with no octave.
    static func notes(_ pitchClasses: [Int]) -> Pool {
        Pool(targets: pitchClasses.map { Target.note(pitchClass: $0, octave: nil) }, transposition: [], inversions: false)
    }

    /// One phrase: one note at beat 0, length 1.
    static func onePhrase(_ midi: Int = 60) -> Pool {
        let note = PhraseNote(pitch: Pitch(midi: midi), startBeat: 0, lengthBeats: 1, position: nil, pinned: false)
        return Pool(targets: [.phrase(Phrase(notes: [note]))], transposition: [], inversions: false)
    }

    /// The same phrase twice: 2 items.
    static func twoPhrases() -> Pool {
        let one = onePhrase()
        return Pool(targets: one.targets + one.targets, transposition: [], inversions: false)
    }

    static func q(_ id: String) -> ChordQuality { BuiltInCatalogs.chordQualities.row(id: id)! }

    static func chords(_ qualityIDs: [String], root: Int = 0) -> Pool {
        Pool(targets: qualityIDs.map { Target.chord(Chord(root: root, quality: q($0), inversion: 0)) },
             transposition: [], inversions: false)
    }

    /// One slot per motif with no override, `.guitar6`, `RunSettings.standard`, `FixedRoute`, `AllMedia`, `ScriptRandom`.
    static func runner(_ motifs: [PracticeModel.Motif], laps: Int = 1, headphones: Bool = false,
                       random: [Double] = [0], clock: any RunClock = ManualClock(),
                       missing: Set<UUID> = []) -> RoutineRunner {
        var table: [UUID: PracticeModel.Motif] = [:]
        var slots: [Slot] = []
        for motif in motifs {
            table[motif.id] = motif
            slots.append(Slot(id: UUID(), motifID: motif.id, baseValue: nil, progression: nil, endCondition: nil))
        }
        let routine = Routine(id: UUID(), name: "routine", instrument: .guitar6, laps: laps, slots: slots)
        do {
            return try RoutineRunner(
                routine: routine, library: MotifLibrary(motifs: table), registry: .engine, settings: .standard,
                clock: clock, route: FixedRoute(headphones: headphones), media: AllMedia(missing: missing),
                stats: [:], random: ScriptRandom(random))
        } catch {
            preconditionFailure("The test routine is invalid: \(error)")
        }
    }
}
