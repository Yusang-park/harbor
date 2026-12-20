import Foundation
import HarborCore

/// Dates and schedules in the words the screens use.
extension Labels {
    private static func format(_ pattern: String, _ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = pattern
        return formatter.string(from: date)
    }

    static func clock(_ date: Date) -> String { format("HH:mm", date) }

    static func schedule(_ schedule: Schedule) -> String {
        let time = String(format: "%02d:%02d", schedule.hour, schedule.minute)
        guard !schedule.weekdays.isEmpty, schedule.weekdays.count < 7 else { return "\(everyDay) \(time)" }
        let names = schedule.weekdays.sorted { ($0 + 5) % 7 < ($1 + 5) % 7 }.map { weekdayNames[$0 - 1] }
        return names.count == 1 ? "\(names[0])요일 \(time)" : "\(names.joined(separator: "·")) \(time)"
    }

    /// "오늘 09:00", "어제 18:00" or "12월 14일".
    static func when(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return "\(today) \(clock(date))" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return "어제 \(clock(date))"
        }
        return format("M월 d일", date)
    }

    /// "오늘", "내일" or "12월 22일 화요일".
    static func day(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDate(date, inSameDayAs: now) { return today }
        if let next = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: next) { return tomorrow }
        return format(isThisYear(date) ? "M월 d일 EEEE" : "yyyy년 M월 d일 EEEE", date)
    }

    static func shortDay(_ date: Date) -> String { format(isThisYear(date) ? "M월 d일" : "yyyy년 M월 d일", date) }

    private static func isThisYear(_ date: Date) -> Bool {
        Calendar.current.component(.year, from: date) == Calendar.current.component(.year, from: Date())
    }

    /// "지금", "3시간 전", "어제" or "2일 전".
    static func ago(_ date: Date?, now: Date = Date()) -> String {
        guard let date else { return never }
        let minutes = Int(now.timeIntervalSince(date) / 60)
        if minutes < 2 { return "지금" }
        if minutes < 60 { return "\(minutes)분 전" }
        if minutes < 24 * 60 { return "\(minutes / 60)시간 전" }
        let days = minutes / (24 * 60)
        return days == 1 ? "어제" : "\(days)일 전"
    }

    static func daysSince(_ date: Date, now: Date = Date()) -> String {
        days(Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: date), to: Calendar.current.startOfDay(for: now)).day!)
    }
}
