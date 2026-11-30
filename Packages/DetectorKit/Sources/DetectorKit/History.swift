import Foundation

public struct HistoryEntry: Equatable, Identifiable, Sendable {
    public let id: Int
    public var mode: EntryMode
    public var event: DetectionEvent
    public var fastTotalTimeMs: Double?
    public var slowTotalTimeMs: Double?
    public var test: TestResult?

    public init(id: Int, mode: EntryMode, event: DetectionEvent, fastTotalTimeMs: Double? = nil,
                slowTotalTimeMs: Double? = nil, test: TestResult? = nil) {
        self.id = id
        self.mode = mode
        self.event = event
        self.fastTotalTimeMs = fastTotalTimeMs
        self.slowTotalTimeMs = slowTotalTimeMs
        self.test = test
    }
}

public struct HistoryStore: Sendable {
    private let limit: Int
    private var nextId: Int = 0
    /// Newest entry first.
    public private(set) var entries: [HistoryEntry] = []

    public init(limit: Int) {
        self.limit = max(0, limit)
    }

    /// Adds an entry at the front and returns its id. Erases the oldest entries above the limit.
    public mutating func append(mode: EntryMode, event: DetectionEvent) -> Int {
        let id = nextId
        nextId += 1
        entries.insert(HistoryEntry(id: id, mode: mode, event: event), at: 0)
        while entries.count > limit {
            entries.removeLast()
        }
        return id
    }

    /// Changes the entry with the given id. Does nothing if no entry has that id.
    public mutating func update(id: Int, _ change: (inout HistoryEntry) -> Void) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else {
            return
        }
        change(&entries[index])
    }

    /// Erases all entries. Ids keep counting up and are never reused.
    public mutating func clear() {
        entries.removeAll()
    }
}
