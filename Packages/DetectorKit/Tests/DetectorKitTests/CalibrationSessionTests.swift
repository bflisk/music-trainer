import XCTest
@testable import DetectorKit

final class CalibrationSessionTests: XCTestCase {
    private let sampleRate = 48000.0

    /// One second of silence, then six one-second plucks of the open strings.
    /// `offsets` holds the cents offset of each string, low E first.
    private func signal(offsets: [Double]) -> [Float] {
        var parts: [[Float]] = [Synth.silence(seconds: 1.0, sampleRate: sampleRate, noiseDb: -70)]
        for (index, note) in CalibrationSession.openStrings.enumerated() {
            parts.append(Synth.pluck(note: note, seconds: 1.0, sampleRate: sampleRate,
                                     centsOffset: offsets[index]))
        }
        return Synth.concat(parts)
    }

    private func run(_ samples: [Float], chunk: Int) -> [CalibrationUpdate] {
        let session = CalibrationSession(sampleRate: sampleRate, parameters: Parameters())
        var updates: [CalibrationUpdate] = []
        var start = 0
        while start < samples.count {
            let end = min(start + chunk, samples.count)
            updates.append(contentsOf: session.process(Array(samples[start..<end])))
            start = end
        }
        return updates
    }

    private func captures(_ updates: [CalibrationUpdate]) -> [StringCapture] {
        var out: [StringCapture] = []
        for update in updates {
            if case .stringCaptured(let capture) = update { out.append(capture) }
        }
        return out
    }

    private func finished(_ updates: [CalibrationUpdate]) -> Calibration? {
        for update in updates {
            if case .finished(let calibration) = update { return calibration }
        }
        return nil
    }

    func testOpenStringsAreStandardTuning() {
        XCTAssertEqual(CalibrationSession.openStrings.map { $0.midi }, [40, 45, 50, 55, 59, 64])
    }

    func testSixStringsWithTenCentsOffset() {
        let updates = run(signal(offsets: [Double](repeating: 10, count: 6)), chunk: 4096)
        guard case .noiseFloorMeasured(let floor)? = updates.first else {
            return XCTFail("The first update must be the noise floor")
        }
        XCTAssertEqual(floor, -70, accuracy: 3)
        let caps = captures(updates)
        XCTAssertEqual(caps.count, 6)
        for (index, capture) in caps.enumerated() {
            XCTAssertEqual(capture.stringIndex, index)
            XCTAssertEqual(capture.expected, CalibrationSession.openStrings[index])
            XCTAssertEqual(capture.detected, capture.expected)
            XCTAssertEqual(capture.centsFromExpected, 10, accuracy: 3)
            XCTAssertGreaterThan(capture.algorithmTimeMs, 0)
            XCTAssertLessThan(capture.algorithmTimeMs, 200)
        }
        guard let calibration = finished(updates) else {
            return XCTFail("The session must finish")
        }
        XCTAssertEqual(calibration.tuningOffsetCents, 10, accuracy: 3)
        XCTAssertEqual(calibration.noiseFloorDb, floor, accuracy: 0.0001)
        XCTAssertEqual(calibration.stringLevelsDb.count, 6)
        for level in calibration.stringLevelsDb {
            XCTAssertGreaterThan(level, floor + 6)
            XCTAssertLessThanOrEqual(level, 0)
        }
        guard let last = updates.last, case .finished = last else {
            return XCTFail("The last update must be .finished")
        }
    }

    func testOneDetunedStringDoesNotMoveTheMedian() {
        var offsets = [Double](repeating: 0, count: 6)
        offsets[2] = -40
        let updates = run(signal(offsets: offsets), chunk: 4096)
        let caps = captures(updates)
        XCTAssertEqual(caps.count, 6)
        guard caps.count == 6 else { return XCTFail("captures: \(caps.count)") }
        XCTAssertEqual(caps[2].centsFromExpected, -40, accuracy: 5)
        guard let calibration = finished(updates) else {
            return XCTFail("The session must finish")
        }
        XCTAssertEqual(calibration.tuningOffsetCents, 0, accuracy: 3)
    }

    func testChunkSizeDoesNotChangeTheResult() {
        let samples = signal(offsets: [Double](repeating: 10, count: 6))
        let a = run(samples, chunk: 4096)
        let b = run(samples, chunk: 1000)
        XCTAssertEqual(a, b)
    }

    func testCurrentStringIndex() {
        let session = CalibrationSession(sampleRate: sampleRate, parameters: Parameters())
        XCTAssertNil(session.currentStringIndex)
        let samples = signal(offsets: [Double](repeating: 0, count: 6))
        let silenceCount = 48000
        _ = session.process(Array(samples[0..<(silenceCount - 1)]))
        XCTAssertNil(session.currentStringIndex)
        let updates = session.process(Array(samples[(silenceCount - 1)..<silenceCount]))
        XCTAssertEqual(updates.count, 1)
        XCTAssertEqual(session.currentStringIndex, 0)
        let rest = session.process(Array(samples[silenceCount..<samples.count]))
        XCTAssertNotNil(finished(rest))
        XCTAssertNil(session.currentStringIndex)
        XCTAssertTrue(session.process([Float](repeating: 0.1, count: 1024)).isEmpty)
    }

    func testNoisyBurstWithoutPitchDoesNotBlockTheFirstString() {
        var parts: [[Float]] = [
            Synth.silence(seconds: 1.0, sampleRate: sampleRate, noiseDb: -70),
            Synth.silence(seconds: 0.3, sampleRate: sampleRate, noiseDb: -30),
            Synth.silence(seconds: 0.5, sampleRate: sampleRate, noiseDb: -70)
        ]
        for note in CalibrationSession.openStrings {
            parts.append(Synth.pluck(note: note, seconds: 1.0, sampleRate: sampleRate))
        }
        let updates = run(Synth.concat(parts), chunk: 4096)
        let caps = captures(updates)
        XCTAssertEqual(caps.count, 6)
        guard caps.count == 6 else { return XCTFail("captures: \(caps.count)") }
        for capture in caps {
            XCTAssertEqual(capture.detected, capture.expected)
        }
        XCTAssertLessThan(caps[0].algorithmTimeMs, 200)
        XCTAssertNotNil(finished(updates))
    }

    func testNoValueInRangeGivesZeroOffset() {
        // Every string is 130 cents sharp, which is outside calibrationMaxOffsetCents.
        let updates = run(signal(offsets: [Double](repeating: 130, count: 6)), chunk: 4096)
        guard let calibration = finished(updates) else {
            return XCTFail("The session must finish")
        }
        XCTAssertEqual(calibration.tuningOffsetCents, 0, accuracy: 0.0001)
    }
}
