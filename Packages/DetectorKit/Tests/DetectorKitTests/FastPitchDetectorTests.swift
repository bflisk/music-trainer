import XCTest
@testable import DetectorKit

final class FastPitchDetectorTests: XCTestCase {
    private let detector = FastPitchDetector(parameters: Parameters())

    /// Samples 4800..<6848 of a signal of 0.5 seconds: one tail of fastWindowLong samples.
    private func tail(_ signal: [Float]) -> [Float] {
        return Array(signal[4800..<6848])
    }

    private func pluckTail(_ name: String, sampleRate: Double, centsOffset: Double = 0) -> [Float] {
        let note = Note(name: name)!
        return tail(Synth.pluck(note: note, seconds: 0.5, sampleRate: sampleRate, centsOffset: centsOffset))
    }

    private func assertDetects(_ name: String, sampleRate: Double,
                               file: StaticString = #filePath, line: UInt = #line) {
        let samples = pluckTail(name, sampleRate: sampleRate)
        XCTAssertEqual(samples.count, Parameters().fastWindowLong, file: file, line: line)
        guard let hz = detector.estimate(tail: samples, sampleRate: sampleRate) else {
            XCTFail("\(name) at \(sampleRate) Hz gave nil", file: file, line: line)
            return
        }
        let result = Note.nearest(toFrequency: hz)
        XCTAssertEqual(result.note.name, name, "detected \(hz) Hz", file: file, line: line)
        XCTAssertEqual(result.cents, 0, accuracy: 10, "detected \(hz) Hz", file: file, line: line)
    }

    func testOpenStringsAndHighNotesAt48k() {
        for name in ["E2", "A2", "D3", "G3", "B3", "E4", "A4", "E5"] {
            assertDetects(name, sampleRate: 48000)
        }
    }

    // Review Focus 1
    func testA2At44100() {
        assertDetects("A2", sampleRate: 44100)
    }

    func testCentsOffsetOfTwenty() {
        let samples = pluckTail("A3", sampleRate: 48000, centsOffset: 20)
        guard let hz = detector.estimate(tail: samples, sampleRate: 48000) else {
            XCTFail("A3 + 20 cents gave nil")
            return
        }
        let result = Note.nearest(toFrequency: hz)
        XCTAssertEqual(result.note.name, "A3")
        XCTAssertEqual(result.cents, 20, accuracy: 5)
    }

    // Review Focus 4: 60 Hz is less than minFrequencyHz (70 Hz), for example mains hum.
    func testSixtyHertzHumGivesNil() {
        let samples = tail(Synth.sine(hz: 60, seconds: 0.5, sampleRate: 48000, amplitude: 0.3))
        XCTAssertNil(detector.estimate(tail: samples, sampleRate: 48000))
    }

    func testZerosGiveNil() {
        let samples = [Float](repeating: 0, count: 2048)
        XCTAssertNil(detector.estimate(tail: samples, sampleRate: 48000))
        XCTAssertNil(detector.estimate(window: samples, sampleRate: 48000))
    }

    func testLowNoiseSilenceGivesNil() {
        let samples = tail(Synth.silence(seconds: 0.5, sampleRate: 48000, noiseDb: -70))
        XCTAssertNil(detector.estimate(tail: samples, sampleRate: 48000))
    }

    func testDegenerateWindowsGiveNil() {
        XCTAssertNil(detector.estimate(window: [], sampleRate: 48000))
        XCTAssertNil(detector.estimate(window: [0.1, -0.1, 0.1], sampleRate: 48000))
        var bad = pluckTail("A3", sampleRate: 48000)
        bad[100] = .nan
        XCTAssertNil(detector.estimate(window: bad, sampleRate: 48000))
        bad[100] = .infinity
        XCTAssertNil(detector.estimate(window: bad, sampleRate: 48000))
    }

    func testStoresParameters() {
        var p = Parameters()
        p.yinThreshold = 0.2
        XCTAssertEqual(FastPitchDetector(parameters: p).parameters, p)
    }
}
