import Foundation
import PracticeModel

public enum TrendMetric: String, CaseIterable, Sendable {
    case score, passRate, accuracy, highestClean, meanTimingErrorMs, timingDeviationMs,
         meanResponseTimeMs, meanGapDriftBpm, attemptCount, practiceSeconds
}

public struct TrendPoint: Equatable, Sendable {
    public let runID: UUID
    public let day: LocalDay
    public let contentVersion: Int
    public let value: Double

    public init(runID: UUID, day: LocalDay, contentVersion: Int, value: Double) {
        self.runID = runID
        self.day = day
        self.contentVersion = contentVersion
        self.value = value
    }
}

public struct LabelAccuracy: Equatable, Sendable {
    public let label: String
    public let attempts: Int               // attempts with a verdict
    public let passes: Int

    public init(label: String, attempts: Int, passes: Int) {
        self.label = label
        self.attempts = attempts
        self.passes = passes
    }
}

public enum Trend {
    /// One point per run that has data for the metric, in the order of `startedAt`.
    /// A `contentVersion` of nil uses every version.
    public static func points(runs: [RunRecord], motifID: UUID, metric: TrendMetric, contentVersion: Int?) -> [TrendPoint] {
        let ordered = runs.enumerated().sorted { a, b in
            if a.element.startedAt != b.element.startedAt { return a.element.startedAt < b.element.startedAt }
            return a.offset < b.offset
        }.map { $0.element }
        var result: [TrendPoint] = []
        for run in ordered {
            let matching = run.attempts.filter { matches($0, motifID: motifID, contentVersion: contentVersion) }
            guard let first = matching.first else { continue }
            guard let value = metricValue(of: metric, attempts: matching) else { continue }
            result.append(TrendPoint(runID: run.id, day: run.day, contentVersion: first.contentVersion, value: value))
        }
        return result
    }

    /// One row per label, in the order of the label text.
    public static func labelAccuracy(runs: [RunRecord], motifID: UUID, contentVersion: Int?) -> [LabelAccuracy] {
        var counts: [String: (attempts: Int, passes: Int)] = [:]
        for run in runs {
            for attempt in run.attempts where matches(attempt, motifID: motifID, contentVersion: contentVersion) {
                guard let label = attempt.label, let verdict = attempt.result.verdict else { continue }
                var entry = counts[label] ?? (attempts: 0, passes: 0)
                entry.attempts += 1
                if verdict == .pass { entry.passes += 1 }
                counts[label] = entry
            }
        }
        return counts.keys.sorted().map { label in
            LabelAccuracy(label: label, attempts: counts[label]?.attempts ?? 0, passes: counts[label]?.passes ?? 0)
        }
    }

    private static func matches(_ attempt: AttemptRecord, motifID: UUID, contentVersion: Int?) -> Bool {
        guard attempt.motifID == motifID else { return false }
        if let contentVersion { return attempt.contentVersion == contentVersion }
        return true
    }

    private static func finite(_ x: Double?) -> Double? {
        guard let x, x.isFinite else { return nil }
        return x
    }

    private static func mean(_ xs: [Double]) -> Double? {
        xs.isEmpty ? nil : xs.reduce(0, +) / Double(xs.count)
    }

    private static func metricValue(of metric: TrendMetric, attempts: [AttemptRecord]) -> Double? {
        let measurements = attempts.flatMap { $0.result.measurements }
        switch metric {
        case .score:
            return mean(attempts.compactMap { finite($0.result.score) })
        case .passRate:
            let verdicts = attempts.compactMap { $0.result.verdict }
            guard !verdicts.isEmpty else { return nil }
            return Double(verdicts.filter { $0 == .pass }.count) / Double(verdicts.count)
        case .accuracy:
            let judged = measurements.filter { $0.targetIndex != nil && $0.correct != nil }
            guard !judged.isEmpty else { return nil }
            return Double(judged.filter { $0.correct == true }.count) / Double(judged.count)
        case .highestClean:
            return attempts.filter { $0.result.verdict == .pass }.map { $0.value }.filter { $0.isFinite }.max()
        case .meanTimingErrorMs:
            return mean(measurements.compactMap { finite($0.timingErrorMs) })
        case .timingDeviationMs:
            let xs = measurements.compactMap { finite($0.timingErrorMs) }
            guard xs.count >= 2, let m = mean(xs) else { return nil }
            let variance = xs.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(xs.count)
            return variance.squareRoot()
        case .meanResponseTimeMs:
            return mean(measurements.compactMap { finite($0.responseTimeMs) })
        case .meanGapDriftBpm:
            return mean(attempts.compactMap { finite($0.gapDriftBpm) })
        case .attemptCount:
            return Double(attempts.count)
        case .practiceSeconds:
            return attempts.compactMap { finite($0.seconds) }.reduce(0, +)
        }
    }
}
