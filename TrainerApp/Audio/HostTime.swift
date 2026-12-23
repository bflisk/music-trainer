import Foundation

/// The audio host clock, in seconds. Every time on the practice time line is on this clock.
enum HostTime {
    private static let timebase: mach_timebase_info_data_t = {
        var info = mach_timebase_info_data_t()
        mach_timebase_info(&info)
        return info
    }()

    /// `mach_absolute_time` in seconds.
    static func now() -> Double {
        seconds(forTicks: mach_absolute_time())
    }

    /// A tick count in seconds.
    static func seconds(forTicks ticks: UInt64) -> Double {
        Double(ticks) * Double(timebase.numer) / Double(timebase.denom) / 1_000_000_000.0
    }

    /// The mach ticks for a time in seconds. A negative time gives 0.
    static func ticks(forSeconds seconds: Double) -> UInt64 {
        guard seconds > 0 else { return 0 }
        return UInt64(seconds * 1_000_000_000.0 * Double(timebase.denom) / Double(timebase.numer))
    }
}
