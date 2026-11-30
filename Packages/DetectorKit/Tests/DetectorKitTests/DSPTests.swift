import XCTest
@testable import DetectorKit

final class DSPTests: XCTestCase {
    func testRmsDbOfZerosIsFloor() {
        XCTAssertEqual(DSP.rmsDb([Float](repeating: 0, count: 256)), -120)
    }

    func testRmsDbOfNaNIsFloor() {
        XCTAssertEqual(DSP.rmsDb([Float](repeating: .nan, count: 256)), -120)
    }

    func testRmsDbOfInfinityIsFloor() {
        XCTAssertEqual(DSP.rmsDb([Float](repeating: .infinity, count: 256)), -120)
    }

    func testRmsDbOfEmptyIsFloor() {
        XCTAssertEqual(DSP.rmsDb([]), -120)
    }

    func testRmsDbOfFullScaleSineIsMinus3dB() {
        let sine = Synth.sine(hz: 440, seconds: 0.1, sampleRate: 48000, amplitude: 1.0)
        XCTAssertEqual(DSP.rmsDb(sine), -3.01, accuracy: 0.1)
    }

    func testRmsDbClampsAtZero() {
        XCTAssertEqual(DSP.rmsDb([Float](repeating: 2, count: 64)), 0)
    }

    func testHannShape() {
        let w = DSP.hann(4)
        XCTAssertEqual(w.count, 4)
        guard w.count == 4 else { return XCTFail("hann: \(w.count)") }
        XCTAssertEqual(w[0], 0, accuracy: 1e-6)
        XCTAssertEqual(w[1], 0.5, accuracy: 1e-6)
        XCTAssertEqual(w[2], 1, accuracy: 1e-6)
        XCTAssertEqual(w[3], 0.5, accuracy: 1e-6)
        XCTAssertEqual(DSP.hann(0).count, 0)
    }

    func testFftPeakBin() {
        // A 1000 Hz sine at 48 kHz in an FFT of 8192: the peak bin is round(1000 / (48000 / 8192)) = 171.
        let mags = FFT(size: 8192).magnitudes(Array(Synth.sine(hz: 1000, seconds: 0.2, sampleRate: 48000, amplitude: 0.5).prefix(8192)))
        XCTAssertEqual(mags.count, 4096)
        XCTAssertEqual(mags.indices.max(by: { mags[$0] < mags[$1] }), 171)
    }

    func testFftOfConstantInput() {
        // The Hann window of size 8 sums to 4. Its transform has only bins 0 and 1 (and 7).
        let mags = FFT(size: 8).magnitudes([Float](repeating: 1, count: 8))
        XCTAssertEqual(mags.count, 4)
        guard mags.count == 4 else { return XCTFail("mags: \(mags.count)") }
        XCTAssertEqual(mags[0], 4, accuracy: 1e-4)
        XCTAssertEqual(mags[1], 2, accuracy: 1e-4)
        XCTAssertEqual(mags[2], 0, accuracy: 1e-4)
        XCTAssertEqual(mags[3], 0, accuracy: 1e-4)
    }

    func testFftPadsShortInputAndTruncatesLongInput() {
        let a: [Float] = [1, -2, 3, -4, 5, -6, 7, -8]
        let fft = FFT(size: 8)
        XCTAssertEqual(fft.magnitudes(Array(a.prefix(5))), fft.magnitudes(Array(a.prefix(5)) + [0, 0, 0]))
        XCTAssertEqual(fft.magnitudes(a + [9, 9]), fft.magnitudes(a))
    }
}

final class SynthTests: XCTestCase {
    func testSilenceLevelAndDeterminism() {
        let a = Synth.silence(seconds: 0.5, sampleRate: 48000, noiseDb: -70)
        XCTAssertEqual(a.count, 24000)
        XCTAssertEqual(DSP.rmsDb(a), -70, accuracy: 1.0)
        XCTAssertEqual(a, Synth.silence(seconds: 0.5, sampleRate: 48000, noiseDb: -70))
    }

    func testPluckStartsAtZeroAndHasLength() {
        let p = Synth.pluck(note: Note(midi: 40), seconds: 0.1, sampleRate: 48000)
        XCTAssertEqual(p.count, 4800)
        guard p.count == 4800 else { return XCTFail("pluck: \(p.count)") }
        XCTAssertEqual(p[0], 0, accuracy: 1e-6)
        XCTAssertGreaterThan(DSP.rmsDb(p), -40)
    }

    func testMixConcatDelayed() {
        XCTAssertEqual(Synth.mix([[1, 2, 3], [10, 20]]), [11, 22, 3])
        XCTAssertEqual(Synth.concat([[1, 2], [3]]), [1, 2, 3])
        XCTAssertEqual(Synth.delayed([5, 6], bySeconds: 0.5, sampleRate: 4), [0, 0, 5, 6])
    }
}
