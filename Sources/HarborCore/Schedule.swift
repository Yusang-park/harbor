import Foundation

/// When an automation runs: a time of day on some or all days of the week.
public struct Schedule: Codable, Equatable {
    public var hour: Int
    public var minute: Int
    /// Days of the week, 1 for Sunday to 7 for Saturday. Empty means every day.
    public var weekdays: [Int]

    public init(hour: Int, minute: Int, weekdays: [Int] = []) {
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
    }

    public func next(after date: Date, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: date)
        for offset in 0...7 {
            let day = calendar.date(byAdding: .day, value: offset, to: start)!
            guard weekdays.isEmpty || weekdays.contains(calendar.component(.weekday, from: day)) else { continue }
            let time = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
            if time > date { return time }
        }
        return calendar.date(byAdding: .day, value: 7, to: date)!
    }

    /// The time it runs on the day of `date`, or nil when it does not run that day.
    public func time(on date: Date, calendar: Calendar = .current) -> Date? {
        guard weekdays.isEmpty || weekdays.contains(calendar.component(.weekday, from: date)) else { return nil }
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date)
    }

    /// A run missed while the Mac slept happens once when it wakes.
    public func isDue(lastRun: Date?, created: Date, now: Date, calendar: Calendar = .current) -> Bool {
        next(after: lastRun ?? created, calendar: calendar) <= now
    }

    /// Reads "9:00" or "09:00".
    public static func time(_ text: String) -> (hour: Int, minute: Int)? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]), (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }
        return (hour, minute)
    }
}
