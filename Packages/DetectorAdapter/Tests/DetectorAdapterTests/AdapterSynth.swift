import Foundation

enum AdapterSynth {
    private static func sampleCount(_ seconds: Double, _ sampleRate: Double) -> Int {
        return max(0, Int((seconds * sampleRate).rounded()))
    }

    /// Uniform white noise with a fixed seed. `noiseDb` is the RMS level.
    static func silence(seconds: Double, sampleRate: Double, noiseDb: Double = -70) -> [Float] {
        let n = sampleCount(seconds, sampleRate)
        let a = pow(10.0, noiseDb / 20.0) * 3.0.squareRoot()
        var state: UInt64 = 0x2545F4914F6CDD1D
        var out = [Float](repeating: 0, count: n)
        for i in 0..<n {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let u = Double(state >> 11) / 9007199254740992.0
            out[i] = Float((u * 2.0 - 1.0) * a)
        }
        return out
    }

    static func pluck(midi: Int, seconds: Double, sampleRate: Double,
                      amplitude: Float = 0.3, decayPerSecond: Double = 3.0,
                      harmonics: Int = 8, centsOffset: Double = 0,
                      fundamentalGain: Float = 1.0) -> [Float] {
        let n = sampleCount(seconds, sampleRate)
        let f0 = 440 * pow(2, (Double(midi) - 69) / 12) * pow(2, centsOffset / 1200)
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
}
