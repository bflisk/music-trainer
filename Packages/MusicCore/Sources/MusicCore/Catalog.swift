import Foundation

public protocol CatalogRow: Hashable, Codable, Sendable {
    var id: String { get }
    var name: String { get }
}

public enum Family: String, Codable, Sendable, CaseIterable {
    case triad, suspended, sixth, seventh, extended, custom
}

public struct ChordQuality: CatalogRow {
    public let id: String
    public let name: String
    public let intervals: [Int]
    public let family: Family
    public let isCustom: Bool

    public init(id: String, name: String, intervals: [Int], family: Family, isCustom: Bool) {
        self.id = id
        self.name = name
        self.intervals = intervals
        self.family = family
        self.isCustom = isCustom
    }

    public var pitchClassSet: Set<Int> {
        Set(intervals.map { (($0 % 12) + 12) % 12 })
    }
}

public struct IntervalQuality: CatalogRow {
    public let id: String
    public let name: String
    public let semitones: Int

    public init(id: String, name: String, semitones: Int) {
        self.id = id
        self.name = name
        self.semitones = semitones
    }
}

public struct ScaleQuality: CatalogRow {
    public let id: String
    public let name: String
    public let intervals: [Int]

    public init(id: String, name: String, intervals: [Int]) {
        self.id = id
        self.name = name
        self.intervals = intervals
    }
}

public enum CatalogError: Error, Equatable {
    case duplicateID(String)
    case emptyIntervals
    case firstIntervalNotZero
}

public struct Catalog<Row: CatalogRow>: Equatable, Codable, Sendable {
    public private(set) var rows: [Row]

    public init(rows: [Row]) {
        self.rows = rows
    }

    public func row(id: String) -> Row? {
        rows.first { $0.id == id }
    }

    public mutating func add(_ row: Row) throws {
        if rows.contains(where: { $0.id == row.id }) {
            throw CatalogError.duplicateID(row.id)
        }
        rows.append(row)
    }
}

public extension Catalog where Row == ChordQuality {
    func rows(in family: Family) -> [ChordQuality] {
        rows.filter { $0.family == family }
    }

    mutating func addCustom(id: String, name: String, intervals: [Int]) throws {
        let sorted = intervals.sorted()
        guard let first = sorted.first else { throw CatalogError.emptyIntervals }
        guard first == 0 else { throw CatalogError.firstIntervalNotZero }
        try add(ChordQuality(id: id, name: name, intervals: sorted, family: .custom, isCustom: true))
    }
}
