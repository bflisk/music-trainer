import Foundation

public struct Note: Hashable, Comparable, Codable, Sendable {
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
        guard let pitchClass = Note.pitchClassNames.firstIndex(of: letter) else { return nil }
        let digits = String(chars[index...])
        guard !digits.isEmpty else { return nil }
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

    public var pitchClassName: String {
        return Note.pitchClassNames[pitchClass]
    }

    public var name: String {
        return pitchClassName + String(octave)
    }

    public func frequency(offsetCents: Double = 0) -> Double {
        let semitones = Double(midi - 69) / 12.0
        return 440.0 * pow(2.0, semitones) * pow(2.0, offsetCents / 1200.0)
    }

    public static func nearest(toFrequency: Double, offsetCents: Double = 0)
        -> (note: Note, cents: Double) {
        let exact = 69.0 + 12.0 * log2(toFrequency / 440.0) - offsetCents / 100.0
        let rounded = exact.rounded()
        return (Note(midi: Int(rounded)), (exact - rounded) * 100.0)
    }

    public static func < (lhs: Note, rhs: Note) -> Bool {
        return lhs.midi < rhs.midi
    }
}
