import Foundation

public enum TestItemKind: Equatable, Sendable {
    case single(Note)
    case poly([Note])                    // dyad or chord, low to high
    case speedRun([Note], bpm: Int)
}

public struct TestItem: Equatable, Sendable {
    public var testNumber: Int           // 1...4
    public var prompt: String
    public var kind: TestItemKind
    public var stringIndex: Int?         // test 1 only, 0 = low E

    public init(testNumber: Int, prompt: String, kind: TestItemKind, stringIndex: Int? = nil) {
        self.testNumber = testNumber
        self.prompt = prompt
        self.kind = kind
        self.stringIndex = stringIndex
    }
}

public enum TestList {
    public static let items: [TestItem] =
        test1Items() + test2Items() + test3Items() + test4Items()

    private static let stringNames = ["Low E", "A", "D", "G", "B", "High E"]
    private static let openMidi = [40, 45, 50, 55, 59, 64]
    private static let frets = [0, 5, 12]

    private static let lowRunMidi = [43, 45, 47, 48, 50, 52, 54, 55, 54, 52, 50, 48, 47, 45, 43]
    private static let highRunOffset = 24

    private static func test1Items() -> [TestItem] {
        var items: [TestItem] = []
        for stringIndex in 0..<stringNames.count {
            for fret in frets {
                let note = Note(midi: openMidi[stringIndex] + fret)
                let prompt = "\(stringNames[stringIndex]) string, fret \(fret) (\(note.name))"
                for _ in 0..<3 {
                    items.append(TestItem(testNumber: 1, prompt: prompt,
                                          kind: .single(note), stringIndex: stringIndex))
                }
            }
        }
        return items
    }

    private static func test2Items() -> [TestItem] {
        let runs: [(String, [Int])] = [
            ("low", lowRunMidi),
            ("high", lowRunMidi.map { $0 + highRunOffset }),
        ]
        var items: [TestItem] = []
        for (label, midis) in runs {
            let notes = midis.map { Note(midi: $0) }
            for bpm in [120, 150, 180] {
                let prompt = "G major, \(label), sixteenth notes, \(bpm) bpm"
                items.append(TestItem(testNumber: 2, prompt: prompt,
                                      kind: .speedRun(notes, bpm: bpm)))
            }
        }
        return items
    }

    private static func test3Items() -> [TestItem] {
        let rootsMidi = [45, 55, 64]                 // A2, G3, E4
        let intervals: [(String, Int)] = [
            ("major third", 4),
            ("perfect fifth", 7),
            ("octave", 12),
        ]
        var items: [TestItem] = []
        for root in rootsMidi {
            for (label, semitones) in intervals {
                let low = Note(midi: root)
                let high = Note(midi: root + semitones)
                let prompt = "\(low.name) + \(high.name) (\(label))"
                items.append(TestItem(testNumber: 3, prompt: prompt,
                                      kind: .poly([low, high])))
            }
        }
        return items
    }

    private static func test4Items() -> [TestItem] {
        let chords: [(String, [Int])] = [
            ("E major, open", [40, 47, 52, 56, 59, 64]),
            ("A major, open", [45, 52, 57, 61, 64]),
            ("D major, open", [50, 57, 62, 66]),
            ("G major, open", [43, 47, 50, 55, 59, 67]),
            ("C major, open", [48, 52, 55, 60, 64]),
            ("A minor, open", [45, 52, 57, 60, 64]),
            ("E minor, open", [40, 47, 52, 55, 59, 64]),
            ("D minor, open", [50, 57, 62, 65]),
            ("F major, barre fret 1", [41, 48, 53, 57, 60, 65]),
            ("B minor, barre fret 2", [47, 54, 59, 62, 66]),
        ]
        var items: [TestItem] = []
        for (prompt, midis) in chords {
            let notes = midis.map { Note(midi: $0) }
            items.append(TestItem(testNumber: 4, prompt: prompt, kind: .poly(notes)))
        }
        return items
    }
}
