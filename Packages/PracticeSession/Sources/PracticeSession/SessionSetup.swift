import Foundation
import MusicCore
import PracticeModel
import PracticeEngine
import PracticeStore

public enum SessionSetup {
    /// One effective motif per slot, in slot order.
    public static func effectiveMotifs(routine: Routine, library: MotifLibrary,
                                       registry: PartRegistry) throws -> [PracticeModel.Motif] {
        try routine.slots.map { try routine.effectiveMotif(for: $0, library: library, registry: registry) }
    }

    /// The issues of each slot that has at least one. The media capabilities of a motif are the union of
    /// `media.resolve(clip.media)?.capabilities` over the clip targets of its pool ([] for none or unresolved).
    public static func issues(motifs: [PracticeModel.Motif], instrument: Instrument,
                              media: any MediaLibrary) -> [Int: [ValidationIssue]] {
        var result: [Int: [ValidationIssue]] = [:]
        for (index, motif) in motifs.enumerated() {
            var capabilities = Set<MediaCapability>()
            for target in motif.pool.targets {
                if case .clip(let clip) = target, let source = media.resolve(clip.media) {
                    capabilities.formUnion(source.capabilities)
                }
            }
            let found = MotifValidator.validate(motif, instrument: instrument, media: capabilities)
            if !found.isEmpty { result[index] = found }
        }
        return result
    }

    /// True if a motif's response provides `.notesPerformance`.
    public static func usesMic(_ motifs: [PracticeModel.Motif]) -> Bool {
        motifs.contains { $0.response.provides.contains(.notesPerformance) }
    }

    /// One `HistoryItemStats` per motif, keyed by motif ID, from every stored run.
    public static func stats(runs: [RunRecord], motifs: [PracticeModel.Motif]) -> [UUID: any ItemStats] {
        var result: [UUID: any ItemStats] = [:]
        for motif in motifs {
            result[motif.id] = HistoryItemStats(runs: runs, motifID: motif.id, contentVersion: motif.contentVersion)
        }
        return result
    }
}
