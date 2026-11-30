import XCTest
@testable import DetectorKit

final class TimingTests: XCTestCase {
    func testOnsetAtAnchorShowsDisplayDelayPlusInputDelay() {
        let ms = Timing.totalTimeMs(onsetSample: 48000, anchorSample: 48000,
                                    anchorHostSeconds: 10.0, displayHostSeconds: 10.030,
                                    sampleRate: 48000, inputLatencySeconds: 0.010)
        XCTAssertEqual(ms, 40.0, accuracy: 0.001)
    }

    func testOnsetBeforeAnchorAddsTenMilliseconds() {
        let ms = Timing.totalTimeMs(onsetSample: 47520, anchorSample: 48000,
                                    anchorHostSeconds: 10.0, displayHostSeconds: 10.030,
                                    sampleRate: 48000, inputLatencySeconds: 0.010)
        XCTAssertEqual(ms, 50.0, accuracy: 0.001)
    }
}
