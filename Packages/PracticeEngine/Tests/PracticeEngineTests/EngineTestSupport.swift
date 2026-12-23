import Foundation
import MusicCore
import PracticeModel
@testable import PracticeEngine

typealias M = PracticeModel.Measurement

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

struct MapStats: ItemStats {
    let table: [String: [Verdict]]

    init(_ table: [String: [Verdict]]) {
        self.table = table
    }

    func recentVerdicts(itemID: String) -> [Verdict] { table[itemID] ?? [] }
}

struct FakeSource: MediaSource {
    var capabilities: Set<MediaCapability> { Set(MediaCapability.allCases) }
}

struct FakeMedia: MediaLibrary {
    let missing: Set<UUID>

    init(missing: Set<UUID>) {
        self.missing = missing
    }

    func resolve(_ ref: MediaRef) -> (any MediaSource)? {
        missing.contains(ref.id) ? nil : FakeSource()
    }
}

/// Fixtures that the runner tests share.
enum Make {
    static func metered(_ tempo: Double) -> TimeBase {
        .metered(tempo: tempo, beatsPerBar: 4, beatUnit: 4)
    }

    /// The preset motif from `PartRegistry.engine`. `timeBase` replaces the default. The end condition is `LapCount` with `laps`.
    static func motif(_ presetID: String, pool: Pool, timeBase: TimeBase? = nil, laps: Int = 1) -> Motif {
        guard let preset = Preset.all.first(where: { $0.id == presetID }),
              var motif = try? preset.makeMotif(id: UUID(), pool: pool, registry: .engine) else {
            preconditionFailure("Unknown preset \(presetID)")
        }
        if let timeBase = timeBase { motif.timeBase = timeBase }
        motif.endCondition = LapCount(settings: Settings(values: ["laps": .number(Double(laps))]))
        return motif
    }

    /// One slot per motif with no override, `.guitar6`, `RunSettings.standard`, `FixedRoute`, `FakeMedia`, `ScriptRandom`.
    static func runner(_ motifs: [Motif], laps: Int = 1, headphones: Bool = false, random: [Double] = [0],
                       clock: ManualClock = ManualClock(), missing: Set<UUID> = [],
                       stats: [UUID: any ItemStats] = [:]) -> RoutineRunner {
        var table: [UUID: Motif] = [:]
        var slots: [Slot] = []
        for motif in motifs {
            table[motif.id] = motif
            slots.append(Slot(id: UUID(), motifID: motif.id, baseValue: nil, progression: nil, endCondition: nil))
        }
        let routine = Routine(id: UUID(), name: "routine", instrument: .guitar6, laps: laps, slots: slots)
        do {
            return try RoutineRunner(
                routine: routine, library: MotifLibrary(motifs: table), registry: .engine, settings: .standard,
                clock: clock, route: FixedRoute(headphones: headphones), media: FakeMedia(missing: missing),
                stats: stats, random: ScriptRandom(random))
        } catch {
            preconditionFailure("The test routine is invalid: \(error)")
        }
    }

    /// One note with 0 cents.
    static func played(_ midi: Int, at ms: Double) -> Performance {
        .notes([PlayedNote(pitch: Pitch(midi: midi), centsError: 0, onsetMs: ms, endMs: nil)])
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

    /// The same motif with an `OrderedSelector`.
    static func ordered(_ m: Motif) -> Motif {
        var copy = m
        copy.selector = OrderedSelector(settings: .empty)
        return copy
    }
}
