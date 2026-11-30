import Foundation

public enum Naming {
    private static let intervalNames: [String] = [
        "unison", "minor second", "major second", "minor third", "major third",
        "perfect fourth", "tritone", "perfect fifth", "minor sixth", "major sixth",
        "minor seventh", "major seventh"
    ]

    private static let chordTable: [(quality: String, intervals: Set<Int>)] = [
        ("major", [0, 4, 7]),
        ("minor", [0, 3, 7]),
        ("diminished", [0, 3, 6]),
        ("augmented", [0, 4, 8]),
        ("sus2", [0, 2, 7]),
        ("sus4", [0, 5, 7]),
        ("dominant 7", [0, 4, 7, 10]),
        ("major 7", [0, 4, 7, 11]),
        ("minor 7", [0, 3, 7, 10])
    ]

    public static func describe(_ notes: [Note], centsOffset: Double? = nil) -> Detection {
        // Sort low to high and remove duplicate MIDI numbers.
        var sorted: [Note] = []
        for note in notes.sorted() {
            if let last = sorted.last, last.midi == note.midi { continue }
            sorted.append(note)
        }
        guard let bass = sorted.first else {
            return Detection(notes: [], kind: .note, name: "\u{2014}", centsOffset: centsOffset)
        }

        // Distinct pitch classes, in order of first appearance from the bass upward.
        var classes: [Int] = []
        for note in sorted {
            if !classes.contains(note.pitchClass) { classes.append(note.pitchClass) }
        }

        if classes.count == 1 {
            return Detection(notes: sorted, kind: .note, name: bass.pitchClassName,
                             centsOffset: centsOffset)
        }

        if classes.count == 2 {
            let other = classes[1]
            let distance = ((other - bass.pitchClass) % 12 + 12) % 12
            let name: String
            if sorted.count >= 3 && distance == 7 {
                name = bass.pitchClassName + "5"
            } else {
                name = bass.pitchClassName + " + " + intervalNames[distance]
            }
            return Detection(notes: sorted, kind: .interval, name: name,
                             centsOffset: centsOffset)
        }

        // Three or more pitch classes: chord.
        let played = Set(classes)
        // Candidate roots: the bass first, then the other pitch classes in order.
        let roots = classes
        var found: (root: Int, quality: String)? = nil

        // Pass 1: the bass as root, table in order.
        for entry in chordTable {
            if intervalSet(played, root: bass.pitchClass) == entry.intervals {
                found = (bass.pitchClass, entry.quality)
                break
            }
        }
        // Pass 2: other roots. The earlier table entry wins.
        if found == nil {
            for entry in chordTable {
                for root in roots where root != bass.pitchClass {
                    if intervalSet(played, root: root) == entry.intervals {
                        found = (root, entry.quality)
                        break
                    }
                }
                if found != nil { break }
            }
        }

        guard let match = found else {
            return Detection(notes: sorted, kind: .chord, name: "unknown",
                             centsOffset: centsOffset)
        }
        var name = Note.pitchClassNames[match.root] + " " + match.quality
        if match.root != bass.pitchClass {
            name += " / " + bass.pitchClassName
        }
        return Detection(notes: sorted, kind: .chord, name: name, centsOffset: centsOffset)
    }

    private static func intervalSet(_ played: Set<Int>, root: Int) -> Set<Int> {
        var result = Set<Int>()
        for pc in played {
            result.insert(((pc - root) % 12 + 12) % 12)
        }
        return result
    }
}
