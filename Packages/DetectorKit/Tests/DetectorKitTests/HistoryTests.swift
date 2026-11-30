import XCTest
@testable import DetectorKit

final class HistoryTests: XCTestCase {
    private func makeEvent(id: Int) -> DetectionEvent {
        return DetectionEvent(id: id, onsetSample: 0)
    }

    func testStoreKeepsNewestEntriesWithinLimit() {
        var store = HistoryStore(limit: 3)
        for i in 0..<4 {
            _ = store.append(mode: .free, event: makeEvent(id: i))
        }
        XCTAssertEqual(store.entries.count, 3)
        XCTAssertEqual(store.entries.map { $0.id }, [3, 2, 1])
    }

    func testUpdateChangesOnlyTheMatchingEntry() {
        var store = HistoryStore(limit: 3)
        let id = store.append(mode: .test, event: makeEvent(id: 0))
        store.update(id: id) { $0.fastTotalTimeMs = 40.0 }
        store.update(id: 99) { $0.fastTotalTimeMs = 1.0 }
        XCTAssertEqual(store.entries.count, 1)
        XCTAssertEqual(store.entries.first?.fastTotalTimeMs, 40.0)
    }
}
