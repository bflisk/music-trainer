import XCTest
@testable import DetectorKit

final class WAVFileTests: XCTestCase {
    func testDecodeReturnsSamplesAndRateFromEncode() throws {
        let data = WAVFile.encode(samples: [0, 0.5, -0.5], sampleRate: 48000)
        let decoded = try XCTUnwrap(WAVFile.decode(data))
        XCTAssertEqual(decoded.samples, [0, 0.5, -0.5])
        XCTAssertEqual(decoded.sampleRate, 48000)
    }

    func testEncodeWritesFortyFourByteHeaderPlusSamples() {
        let data = WAVFile.encode(samples: [0, 0.5, -0.5], sampleRate: 48000)
        XCTAssertEqual(data.count, 44 + 3 * 4)
    }

    func testDecodeReturnsNilForShortData() {
        XCTAssertNil(WAVFile.decode(Data([1, 2, 3])))
    }
}
