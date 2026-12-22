import Foundation
import MusicCore

public protocol RandomSource { mutating func nextUnit() -> Double }      // 0 ..< 1

public struct SystemRandom: RandomSource {
    public init() {}

    public mutating func nextUnit() -> Double {
        Double.random(in: 0..<1)
    }
}

public protocol ItemStats { func recentVerdicts(itemID: String) -> [Verdict] }   // oldest first

public struct SelectorState: Equatable, Codable, Sendable {
    public var previous: Int?
    public var cursor: Int

    public init(previous: Int?, cursor: Int) {
        self.previous = previous
        self.cursor = cursor
    }

    public static let start = SelectorState(previous: nil, cursor: 0)
}

/// Shared by the random and weighted selectors. Structs cannot share a base class.
enum SelectorSupport {
    static let excludePreviousDescriptor = SettingDescriptor(
        key: "excludePrevious", defaultValue: .bool(true),
        basic: nil,
        advanced: Constraint.anyBool)

    /// All indexes, minus the previous pick when `excludePrevious` is on and the list has more than one item.
    static func candidates(count: Int, previous: Int?, excludePrevious: Bool) -> [Int] {
        let all = Array(0..<count)
        guard excludePrevious, count > 1, let previous = previous else { return all }
        return all.filter { $0 != previous }
    }
}

public struct RandomSelector: Selector {
    public static let kind = "random"
    public static let descriptors: [SettingDescriptor] = [
        SelectorSupport.excludePreviousDescriptor
    ]
    public let settings: Settings

    public init(settings: Settings) { self.settings = settings }

    public func pick(from items: [PoolItem], state: inout SelectorState, stats: ItemStats?, random: inout any RandomSource) -> Int? {
        if items.isEmpty { return nil }
        let candidates = SelectorSupport.candidates(
            count: items.count, previous: state.previous,
            excludePrevious: settings.bool("excludePrevious", Self.descriptors))
        let position = min(Int(random.nextUnit() * Double(candidates.count)), candidates.count - 1)
        let result = candidates[position]
        state.previous = result
        return result
    }
}

public struct OrderedSelector: Selector {
    public static let kind = "ordered"
    public static let descriptors: [SettingDescriptor] = []
    public let settings: Settings

    public init(settings: Settings) { self.settings = settings }

    public func pick(from items: [PoolItem], state: inout SelectorState, stats: ItemStats?, random: inout any RandomSource) -> Int? {
        if items.isEmpty { return nil }
        let result = state.cursor % items.count
        state.cursor += 1
        state.previous = result
        return result
    }
}

public struct WeightedSelector: Selector {
    public static let kind = "weighted"
    public static let descriptors: [SettingDescriptor] = [
        SelectorSupport.excludePreviousDescriptor,
        SettingDescriptor(key: "window", defaultValue: .number(20),
                          basic: nil,
                          advanced: Constraint(range: 5...100, step: 1, choices: nil))
    ]
    public let settings: Settings

    public init(settings: Settings) { self.settings = settings }

    private static let noHistoryWeight = 3.0

    /// The last `window` verdicts decide the weight. No verdicts gives 3. Otherwise 1 + 2 x failures / count.
    public static func weight(for verdicts: [Verdict], window: Int) -> Double {
        let recent = Array(verdicts.suffix(max(window, 0)))
        if recent.isEmpty { return noHistoryWeight }
        let failures = recent.filter { $0 == .fail }.count
        return 1 + 2 * Double(failures) / Double(recent.count)
    }

    public func pick(from items: [PoolItem], state: inout SelectorState, stats: ItemStats?, random: inout any RandomSource) -> Int? {
        if items.isEmpty { return nil }
        let candidates = SelectorSupport.candidates(
            count: items.count, previous: state.previous,
            excludePrevious: settings.bool("excludePrevious", Self.descriptors))
        let window = Int(settings.number("window", Self.descriptors))

        var weights: [Double] = []
        for index in candidates {
            if let stats = stats {
                weights.append(Self.weight(for: stats.recentVerdicts(itemID: items[index].id), window: window))
            } else {
                weights.append(Self.noHistoryWeight)
            }
        }

        var remaining = random.nextUnit() * weights.reduce(0, +)
        var result = candidates[candidates.count - 1]
        for (position, index) in candidates.enumerated() {
            remaining -= weights[position]
            if remaining < 0 {
                result = index
                break
            }
        }
        state.previous = result
        return result
    }
}
