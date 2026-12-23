import XCTest
import DetectorKit
import MusicCore
import PracticeModel
@testable import DetectorAdapter

private func path(_ midis: [Int], cents: Double? = nil) -> PathResult {
    PathResult(detection: Detection(notes: midis.map { Note(midi: $0) }, kind: midis.count == 1 ? .note : .chord,
                                    name: "", centsOffset: cents),
               decisionSample: 0, algorithmTimeMs: 0, correctionCount: 0)
}

final class DetectionMappingTests: XCTestCase {
    func testMappingTakesTheSingleNoteAndTheFastCents() {
        let e = DetectionEvent(id: 1, onsetSample: 0, fast: path([57], cents: 12))
        let p = DetectionMapping.playedNote(e, onsetTime: 10.5, endTime: 10.8, zeroTime: 10.2)
        XCTAssertEqual(p?.pitch, Pitch(midi: 57))
        XCTAssertEqual(p?.centsError, 12)
        XCTAssertEqual(p!.onsetMs, 300, accuracy: 1e-9)
        XCTAssertEqual(p!.endMs!, 600, accuracy: 1e-9)
    }
    func testMappingUsesZeroCentsWithoutAFastPath() {
        let e = DetectionEvent(id: 1, onsetSample: 0, slow: path([57]))
        XCTAssertEqual(DetectionMapping.playedNote(e, onsetTime: 10, endTime: nil, zeroTime: 10)?.centsError, 0)
    }
    func testMappingDropsAChordAndAnEventWithNoDetection() {
        XCTAssertNil(DetectionMapping.playedNote(DetectionEvent(id: 1, onsetSample: 0, slow: path([45, 52, 57])),
                                                 onsetTime: 0, endTime: nil, zeroTime: 0))
        XCTAssertNil(DetectionMapping.playedNote(DetectionEvent(id: 2, onsetSample: 0),
                                                 onsetTime: 0, endTime: nil, zeroTime: 0))
    }
    func testAnOnsetBeforeTimeZeroIsNegative() {
        let e = DetectionEvent(id: 1, onsetSample: 0, fast: path([57]))
        XCTAssertEqual(DetectionMapping.playedNote(e, onsetTime: 10.5, endTime: nil, zeroTime: 10.6)!.onsetMs, -100, accuracy: 1e-9)
    }
}
