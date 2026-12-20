import Foundation

/// Reads a day typed by hand: "12/24", "12-24", "2027-01-05", "오늘", "내일". Returns "yyyy-MM-dd".
public enum DueDate {
    public static func parse(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> String? {
        let text = text.trimmingCharacters(in: .whitespaces)
        let today = calendar.startOfDay(for: now)
        switch text {
        case "오늘", "today": return format(today, calendar)
        case "내일", "tomorrow": return format(calendar.date(byAdding: .day, value: 1, to: today)!, calendar)
        default: break
        }
        let numbers = text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        var parts = DateComponents()
        switch numbers.count {
        case 3: (parts.year, parts.month, parts.day) = (numbers[0], numbers[1], numbers[2])
        case 2: (parts.year, parts.month, parts.day) = (calendar.component(.year, from: today), numbers[0], numbers[1])
        default: return nil
        }
        guard (1...12).contains(parts.month!), (1...31).contains(parts.day!), var date = calendar.date(from: parts) else { return nil }
        // A month and day already past this year mean next year.
        if numbers.count == 2, date < today { date = calendar.date(byAdding: .year, value: 1, to: date)! }
        return format(date, calendar)
    }

    private static func format(_ date: Date, _ calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
}
