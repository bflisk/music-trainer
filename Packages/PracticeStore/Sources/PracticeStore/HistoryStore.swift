import Foundation
import PracticeModel

public struct RoutineSchedule: Equatable, Codable, Sendable {
    public let routineID: UUID
    public let schedule: Schedule

    public init(routineID: UUID, schedule: Schedule) {
        self.routineID = routineID
        self.schedule = schedule
    }
}

public struct HistoryFile: Equatable, Codable, Sendable {
    public var formatVersion: Int
    public var runs: [RunRecord]
    public var schedules: [RoutineSchedule]

    public init(formatVersion: Int, runs: [RunRecord], schedules: [RoutineSchedule]) {
        self.formatVersion = formatVersion
        self.runs = runs
        self.schedules = schedules
    }

    public static let empty = HistoryFile(formatVersion: StoreDefaults.formatVersion, runs: [], schedules: [])
}

public enum StoreError: Error, Equatable {
    case unreadable
    case newerFormat(Int)
    case writeFailed
}

public final class PracticeHistoryStore {
    public private(set) var file: HistoryFile
    private let url: URL

    private struct VersionProbe: Decodable {
        let formatVersion: Int
    }

    private static let floatStrategy = JSONEncoder.NonConformingFloatEncodingStrategy.convertToString(
        positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")
    private static let floatDecodeStrategy = JSONDecoder.NonConformingFloatDecodingStrategy.convertFromString(
        positiveInfinity: "inf", negativeInfinity: "-inf", nan: "nan")

    public init(url: URL) throws {
        self.url = url
        guard FileManager.default.fileExists(atPath: url.path) else {
            self.file = .empty
            return
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw StoreError.unreadable
        }
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = PracticeHistoryStore.floatDecodeStrategy
        let probe: VersionProbe
        do {
            probe = try decoder.decode(VersionProbe.self, from: data)
        } catch {
            throw StoreError.unreadable
        }
        if probe.formatVersion > StoreDefaults.formatVersion {
            throw StoreError.newerFormat(probe.formatVersion)
        }
        do {
            self.file = try decoder.decode(HistoryFile.self, from: data)
        } catch {
            throw StoreError.unreadable
        }
    }

    public func add(_ run: RunRecord) throws {
        var next = file
        if let index = next.runs.firstIndex(where: { $0.id == run.id }) {
            next.runs[index] = run
        } else {
            next.runs.append(run)
        }
        try commit(next)
    }

    public func runs(routineID: UUID) -> [RunRecord] {
        let matching = file.runs.enumerated().filter { $0.element.routineID == routineID }
        let ordered = matching.sorted { a, b in
            if a.element.startedAt != b.element.startedAt {
                return a.element.startedAt < b.element.startedAt
            }
            return a.offset < b.offset
        }
        return ordered.map { $0.element }
    }

    public func schedule(routineID: UUID) -> Schedule {
        file.schedules.first(where: { $0.routineID == routineID })?.schedule ?? .everyDay
    }

    public func setSchedule(_ schedule: Schedule, routineID: UUID) throws {
        var next = file
        let entry = RoutineSchedule(routineID: routineID, schedule: schedule)
        if let index = next.schedules.firstIndex(where: { $0.routineID == routineID }) {
            next.schedules[index] = entry
        } else {
            next.schedules.append(entry)
        }
        try commit(next)
    }

    public func streak(routineID: UUID, today: LocalDay) -> Int {
        let days = Set(file.runs
            .filter { $0.routineID == routineID && $0.streakEligible }
            .map { $0.day })
        return Streak.count(completedDays: days, schedule: schedule(routineID: routineID), today: today)
    }

    public func eraseHistory(routineID: UUID) throws {
        var next = file
        next.runs.removeAll { $0.routineID == routineID }
        try commit(next)
    }

    public func eraseAll() throws {
        var next = file
        next.runs = []
        try commit(next)
    }

    // Writes the new value. The property `file` changes only after the write succeeds.
    private func commit(_ next: HistoryFile) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        encoder.nonConformingFloatEncodingStrategy = PracticeHistoryStore.floatStrategy
        do {
            let data = try encoder.encode(next)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {
            throw StoreError.writeFailed
        }
        file = next
    }
}
