import Foundation
@testable import DetectorKit

enum Synth {
    private static func sampleCount(_ seconds: Double, _ sampleRate: Double) -> Int {
        return max(0, Int((seconds * sampleRate).rounded()))
    }

    /// Uniform white noise with a fixed seed. `noiseDb` is the RMS level.
    static func silence(seconds: Double, sampleRate: Double, noiseDb: Double = -70) -> [Float] {
        let n = sampleCount(seconds, sampleRate)
        // Uniform noise in [-a, a] has an RMS of a / sqrt(3).
        let a = pow(10.0, noiseDb / 20.0) * 3.0.squareRoot()
        var state: UInt64 = 0x2545F4914F6CDD1D
        var out = [Float](repeating: 0, count: n)
        for i in 0..<n {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let u = Double(state >> 11) / 9007199254740992.0   // [0, 1), 2^53
            out[i] = Float((u * 2.0 - 1.0) * a)
        }
        return out
    }

    static func pluck(note: Note, seconds: Double, sampleRate: Double,
                      amplitude: Float = 0.3, decayPerSecond: Double = 3.0,
                      harmonics: Int = 8, centsOffset: Double = 0,
                      fundamentalGain: Float = 1.0) -> [Float] {
        let n = sampleCount(seconds, sampleRate)
        let f0 = note.frequency(offsetCents: centsOffset)
        var acc = [Double](repeating: 0, count: n)
        if harmonics >= 1 {
            for k in 1...harmonics {
                let f = f0 * Double(k)
                if f >= sampleRate / 2.0 { continue }
                var amp = Double(amplitude) / Double(k)
                if k == 1 { amp *= Double(fundamentalGain) }
                for i in 0..<n {
                    let t = Double(i) / sampleRate
                    acc[i] += amp * exp(-decayPerSecond * t) * sin(2.0 * Double.pi * f * t)
                }
            }
        }
        return acc.map { Float($0) }
    }

    static func sine(hz: Double, seconds: Double, sampleRate: Double, amplitude: Float) -> [Float] {
        let n = sampleCount(seconds, sampleRate)
        var out = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Double(i) / sampleRate
            out[i] = Float(Double(amplitude) * sin(2.0 * Double.pi * hz * t))
        }
        return out
    }

    /// Sample sum. The result has the length of the longest signal.
    static func mix(_ signals: [[Float]]) -> [Float] {
        var length = 0
        for s in signals { length = max(length, s.count) }
        var out = [Float](repeating: 0, count: length)
        for s in signals {
            for i in 0..<s.count { out[i] += s[i] }
        }
        return out
    }

    static func concat(_ signals: [[Float]]) -> [Float] {
        var out = [Float]()
        for s in signals { out.append(contentsOf: s) }
        return out
    }

    static func delayed(_ signal: [Float], bySeconds: Double, sampleRate: Double) -> [Float] {
        let zeros = [Float](repeating: 0, count: sampleCount(bySeconds, sampleRate))
        return zeros + signal
    }
}
