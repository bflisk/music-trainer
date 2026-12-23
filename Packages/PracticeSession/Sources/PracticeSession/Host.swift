import Foundation
import MusicCore
import PracticeModel
import PracticeEngine

/// Host time of the audio system, in seconds. It is the RunClock of the runner.
public protocol PracticeTimeLine: RunClock {
    /// Calls `action` on the driver's thread at `time` or later. A new call replaces the pending one.
    func wake(at time: Double, _ action: @escaping () -> Void)
    func cancelWake()
}

public struct Tone: Equatable, Sendable {
    public let pitch: Pitch
    public let offsetSeconds: Double       // from the start time of the request
    public let seconds: Double

    public init(pitch: Pitch, offsetSeconds: Double, seconds: Double) {
        self.pitch = pitch
        self.offsetSeconds = offsetSeconds
        self.seconds = seconds
    }
}

public enum SoundRequest: Equatable, Sendable {
    case click(startTime: Double, cues: [Cue])                       // cue times count from startTime
    case tones(startTime: Double, tones: [Tone])
    case clip(ClipTarget, startTime: Double, speed: Double)
}

public protocol SoundOutput: AnyObject {
    /// Every start time is on the time line and not in the past.
    func play(_ request: SoundRequest)
    func stopAll()
}

public protocol NoteSource: AnyObject {
    /// The notes with an onset time in fromTime...toTime, sorted by onset. Times count from zeroTime.
    func notes(fromTime: Double, toTime: Double, zeroTime: Double) -> [PlayedNote]
    /// The host calls it on the driver's thread after each new note.
    var onNote: (() -> Void)? { get set }
}
