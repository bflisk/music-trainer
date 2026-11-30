import XCTest
@testable import DetectorKit

final class TestSummaryTests: XCTestCase {
    private func monoEntry(id: Int, testNumber: Int = 1, itemIndex: Int = 0, correct: Bool,
                           timeMs: Double, corrections: Int = 0) -> HistoryEntry {
        let note = Note(midi: 45)
        let detection = Naming.describe([note])
        let fast = PathResult(detection: detection, decisionSample: 0,
                              algorithmTimeMs: timeMs, correctionCount: corrections)
        let event = DetectionEvent(id: id, onsetSample: 0, fast: fast)
        let result = TestResult(testNumber: testNumber, itemIndex: itemIndex, expected: "A2",
                                nameCorrect: correct, notesCorrect: nil, redoCount: 0,
                                superseded: false)
        return HistoryEntry(id: id, mode: .test, event: event, test: result)
    }

    private func items() -> [TestItem] {
        let note = Note(midi: 45)
        return [TestItem(testNumber: 1, prompt: "p", kind: .single(note), stringIndex: 1),
                TestItem(testNumber: 1, prompt: "q", kind: .single(note), stringIndex: 2)]
    }

    /// 20 entries with times 10...29 ms, where the entry with index `wrongIndex` is wrong.
    private func twentyEntries(times: [Double]) -> [HistoryEntry] {
        var entries: [HistoryEntry] = []
        for i in 0..<20 {
            entries.append(monoEntry(id: i, correct: i != 0, timeMs: times[i]))
        }
        return entries
    }

    private func baseTimes() -> [Double] {
        var times: [Double] = []
        for i in 0..<20 { times.append(Double(10 + i)) }
        return times
    }

    func testTest1PassesWithNinetyFivePercentAndFastTimes() {
        let summary = TestSummary.compute(entries: twentyEntries(times: baseTimes()),
                                          speedRuns: [], items: items(), parameters: Parameters())
        XCTAssertEqual(summary.test1.count, 20)
        XCTAssertEqual(summary.test1.correctFraction, 0.95)
        XCTAssertEqual(summary.test1.correctionRate, 0.0)
        XCTAssertEqual(summary.test1.p95AlgorithmTimeMs, 28.0)
        XCTAssertTrue(summary.test1.passes)
    }

    func testOneSlowTimeStillPasses() {
        var times = baseTimes()
        times[19] = 60.0
        let summary = TestSummary.compute(entries: twentyEntries(times: times),
                                          speedRuns: [], items: items(), parameters: Parameters())
        XCTAssertEqual(summary.test1.p95AlgorithmTimeMs, 28.0)
        XCTAssertTrue(summary.test1.passes)
    }

    func testTwoSlowTimesFail() {
        var times = baseTimes()
        times[18] = 60.0
        times[19] = 60.0
        let summary = TestSummary.compute(entries: twentyEntries(times: times),
                                          speedRuns: [], items: items(), parameters: Parameters())
        XCTAssertEqual(summary.test1.p95AlgorithmTimeMs, 60.0)
        XCTAssertFalse(summary.test1.passes)
    }

    func testSupersededEntriesAreIgnored() {
        var entries = twentyEntries(times: baseTimes())
        var bad = monoEntry(id: 100, correct: false, timeMs: 500.0)
        bad.test?.superseded = true
        entries.append(bad)
        let summary = TestSummary.compute(entries: entries, speedRuns: [], items: items(),
                                          parameters: Parameters())
        XCTAssertEqual(summary.test1.count, 20)
        XCTAssertTrue(summary.test1.passes)
    }

    func testCorrectionRateCountsEntriesWithCorrections() {
        var entries: [HistoryEntry] = []
        for i in 0..<10 {
            entries.append(monoEntry(id: i, correct: true, timeMs: 10.0,
                                     corrections: i < 2 ? 1 : 0))
        }
        let summary = TestSummary.compute(entries: entries, speedRuns: [], items: items(),
                                          parameters: Parameters())
        XCTAssertEqual(summary.test1.correctionRate, 0.2)
        XCTAssertFalse(summary.test1.passes)
    }

