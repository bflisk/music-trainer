import XCTest
@testable import DetectorKit

final class SequenceMatcherTests: XCTestCase {

    // Letters stand for notes. A, B, C, D are four different notes. X is a fifth note.
    private let a = Note(midi: 60)
    private let b = Note(midi: 61)
    private let c = Note(midi: 62)
    private let d = Note(midi: 63)
    private let x = Note(midi: 70)

    func testIdenticalSequences() {
        let result = SequenceMatcher.match(expected: [a, b, c, d], detected: [a, b, c, d])
        XCTAssertEqual(result, SequenceMatch(matched: 4, extra: 0, missing: 0,
                                             detectedMatched: [true, true, true, true]))
    }

    func testMissingNote() {
        let result = SequenceMatcher.match(expected: [a, b, c, d], detected: [a, c, d])
        XCTAssertEqual(result, SequenceMatch(matched: 3, extra: 0, missing: 1,
                                             detectedMatched: [true, true, true]))
    }

    func testExtraNote() {
        let result = SequenceMatcher.match(expected: [a, b, c, d], detected: [a, b, x, c, d])
        XCTAssertEqual(result, SequenceMatch(matched: 4, extra: 1, missing: 0,
                                             detectedMatched: [true, true, false, true, true]))
    }

    func testNothingDetected() {
        let result = SequenceMatcher.match(expected: [a, b, c, d], detected: [])
        XCTAssertEqual(result, SequenceMatch(matched: 0, extra: 0, missing: 4,
                                             detectedMatched: []))
    }

    func testWrongOrderCountsOnlyOneMatch() {
        let result = SequenceMatcher.match(expected: [a, b], detected: [b, a])
        XCTAssertEqual(result, SequenceMatch(matched: 1, extra: 1, missing: 1,
                                             detectedMatched: [false, true]))
    }
}
