import XCTest
@testable import DetectorKit

final class DetectionEngineTests: XCTestCase {
    private let sampleRate = 48000.0
    private let calibration = Calibration(tuningOffsetCents: 0, noiseFloorDb: -70,
                                          stringLevelsDb: [0, 0, 0, 0, 0, 0])

    private func note(_ name: String) -> Note {
        return Note(name: name)!
    }

    private func silence(_ seconds: Double) -> [Float] {
        return Synth.silence(seconds: seconds, sampleRate: sampleRate)
    }

    private func pluck(_ name: String, _ seconds: Double, decayPerSecond: Double = 3.0) -> [Float] {
        return Synth.pluck(note: note(name), seconds: seconds, sampleRate: sampleRate,
                           decayPerSecond: decayPerSecond)
    }

    private func makeEngine() -> DetectionEngine {
        return DetectionEngine(sampleRate: sampleRate, parameters: Parameters(),
                               calibration: calibration)
    }

    /// Feeds the signal in chunks of `chunkSize` samples and collects every update.
    private func run(_ signal: [Float], chunkSize: Int = 1024) -> [EngineUpdate] {
        let engine = makeEngine()
        var updates: [EngineUpdate] = []
        var start = 0
        while start < signal.count {
            let end = min(signal.count, start + chunkSize)
            updates.append(contentsOf: engine.process(Array(signal[start..<end])))
            start = end
        }
        return updates
    }

    private func event(of update: EngineUpdate) -> DetectionEvent {
        switch update {
        case .started(let e): return e
        case .updated(let e): return e
        case .ended(let e): return e
        }
    }

    private func startedEvents(_ updates: [EngineUpdate]) -> [DetectionEvent] {
        var result: [DetectionEvent] = []
        for u in updates {
            if case .started(let e) = u { result.append(e) }
        }
        return result
    }

    private func endedEvents(_ updates: [EngineUpdate]) -> [DetectionEvent] {
        var result: [DetectionEvent] = []
        for u in updates {
            if case .ended(let e) = u { result.append(e) }
        }
        return result
    }

    /// The event in the last update that carries the id.
    private func finalEvent(id: Int, in updates: [EngineUpdate]) -> DetectionEvent? {
        var result: DetectionEvent? = nil
        for u in updates {
            let e = event(of: u)
            if e.id == id { result = e }
        }
        return result
    }

    private var oneNoteSignal: [Float] {
        return Synth.concat([silence(0.5), pluck("A3", 1.0)])
    }

    func testOneNote() {
        let updates = run(oneNoteSignal)
        let started = startedEvents(updates)
        XCTAssertEqual(started.count, 1)
        guard let first = started.first else { return }
        XCTAssertLessThanOrEqual(abs(first.onsetSample - 24000), 512)

        guard let last = finalEvent(id: first.id, in: updates) else {
            XCTFail("no final event")
            return
        }
        XCTAssertEqual(last.fast?.detection.notes, [note("A3")])
        XCTAssertEqual(last.displayed?.name, "A")
        // The slow path waits for slowMinWindow post-onset samples, so it shows no ghost chord.
        XCTAssertEqual(last.slow?.correctionCount, 0)
        XCTAssertEqual(last.slow?.detection.notes, [note("A3")])
        if let fast = last.fast {
            XCTAssertGreaterThan(fast.algorithmTimeMs, 0)
            XCTAssertLessThan(fast.algorithmTimeMs, 100)
        } else {
            XCTFail("no fast result")
        }
    }

    func testEnd() {
        let signal = Synth.concat([silence(0.5), pluck("A3", 0.5, decayPerSecond: 20),
                                   silence(1.0)])
        let updates = run(signal)
        let ended = endedEvents(updates)
        XCTAssertEqual(ended.count, 1)
        if let e = ended.first {
            XCTAssertNotNil(e.holdTimeMs)
            XCTAssertGreaterThan(e.holdTimeMs ?? 0, 0)
            XCTAssertNotNil(e.endSample)
        }
    }

    func testTwoEvents() {
        let signal = Synth.concat([silence(0.5), pluck("A3", 0.3, decayPerSecond: 20),
                                   pluck("C4", 0.5)])
        let updates = run(signal)
        XCTAssertEqual(startedEvents(updates).map { $0.id }, [0, 1])

        // The .ended update of event 0 comes before every update of event 1.
        var endedIndex: Int? = nil
        var firstIndexOfOne: Int? = nil
        for (i, u) in updates.enumerated() {
            if case .ended(let e) = u, e.id == 0, endedIndex == nil { endedIndex = i }
            if event(of: u).id == 1 && firstIndexOfOne == nil { firstIndexOfOne = i }
        }
        XCTAssertNotNil(endedIndex)
        if let a = endedIndex, let b = firstIndexOfOne {
            XCTAssertLessThan(a, b)
        }
    }

    func testStrumIsOneChordEvent() {
        let names = ["E2", "B2", "E3", "G#3", "B3", "E4"]
        var strings: [[Float]] = []
        for (i, name) in names.enumerated() {
            strings.append(Synth.delayed(pluck(name, 1.0), bySeconds: 0.01 * Double(i),
                                         sampleRate: sampleRate))
        }
        let signal = Synth.concat([silence(0.5), Synth.mix(strings)])
        let updates = run(signal)

        var ids = Set<Int>()
        for u in updates { ids.insert(event(of: u).id) }
        XCTAssertEqual(ids.count, 1)
        XCTAssertEqual(startedEvents(updates).count, 1)

        guard let id = ids.first, let last = finalEvent(id: id, in: updates) else {
            XCTFail("no event")
            return
        }
        XCTAssertEqual(last.displayed?.name, "E major",
                       "slow \(last.slow?.detection.rawLine ?? "nil")")
        XCTAssertEqual(last.displayed?.kind, DetectionKind.chord)
        XCTAssertEqual(last.slow?.correctionCount, 0)
    }

    func testChunkSizeDoesNotChangeTheUpdates() {
        let signal = oneNoteSignal
        let a = run(signal, chunkSize: 256)
        let b = run(signal, chunkSize: 1000)
        let c = run(signal, chunkSize: 37)
        XCTAssertFalse(a.isEmpty)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a, c)
    }

    func testChunkSizeDoesNotChangeSamplesProcessed() {
        let signal = [Float](repeating: 0, count: 1000)
        let engine = makeEngine()
        _ = engine.process(Array(signal[0..<300]))
        XCTAssertEqual(engine.samplesProcessed, 256)
        _ = engine.process(Array(signal[300..<1000]))
        XCTAssertEqual(engine.samplesProcessed, 768)
    }

    func testZerosGiveNoUpdates() {
        let zeros = [Float](repeating: 0, count: 48000)
        XCTAssertEqual(run(zeros), [])
    }

    func testNaNGivesNoUpdates() {
        let nans = [Float](repeating: Float.nan, count: 48000)
        let engine = makeEngine()
        let updates = engine.process(nans)
        XCTAssertEqual(updates, [])
        // 48000 samples hold 187 complete hops. The last 128 samples stay pending.
        XCTAssertEqual(engine.samplesProcessed, 187 * 256)
        XCTAssertEqual(engine.currentLevelDb, -120, accuracy: 0.0001)
    }
}