    func testPerStringGroupsByItemStringIndex() {
        let entries = [monoEntry(id: 0, itemIndex: 0, correct: true, timeMs: 10.0),
                       monoEntry(id: 1, itemIndex: 1, correct: false, timeMs: 10.0),
                       monoEntry(id: 2, itemIndex: 1, correct: true, timeMs: 10.0)]
        let summary = TestSummary.compute(entries: entries, speedRuns: [], items: items(),
                                          parameters: Parameters())
        XCTAssertEqual(summary.perString.count, 6)
        guard summary.perString.count == 6 else { return XCTFail("perString: \(summary.perString.count)") }
        XCTAssertEqual(summary.perString[1].count, 1)
        XCTAssertEqual(summary.perString[2].count, 2)
        XCTAssertEqual(summary.perString[2].correctFraction, 0.5)
        XCTAssertEqual(summary.perString[0].count, 0)
        XCTAssertEqual(summary.perString[0].correctFraction, 0.0)
        XCTAssertFalse(summary.perString[0].passes)
    }

    func testEmptyInputGivesZerosAndNoPass() {
        let summary = TestSummary.compute(entries: [], speedRuns: [], items: items(),
                                          parameters: Parameters())
        XCTAssertEqual(summary.test1.count, 0)
        XCTAssertFalse(summary.test1.passes)
        XCTAssertFalse(summary.test2.passes)
        XCTAssertEqual(summary.test3.count, 0)
        XCTAssertEqual(summary.test3.meanTotalTimeMs, 0.0)
        XCTAssertEqual(summary.test4.nameCorrectFraction, 0.0)
    }

    func testTest2UsesSpeedRunMatchedFraction() {
        let runs = [SpeedRunResult(itemIndex: 0, bpm: 120, expectedCount: 10, matched: 10,
                                   extra: 0, missing: 0),
                    SpeedRunResult(itemIndex: 1, bpm: 150, expectedCount: 10, matched: 9,
                                   extra: 0, missing: 1)]
        let entries = [monoEntry(id: 0, testNumber: 2, correct: true, timeMs: 12.0)]
        let summary = TestSummary.compute(entries: entries, speedRuns: runs, items: items(),
                                          parameters: Parameters())
        XCTAssertEqual(summary.test2.correctFraction, 0.95)
        XCTAssertEqual(summary.test2.p95AlgorithmTimeMs, 12.0)
        XCTAssertTrue(summary.test2.passes)
    }

    func testPolyStats() {
        let notes = [Note(midi: 45), Note(midi: 52)]
        let detection = Naming.describe(notes)
        let slow = PathResult(detection: detection, decisionSample: 0,
                              algorithmTimeMs: 100.0, correctionCount: 0)
        let event = DetectionEvent(id: 0, onsetSample: 0, slow: slow)
        func entry(id: Int, nameOK: Bool, notesOK: Bool, total: Double?) -> HistoryEntry {
            let result = TestResult(testNumber: 3, itemIndex: 0, expected: "A2 E3",
                                    nameCorrect: nameOK, notesCorrect: notesOK, redoCount: 0,
                                    superseded: false)
            return HistoryEntry(id: id, mode: .test, event: event, slowTotalTimeMs: total,
                                test: result)
        }
        let entries = [entry(id: 0, nameOK: true, notesOK: true, total: 100.0),
                       entry(id: 1, nameOK: true, notesOK: false, total: 200.0),
                       entry(id: 2, nameOK: false, notesOK: false, total: nil),
                       entry(id: 3, nameOK: true, notesOK: true, total: 300.0)]
        let summary = TestSummary.compute(entries: entries, speedRuns: [], items: items(),
                                          parameters: Parameters())
        XCTAssertEqual(summary.test3.count, 4)
        XCTAssertEqual(summary.test3.nameCorrectFraction, 0.75)
        XCTAssertEqual(summary.test3.notesCorrectFraction, 0.5)
        XCTAssertEqual(summary.test3.meanTotalTimeMs, 200.0)
        XCTAssertEqual(summary.test4.count, 0)
    }
}
