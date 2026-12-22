import Foundation
import MusicCore

public enum Step: Equatable, Sendable { case attempt(value: Double), lapComplete }

public struct ProgressionState: Equatable, Codable, Sendable {
    public var base: Double
    public var holdAtEnd: Bool
    public var index: Int                 // position in the list of ramp values
    public var passesAtValue: Int
    public var triesAtValue: Int
    public var attemptsInLap: Int
    public var highestClean: Double?
    public var lapEnded: Bool
    public var succeeded: Bool

    public init(base: Double, holdAtEnd: Bool, index: Int, passesAtValue: Int, triesAtValue: Int,
                attemptsInLap: Int, highestClean: Double?, lapEnded: Bool, succeeded: Bool) {
        self.base = base
        self.holdAtEnd = holdAtEnd
        self.index = index
        self.passesAtValue = passesAtValue
        self.triesAtValue = triesAtValue
        self.attemptsInLap = attemptsInLap
        self.highestClean = highestClean
        self.lapEnded = lapEnded
        self.succeeded = succeeded
    }
}

public enum Ramp {
    public static let maximumValues = 10_000

    /// base, base + step, ... and the end value last.
    /// [base] if step <= 0, end <= base, a number is not finite, or the list would hold more than `maximumValues`.
    public static func values(base: Double, end: Double, step: Double) -> [Double] {
        guard base.isFinite, end.isFinite, step.isFinite, step > 0, end > base else { return [base] }
        let epsilon = 1e-9
        let rawCount = ((end - base) / step + epsilon).rounded(.down)
        // The list holds rawCount + 1 values, and one more if the end value is added.
        guard rawCount.isFinite, rawCount + 2 <= Double(maximumValues) else { return [base] }
        let count = Int(rawCount)
        var result: [Double] = []
        for i in 0...count { result.append(base + Double(i) * step) }
        if let last = result.last, last < end - epsilon { result.append(end) }
        return result
    }
}

/// Shared by `ScheduledRamp` and `CheckedRamp`. Structs cannot share a base class.
enum RampSupport {
    static let spanDescriptor = SettingDescriptor(
        key: "span", defaultValue: .number(40),
        basic: Constraint(range: 1...200, step: 1, choices: nil),
        advanced: Constraint(range: 0.05...200, step: 0.05, choices: nil))

    static let stepDescriptor = SettingDescriptor(
        key: "step", defaultValue: .number(4),
        basic: nil,
        advanced: Constraint(range: 0.05...50, step: 0.05, choices: nil))

    static func values(base: Double, settings: Settings, descriptors: [SettingDescriptor]) -> [Double] {
        let span = settings.number("span", descriptors)
        let step = settings.number("step", descriptors)
        return Ramp.values(base: base, end: base + span, step: step)
    }

    static func begin(base: Double, holdAtEnd: Bool) -> ProgressionState {
        ProgressionState(base: base, holdAtEnd: holdAtEnd, index: 0, passesAtValue: 0, triesAtValue: 0,
                         attemptsInLap: 0, highestClean: nil, lapEnded: false, succeeded: false)
    }
}

public struct FixedTempo: Progression {
    public static let kind = "fixed"
    public static let descriptors: [SettingDescriptor] = []
    public let settings: Settings

    public init(settings: Settings) { self.settings = settings }

    public func begin(base: Double, holdAtEnd: Bool) -> ProgressionState {
        RampSupport.begin(base: base, holdAtEnd: holdAtEnd)
    }

    public func next(_ state: inout ProgressionState) -> Step {
        state.attemptsInLap == 0 ? .attempt(value: state.base) : .lapComplete
    }

    public func record(_ result: AttemptResult, state: inout ProgressionState) {
        state.attemptsInLap += 1
    }
}

public struct ScheduledRamp: Progression {
    public static let kind = "scheduledRamp"
    public static let descriptors: [SettingDescriptor] = [
        RampSupport.spanDescriptor,
        RampSupport.stepDescriptor,
        SettingDescriptor(key: "attemptsPerStep", defaultValue: .number(1),
                          basic: Constraint(range: 1...20, step: 1, choices: nil),
                          advanced: Constraint(range: 1...20, step: 1, choices: nil))
    ]
    public let settings: Settings

    public init(settings: Settings) { self.settings = settings }

    public var requires: Set<Capability> { [.rampableTimeBase] }

