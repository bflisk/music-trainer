import Foundation
import PracticeEngine

/// The metronome click: a short decaying sine.
enum ClickSound {
    static func samples(_ kind: CueKind, sampleRate: Double) -> [Float] {
        let frequency: Double = kind == .accent ? 1500 : 1000
        let seconds = 0.020
        let count = Int((seconds * sampleRate).rounded())
        guard count > 0 else { return [] }
        // The envelope falls to about 1/1000 at the end.
        let rate = log(1000.0) / seconds
        return (0..<count).map { n in
            let t = Double(n) / sampleRate
            return Float(0.5 * sin(2 * Double.pi * frequency * t) * exp(-rate * t))
        }
    }
}
