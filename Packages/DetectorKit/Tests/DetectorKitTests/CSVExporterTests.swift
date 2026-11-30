import XCTest
@testable import DetectorKit

final class CSVExporterTests: XCTestCase {
    private let columnLine = "entry_id,mode,kind,name,raw_notes,cents,onset_s,fast_note,fast_algorithm_ms,fast_total_ms,fast_corrections,slow_notes,slow_algorithm_ms,slow_total_ms,slow_corrections,hold_ms,corrected,test_number,item_index,expected,name_correct,notes_correct,redo_count,superseded"

    private func exportLines(entries: [HistoryEntry], inputName: String = "USB Interface") -> [String] {
        let session = SessionInfo(sampleRate: 48000, bufferFrames: 256,
                                  inputDelayMs: 10, inputName: inputName)
        let calibration = Calibration(tuningOffsetCents: 0, noiseFloorDb: -60,
                                      stringLevelsDb: [-40, -41, -42, -43, -44, -45])
        let text = CSVExporter.export(entries: entries, session: session,
                                      calibration: calibration, speedRuns: [],
                                      sampleRate: 48000)
        return text.components(separatedBy: "\n")
    }

    private func freeA3Entry() -> HistoryEntry {
        let path = PathResult(
            detection: Detection(notes: [Note(midi: 57)], kind: .note, name: "A", centsOffset: 0),
            decisionSample: 0, algorithmTimeMs: 12.5, correctionCount: 0)
        let event = DetectionEvent(id: 0, onsetSample: 0, fast: path)
        return HistoryEntry(id: 0, mode: .free, event: event, fastTotalTimeMs: 40)
    }

    func testFirstLineIsSampleRateHeader() {
        let lines = exportLines(entries: [freeA3Entry()])
        XCTAssertEqual(lines.first, "# sample_rate=48000.00")
    }

    func testFirstLineWithoutHashIsColumnLine() {
        let lines = exportLines(entries: [freeA3Entry()])
        XCTAssertEqual(lines.first { !$0.hasPrefix("#") }, columnLine)
    }

    func testInputNameWithCommaIsQuoted() {
        let lines = exportLines(entries: [freeA3Entry()], inputName: "USB, Audio")
        XCTAssertTrue(lines.contains("# input_name=\"USB, Audio\""))
    }

    func testFreeA3EntryHasTwentyFourFieldsAndNameA() throws {
        let lines = exportLines(entries: [freeA3Entry()])
        let index = try XCTUnwrap(lines.firstIndex(of: columnLine))
        guard index + 1 < lines.count else { return XCTFail("lines: \(lines.count)") }
        let fields = lines[index + 1].components(separatedBy: ",")
        XCTAssertEqual(fields.count, 24)
        XCTAssertEqual(fields[3], "A")
    }
}