    public func begin(base: Double, holdAtEnd: Bool) -> ProgressionState {
        RampSupport.begin(base: base, holdAtEnd: holdAtEnd)
    }

    public func next(_ state: inout ProgressionState) -> Step {
        let values = RampSupport.values(base: state.base, settings: settings, descriptors: Self.descriptors)
        let perStep = max(1, settings.integer("attemptsPerStep", Self.descriptors))
        let position = state.attemptsInLap / perStep
        if position < values.count { return .attempt(value: values[position]) }
        if state.holdAtEnd, let last = values.last { return .attempt(value: last) }
        return .lapComplete
    }

    public func record(_ result: AttemptResult, state: inout ProgressionState) {
        state.attemptsInLap += 1
    }
}

public struct CheckedRamp: Progression {
    public static let kind = "checkedRamp"
    public static let descriptors: [SettingDescriptor] = [
        RampSupport.spanDescriptor,
        RampSupport.stepDescriptor,
        SettingDescriptor(key: "passesToAdvance", defaultValue: .number(3),
                          basic: nil,
                          advanced: Constraint(range: 1...10, step: 1, choices: nil)),
        SettingDescriptor(key: "inARow", defaultValue: .bool(true),
                          basic: nil,
                          advanced: Constraint.anyBool),
        SettingDescriptor(key: "triesPerValue", defaultValue: .number(10),
                          basic: nil,
                          advanced: Constraint(range: 1...50, step: 1, choices: nil)),
        SettingDescriptor(key: "onFail", defaultValue: .text("stepDown"),
                          basic: nil,
                          advanced: Constraint(range: nil, step: nil, choices: [.text("stepDown"), .text("stop")])),
        SettingDescriptor(key: "attemptLimit", defaultValue: .number(0),
                          basic: nil,
                          advanced: Constraint(range: 0...999, step: 1, choices: nil))
    ]
    public let settings: Settings

    public init(settings: Settings) { self.settings = settings }

    public var requires: Set<Capability> { [.verdict, .rampableTimeBase] }

    private func values(base: Double) -> [Double] {
        RampSupport.values(base: base, settings: settings, descriptors: Self.descriptors)
    }

    public func attemptLimit(base: Double) -> Int {
        let configured = settings.integer("attemptLimit", Self.descriptors)
        if configured > 0 { return configured }
        return values(base: base).count * settings.integer("triesPerValue", Self.descriptors)
    }

    public func begin(base: Double, holdAtEnd: Bool) -> ProgressionState {
        RampSupport.begin(base: base, holdAtEnd: holdAtEnd)
    }

    public func next(_ state: inout ProgressionState) -> Step {
        if state.lapEnded { return .lapComplete }
        if !state.holdAtEnd && state.attemptsInLap >= attemptLimit(base: state.base) { return .lapComplete }
        let list = values(base: state.base)
        let position = min(max(state.index, 0), list.count - 1)
        return .attempt(value: list[position])
    }

    public func record(_ result: AttemptResult, state: inout ProgressionState) {
        state.attemptsInLap += 1
        guard let verdict = result.verdict else { return }
        if state.succeeded { return }

        let list = values(base: state.base)
        let lastIndex = list.count - 1
        let current = list[min(max(state.index, 0), lastIndex)]
        let passesToAdvance = settings.integer("passesToAdvance", Self.descriptors)
        let triesPerValue = settings.integer("triesPerValue", Self.descriptors)
        let inARow = settings.bool("inARow", Self.descriptors)
        let onFail = settings.text("onFail", Self.descriptors)

        state.triesAtValue += 1
        if verdict == .pass {
            state.passesAtValue += 1
        } else if inARow {
            state.passesAtValue = 0
        }

        if state.passesAtValue >= passesToAdvance {
            state.highestClean = max(state.highestClean ?? current, current)
            if state.index >= lastIndex {
                state.succeeded = true
                if !state.holdAtEnd { state.lapEnded = true }
            } else {
                state.index += 1
            }
            state.passesAtValue = 0
            state.triesAtValue = 0
        } else if state.triesAtValue >= triesPerValue {
            if onFail == "stop" {
                state.lapEnded = true
            } else if state.index > 0 {
                state.index -= 1
            }
            state.passesAtValue = 0
            state.triesAtValue = 0
        }
    }
}
