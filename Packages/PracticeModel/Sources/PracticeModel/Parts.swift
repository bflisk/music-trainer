import Foundation
import MusicCore

public enum Capability: String, Codable, Sendable, CaseIterable {
    case verdict                 // the evaluator returns pass or fail
    case notesPerformance        // the response produces .notes
    case choicePerformance       // the response produces .choice
    case singleNoteTargets       // every pool item is a note, an interval, or a phrase
    case twoOrMoreLabels         // the pool has 2 or more distinct answer labels
    case rampableTimeBase        // the time base is metered or clip
    case promptEndsBeforeAnswer  // response time has a start point
    case beatSync                // a click can align to the material
    case audibleDuringAnswer     // app audio plays while the user answers
}

public enum MediaCapability: String, Codable, Sendable, CaseIterable { case fineSpeed, exactLoop, beatSync, silentPass, offline }

public protocol MotifPart: Sendable {
    static var kind: String { get }
    static var descriptors: [SettingDescriptor] { get }
    var settings: Settings { get }
    init(settings: Settings)
    var requires: Set<Capability> { get }
    var provides: Set<Capability> { get }
}

public extension MotifPart {
    var requires: Set<Capability> { [] }
    var provides: Set<Capability> { [] }
    var box: PartBox { PartBox(kind: Self.kind, settings: settings) }
}

public protocol Prompt: MotifPart {}
public protocol Response: MotifPart {}

public protocol Evaluator: MotifPart {
    var earnsPoints: Bool { get }
    var usesSelfGrade: Bool { get }
    func grade(_ performance: Performance, target: Target, context: GradeContext) -> AttemptResult
}

public extension Evaluator {
    var usesSelfGrade: Bool { false }
}

public protocol Progression: MotifPart {
    func begin(base: Double, holdAtEnd: Bool) -> ProgressionState
    func next(_ state: inout ProgressionState) -> Step
    func record(_ result: AttemptResult, state: inout ProgressionState)
}

public protocol EndCondition: MotifPart {
    var isTimeBased: Bool { get }
    func isComplete(_ progress: MotifProgress) -> Bool
}

public protocol Selector: MotifPart {
    func pick(from items: [PoolItem], state: inout SelectorState, stats: ItemStats?, random: inout any RandomSource) -> Int?
}

public struct PartBox: Equatable, Hashable, Codable, Sendable {
    public let kind: String
    public let settings: Settings

    public init(kind: String, settings: Settings) {
        self.kind = kind
        self.settings = settings
    }
}

public enum PartAxis: String, Sendable, CaseIterable { case prompt, response, evaluator, progression, endCondition, selector }

public enum RegistryError: Error, Equatable { case unknownPart(String), wrongAxis(String), duplicateKind(String) }

public struct PartRegistry: Sendable {
    private struct Entry: Sendable {
        let axis: PartAxis
        let descriptors: [SettingDescriptor]
        let make: @Sendable (Settings) -> any MotifPart
    }

    private var entries: [String: Entry] = [:]
    private var order: [String] = []

    public init() {}

    public mutating func register<P: MotifPart>(_ type: P.Type, axis: PartAxis) throws {
        let kind = P.kind
        if entries[kind] != nil { throw RegistryError.duplicateKind(kind) }
        entries[kind] = Entry(axis: axis, descriptors: P.descriptors, make: { settings in P(settings: settings) })
        order.append(kind)
    }

    public func kinds(on axis: PartAxis) -> [String] {
        order.filter { entries[$0]?.axis == axis }
    }

    public func descriptors(kind: String) -> [SettingDescriptor]? {
        entries[kind]?.descriptors
    }

    private func make(_ box: PartBox, axis: PartAxis) throws -> any MotifPart {
        guard let entry = entries[box.kind] else { throw RegistryError.unknownPart(box.kind) }
        guard entry.axis == axis else { throw RegistryError.wrongAxis(box.kind) }
        return entry.make(box.settings)
    }

    public func prompt(_ box: PartBox) throws -> any Prompt {
        guard let part = try make(box, axis: .prompt) as? any Prompt else { throw RegistryError.wrongAxis(box.kind) }
        return part
    }

    public func response(_ box: PartBox) throws -> any Response {
        guard let part = try make(box, axis: .response) as? any Response else { throw RegistryError.wrongAxis(box.kind) }
        return part
    }

    public func evaluator(_ box: PartBox) throws -> any Evaluator {
        guard let part = try make(box, axis: .evaluator) as? any Evaluator else { throw RegistryError.wrongAxis(box.kind) }
        return part
    }

    public func progression(_ box: PartBox) throws -> any Progression {
        guard let part = try make(box, axis: .progression) as? any Progression else { throw RegistryError.wrongAxis(box.kind) }
        return part
    }

    public func endCondition(_ box: PartBox) throws -> any EndCondition {
        guard let part = try make(box, axis: .endCondition) as? any EndCondition else { throw RegistryError.wrongAxis(box.kind) }
        return part
    }

    public func selector(_ box: PartBox) throws -> any Selector {
        guard let part = try make(box, axis: .selector) as? any Selector else { throw RegistryError.wrongAxis(box.kind) }
        return part
    }
}
