import Foundation

public struct FretPosition: Hashable, Codable, Sendable {
    public let string: Int
    public let fret: Int

    public init(string: Int, fret: Int) {
        self.string = string
        self.fret = fret
    }
}

public struct Instrument: Equatable, Codable, Sendable {
    public let name: String
    public let openStrings: [Pitch]
    public let fretCount: Int
    public let transposeSemitones: Int
    public let referenceHz: Double

    public init(name: String, openStrings: [Pitch], fretCount: Int, transposeSemitones: Int, referenceHz: Double) {
        self.name = name
        self.openStrings = openStrings
        self.fretCount = fretCount
        self.transposeSemitones = transposeSemitones
        self.referenceHz = referenceHz
    }

    public var soundingOpenStrings: [Pitch] {
        return openStrings.map { $0.transposed(by: transposeSemitones) }
    }

    public var range: PitchRange {
        let sounding = soundingOpenStrings
        guard let lowest = sounding.min(), let highest = sounding.max() else {
            return PitchRange(low: Pitch(midi: 0), high: Pitch(midi: 0))
        }
        return PitchRange(low: lowest, high: highest.transposed(by: fretCount))
    }

    public func positions(for pitch: Pitch) -> [FretPosition] {
        var result: [FretPosition] = []
        for (index, open) in soundingOpenStrings.enumerated() {
            let fret = pitch.midi - open.midi
            if fret >= 0 && fret <= fretCount {
                result.append(FretPosition(string: index, fret: fret))
            }
        }
        return result
    }

    public static let guitar6 = Instrument(
        name: "Guitar",
        openStrings: [40, 45, 50, 55, 59, 64].map { Pitch(midi: $0) },
        fretCount: 24,
        transposeSemitones: 0,
        referenceHz: 440
    )
}
