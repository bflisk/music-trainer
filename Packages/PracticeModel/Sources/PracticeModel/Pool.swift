import Foundation
import MusicCore

public struct PoolItem: Hashable, Sendable {
    public let id: String                 // "<source index>/<transposition index>/<inversion>"
    public let target: Target
    public let sourceIndex: Int

    public init(id: String, target: Target, sourceIndex: Int) {
        self.id = id
        self.target = target
        self.sourceIndex = sourceIndex
    }
}

public struct SkippedKey: Equatable, Sendable {
    public let sourceIndex: Int
    public let semitones: Int

    public init(sourceIndex: Int, semitones: Int) {
        self.sourceIndex = sourceIndex
        self.semitones = semitones
    }
}

public struct PoolExpansion: Equatable, Sendable {
    public let items: [PoolItem]
    public let skipped: [SkippedKey]

    public init(items: [PoolItem], skipped: [SkippedKey]) {
        self.items = items
        self.skipped = skipped
    }

    /// Distinct answer labels, in order of first appearance.
    public var labels: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in items {
            let label = item.target.answerLabel
            if seen.insert(label).inserted {
                result.append(label)
            }
        }
        return result
    }
}

public struct Pool: Equatable, Hashable, Codable, Sendable {
    public let targets: [Target]
    public let transposition: [Int]       // semitone offsets in order. Empty = no transposition.
    public let inversions: Bool           // expand each chord into all its inversions

    public init(targets: [Target], transposition: [Int], inversions: Bool) {
        self.targets = targets
        self.transposition = transposition
        self.inversions = inversions
    }

    public static let allTwelveKeys: [Int] = Array(0...11)
    public static let circleOfFourths: [Int] = [0, 5, 10, 3, 8, 1, 6, 11, 4, 9, 2, 7]

    private static let octaveSemitones = 12

    public func expanded(for instrument: Instrument) -> PoolExpansion {
        let keys: [Int] = transposition.isEmpty ? [0] : transposition
        let range = instrument.range
        var items: [PoolItem] = []
        var skipped: [SkippedKey] = []

        for (sourceIndex, target) in targets.enumerated() {
            switch target {
            case .interval, .clip:
                items.append(PoolItem(id: "\(sourceIndex)/0/0", target: target, sourceIndex: sourceIndex))

            case .note(let pitchClass, let octave):
                for (keyIndex, semitones) in keys.enumerated() {
                    guard let octave = octave else {
                        let shifted = (((pitchClass + semitones) % 12) + 12) % 12
                        items.append(PoolItem(
                            id: "\(sourceIndex)/\(keyIndex)/0",
                            target: .note(pitchClass: shifted, octave: nil),
                            sourceIndex: sourceIndex
                        ))
                        continue
                    }
                    let candidates = [semitones, semitones + Pool.octaveSemitones, semitones - Pool.octaveSemitones]
                    var fittedMidi: Int? = nil
                    for candidate in candidates {
                        let midi = (octave + 1) * Pool.octaveSemitones + pitchClass + candidate
                        if range.contains(Pitch(midi: midi)) {
                            fittedMidi = midi
                            break
                        }
                    }
                    if let midi = fittedMidi {
                        let newPitchClass = ((midi % Pool.octaveSemitones) + Pool.octaveSemitones) % Pool.octaveSemitones
                        let newOctave = (midi - newPitchClass) / Pool.octaveSemitones - 1
                        items.append(PoolItem(
                            id: "\(sourceIndex)/\(keyIndex)/0",
                            target: .note(pitchClass: newPitchClass, octave: newOctave),
                            sourceIndex: sourceIndex
                        ))
                    } else {
                        skipped.append(SkippedKey(sourceIndex: sourceIndex, semitones: semitones))
                    }
                }

            case .chord(let chord):
                for (keyIndex, semitones) in keys.enumerated() {
                    let moved = chord.transposed(by: semitones)
                    if inversions {
                        for inversion in 0..<moved.inversionCount {
                            let shaped = Chord(root: moved.root, quality: moved.quality, inversion: inversion)
                            items.append(PoolItem(
                                id: "\(sourceIndex)/\(keyIndex)/\(inversion)",
                                target: .chord(shaped),
                                sourceIndex: sourceIndex
                            ))
                        }
                    } else {
                        items.append(PoolItem(
                            id: "\(sourceIndex)/\(keyIndex)/0",
                            target: .chord(moved),
                            sourceIndex: sourceIndex
                        ))
                    }
                }

            case .phrase(let phrase):
                for (keyIndex, semitones) in keys.enumerated() {
                    let candidates = [semitones, semitones + Pool.octaveSemitones, semitones - Pool.octaveSemitones]
                    var fitted: Phrase? = nil
                    for candidate in candidates {
                        if let result = phrase.transposed(by: candidate, in: range) {
                            fitted = result
                            break
                        }
                    }
                    if let fitted = fitted {
                        items.append(PoolItem(
                            id: "\(sourceIndex)/\(keyIndex)/0",
                            target: .phrase(fitted),
                            sourceIndex: sourceIndex
                        ))
                    } else {
                        skipped.append(SkippedKey(sourceIndex: sourceIndex, semitones: semitones))
                    }
                }
            }
        }
        return PoolExpansion(items: items, skipped: skipped)
    }
}
