import Foundation
import MusicCore
import PracticeModel

/// Maps beats to milliseconds. Swing moves the second half of each pair of beats.
public struct RhythmGrid: Equatable, Sendable {
    public let tempo: Double
    public let swingPercent: Double
    public let swingPairBeats: Double
    public let offsetMs: Double

    /// The pair length in beats for the swing unit `eighth`.
    static let eighthPairBeats: Double = 1
    /// The pair length in beats for the swing unit `sixteenth`.
    static let sixteenthPairBeats: Double = 0.5
    /// The tempo of every time base that has no tempo of its own.
    static let fallbackTempo: Double = 60
    /// The swing percent of a straight grid.
    static let straightPercent: Double = 50

    public init(tempo: Double, swingPercent: Double, swingPairBeats: Double, offsetMs: Double) {
        self.tempo = tempo
        self.swingPercent = swingPercent
        self.swingPairBeats = swingPairBeats
        self.offsetMs = offsetMs
    }

    public init(timeBase: TimeBase) {
        switch timeBase {
        case .metered(let tempo, _, _, let options):
            let unit = options.text("swingUnit", TimeBase.meteredOptions)
            self.init(
                tempo: tempo,
                swingPercent: options.number("swingPercent", TimeBase.meteredOptions),
                swingPairBeats: unit == "sixteenth" ? RhythmGrid.sixteenthPairBeats : RhythmGrid.eighthPairBeats,
                offsetMs: options.number("timingOffsetMs", TimeBase.meteredOptions))
        case .clip(let speed, let bpm?, _, _):
            self.init(tempo: bpm * speed, swingPercent: RhythmGrid.straightPercent,
                      swingPairBeats: RhythmGrid.eighthPairBeats, offsetMs: 0)
        default:
            self.init(tempo: RhythmGrid.fallbackTempo, swingPercent: RhythmGrid.straightPercent,
                      swingPairBeats: RhythmGrid.eighthPairBeats, offsetMs: 0)
        }
    }

    public func warped(_ beat: Double) -> Double {
        let w = swingPairBeats
        let r = swingPercent / 100
        let q = beat / w
        let k = q.rounded(.down)
        let p = q - k
        let position: Double
        if p < 0.5 {
            position = p * 2 * r
        } else {
            position = r + (p - 0.5) * 2 * (1 - r)
        }
        return (k + position) * w
    }

    public func timeMs(beat: Double) -> Double {
        guard tempo > 0 else { return offsetMs }
        return warped(beat) * 60000 / tempo + offsetMs
    }

    public func targetTimesMs(_ phrase: Phrase) -> [Double] {
        phrase.notes.map { timeMs(beat: $0.startBeat) }
    }

    public static func lengthBeats(_ phrase: Phrase) -> Double {
        var result = 0.0
        for note in phrase.notes {
            result = max(result, note.startBeat + note.lengthBeats)
        }
        return result
    }
}
