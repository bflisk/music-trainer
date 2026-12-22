import Foundation

public enum BuiltInCatalogs {
    public static let chordQualities = Catalog<ChordQuality>(rows: [
        ChordQuality(id: "maj", name: "", intervals: [0, 4, 7], family: .triad, isCustom: false),
        ChordQuality(id: "min", name: "m", intervals: [0, 3, 7], family: .triad, isCustom: false),
        ChordQuality(id: "dim", name: "dim", intervals: [0, 3, 6], family: .triad, isCustom: false),
        ChordQuality(id: "aug", name: "aug", intervals: [0, 4, 8], family: .triad, isCustom: false),
        ChordQuality(id: "sus2", name: "sus2", intervals: [0, 2, 7], family: .suspended, isCustom: false),
        ChordQuality(id: "sus4", name: "sus4", intervals: [0, 5, 7], family: .suspended, isCustom: false),
        ChordQuality(id: "6", name: "6", intervals: [0, 4, 7, 9], family: .sixth, isCustom: false),
        ChordQuality(id: "m6", name: "m6", intervals: [0, 3, 7, 9], family: .sixth, isCustom: false),
        ChordQuality(id: "6/9", name: "6/9", intervals: [0, 4, 7, 9, 14], family: .sixth, isCustom: false),
        ChordQuality(id: "maj7", name: "maj7", intervals: [0, 4, 7, 11], family: .seventh, isCustom: false),
        ChordQuality(id: "7", name: "7", intervals: [0, 4, 7, 10], family: .seventh, isCustom: false),
        ChordQuality(id: "m7", name: "m7", intervals: [0, 3, 7, 10], family: .seventh, isCustom: false),
        ChordQuality(id: "m7b5", name: "m7b5", intervals: [0, 3, 6, 10], family: .seventh, isCustom: false),
        ChordQuality(id: "dim7", name: "dim7", intervals: [0, 3, 6, 9], family: .seventh, isCustom: false),
        ChordQuality(id: "mMaj7", name: "mMaj7", intervals: [0, 3, 7, 11], family: .seventh, isCustom: false),
        ChordQuality(id: "9", name: "9", intervals: [0, 4, 7, 10, 14], family: .extended, isCustom: false),
        ChordQuality(id: "maj9", name: "maj9", intervals: [0, 4, 7, 11, 14], family: .extended, isCustom: false),
        ChordQuality(id: "m9", name: "m9", intervals: [0, 3, 7, 10, 14], family: .extended, isCustom: false),
    ])

    public static let intervals = Catalog<IntervalQuality>(rows: [
        IntervalQuality(id: "m2", name: "m2", semitones: 1),
        IntervalQuality(id: "M2", name: "M2", semitones: 2),
        IntervalQuality(id: "m3", name: "m3", semitones: 3),
        IntervalQuality(id: "M3", name: "M3", semitones: 4),
        IntervalQuality(id: "P4", name: "P4", semitones: 5),
        IntervalQuality(id: "TT", name: "TT", semitones: 6),
        IntervalQuality(id: "P5", name: "P5", semitones: 7),
        IntervalQuality(id: "m6", name: "m6", semitones: 8),
        IntervalQuality(id: "M6", name: "M6", semitones: 9),
        IntervalQuality(id: "m7", name: "m7", semitones: 10),
        IntervalQuality(id: "M7", name: "M7", semitones: 11),
        IntervalQuality(id: "P8", name: "P8", semitones: 12),
    ])

    public static let scales = Catalog<ScaleQuality>(rows: [
        ScaleQuality(id: "ionian", name: "ionian", intervals: [0, 2, 4, 5, 7, 9, 11]),
        ScaleQuality(id: "dorian", name: "dorian", intervals: [0, 2, 3, 5, 7, 9, 10]),
        ScaleQuality(id: "phrygian", name: "phrygian", intervals: [0, 1, 3, 5, 7, 8, 10]),
        ScaleQuality(id: "lydian", name: "lydian", intervals: [0, 2, 4, 6, 7, 9, 11]),
        ScaleQuality(id: "mixolydian", name: "mixolydian", intervals: [0, 2, 4, 5, 7, 9, 10]),
        ScaleQuality(id: "aeolian", name: "aeolian", intervals: [0, 2, 3, 5, 7, 8, 10]),
        ScaleQuality(id: "locrian", name: "locrian", intervals: [0, 1, 3, 5, 6, 8, 10]),
        ScaleQuality(id: "majorPentatonic", name: "majorPentatonic", intervals: [0, 2, 4, 7, 9]),
        ScaleQuality(id: "minorPentatonic", name: "minorPentatonic", intervals: [0, 3, 5, 7, 10]),
        ScaleQuality(id: "blues", name: "blues", intervals: [0, 3, 5, 6, 7, 10]),
    ])
}
