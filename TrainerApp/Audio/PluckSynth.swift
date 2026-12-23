import Foundation
import PracticeSession

/// Karplus-Strong plucked tones.
enum PluckSynth {
    private static let peak: Float = 0.3
    private static let feedback: Float = 0.996
    private static let fadeSeconds = 0.010

    /// Mixes one plucked tone per entry into one buffer. Deterministic.
    static func render(_ tones: [Tone], sampleRate: Double) -> [Float] {
        var total = 0
        for tone in tones {
            total = max(total, Int(((tone.offsetSeconds + tone.seconds) * sampleRate).rounded(.up)))
        }
        var mix = [Float](repeating: 0, count: max(0, total))
        for tone in tones {
            let samples = pluck(midi: tone.pitch.midi, seconds: tone.seconds, sampleRate: sampleRate)
            let start = max(0, Int((tone.offsetSeconds * sampleRate).rounded()))
            for (i, value) in samples.enumerated() where start + i < mix.count {
                mix[start + i] += value
            }
        }
        for i in 0..<mix.count { mix[i] = min(1, max(-1, mix[i])) }
        return mix
    }

    private static func pluck(midi: Int, seconds: Double, sampleRate: Double) -> [Float] {
        let count = Int((seconds * sampleRate).rounded())
        guard count > 0 else { return [] }
        let frequency = 440.0 * pow(2.0, Double(midi - 69) / 12.0)
        let length = max(2, Int((sampleRate / frequency).rounded()))
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        var delay = [Float](repeating: 0, count: length)
        for i in 0..<length {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            delay[i] = Float(Double(state % 20001) / 10000.0 - 1.0)
        }
        var out = [Float](repeating: 0, count: count)
        var index = 0
        var maxAbs: Float = 0
        for n in 0..<count {
            let next = (index + 1) % length
            out[n] = delay[index]
            delay[index] = 0.5 * (delay[index] + delay[next]) * feedback
            index = next
            maxAbs = max(maxAbs, abs(out[n]))
        }
        let scale = maxAbs > 0 ? peak / maxAbs : 0
        let fadeCount = min(count, Int((fadeSeconds * sampleRate).rounded()))
        for n in 0..<count {
            var gain = scale
            let fromEnd = count - n
            if fromEnd <= fadeCount {
                gain *= Float(fromEnd - 1) / Float(max(1, fadeCount))
            }
            out[n] *= gain
        }
        return out
    }
}
