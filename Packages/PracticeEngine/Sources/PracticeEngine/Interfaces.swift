import Foundation
import MusicCore
import PracticeModel

/// Time source of a run, in seconds. It never goes back.
public protocol RunClock: AnyObject { var now: Double { get } }

public final class ManualClock: RunClock {
    public private(set) var now: Double

    public init(now: Double = 0) {
        self.now = now
    }

    /// A negative value changes nothing.
    public func advance(_ seconds: Double) {
        if seconds > 0 { now += seconds }
    }
}

public protocol AudioRoute { var headphones: Bool { get } }

public struct FixedRoute: AudioRoute {
    public let headphones: Bool
    public init(headphones: Bool) {
        self.headphones = headphones
    }
}

public protocol MediaSource { var capabilities: Set<MediaCapability> { get } }

public protocol MediaLibrary { func resolve(_ ref: MediaRef) -> (any MediaSource)? }

public protocol PitchDetecting: AnyObject {
    /// Time zero of onsetMs.
    func start()
    func stop() -> [PlayedNote]
}

public struct RunSettings: Equatable, Sendable {
    public var moreLaps: Int                 // 2
    public var moreSeconds: Double           // 60
    public var guardMs: Double               // 200. The host ignores onsets before it. 0 on headphones.
    public var resumeLimitSeconds: Double    // 1800
    public var referenceToneSeconds: Double  // 1
    public var chordPromptSeconds: Double    // 2
    public var earlyListenMs: Double         // 150. The host opens the mic this long before time zero.
    public var gapMinimumNotes: Int          // 8

    public init(moreLaps: Int, moreSeconds: Double, guardMs: Double, resumeLimitSeconds: Double,
                referenceToneSeconds: Double, chordPromptSeconds: Double, earlyListenMs: Double, gapMinimumNotes: Int) {
        self.moreLaps = moreLaps
        self.moreSeconds = moreSeconds
        self.guardMs = guardMs
        self.resumeLimitSeconds = resumeLimitSeconds
        self.referenceToneSeconds = referenceToneSeconds
        self.chordPromptSeconds = chordPromptSeconds
        self.earlyListenMs = earlyListenMs
        self.gapMinimumNotes = gapMinimumNotes
    }

    public static let standard = RunSettings(
        moreLaps: 2, moreSeconds: 60, guardMs: 200, resumeLimitSeconds: 1800,
        referenceToneSeconds: 1, chordPromptSeconds: 2, earlyListenMs: 150, gapMinimumNotes: 8)
}
