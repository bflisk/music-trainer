import Foundation
import MusicCore

public struct Motif: Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var contentVersion: Int
    public var timeBase: TimeBase
    public var prompt: any Prompt
    public var response: any Response
    public var evaluator: any Evaluator
    public var progression: any Progression
    public var endCondition: any EndCondition
    public var selector: any Selector
    public var pool: Pool

    public init(id: UUID, name: String, contentVersion: Int, timeBase: TimeBase, prompt: any Prompt,
                response: any Response, evaluator: any Evaluator, progression: any Progression,
                endCondition: any EndCondition, selector: any Selector, pool: Pool) {
        self.id = id
        self.name = name
        self.contentVersion = contentVersion
        self.timeBase = timeBase
        self.prompt = prompt
        self.response = response
        self.evaluator = evaluator
        self.progression = progression
        self.endCondition = endCondition
        self.selector = selector
        self.pool = pool
    }

    /// True when the edit changes what the user plays or who judges it: the pool differs, or the evaluator kind differs.
    public static func contentChanged(from old: Motif, to new: Motif) -> Bool {
        old.pool != new.pool || old.evaluator.box.kind != new.evaluator.box.kind
    }
}

extension Motif: Equatable {
    public static func == (lhs: Motif, rhs: Motif) -> Bool {
        lhs.id == rhs.id
            && lhs.name == rhs.name
            && lhs.contentVersion == rhs.contentVersion
            && lhs.timeBase == rhs.timeBase
            && lhs.pool == rhs.pool
            && lhs.prompt.box == rhs.prompt.box
            && lhs.response.box == rhs.response.box
            && lhs.evaluator.box == rhs.evaluator.box
            && lhs.progression.box == rhs.progression.box
            && lhs.endCondition.box == rhs.endCondition.box
            && lhs.selector.box == rhs.selector.box
    }
}

public enum LibraryError: Error, Equatable { case missingMotif(UUID) }

public struct MotifLibrary: Sendable {
    public private(set) var motifs: [UUID: Motif]

    public init(motifs: [UUID: Motif]) {
        self.motifs = motifs
    }

    public mutating func add(_ motif: Motif) {
        motifs[motif.id] = motif
    }

    /// Replaces the motif with the same id. Sets contentVersion to old + 1 if the content changed, else keeps the old version.
    public mutating func update(_ motif: Motif) throws {
        guard let old = motifs[motif.id] else { throw LibraryError.missingMotif(motif.id) }
        var next = motif
        next.contentVersion = Motif.contentChanged(from: old, to: motif) ? old.contentVersion + 1 : old.contentVersion
        motifs[motif.id] = next
    }

    public mutating func remove(id: UUID) {
        motifs[id] = nil
    }

    public mutating func duplicate(id: UUID, newID: UUID) throws -> Motif {
        guard let old = motifs[id] else { throw LibraryError.missingMotif(id) }
        let copy = Motif(
            id: newID, name: old.name + " copy", contentVersion: 1, timeBase: old.timeBase,
            prompt: old.prompt, response: old.response, evaluator: old.evaluator,
            progression: old.progression, endCondition: old.endCondition,
            selector: old.selector, pool: old.pool)
        motifs[newID] = copy
        return copy
    }
}
