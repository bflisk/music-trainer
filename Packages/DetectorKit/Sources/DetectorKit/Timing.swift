import Foundation

public enum Timing {
    /// Returns the total time from the onset to the display, in milliseconds.
    /// The onset host time comes from the anchor, then the input latency is added.
    public static func totalTimeMs(onsetSample: Int, anchorSample: Int,
                                   anchorHostSeconds: Double, displayHostSeconds: Double,
                                   sampleRate: Double, inputLatencySeconds: Double) -> Double {
        let onsetHostSeconds = anchorHostSeconds - Double(anchorSample - onsetSample) / sampleRate
        return (displayHostSeconds - onsetHostSeconds + inputLatencySeconds) * 1000.0
    }
}
