import Foundation

public struct MonoStats: Equatable, Sendable {
    public var count: Int
    public var correctFraction: Double
    public var correctionRate: Double
    public var p95AlgorithmTimeMs: Double
    public var passes: Bool

    public init(count: Int, correctFraction: Double, correctionRate: Double,
                p95AlgorithmTimeMs: Double, passes: Bool) {
        self.count = count
        self.correctFraction = correctFraction
        self.correctionRate = correctionRate
        self.p95AlgorithmTimeMs = p95AlgorithmTimeMs
        self.passes = passes
    }
}

public struct PolyStats: Equatable, Sendable {
    public var count: Int
    public var nameCorrectFraction: Double
    public var notesCorrectFraction: Double
    public var meanTotalTimeMs: Double

    public init(count: Int, nameCorrectFraction: Double, notesCorrectFraction: Double,
                meanTotalTimeMs: Double) {
        self.count = count
        self.nameCorrectFraction = nameCorrectFraction
        self.notesCorrectFraction = notesCorrectFraction
        self.meanTotalTimeMs = meanTotalTimeMs
    }
}

public struct TestSummary: Equatable, Sendable {
    public var perString: [MonoStats]    // 6 values, test 1
    public var test1: MonoStats
    public var test2: MonoStats
    public var test3: PolyStats
    public var test4: PolyStats

    public init(perString: [MonoStats], test1: MonoStats, test2: MonoStats,
                test3: PolyStats, test4: PolyStats) {
        self.perString = perString
        self.test1 = test1
        self.test2 = test2
        self.test3 = test3
        self.test4 = test4
    }

    public static func compute(entries: [HistoryEntry], speedRuns: [SpeedRunResult],
                               items: [TestItem], parameters: Parameters) -> TestSummary {
        // A test entry has mode .test and a test result that is not superseded.
        var testEntries: [HistoryEntry] = []
        for entry in entries {
            guard entry.mode == .test, let result = entry.test else { continue }
            if result.superseded { continue }
            testEntries.append(entry)
        }

        let test1Entries = testEntries.filter { $0.test?.testNumber == 1 }
        let test2Entries = testEntries.filter { $0.test?.testNumber == 2 }
        let test3Entries = testEntries.filter { $0.test?.testNumber == 3 }
        let test4Entries = testEntries.filter { $0.test?.testNumber == 4 }

        var perString: [MonoStats] = []
        for stringIndex in 0..<6 {
            let group = test1Entries.filter { entry in
                guard let result = entry.test,
                      result.itemIndex >= 0, result.itemIndex < items.count else { return false }
                return items[result.itemIndex].stringIndex == stringIndex
            }
            perString.append(monoStats(entries: group, correctFractionOverride: nil,
                                       hasData: !group.isEmpty, parameters: parameters))
        }

        let test1 = monoStats(entries: test1Entries, correctFractionOverride: nil,
                              hasData: !test1Entries.isEmpty, parameters: parameters)

        var matchedSum = 0
        var expectedSum = 0
        for run in speedRuns {
            matchedSum += run.matched
            expectedSum += run.expectedCount
        }
        let runFraction = expectedSum > 0 ? Double(matchedSum) / Double(expectedSum) : 0.0
        let test2 = monoStats(entries: test2Entries, correctFractionOverride: runFraction,
                              hasData: !test2Entries.isEmpty || expectedSum > 0,
                              parameters: parameters)

        return TestSummary(perString: perString, test1: test1, test2: test2,
                           test3: polyStats(entries: test3Entries),
                           test4: polyStats(entries: test4Entries))
    }

    private static func monoStats(entries: [HistoryEntry], correctFractionOverride: Double?,
                                  hasData: Bool, parameters: Parameters) -> MonoStats {
        let count = entries.count
        var correctFraction = 0.0
        if let fixedFraction = correctFractionOverride {
            correctFraction = fixedFraction
        } else if count > 0 {
            var correct = 0
            for entry in entries where entry.test?.nameCorrect == true {
                correct += 1
            }
            correctFraction = Double(correct) / Double(count)
        }

        var times: [Double] = []
        var corrected = 0
        for entry in entries {
            guard let fast = entry.event.fast else { continue }
            times.append(fast.algorithmTimeMs)
            if fast.correctionCount > 0 {
                corrected += 1
            }
        }
        let correctionRate = times.isEmpty ? 0.0 : Double(corrected) / Double(times.count)

        var p95 = 0.0
        if !times.isEmpty {
            times.sort()
            let rank = Int((parameters.passPercentile * Double(times.count) - 1e-9).rounded(.up))
            let index = min(max(rank - 1, 0), times.count - 1)
            p95 = times[index]
        }

        let passes = hasData
            && correctFraction >= parameters.passCorrectFraction
            && correctionRate < parameters.passCorrectionRate
            && p95 <= parameters.passAlgorithmTimeMs
        return MonoStats(count: count, correctFraction: correctFraction,
                         correctionRate: correctionRate, p95AlgorithmTimeMs: p95,
                         passes: passes)
    }

    private static func polyStats(entries: [HistoryEntry]) -> PolyStats {
        let count = entries.count
        if count == 0 {
            return PolyStats(count: 0, nameCorrectFraction: 0.0, notesCorrectFraction: 0.0,
                             meanTotalTimeMs: 0.0)
        }
        var nameCorrect = 0
        var notesCorrect = 0
        var totalSum = 0.0
        var totalCount = 0
        for entry in entries {
            if entry.test?.nameCorrect == true { nameCorrect += 1 }
            if entry.test?.notesCorrect == true { notesCorrect += 1 }
            if let total = entry.slowTotalTimeMs {
                totalSum += total
                totalCount += 1
            }
        }
        let mean = totalCount > 0 ? totalSum / Double(totalCount) : 0.0
        return PolyStats(count: count,
                         nameCorrectFraction: Double(nameCorrect) / Double(count),
                         notesCorrectFraction: Double(notesCorrect) / Double(count),
                         meanTotalTimeMs: mean)
    }
}
