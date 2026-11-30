import XCTest
@testable import DetectorKit

final class OnsetDetectorTests: XCTestCase {
    private let sampleRate = 48000.0
    private let noiseFloorDb = -70.0

    private func onsets(in signal: [Float]) -> (onsets: [Int], finalLevelDb: Double) {
        let parameters = Parameters()
        var detector = OnsetDetector(sampleRate: sampleRate, noiseFloorDb: noiseFloorDb,
                                     parameters: parameters)
        var found = [Int]()
        var start = 0
        while start + parameters.hopSize <= signal.count {
            let hop = Array(signal[start..<(start + parameters.hopSize)])
            if let onset = detector.process(hop: hop, hopStartSample: start) {
                found.append(onset)
            }
            start += parameters.hopSize
        }
        return (found, detector.currentLevelDb)
    }

    func testSinglePluckGivesOneOnsetNearItsStart() {
        let signal = Synth.concat([
            Synth.silence(seconds: 0.5, sampleRate: sampleRate),
            Synth.pluck(note: Note(name: "A3")!, seconds: 1.0, sampleRate: sampleRate)
        ])
        let result = onsets(in: signal)
        XCTAssertEqual(result.onsets.count, 1)
        if let first = result.onsets.first {
            XCTAssertLessThanOrEqual(abs(first - 24000), 512)
        }
    }

    func testTwoNotesGiveTwoOnsets() {
        let signal = Synth.concat([
            Synth.silence(seconds: 0.5, sampleRate: sampleRate),
            Synth.pluck(note: Note(name: "A3")!, seconds: 0.083, sampleRate: sampleRate,
                        decayPerSecond: 40),
            Synth.pluck(note: Note(name: "C4")!, seconds: 0.5, sampleRate: sampleRate)
        ])
        let result = onsets(in: signal)
        XCTAssertEqual(result.onsets.count, 2)
    }

    func testDigitalSilenceGivesNoOnsetAndMinimumLevel() {
        let signal = [Float](repeating: 0, count: 48000)
        let result = onsets(in: signal)
        XCTAssertEqual(result.onsets.count, 0)
        XCTAssertEqual(result.finalLevelDb, -120, accuracy: 0.0001)
    }

    func testNoiseAtTheNoiseFloorGivesNoOnset() {
        let signal = Synth.silence(seconds: 1.0, sampleRate: sampleRate, noiseDb: -70)
        let result = onsets(in: signal)
        XCTAssertEqual(result.onsets.count, 0)
    }
}
