import Foundation
import MusicCore

public enum SettingValue: Equatable, Hashable, Codable, Sendable {
    case number(Double)
    case bool(Bool)
    case text(String)
}

public struct Constraint: Equatable, Sendable {
    public let range: ClosedRange<Double>?
    public let step: Double?
    public let choices: [SettingValue]?

    public init(range: ClosedRange<Double>?, step: Double?, choices: [SettingValue]?) {
        self.range = range
        self.step = step
        self.choices = choices
    }

    public static let anyBool = Constraint(range: nil, step: nil, choices: [.bool(false), .bool(true)])

    static let tolerance = 1e-6

    public func allows(_ value: SettingValue) -> Bool {
        if let choices = choices, !choices.contains(value) { return false }
        guard case .number(let n) = value else {
            // A bool or text value has no range or step to satisfy.
            return range == nil && step == nil
        }
        if let range = range, !range.contains(n) { return false }
        if let step = step {
            let base = range?.lowerBound ?? 0
            let q = (n - base) / step
            if abs(q - q.rounded()) > Constraint.tolerance { return false }
        }
        return true
    }

    public func isSubset(of other: Constraint) -> Bool {
        // Range
        if let mine = range {
            if let theirs = other.range {
                if mine.lowerBound < theirs.lowerBound || mine.upperBound > theirs.upperBound { return false }
            }
        } else if other.range != nil {
            return false
        }
        // Step
        if let mine = step {
            if let theirs = other.step {
                let q = mine / theirs
                if abs(q - q.rounded()) > Constraint.tolerance { return false }
            }
        } else if other.step != nil {
            return false
        }
        // Choices
        if let mine = choices {
            if let theirs = other.choices {
                if !mine.allSatisfy({ theirs.contains($0) }) { return false }
            }
        } else if other.choices != nil {
            return false
        }
        return true
    }
}

public enum Mode: String, Codable, Sendable { case basic, advanced }

public enum EditState: Equatable, Sendable { case editable(Constraint), readOnly, hidden }

public struct SettingDescriptor: Equatable, Sendable {
    public let key: String
    public let defaultValue: SettingValue
    public let basic: Constraint?
    public let advanced: Constraint

    public init(key: String, defaultValue: SettingValue, basic: Constraint?, advanced: Constraint) {
        self.key = key
        self.defaultValue = defaultValue
        self.basic = basic
        self.advanced = advanced
    }

    public func problems() -> [String] {
        var result: [String] = []
        if let basic = basic {
            if !basic.isSubset(of: advanced) { result.append("basic is not a subset of advanced") }
            if !basic.allows(defaultValue) { result.append("default breaks basic") }
        } else if !advanced.allows(defaultValue) {
            result.append("default breaks advanced")
        }
        return result
    }

    public func editState(value: SettingValue, mode: Mode) -> EditState {
        switch mode {
        case .advanced:
            return .editable(advanced)
        case .basic:
            guard let basic = basic else {
                return value == defaultValue ? .hidden : .readOnly
            }
            return basic.allows(value) ? .editable(basic) : .readOnly
        }
    }
}

public struct Settings: Equatable, Hashable, Codable, Sendable {
    public var values: [String: SettingValue]

    public init(values: [String: SettingValue]) {
        self.values = values
    }

    public static let empty = Settings(values: [:])

    private func fallback(_ key: String, _ descriptors: [SettingDescriptor]) -> SettingValue? {
        descriptors.first(where: { $0.key == key })?.defaultValue
    }

    public func number(_ key: String, _ descriptors: [SettingDescriptor]) -> Double {
        if case .number(let n)? = values[key] { return n }
        if case .number(let n)? = fallback(key, descriptors) { return n }
        return 0
    }

    /// A whole number that cannot trap. A value that is not finite becomes the descriptor default.
    /// The result is clamped to the advanced range, or to -1_000_000...1_000_000 without a range.
    public func integer(_ key: String, _ descriptors: [SettingDescriptor]) -> Int {
        let descriptor = descriptors.first(where: { $0.key == key })
        var value = number(key, descriptors)
        if !value.isFinite {
            if case .number(let fallbackValue)? = descriptor?.defaultValue, fallbackValue.isFinite {
                value = fallbackValue
            } else {
                value = 0
            }
        }
        if let range = descriptor?.advanced.range {
            value = min(max(value, range.lowerBound), range.upperBound)
        } else {
            value = min(max(value, -1_000_000), 1_000_000)
        }
        return Int(value)
    }

    public func bool(_ key: String, _ descriptors: [SettingDescriptor]) -> Bool {
        if case .bool(let b)? = values[key] { return b }
        if case .bool(let b)? = fallback(key, descriptors) { return b }
        return false
    }

    public func text(_ key: String, _ descriptors: [SettingDescriptor]) -> String {
        if case .text(let t)? = values[key] { return t }
        if case .text(let t)? = fallback(key, descriptors) { return t }
        return ""
    }

    public func setting(_ key: String, _ value: SettingValue) -> Settings {
        var copy = self
        copy.values[key] = value
        return copy
    }
}
