import Foundation
import MusicCore

public struct PhraseNote: Hashable, Codable, Sendable {
    public let pitch: Pitch
    public let startBeat: Double
    public let lengthBeats: Double
    public let position: FretPosition?
    public let pinned: Bool

    public init(pitch: Pitch, startBeat: Double, lengthBeats: Double, position: FretPosition?, pinned: Bool) {
        self.pitch = pitch
        self.startBeat = startBeat
        self.lengthBeats = lengthBeats
        self.position = position
        self.pinned = pinned
    }
}

public struct Phrase: Hashable, Codable, Sendable {
    public let notes: [PhraseNote]

    public init(notes: [PhraseNote]) {
        self.notes = notes
    }

    public static let maximumNotes: Int = 64

    /// Shifts every pitch. Erases each position that is not pinned. Returns nil if a pitch leaves `range`.
    public func transposed(by semitones: Int, in range: PitchRange) -> Phrase? {
        var result: [PhraseNote] = []
        for note in notes {
            let shifted = note.pitch.transposed(by: semitones)
            guard range.contains(shifted) else { return nil }
            result.append(PhraseNote(
                pitch: shifted,
                startBeat: note.startBeat,
                lengthBeats: note.lengthBeats,
                position: note.pinned ? note.position : nil,
                pinned: note.pinned
            ))
        }
        return Phrase(notes: result)
    }
}

public enum MediaSourceKind: String, Codable, Sendable {
    case localFile, recordedTake, youTube
}

public struct MediaRef: Hashable, Codable, Sendable {
    public let id: UUID
    public let source: MediaSourceKind
    public let displayName: String
    public let durationSeconds: Double
    public let youTubeID: String?

    public init(id: UUID, source: MediaSourceKind, displayName: String, durationSeconds: Double, youTubeID: String?) {
        self.id = id
        self.source = source
        self.displayName = displayName
        self.durationSeconds = durationSeconds
        self.youTubeID = youTubeID
    }
}

public struct ClipTarget: Hashable, Codable, Sendable {
    public let media: MediaRef
    public let start: Double
    public let end: Double

    public init(media: MediaRef, start: Double, end: Double) {
        self.media = media
        self.start = start
        self.end = end
    }
}

public enum Target: Hashable, Codable, Sendable {
    case note(pitchClass: Int, octave: Int?)          // nil octave = any octave in the register range
    case interval(semitones: Int, ascending: Bool)
    case phrase(Phrase)
    case chord(Chord)
    case clip(ClipTarget)

    public var answerLabel: String {
        switch self {
        case .note(let pitchClass, _):
            return Pitch.pitchClassNames[((pitchClass % 12) + 12) % 12]
        case .interval(let semitones, _):
            if let row = BuiltInCatalogs.intervals.rows.first(where: { $0.semitones == semitones }) {
                return row.name
            }
            return String(semitones)
        case .phrase:
            return ""
        case .chord(let chord):
            let name = chord.quality.name
            return name.isEmpty ? "maj" : name
        case .clip(let clip):
            return clip.media.displayName
        }
    }

    public var isSingleNote: Bool {
        switch self {
        case .note, .interval, .phrase:
            return true
        case .chord, .clip:
            return false
        }
    }

    public var isClip: Bool {
        if case .clip = self { return true }
        return false
    }
}
