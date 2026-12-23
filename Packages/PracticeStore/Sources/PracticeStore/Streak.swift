import Foundation

public enum Streak {
    /// The number of due days in a row, back from `today`, that have a completed run.
    public static func count(completedDays: Set<LocalDay>, schedule: Schedule, today: LocalDay) -> Int {
        guard let lowest = completedDays.map({ $0.dayNumber }).min() else { return 0 }
        guard schedule.weekdays.contains(where: { (1...7).contains($0) }) else { return 0 }
        let todayNumber = today.dayNumber
        var total = 0
        for number in stride(from: todayNumber, through: lowest, by: -1) {
            let day = LocalDay(dayNumber: number)
            if !schedule.isDue(day) { continue }
            if completedDays.contains(day) {
                total += 1
            } else if number != todayNumber {
                break
            }
        }
        return total
    }
}
