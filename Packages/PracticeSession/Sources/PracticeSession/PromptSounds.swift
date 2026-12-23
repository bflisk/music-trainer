import Foundation
import MusicCore
import PracticeModel
import PracticeEngine

public enum PromptSounds {
    /// The tones that the prompt plays before the window, offsets from the start of the attempt. [] for no sound.
    public static func tones(plan: AttemptPlan, prompt: any Prompt, settings: RunSettings, defaults: SessionDefaults) -> [Tone] {
        let kind = type(of: prompt).kind
        let values = prompt.settings
        switch kind {
        case IntervalPrompt.kind:
            guard values.bool("referenceTone", IntervalPrompt.descriptors), let reference = plan.referencePitch else { return [] }
            return [Tone(pitch: reference, offsetSeconds: 0, seconds: settings.referenceToneSeconds)]
        case ChordPrompt.kind:
            guard values.bool("audible", ChordPrompt.descriptors), case .free = plan.timeBase,
                  case .chord(let chord) = plan.target else { return [] }
            let pitches = voicing(chord)
            let arpeggio = values.text("playback", ChordPrompt.descriptors) == "arpeggio"
            return pitches.enumerated().map { index, pitch in
                let offset = arpeggio ? Double(index) * defaults.arpeggioStepSeconds : 0
                return Tone(pitch: pitch, offsetSeconds: offset, seconds: settings.chordPromptSeconds - offset)
            }
        case NotationPrompt.kind:
            let disclosure = values.text("disclosure", NotationPrompt.descriptors)
            guard disclosure == "heard" || disclosure == "both", case .phrase(let phrase) = plan.target else { return [] }
            let plays = values.integer("maxPlays", NotationPrompt.descriptors)
            let grid = RhythmGrid(timeBase: plan.timeBase)
            var result: [Tone] = []
            for copy in 0..<max(0, plays) {
                let copyStart = Double(copy) * plan.listenSeconds
                for note in phrase.notes {
                    let start = grid.timeMs(beat: note.startBeat) / 1000
                    let length = grid.tempo > 0 ? note.lengthBeats * 60 / grid.tempo : 0
                    result.append(Tone(pitch: note.pitch, offsetSeconds: copyStart + start, seconds: length))
                }
            }
            return result
        default:
            return []
        }
    }

    /// The voicing: the root at MIDI 48 + root, then each next pitch class at the first MIDI note above the previous one.
    /// An inverted chord starts with its bass pitch class, because `Chord.pitchClasses` is rotated.
    public static func voicing(_ chord: Chord) -> [Pitch] {
        var result: [Pitch] = []
        for pitchClass in chord.pitchClasses {
            if let previous = result.last {
                var midi = previous.midi + 1
                while ((midi % 12) + 12) % 12 != pitchClass { midi += 1 }
                result.append(Pitch(midi: midi))
            } else {
                result.append(Pitch(midi: 48 + pitchClass))
            }
        }
        return result
    }
}
