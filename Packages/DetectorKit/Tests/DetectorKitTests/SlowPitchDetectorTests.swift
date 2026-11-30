import XCTest
@testable import DetectorKit

final class SlowPitchDetectorTests: XCTestCase {
    private let sampleRate = 48000.0

    private func note(_ name: String) -> Note {
        return Note(name: name)!
    }

    private func notes(_ names: String) -> [Note] {
        return names.split(separator: " ").map { Note(name: String($0))! }
    }

    private func pluck(_ name: String, fundamentalGain: Float = 1.0) -> [Float] {
        return Synth.pluck(note: note(name), seconds: 0.5, sampleRate: sampleRate,
                           fundamentalGain: fundamentalGain)
    }

    private func mix(_ names: String) -> [Float] {
        let signals = names.split(separator: " ").map { pluck(String($0)) }
        return Synth.mix(signals)
    }

    /// Samples 2400..<10592 of the signal, with the default parameters and an offset of 0.
    private func detect(_ signal: [Float]) -> [Note] {
        let detector = SlowPitchDetector(parameters: Parameters())
        let window = Array(signal[2400..<10592])
        return detector.detect(window: window, sampleRate: sampleRate, offsetCents: 0)
    }

    func testPluckE3() {
        XCTAssertEqual(detect(pluck("E3")), notes("E3"))
    }

    func testPluckE2() {
        XCTAssertEqual(detect(pluck("E2")), notes("E2"))
    }

    func testPluckE2WithWeakFundamental() {
        // A phone mic is weak at 82 Hz.
        XCTAssertEqual(detect(pluck("E2", fundamentalGain: 0.1)), notes("E2"))
    }

    func testDyadA2E3() {
        XCTAssertEqual(detect(mix("A2 E3")), notes("A2 E3"))
    }

    func testDyadA2CSharp3() {
        XCTAssertEqual(detect(mix("A2 C#3")), notes("A2 C#3"))
    }

    func testEMajorChord() {
        let result = detect(mix("E2 B2 E3 G#3 B3 E4"))
        XCTAssertEqual(Naming.describe(result).name, "E major", "detected \(result.map { $0.name })")
    }

    func testOctaveA2A3() {
        // A note on a harmonic of a lower note can be lost. This weakness is accepted.
        let result = detect(mix("A2 A3"))
        XCTAssertTrue(result.contains(note("A2")), "detected \(result.map { $0.name })")
        XCTAssertEqual(Naming.describe(result).name, "A")
    }

    func testZerosGiveNoNotes() {
        let zeros = [Float](repeating: 0, count: 24000)
        XCTAssertEqual(detect(zeros), [])
    }
}
