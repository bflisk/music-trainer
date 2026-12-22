import XCTest
@testable import PracticeModel

final class TimeBaseTests: XCTestCase {
    func testStandardValues() {
        XCTAssertEqual(TimeBase.standard(.free), .free(timeoutSeconds: 5, pauseSeconds: 0.5, strict: false))
        XCTAssertEqual(TimeBase.standard(.clip), .clip(speed: 1.0, bpm: nil, beatOffsetSeconds: 0, countInSeconds: 2))
        XCTAssertEqual(TimeBase.standard(.metered), .metered(tempo: 100, beatsPerBar: 4, beatUnit: 4))
    }

    func testBaseValueRoundTrip() {
        XCTAssertEqual(TimeBase.standard(.metered).withBaseValue(90).baseValue, 90)
        XCTAssertEqual(TimeBase.standard(.clip).withBaseValue(0.75).baseValue, 0.75)
        XCTAssertEqual(TimeBase.standard(.free).withBaseValue(8).baseValue, 8)
        XCTAssertEqual(TimeBase.standard(.free).withBaseValue(8).kind, .free)
    }

    func testEveryDescriptorObeysTheRules() {
        for kind in [TimeBaseKind.metered, .clip, .free] {
            for d in TimeBase.descriptors(for: kind) { XCTAssertTrue(d.problems().isEmpty, d.key) }
        }
    }

    func testPauseAndStrictAreAdvancedOnly() {
        let d = TimeBase.descriptors(for: .free)
        XCTAssertNil(d.first { $0.key == "pauseSeconds" }?.basic)
        XCTAssertNil(d.first { $0.key == "strict" }?.basic)
        XCTAssertNotNil(d.first { $0.key == "timeoutSeconds" }?.basic)
    }
}
