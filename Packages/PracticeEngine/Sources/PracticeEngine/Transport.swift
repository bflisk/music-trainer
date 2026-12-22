import Foundation
import MusicCore
import PracticeModel

public enum CueKind: String, Sendable { case accent, normal }

public struct Cue: Equatable, Sendable {
    public let timeMs: Double
    public let kind: CueKind

    public init(timeMs: Double, kind: CueKind) {
        self.timeMs = timeMs
        self.kind = kind
    }
}

/// Pure functions that compute segment lengths and click times.
public enum Transport {
    /// The most cues that one call makes. It bounds every cue loop.
    static let maximumCues = 100_000

    // MARK: Prompt setting readers

    private static func descriptors(of prompt: any Prompt) -> [SettingDescriptor] {
        type(of: prompt).descriptors
    }

    private static func hasSetting(_ key: String, _ prompt: any Prompt) -> Bool {
        descriptors(of: prompt).contains(where: { $0.key == key })
    }

    private static func promptInteger(_ key: String, _ prompt: any Prompt) -> Int? {
        guard hasSetting(key, prompt) else { return nil }
        return prompt.settings.integer(key, descriptors(of: prompt))
    }

    private static func promptBool(_ key: String, _ prompt: any Prompt) -> Bool {
        guard hasSetting(key, prompt) else { return false }
        return prompt.settings.bool(key, descriptors(of: prompt))
    }

    private static func promptText(_ key: String, _ prompt: any Prompt) -> String? {
        guard hasSetting(key, prompt) else { return nil }
        return prompt.settings.text(key, descriptors(of: prompt))
    }

    // MARK: Lengths

    public static func barSeconds(_ timeBase: TimeBase) -> Double {
        guard case .metered(let tempo, let beatsPerBar, _, _) = timeBase, tempo > 0, tempo.isFinite, beatsPerBar > 0 else { return 0 }
        return Double(beatsPerBar) * 60 / tempo
    }

    public static func countInSeconds(_ timeBase: TimeBase) -> Double {
        switch timeBase {
        case .metered(_, _, _, let options):
            let bars = options.integer("countInBars", TimeBase.meteredOptions)
            return Double(bars) * barSeconds(timeBase)
        case .clip(_, _, _, let countInSeconds):
            return countInSeconds
        case .free:
            return 0
        }
    }

    public static func restSeconds(_ timeBase: TimeBase, poolCount: Int) -> Double {
        switch timeBase {
        case .metered(let tempo, _, _, let options):
            let restBeats = options.integer("restBeats", TimeBase.meteredOptions)
            if restBeats < 0 {
                return poolCount > 1 ? barSeconds(timeBase) : 0
            }
            guard tempo > 0, tempo.isFinite else { return 0 }
            return Double(restBeats) * 60 / tempo
        case .free(_, let pauseSeconds, _):
            return pauseSeconds
        case .clip:
            return 0
        }
    }

    public static func listenSeconds(target: Target, timeBase: TimeBase, prompt: any Prompt) -> Double {
        switch timeBase {
        case .free(let timeoutSeconds, _, _):
            return max(0, timeoutSeconds)
        case .clip(let speed, _, _, _):
            guard case .clip(let clip) = target, speed > 0 else { return 0 }
            return max(0, (clip.end - clip.start) / speed)
        case .metered(_, let beatsPerBar, _, _):
            var bars = 1
            switch target {
            case .phrase(let phrase):
                if beatsPerBar > 0 {
                    let raw = (RhythmGrid.lengthBeats(phrase) / Double(beatsPerBar)).rounded(.up)
                    bars = raw.isNaN ? 1 : Int(min(max(raw, 1), Double(maximumCues)))
                }
            case .chord:
                if let perChord = promptInteger("barsPerChord", prompt) { bars = perChord }
            default:
                break
            }
            return Double(bars) * barSeconds(timeBase)
        }
    }

