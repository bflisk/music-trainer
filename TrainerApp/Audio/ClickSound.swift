import Foundation
import PracticeEngine

/// The metronome click: a short decaying sine.
enum ClickSound {
    static let normalHz: Double = 1000
    static let accentHz: Double = 1500
    static let seconds: Double = 0.020
    static let peak: Double = 0.5
    /// The envelope falls to 1/decayRatio at the end of the click.
    static let decayRatio: Double = 1000

    static func samples(_ kind: CueKind, sampleRate: Double) -> [Float] {
        let frequency: Double = kind == .accent ? accentHz : normalHz
        let count = Int((seconds * sampleRate).rounded())
        guard count > 0 else { return [] }
        let rate = log(decayRatio) / seconds
        return (0..<count).map { n in
            let t = Double(n) / sampleRate
            return Float(peak * sin(2 * Double.pi * frequency * t) * exp(-rate * t))
        }
    }
}
