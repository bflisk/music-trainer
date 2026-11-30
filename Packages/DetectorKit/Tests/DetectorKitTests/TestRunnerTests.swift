import XCTest
@testable import DetectorKit

final class TestRunnerTests: XCTestCase {
    private let rate = 48000.0

    private func note(_ name: String) -> Note {
        return Note(name: name)!
    }

    private func path(_ notes: [Note]) -> PathResult {
        return PathResult(detection: Naming.describe(notes), decisionSample: 0,
                          algorithmTimeMs: 10.0, correctionCount: 0)
    }

    private func makeEvent(id: Int, onset: Int, fast: [Note]? = nil, slow: [Note]? = nil,
                           endSample: Int? = nil) -> DetectionEvent {
        return DetectionEvent(id: id, onsetSample: onset,
                              fast: fast.map { path($0) },
                              slow: slow.map { path($0) },
                              endSample: endSample)
    }

    private func firstResult(_ outputs: [TestRunnerOutput]) -> TestResult? {
        for output in outputs {
            if case .itemScored(_, let result) = output {
                return result
            }
        }
        return nil
    }

    private func singleItem(_ n: Note) -> TestItem {
        return TestItem(testNumber: 1, prompt: "single", kind: .single(n), stringIndex: 0)
    }

    private func polyItem(_ notes: [Note]) -> TestItem {
        return TestItem(testNumber: 3, prompt: "poly", kind: .poly(notes))
    }

    func testSingleItemCorrectAfterEnd() {
        let a2 = note("A2")
        let runner = TestRunner(items: [singleItem(a2), polyItem([a2, note("E3")])],
                                sampleRate: rate, parameters: Parameters())
        let started = makeEvent(id: 0, onset: 1000, fast: [a2])
        var ended = started
        ended.endSample = 20000
        let outputs = runner.handle(updates: [.started(started), .ended(ended)],
                                    samplesProcessed: 20000)
        let expected = TestResult(testNumber: 1, itemIndex: 0, expected: "A2", nameCorrect: true,
                                  notesCorrect: nil, redoCount: 0, superseded: false)
        XCTAssertEqual(outputs, [.itemScored(eventID: 0, result: expected)])
        XCTAssertEqual(runner.currentIndex, 1)
        XCTAssertEqual(runner.currentItem, polyItem([a2, note("E3")]))
    }

    func testSingleItemWrongNote() {
        let a2 = note("A2")
        let runner = TestRunner(items: [singleItem(a2), polyItem([a2, note("E3")])],
                                sampleRate: rate, parameters: Parameters())
        let started = makeEvent(id: 0, onset: 1000, fast: [note("A3")])
        var ended = started
        ended.endSample = 20000
        let outputs = runner.handle(updates: [.started(started), .ended(ended)],
                                    samplesProcessed: 20000)
        XCTAssertEqual(firstResult(outputs)?.nameCorrect, false)
        XCTAssertEqual(runner.currentIndex, 1)
    }

    func testEventThatNeverEndsIsScoredAfterEvaluationDelay() {
        let a2 = note("A2")
        let runner = TestRunner(items: [singleItem(a2), singleItem(a2)],
                                sampleRate: rate, parameters: Parameters())
        let started = makeEvent(id: 0, onset: 1000, fast: [a2])
        let first = runner.handle(updates: [.started(started)], samplesProcessed: 1000)
        XCTAssertEqual(first, [])
        let early = runner.handle(updates: [], samplesProcessed: 1000 + 28799)
        XCTAssertEqual(early, [])
        XCTAssertEqual(runner.currentIndex, 0)
        let late = runner.handle(updates: [], samplesProcessed: 1000 + 28800)
        XCTAssertEqual(firstResult(late)?.nameCorrect, true)
        XCTAssertEqual(runner.currentIndex, 1)
    }

    func testPolyItemWithMatchingSlowNotes() {
        let notes = [note("A2"), note("E3")]
        let runner = TestRunner(items: [polyItem(notes)], sampleRate: rate, parameters: Parameters())
        let started = makeEvent(id: 0, onset: 1000, slow: notes)
        var ended = started
        ended.endSample = 30000
        let outputs = runner.handle(updates: [.started(started), .ended(ended)],
                                    samplesProcessed: 30000)
        let result = firstResult(outputs)
        XCTAssertEqual(result?.nameCorrect, true)
        XCTAssertEqual(result?.notesCorrect, true)
        XCTAssertEqual(result?.expected, "A2 E3")
        XCTAssertEqual(outputs.last, .finished)
        XCTAssertNil(runner.currentItem)
        XCTAssertEqual(runner.currentIndex, 1)
    }

    func testPolyItemWithWrongOctaveKeepsNameButNotNotes() {
        let notes = [note("A2"), note("E3")]
        let runner = TestRunner(items: [polyItem(notes)], sampleRate: rate, parameters: Parameters())
        let started = makeEvent(id: 0, onset: 1000, slow: [note("A2"), note("E4")])
        var ended = started
        ended.endSample = 30000
        let outputs = runner.handle(updates: [.started(started), .ended(ended)],
                                    samplesProcessed: 30000)
        let result = firstResult(outputs)
        XCTAssertEqual(result?.nameCorrect, true)
        XCTAssertEqual(result?.notesCorrect, false)
    }