    public static func promptSeconds(target: Target, timeBase: TimeBase, prompt: any Prompt, settings: RunSettings) -> Double {
        if case .phrase = target, let disclosure = promptText("disclosure", prompt),
           disclosure == "heard" || disclosure == "both" {
            let plays = promptInteger("maxPlays", prompt) ?? 1
            return Double(plays) * listenSeconds(target: target, timeBase: timeBase, prompt: prompt)
                + barSeconds(timeBase)
        }
        if promptBool("referenceTone", prompt) {
            return settings.referenceToneSeconds
        }
        if case .chord = target, case .free = timeBase, promptBool("audible", prompt) {
            return settings.chordPromptSeconds
        }
        return 0
    }

    // MARK: Cues

    private static func clickKind(beatInBar: Int, pattern: [Character]) -> CueKind? {
        if pattern.isEmpty { return beatInBar == 0 ? .accent : .normal }
        let c = pattern[beatInBar % pattern.count]
        if c == "A" { return .accent }
        if c == "x" { return .normal }
        return nil
    }

    public static func countInCues(_ timeBase: TimeBase) -> [Cue] {
        guard case .metered(let tempo, let beatsPerBar, _, let options) = timeBase,
              tempo > 0, tempo.isFinite, beatsPerBar > 0 else { return [] }
        let bars = options.integer("countInBars", TimeBase.meteredOptions)
        let pattern = Array(options.text("clickPattern", TimeBase.meteredOptions))
        let product = max(0, bars).multipliedReportingOverflow(by: beatsPerBar)
        let total = product.overflow ? maximumCues : min(product.partialValue, maximumCues)
        var cues: [Cue] = []
        for beat in 0..<total {
            if let kind = clickKind(beatInBar: beat % beatsPerBar, pattern: pattern) {
                cues.append(Cue(timeMs: Double(beat) * 60000 / tempo, kind: kind))
            }
        }
        return cues
    }

    public static func attemptCues(seconds: Double, timeBase: TimeBase, clip: ClipTarget?) -> [Cue] {
        guard seconds.isFinite, seconds > 0 else { return [] }
        switch timeBase {
        case .metered(let tempo, let beatsPerBar, _, let options):
            guard tempo > 0, tempo.isFinite, beatsPerBar > 0 else { return [] }
            let pattern = Array(options.text("clickPattern", TimeBase.meteredOptions))
            let gapStart = options.integer("gapStartBar", TimeBase.meteredOptions)
            let gapBars = options.integer("gapBars", TimeBase.meteredOptions)
            var cues: [Cue] = []
            var beat = 0
            while beat < maximumCues {
                let timeMs = Double(beat) * 60000 / tempo
                if timeMs / 1000 >= seconds { break }
                let bar = beat / beatsPerBar + 1
                let inGap = gapStart > 0 && bar >= gapStart && bar < gapStart + gapBars
                if !inGap, let kind = clickKind(beatInBar: beat % beatsPerBar, pattern: pattern) {
                    cues.append(Cue(timeMs: timeMs, kind: kind))
                }
                beat += 1
            }
            return cues
        case .clip(let speed, let bpm, let offset, _):
            guard let bpm = bpm, bpm > 0, bpm.isFinite, speed > 0, speed.isFinite,
                  let clip = clip, clip.start.isFinite, clip.end.isFinite, offset.isFinite,
                  clip.end > clip.start else { return [] }
            let period = 60 / bpm
            let first = ((clip.start - offset) / period).rounded(.up)
            guard abs(first) <= Double(maximumCues) else { return [] }
            var k = Int(first)
            var cues: [Cue] = []
            var count = 0
            while count < maximumCues {
                let t = offset + Double(k) * period
                if t >= clip.end { break }
                if t >= clip.start {
                    cues.append(Cue(timeMs: (t - clip.start) / speed * 1000, kind: .normal))
                }
                k += 1
                count += 1
            }
            return cues
        case .free:
            return []
        }
    }
}
