import Foundation

public struct Chord: Hashable, Codable, Sendable {
    public let root: Int             // pitch class 0...11
    public let quality: ChordQuality
    public let inversion: Int        // 0 = root position. Taken modulo the number of intervals.

    public init(root: Int, quality: ChordQuality, inversion: Int) {
        self.root = root
        self.quality = quality
        self.inversion = inversion
    }

    public var inversionCount: Int {
        return quality.intervals.count
    }

    /// Chord tones as pitch classes, rotated so that tone number `inversion` is first.
    public var pitchClasses: [Int] {
        let count = quality.intervals.count
        guard count > 0 else { return [] }
        let tones = quality.intervals.map { (((root + $0) % 12) + 12) % 12 }
        let shift = ((inversion % count) + count) % count
        return Array(tones[shift...] + tones[..<shift])
    }

    public var symbol: String {
        let rootName = Pitch.pitchClassNames[((root % 12) + 12) % 12]
        var result = rootName + quality.name
        if let bass = pitchClasses.first, !pitchClasses.isEmpty, bassIsInverted {
            result += "/" + Pitch.pitchClassNames[bass]
        }
        return result
    }

    public func transposed(by semitones: Int) -> Chord {
        let newRoot = (((root + semitones) % 12) + 12) % 12
        return Chord(root: newRoot, quality: quality, inversion: inversion)
    }

    private var bassIsInverted: Bool {
        let count = quality.intervals.count
        guard count > 0 else { return false }
        return ((inversion % count) + count) % count != 0
    }
}

public enum ChordMatcher {
    /// Every quality in `among` that, at some root, has exactly the pitch classes in `sounding`.
    /// The order of the result follows `among`.
    public static func matches(sounding: Set<Int>, among: [ChordQuality]) -> [ChordQuality] {
        guard !sounding.isEmpty else { return [] }
        return among.filter { quality in
            let intervalSet = quality.pitchClassSet
            for root in 0..<12 {
                let shifted = Set(intervalSet.map { ($0 + root) % 12 })
                if shifted == sounding { return true }
            }
            return false
        }
    }
}
