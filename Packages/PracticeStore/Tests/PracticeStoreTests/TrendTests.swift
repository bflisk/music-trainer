import XCTest
import Foundation
import PracticeStore
import PracticeModel

private func trendValue(_ metric: TrendMetric, _ attempts: [AttemptRecord]) -> Double? {
    Trend.points(runs: [Make.run(day: Make.day(22), attempts: attempts)], motifID: Make.motif,
                 metric: metric, contentVersion: nil).first?.value
}

final class TrendTests: XCTestCase {
    func testScoreAndPassRate() {
        let a = [Make.attempt(verdict: .pass, score: 80), Make.attempt(verdict: .fail, score: 60), Make.attempt()]
        XCTAssertEqual(trendValue(.score, a), 70)
        XCTAssertEqual(trendValue(.passRate, a), 0.5)
        XCTAssertEqual(trendValue(.attemptCount, a), 3)
        XCTAssertEqual(trendValue(.practiceSeconds, a), 6)
        XCTAssertNil(trendValue(.score, [Make.attempt()]))
        XCTAssertNil(trendValue(.passRate, [Make.attempt()]))
    }

    func testHighestCleanUsesPassedAttemptsOnly() {
        let a = [Make.attempt(verdict: .pass, value: 100), Make.attempt(verdict: .pass, value: 120),
                 Make.attempt(verdict: .fail, value: 140), Make.attempt(verdict: .pass, value: 110)]
        XCTAssertEqual(trendValue(.highestClean, a), 120)
        XCTAssertNil(trendValue(.highestClean, [Make.attempt(verdict: .fail, value: 140)]))
    }

    func testTimingMetrics() {
        let a = [Make.attempt(measurements: [Make.timing(10)]), Make.attempt(measurements: [Make.timing(30)])]
        XCTAssertEqual(trendValue(.meanTimingErrorMs, a), 20)
        XCTAssertEqual(trendValue(.timingDeviationMs, a)!, 10, accuracy: 1e-9)
        XCTAssertNil(trendValue(.timingDeviationMs, [Make.attempt(measurements: [Make.timing(10)])]))
    }

    func testAccuracyResponseTimeAndGapDrift() {
        let extra = PracticeModel.Measurement(targetIndex: nil, correct: nil, centsError: nil, timingErrorMs: nil, responseTimeMs: nil)
        let wrong = PracticeModel.Measurement(targetIndex: 1, correct: false, centsError: nil, timingErrorMs: nil, responseTimeMs: 900)
        let right = PracticeModel.Measurement(targetIndex: 0, correct: true, centsError: nil, timingErrorMs: nil, responseTimeMs: 700)
        let a = [Make.attempt(measurements: [right, wrong, extra], gapDrift: 2), Make.attempt(gapDrift: -1)]
        XCTAssertEqual(trendValue(.accuracy, a), 0.5)
        XCTAssertEqual(trendValue(.meanResponseTimeMs, a), 800)
        XCTAssertEqual(trendValue(.meanGapDriftBpm, a), 0.5)
    }

    func testAValueThatIsNotFiniteIsSkipped() {
        let a = [Make.attempt(score: .nan, measurements: [Make.timing(.infinity)]),
                 Make.attempt(score: 50, measurements: [Make.timing(10)])]
        XCTAssertEqual(trendValue(.score, a), 50)
        XCTAssertEqual(trendValue(.meanTimingErrorMs, a), 10)
        XCTAssertEqual(trendValue(.practiceSeconds, [Make.attempt(seconds: .nan), Make.attempt(seconds: 3)]), 3)
    }

    func testHighestCleanSkipsAValueThatIsNotFinite() {
        let a = [Make.attempt(verdict: .pass, value: .infinity), Make.attempt(verdict: .pass, value: 90)]
        XCTAssertEqual(trendValue(.highestClean, a), 90)
    }

    func testOnePointPerRunInTimeOrderWithTheVersionFilter() {
        let old = Make.run(day: Make.day(20), attempts: [Make.attempt(score: 40, version: 1)])
        let new = Make.run(day: Make.day(22), attempts: [Make.attempt(score: 90, version: 2)])
        let other = Make.run(day: Make.day(21), attempts: [Make.attempt(score: 10, motif: Make.otherMotif)])
        let all = Trend.points(runs: [new, other, old], motifID: Make.motif, metric: .score, contentVersion: nil)
        XCTAssertEqual(all.map(\.value), [40, 90])
        XCTAssertEqual(all.map(\.contentVersion), [1, 2])
        XCTAssertEqual(all.map(\.day), [Make.day(20), Make.day(22)])
        XCTAssertEqual(all.map(\.runID), [old.id, new.id])
        let current = Trend.points(runs: [new, other, old], motifID: Make.motif, metric: .score, contentVersion: 2)
        XCTAssertEqual(current.map(\.value), [90])
    }

    func testLabelAccuracy() {
        let run = Make.run(day: Make.day(22), attempts: [
            Make.attempt(verdict: .pass, label: "min7"), Make.attempt(verdict: .fail, label: "min7"),
            Make.attempt(verdict: .pass, label: "maj7"), Make.attempt(verdict: nil, label: "maj7"),
            Make.attempt(verdict: .pass),
        ])
        XCTAssertEqual(Trend.labelAccuracy(runs: [run], motifID: Make.motif, contentVersion: nil),
                       [LabelAccuracy(label: "maj7", attempts: 1, passes: 1), LabelAccuracy(label: "min7", attempts: 2, passes: 1)])
    }
}
