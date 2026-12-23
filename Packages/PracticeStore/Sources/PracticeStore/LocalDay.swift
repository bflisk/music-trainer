import Foundation

public enum StoreDefaults {
    /// The design: "its last 20 attempts".
    public static let statsWindow: Int = 20
    public static let formatVersion: Int = 1
}

public struct LocalDay: Hashable, Comparable, Codable, Sendable {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    public init(dayNumber: Int) {
        let c = LocalDay.civil(dayNumber)
        self.init(year: c.year, month: c.month, day: c.day)
    }

    /// Days from 1970-01-01. That day is 0.
    public var dayNumber: Int {
        LocalDay.days(year: year, month: month, day: day)
    }

    /// 1 = Sunday ... 7 = Saturday, as Calendar gives it.
    public var weekday: Int {
        ((dayNumber % 7) + 7 + 4) % 7 + 1
    }

    public func adding(days: Int) -> LocalDay {
        LocalDay(dayNumber: dayNumber + days)
    }

    public static func < (a: LocalDay, b: LocalDay) -> Bool {
        a.dayNumber < b.dayNumber
    }

    // Days from 1970-01-01 for a civil date. Integer division truncates toward zero.
    static func days(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let doy = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }

    // The civil date for a day number.
    static func civil(_ dayNumber: Int) -> (year: Int, month: Int, day: Int) {
        let z = dayNumber + 719468
        let era = (z >= 0 ? z : z - 146096) / 146097
        let doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let day = doy - (153 * mp + 2) / 5 + 1
        let month = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (month <= 2 ? 1 : 0), month, day)
    }
}

public struct Schedule: Equatable, Codable, Sendable {
    /// 1 = Sunday ... 7 = Saturday.
    public let weekdays: Set<Int>

    /// Keeps 1...7 only. An empty result becomes every day.
    public init(weekdays: Set<Int>) {
        let kept = weekdays.filter { (1...7).contains($0) }
        self.weekdays = kept.isEmpty ? Set(1...7) : kept
    }

    public static let everyDay = Schedule(weekdays: Set(1...7))

    public func isDue(_ day: LocalDay) -> Bool {
        weekdays.contains(day.weekday)
    }
}
