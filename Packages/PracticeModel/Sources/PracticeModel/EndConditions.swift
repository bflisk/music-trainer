import Foundation
import MusicCore

public struct MotifProgress: Equatable, Sendable {
    public var lapsCompleted: Int
    public var elapsedSeconds: Double
    public var extraLaps: Int             // from the "more" button
    public var extraSeconds: Double

    public init(lapsCompleted: Int, elapsedSeconds: Double, extraLaps: Int, extraSeconds: Double) {
        self.lapsCompleted = lapsCompleted
        self.elapsedSeconds = elapsedSeconds
        self.extraLaps = extraLaps
        self.extraSeconds = extraSeconds
    }

    public static let start = MotifProgress(lapsCompleted: 0, elapsedSeconds: 0, extraLaps: 0, extraSeconds: 0)
}

public struct LapCount: EndCondition {
    public static let kind = "lapCount"
    public static let descriptors: [SettingDescriptor] = {
        let laps = Constraint(range: 1...99, step: 1, choices: nil)
        return [SettingDescriptor(key: "laps", defaultValue: .number(1), basic: laps, advanced: laps)]
    }()

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var isTimeBased: Bool { false }

    public func isComplete(_ progress: MotifProgress) -> Bool {
        let laps = Int(settings.number("laps", LapCount.descriptors))
        return progress.lapsCompleted >= laps + progress.extraLaps
    }
}

public struct Duration: EndCondition {
    public static let kind = "duration"
    public static let descriptors: [SettingDescriptor] = [
        SettingDescriptor(
            key: "seconds",
            defaultValue: .number(300),
            basic: Constraint(range: 60...3600, step: 60, choices: nil),
            advanced: Constraint(range: 10...3600, step: 10, choices: nil)
        )
    ]

    public let settings: Settings

    public init(settings: Settings) {
        self.settings = settings
    }

    public var isTimeBased: Bool { true }

    public func isComplete(_ progress: MotifProgress) -> Bool {
        let seconds = settings.number("seconds", Duration.descriptors)
        return progress.elapsedSeconds >= seconds + progress.extraSeconds
    }
}
