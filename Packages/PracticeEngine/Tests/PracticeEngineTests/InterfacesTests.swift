import XCTest
import MusicCore
import PracticeModel
@testable import PracticeEngine

final class InterfacesTests: XCTestCase {
    func testManualClock() {
        let c = ManualClock()
        XCTAssertEqual(c.now, 0)
        c.advance(2.5); c.advance(-1)
        XCTAssertEqual(c.now, 2.5)
    }

    func testStandardRunSettings() {
        let s = RunSettings.standard
        XCTAssertEqual(s.moreLaps, 2); XCTAssertEqual(s.moreSeconds, 60); XCTAssertEqual(s.guardMs, 200)
        XCTAssertEqual(s.resumeLimitSeconds, 1800); XCTAssertEqual(s.referenceToneSeconds, 1)
        XCTAssertEqual(s.chordPromptSeconds, 2); XCTAssertEqual(s.earlyListenMs, 150); XCTAssertEqual(s.gapMinimumNotes, 8)
    }

    func testFakeMedia() {
        let id = UUID()
        let ref = MediaRef(id: id, source: .localFile, displayName: "a", durationSeconds: 30, youTubeID: nil)
        XCTAssertNil(FakeMedia(missing: [id]).resolve(ref))
        XCTAssertNotNil(FakeMedia(missing: []).resolve(ref))
    }
}
