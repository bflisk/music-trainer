import Foundation
import MusicCore
import PracticeModel

/// The result of a run, as the runner reports it at any moment.
public struct RunSummary: Equatable, Sendable {
    public let status: RunStatus
    public let wasPaused: Bool
    public let everyAttemptCounted: Bool
    public let streakEligible: Bool
    public let score: Double?                  // nil for a run that paused or did not finish
    public let slotScores: [Double?]           // one per slot. nil = the motif earns no points.
    public let motifsWithoutPoints: Int

    public init(status: RunStatus, wasPaused: Bool, everyAttemptCounted: Bool, streakEligible: Bool,
                score: Double?, slotScores: [Double?], motifsWithoutPoints: Int) {
        self.status = status
        self.wasPaused = wasPaused
        self.everyAttemptCounted = everyAttemptCounted
        self.streakEligible = streakEligible
        self.score = score
        self.slotScores = slotScores
        self.motifsWithoutPoints = motifsWithoutPoints
    }
}

public enum RunScore {
    /// The score of one lap. `attempts` are the attempts of that lap only.
    public static func lapScore(attempts: [AttemptEvent], lap: LapEvent, goalRamp: Bool) -> Double {
        guard let first = attempts.first else { return 0 }
        if goalRamp {
            if lap.isExtra { return 0 }
            let value = lap.highestClean ?? first.plan.base
            let raw = attempts.filter { $0.plan.value == value }.compactMap { $0.result.score }.max() ?? 0
            return raw * ratio(value, base: first.plan.base)
        }
        var total = 0.0
        for attempt in attempts where !attempt.plan.isExtra {
            total += (attempt.result.score ?? 0) * ratio(attempt.plan.value, base: attempt.plan.base)
        }
        return total
    }

    /// The value of an attempt divided by its base. A base of 0 or less gives 1.
    private static func ratio(_ value: Double, base: Double) -> Double {
        base > 0 ? value / base : 1
    }
}

public enum GapDrift {
    /// The drift of the user in the gap, in beats per minute. A positive number means that the user sped up.
    /// The result is nil with fewer than `minimumNotes` pairs, with equal times, or if the fit gives a tempo of 0 or less.
    public static func bpm(errorsMs: [Double], timesMs: [Double], tempo: Double, minimumNotes: Int) -> Double? {
        let count = min(errorsMs.count, timesMs.count)
        guard count >= minimumNotes, count >= 2 else { return nil }
        let errors = Array(errorsMs.prefix(count))
        let times = Array(timesMs.prefix(count))
        guard let lowest = times.min(), let highest = times.max(), lowest < highest else { return nil }
        let n = Double(count)
        let meanTime = times.reduce(0, +) / n
        let meanError = errors.reduce(0, +) / n
        var covariance = 0.0
        var variance = 0.0
        for index in 0..<count {
            let dt = times[index] - meanTime
            covariance += dt * (errors[index] - meanError)
            variance += dt * dt
        }
        guard variance > 0 else { return nil }
        let slope = covariance / variance
        guard 1 + slope > 0 else { return nil }
        return tempo / (1 + slope) - tempo
    }
}
