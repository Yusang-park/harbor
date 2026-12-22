import Foundation

/// When an automation runs: a time of day on some or all days of the week, or once on one day.
public struct Schedule: Codable, Equatable {
    public var hour: Int
    public var minute: Int
    /// Days of the week, 1 for Sunday to 7 for Saturday. Empty means every day.
    public var weekdays: [Int]
    /// "yyyy-MM-dd" when it runs only once, on that day.
    public var day: String?

    public init(hour: Int, minute: Int, weekdays: [Int] = []) {
        self.hour = hour
        self.minute = minute
        self.weekdays = weekdays
    }

    public init(hour: Int, minute: Int, day: String) {
        self.init(hour: hour, minute: minute)
        self.day = day
    }

    public var isOnce: Bool { day != nil }

    /// The one run of a schedule that runs once.
    public func onceTime(calendar: Calendar = .current) -> Date? {
        guard let day else { return nil }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: hour, minute: minute))
    }

    /// A schedule that runs once has no run after its own; then it is far in the future.
    public func next(after date: Date, calendar: Calendar = .current) -> Date {
        if isOnce {
            guard let time = onceTime(calendar: calendar), time > date else { return .distantFuture }
            return time
        }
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
        if isOnce { return onceTime(calendar: calendar).flatMap { calendar.isDate($0, inSameDayAs: date) ? $0 : nil } }
        guard weekdays.isEmpty || weekdays.contains(calendar.component(.weekday, from: date)) else { return nil }
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: date)
    }

    /// A run missed while the Mac slept happens once when it wakes.
    /// One that runs once is due when its time has come and it has not run yet, even if it was set for a time already past.
    public func isDue(lastRun: Date?, created: Date, now: Date, calendar: Calendar = .current) -> Bool {
        if isOnce { return lastRun == nil && onceTime(calendar: calendar).map { $0 <= now } == true }
        return next(after: lastRun ?? created, calendar: calendar) <= now
    }

    /// Reads "9:00" or "09:00".
    public static func time(_ text: String) -> (hour: Int, minute: Int)? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]), (0..<24).contains(hour), (0..<60).contains(minute) else { return nil }
        return (hour, minute)
    }
}
