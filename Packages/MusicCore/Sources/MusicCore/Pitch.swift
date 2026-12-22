import Foundation

public struct Pitch: Hashable, Comparable, Codable, Sendable {
    public let midi: Int

    public static let pitchClassNames: [String] =
        ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

    public init(midi: Int) {
        self.midi = midi
    }

    /// Accepts sharps only, for example "E2", "G#3", "C4". Returns nil for anything else.
    public init?(name: String) {
        let chars = Array(name)
        guard chars.count >= 2 else { return nil }
        var letter = String(chars[0])
        var index = 1
        if chars[1] == "#" {
            letter += "#"
            index = 2
        }
        guard let pitchClass = Pitch.pitchClassNames.firstIndex(of: letter) else { return nil }
        guard index < chars.count else { return nil }
        let digits = String(chars[index...])
        for c in digits {
            guard c >= "0" && c <= "9" else { return nil }
        }
        guard let octave = Int(digits) else { return nil }
        self.midi = (octave + 1) * 12 + pitchClass
    }

    public var pitchClass: Int {
        return ((midi % 12) + 12) % 12
    }

    public var octave: Int {
        return (midi - pitchClass) / 12 - 1
    }

    public var name: String {
        return Pitch.pitchClassNames[pitchClass] + String(octave)
    }

    public func transposed(by semitones: Int) -> Pitch {
        return Pitch(midi: midi + semitones)
    }

    public static func < (lhs: Pitch, rhs: Pitch) -> Bool {
        return lhs.midi < rhs.midi
    }
}

public struct PitchRange: Equatable, Codable, Sendable {
    public let low: Pitch
    public let high: Pitch

    public init(low: Pitch, high: Pitch) {
        self.low = low
        self.high = high
    }

    public func contains(_ pitch: Pitch) -> Bool {
        return pitch >= low && pitch <= high
    }
}
