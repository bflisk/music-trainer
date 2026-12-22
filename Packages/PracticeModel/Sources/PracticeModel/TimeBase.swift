import Foundation
import MusicCore

public enum TimeBaseKind: String, Codable, Sendable { case metered, clip, free }

public enum TimeBase: Equatable, Hashable, Codable, Sendable {
    case metered(tempo: Double, beatsPerBar: Int, beatUnit: Int)
    case clip(speed: Double, bpm: Double?, beatOffsetSeconds: Double, countInSeconds: Double)
    case free(timeoutSeconds: Double, pauseSeconds: Double, strict: Bool)

    public static let maximumRampTempo: Double = 180
    public static let maximumClipSpeed: Double = 1.0

    /// The fields as setting values, keyed like `descriptors(for:)`. A clip without a bpm gives 0.
    var settingValues: [String: SettingValue] {
        switch self {
        case .metered(let tempo, let beatsPerBar, let beatUnit):
            return ["tempo": .number(tempo), "beatsPerBar": .number(Double(beatsPerBar)),
                    "beatUnit": .number(Double(beatUnit))]
        case .clip(let speed, let bpm, let beatOffsetSeconds, let countInSeconds):
            return ["speed": .number(speed), "bpm": .number(bpm ?? 0),
                    "beatOffsetSeconds": .number(beatOffsetSeconds), "countInSeconds": .number(countInSeconds)]
        case .free(let timeoutSeconds, let pauseSeconds, let strict):
            return ["timeoutSeconds": .number(timeoutSeconds), "pauseSeconds": .number(pauseSeconds),
                    "strict": .bool(strict)]
        }
    }

    public var kind: TimeBaseKind {
        switch self {
        case .metered: return .metered
        case .clip: return .clip
        case .free: return .free
        }
    }

    /// The tempo, the speed, or the timeout in seconds.
    public var baseValue: Double {
        switch self {
        case .metered(let tempo, _, _): return tempo
        case .clip(let speed, _, _, _): return speed
        case .free(let timeoutSeconds, _, _): return timeoutSeconds
        }
    }

    public func withBaseValue(_ value: Double) -> TimeBase {
        switch self {
        case .metered(_, let beatsPerBar, let beatUnit):
            return .metered(tempo: value, beatsPerBar: beatsPerBar, beatUnit: beatUnit)
        case .clip(_, let bpm, let beatOffsetSeconds, let countInSeconds):
            return .clip(speed: value, bpm: bpm, beatOffsetSeconds: beatOffsetSeconds, countInSeconds: countInSeconds)
        case .free(_, let pauseSeconds, let strict):
            return .free(timeoutSeconds: value, pauseSeconds: pauseSeconds, strict: strict)
        }
    }

    public static func descriptors(for kind: TimeBaseKind) -> [SettingDescriptor] {
        switch kind {
        case .metered:
            let beatsPerBar = Constraint(range: 1...16, step: 1, choices: nil)
            let beatUnit = Constraint(
                range: nil, step: nil,
                choices: [.number(2), .number(4), .number(8), .number(16)])
            return [
                SettingDescriptor(
                    key: "tempo", defaultValue: .number(100),
                    basic: Constraint(range: 1...300, step: 1, choices: nil),
                    advanced: Constraint(range: 1...300, step: 0.1, choices: nil)),
                SettingDescriptor(
                    key: "beatsPerBar", defaultValue: .number(4),
                    basic: beatsPerBar, advanced: beatsPerBar),
                SettingDescriptor(
                    key: "beatUnit", defaultValue: .number(4),
                    basic: beatUnit, advanced: beatUnit),
            ]
        case .clip:
            let speed = Constraint(range: 0.5...1.0, step: 0.05, choices: nil)
            let beatOffset = Constraint(range: 0...60, step: 0.01, choices: nil)
            let countIn = Constraint(range: 0...10, step: 1, choices: nil)
            return [
                SettingDescriptor(
                    key: "speed", defaultValue: .number(1.0),
                    basic: speed, advanced: speed),
                SettingDescriptor(
                    key: "bpm", defaultValue: .number(0),
                    basic: Constraint(range: 0...300, step: 1, choices: nil),
                    advanced: Constraint(range: 0...300, step: 0.1, choices: nil)),
                SettingDescriptor(
                    key: "beatOffsetSeconds", defaultValue: .number(0),
                    basic: beatOffset, advanced: beatOffset),
                SettingDescriptor(
                    key: "countInSeconds", defaultValue: .number(2),
                    basic: countIn, advanced: countIn),
            ]
        case .free:
            let timeout = Constraint(range: 1...60, step: 1, choices: nil)
            return [
                SettingDescriptor(
                    key: "timeoutSeconds", defaultValue: .number(5),
                    basic: timeout, advanced: timeout),
                SettingDescriptor(
                    key: "pauseSeconds", defaultValue: .number(0.5),
                    basic: nil,
                    advanced: Constraint(range: 0...10, step: 0.1, choices: nil)),
                SettingDescriptor(
                    key: "strict", defaultValue: .bool(false),
                    basic: nil, advanced: Constraint.anyBool),
            ]
        }
    }

    private static func defaultNumber(_ key: String, _ descriptors: [SettingDescriptor]) -> Double {
        Settings.empty.number(key, descriptors)
    }

    public static func standard(_ kind: TimeBaseKind) -> TimeBase {
        let d = descriptors(for: kind)
        switch kind {
        case .metered:
            return .metered(
                tempo: defaultNumber("tempo", d),
                beatsPerBar: Int(defaultNumber("beatsPerBar", d)),
                beatUnit: Int(defaultNumber("beatUnit", d)))
        case .clip:
            let bpm = defaultNumber("bpm", d)
            return .clip(
                speed: defaultNumber("speed", d),
                bpm: bpm == 0 ? nil : bpm,
                beatOffsetSeconds: defaultNumber("beatOffsetSeconds", d),
                countInSeconds: defaultNumber("countInSeconds", d))
        case .free:
            return .free(
                timeoutSeconds: defaultNumber("timeoutSeconds", d),
                pauseSeconds: defaultNumber("pauseSeconds", d),
                strict: Settings.empty.bool("strict", d))
        }
    }
}
