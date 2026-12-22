import Foundation
import MusicCore

public struct Slot: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var motifID: UUID
    public var baseValue: Double?         // overrides tempo, speed, or timeout
    public var progression: PartBox?
    public var endCondition: PartBox?

    public init(id: UUID, motifID: UUID, baseValue: Double?, progression: PartBox?, endCondition: PartBox?) {
        self.id = id
        self.motifID = motifID
        self.baseValue = baseValue
        self.progression = progression
        self.endCondition = endCondition
    }
}

public struct Routine: Identifiable, Equatable, Codable, Sendable {
    public let id: UUID
    public var name: String
    public var instrument: Instrument
    public var laps: Int                  // 1...99
    public var slots: [Slot]

    public init(id: UUID, name: String, instrument: Instrument, laps: Int, slots: [Slot]) {
        self.id = id
        self.name = name
        self.instrument = instrument
        self.laps = laps
        self.slots = slots
    }

    public static let maximumLaps: Int = 99

    /// The motif of the slot with the overrides applied. The id and the content version do not change.
    public func effectiveMotif(for slot: Slot, library: MotifLibrary, registry: PartRegistry) throws -> Motif {
        guard var motif = library.motifs[slot.motifID] else { throw LibraryError.missingMotif(slot.motifID) }
        if let value = slot.baseValue {
            motif.timeBase = motif.timeBase.withBaseValue(value)
        }
        if let box = slot.progression {
            motif.progression = try registry.progression(box)
        }
        if let box = slot.endCondition {
            motif.endCondition = try registry.endCondition(box)
        }
        return motif
    }

    /// The ids of the routines, among `routines`, that have a slot for this motif.
    public static func routines(using motifID: UUID, in routines: [Routine]) -> [UUID] {
        routines.filter { routine in routine.slots.contains { $0.motifID == motifID } }.map { $0.id }
    }
}