    func testPolyItemWithoutSlowResultIsWrong() {
        let notes = [note("A2"), note("E3")]
        let runner = TestRunner(items: [polyItem(notes)], sampleRate: rate, parameters: Parameters())
        let started = makeEvent(id: 0, onset: 1000, fast: [note("A2")])
        let outputs = runner.handle(updates: [.started(started)], samplesProcessed: 1000 + 28800)
        let result = firstResult(outputs)
        XCTAssertEqual(result?.nameCorrect, false)
        XCTAssertEqual(result?.notesCorrect, false)
    }

    func testSpeedRunMatchesNotesAfterEndGap() {
        let notes = [note("G2"), note("A2"), note("B2")]
        let item = TestItem(testNumber: 2, prompt: "run", kind: .speedRun(notes, bpm: 120))
        let runner = TestRunner(items: [item], sampleRate: rate, parameters: Parameters())
        XCTAssertTrue(runner.waitingForCountIn)

        let early = makeEvent(id: 0, onset: 1000, fast: [note("C3")])
        XCTAssertEqual(runner.handle(updates: [.started(early)], samplesProcessed: 1000), [])

        runner.armSpeedRun(atSample: 5000)
        XCTAssertFalse(runner.waitingForCountIn)

        let e1 = makeEvent(id: 1, onset: 6000, fast: [note("G2")])
        let e2 = makeEvent(id: 2, onset: 12000, fast: [note("A2")])
        let e3 = makeEvent(id: 3, onset: 18000, fast: [note("B2")])
        let during = runner.handle(updates: [.started(e1), .started(e2), .started(e3)],
                                   samplesProcessed: 18000)
        XCTAssertEqual(during, [])

        let outputs = runner.handle(updates: [], samplesProcessed: 18000 + 96000)
        let expected = SpeedRunResult(itemIndex: 0, bpm: 120, expectedCount: 3,
                                      matched: 3, extra: 0, missing: 0)
        let marks = [SpeedNoteMark(eventID: 1, matched: true),
                     SpeedNoteMark(eventID: 2, matched: true),
                     SpeedNoteMark(eventID: 3, matched: true)]
        XCTAssertEqual(outputs, [.speedRunScored(expected, marks: marks), .finished])
        XCTAssertEqual(runner.currentIndex, 1)
    }

    func testRedoMovesBackAndCountsRedo() {
        let a2 = note("A2")
        let runner = TestRunner(items: [singleItem(a2), singleItem(a2)],
                                sampleRate: rate, parameters: Parameters())
        XCTAssertNil(runner.redo())

        let first = makeEvent(id: 0, onset: 1000, fast: [a2], endSample: 5000)
        _ = runner.handle(updates: [.started(first), .ended(first)], samplesProcessed: 5000)
        XCTAssertEqual(runner.currentIndex, 1)

        XCTAssertEqual(runner.redo(), 0)
        XCTAssertEqual(runner.currentIndex, 0)

        // An update for the old event does not count for the repeated item.
        XCTAssertEqual(runner.handle(updates: [.started(first), .ended(first)],
                                     samplesProcessed: 6000), [])
        let second = makeEvent(id: 1, onset: 7000, fast: [a2], endSample: 9000)
        let outputs = runner.handle(updates: [.started(second), .ended(second)],
                                    samplesProcessed: 9000)
        XCTAssertEqual(firstResult(outputs)?.redoCount, 1)
        XCTAssertEqual(runner.currentIndex, 1)
    }

    func testRedoAfterFinishedAllowsFinishedAgain() {
        let a2 = note("A2")
        let runner = TestRunner(items: [singleItem(a2)], sampleRate: rate, parameters: Parameters())
        let first = makeEvent(id: 0, onset: 1000, fast: [a2], endSample: 5000)
        let out1 = runner.handle(updates: [.started(first), .ended(first)], samplesProcessed: 5000)
        XCTAssertEqual(out1.last, .finished)
        XCTAssertEqual(runner.redo(), 0)
        let second = makeEvent(id: 1, onset: 7000, fast: [a2], endSample: 9000)
        let out2 = runner.handle(updates: [.started(second), .ended(second)], samplesProcessed: 9000)
        XCTAssertEqual(out2.last, .finished)
    }

    func testRedoRestartsArmedSpeedRun() {
        let notes = [note("G2"), note("A2")]
        let item = TestItem(testNumber: 2, prompt: "run", kind: .speedRun(notes, bpm: 120))
        let runner = TestRunner(items: [item], sampleRate: rate, parameters: Parameters())
        runner.armSpeedRun(atSample: 0)
        let e1 = makeEvent(id: 0, onset: 1000, fast: [note("G2")])
        _ = runner.handle(updates: [.started(e1)], samplesProcessed: 1000)
        XCTAssertEqual(runner.redo(), 0)
        XCTAssertTrue(runner.waitingForCountIn)
        XCTAssertEqual(runner.currentIndex, 0)
    }
}
