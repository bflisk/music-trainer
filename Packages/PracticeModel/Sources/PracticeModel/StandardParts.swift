import Foundation
import MusicCore

public enum TapQuiz {
    public static let maximumButtons = 8
}

// Builds a descriptor whose basic and advanced constraints are the same.
private func sameDescriptor(_ key: String, _ defaultValue: SettingValue, _ constraint: Constraint) -> SettingDescriptor {
    SettingDescriptor(key: key, defaultValue: defaultValue, basic: constraint, advanced: constraint)
}

private func choices(_ names: [String]) -> Constraint {
    Constraint(range: nil, step: nil, choices: names.map { SettingValue.text($0) })
}

private func whole(_ range: ClosedRange<Double>) -> Constraint {
    Constraint(range: range, step: 1, choices: nil)
}

// MARK: Prompts

public struct NoteNamePrompt: Prompt {
    public static let kind = "noteName"
    public static let descriptors: [SettingDescriptor] = [
        sameDescriptor("showRegister", .bool(true), .anyBool)
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var provides: Set<Capability> { [.promptEndsBeforeAnswer] }
}

public struct IntervalPrompt: Prompt {
    public static let kind = "interval"
    public static let descriptors: [SettingDescriptor] = [
        sameDescriptor("referenceTone", .bool(true), .anyBool),
        sameDescriptor("disclosure", .text("named"), choices(["named", "blind"]))
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var provides: Set<Capability> { [.promptEndsBeforeAnswer] }
}

public struct NotationPrompt: Prompt {
    public static let kind = "notation"
    public static let descriptors: [SettingDescriptor] = [
        sameDescriptor("display", .text("tab"), choices(["tab", "notation"])),
        sameDescriptor("disclosure", .text("shown"), choices(["shown", "heard", "both"])),
        sameDescriptor("previewBeats", .number(0), whole(0...16)),
        sameDescriptor("maxPlays", .number(2), whole(1...10))
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var provides: Set<Capability> {
        if settings.text("disclosure", NotationPrompt.descriptors) == "heard" {
            return [.promptEndsBeforeAnswer]
        }
        return []
    }
}

public struct ChordPrompt: Prompt {
    public static let kind = "chord"
    public static let descriptors: [SettingDescriptor] = [
        sameDescriptor("barsPerChord", .number(2), whole(1...16)),
        sameDescriptor("playback", .text("block"), choices(["block", "arpeggio"])),
        sameDescriptor("audible", .bool(false), .anyBool)
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var provides: Set<Capability> {
        if settings.bool("audible", ChordPrompt.descriptors) {
            return [.audibleDuringAnswer]
        }
        return []
    }
}

public struct ClipPrompt: Prompt {
    public static let kind = "clip"
    public static let descriptors: [SettingDescriptor] = [
        sameDescriptor("audiblePasses", .number(1), whole(0...20)),
        sameDescriptor("silentPasses", .number(0), whole(0...20))
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var provides: Set<Capability> {
        if settings.number("audiblePasses", ClipPrompt.descriptors) > 0 {
            return [.audibleDuringAnswer]
        }
        return []
    }
}

// MARK: Responses

public struct MicResponse: Response {
    public static let kind = "mic"
    public static let descriptors: [SettingDescriptor] = [
        sameDescriptor("autoReview", .bool(false), .anyBool)
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var provides: Set<Capability> { [.notesPerformance] }
}

public struct TapResponse: Response {
    public static let kind = "tap"
    public static let descriptors: [SettingDescriptor] = []

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var requires: Set<Capability> { [.twoOrMoreLabels] }
    public var provides: Set<Capability> { [.choicePerformance] }
}

public struct NoResponse: Response {
    public static let kind = "noResponse"
    public static let descriptors: [SettingDescriptor] = []

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }
}

// MARK: Evaluators

public struct NoEvaluator: Evaluator {
    public static let kind = "noEvaluator"
    public static let descriptors: [SettingDescriptor] = []

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var earnsPoints: Bool { false }

    public func grade(_ performance: Performance, target: Target, context: GradeContext) -> AttemptResult {
        .ungraded
    }
}

public struct SelfEvaluator: Evaluator {
    public static let kind = "self"
    public static let descriptors: [SettingDescriptor] = []

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var provides: Set<Capability> { [.verdict] }
    public var earnsPoints: Bool { false }
    public var usesSelfGrade: Bool { true }

    public func grade(_ performance: Performance, target: Target, context: GradeContext) -> AttemptResult {
        AttemptResult(verdict: context.selfGrade, score: nil, measurements: [])
    }
}

// MARK: Registry

public extension PartRegistry {
    static var standard: PartRegistry {
        var registry = PartRegistry()
        do {
            try registry.register(NoteNamePrompt.self, axis: .prompt)
            try registry.register(IntervalPrompt.self, axis: .prompt)
            try registry.register(NotationPrompt.self, axis: .prompt)
            try registry.register(ChordPrompt.self, axis: .prompt)
            try registry.register(ClipPrompt.self, axis: .prompt)
            try registry.register(MicResponse.self, axis: .response)
            try registry.register(TapResponse.self, axis: .response)
            try registry.register(NoResponse.self, axis: .response)
            try registry.register(NoEvaluator.self, axis: .evaluator)
            try registry.register(SelfEvaluator.self, axis: .evaluator)
            try registry.register(FixedTempo.self, axis: .progression)
            try registry.register(ScheduledRamp.self, axis: .progression)
            try registry.register(CheckedRamp.self, axis: .progression)
            try registry.register(LapCount.self, axis: .endCondition)
            try registry.register(Duration.self, axis: .endCondition)
            try registry.register(RandomSelector.self, axis: .selector)
            try registry.register(OrderedSelector.self, axis: .selector)
            try registry.register(WeightedSelector.self, axis: .selector)
        } catch {
            preconditionFailure("The standard part registry has a duplicate kind: \(error)")
        }
        return registry
    }
}
