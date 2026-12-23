import DetectorKit
import MusicCore
import PracticeModel

public enum DetectionMapping {
    /// Nil if the event has no displayed detection, or if that detection does not have exactly one note.
    /// `centsError` is the `centsOffset` of the fast path, or 0. Times are seconds on the time line.
    public static func playedNote(_ event: DetectionEvent, onsetTime: Double, endTime: Double?, zeroTime: Double) -> PlayedNote? {
        guard let detection = event.displayed, detection.notes.count == 1 else { return nil }
        return PlayedNote(pitch: Pitch(midi: detection.notes[0].midi),
                          centsError: event.fast?.detection.centsOffset ?? 0,
                          onsetMs: ms(onsetTime - zeroTime),
                          endMs: endTime.map { ms($0 - zeroTime) })
    }

    /// Seconds to milliseconds, rounded to a nanosecond to drop the binary noise of the subtraction.
    private static func ms(_ seconds: Double) -> Double {
        (seconds * 1000 * 1e6).rounded() / 1e6
    }
}
