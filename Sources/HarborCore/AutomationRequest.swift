import Foundation

/// An automation asked for from a session with `harbor automation add`, before Harbor takes it into its list.
public struct AutomationRequest: Codable, Equatable {
    public let id: String
    public let name: String
    /// Nil goes in the group Harbor gives automations without one.
    public let group: String?
    public let folder: String
    public let instruction: String
    public let schedule: Schedule

    public struct Problem: Error, Equatable {
        public let message: String
    }

    public static let usage = """
    Usage: harbor automation add --name <name> --time <HH:MM> [--day <day> | --weekdays <mon,tue,…>] [--group <group>] [--folder <folder>] <instruction>

    Without --day or --weekdays it runs every day. A day is written 2027-01-28, 1/28, today or tomorrow, and the automation runs once.
    The folder is the current one unless --folder names another. The automation reads, searches the web and reports; it changes nothing.
    """

    private static let options = ["--name", "--group", "--folder", "--time", "--day", "--weekdays"]
    private static let weekdayNames = ["sun", "mon", "tue", "wed", "thu", "fri", "sat"]

    /// Reads what follows `harbor automation add`.
    public static func parse(_ arguments: [String], currentFolder: String, id: String = UUID().uuidString, now: Date = Date(),
                             calendar: Calendar = .current) throws -> AutomationRequest {
        var values: [String: String] = [:], words: [String] = []
        var rest = arguments[...]
        while let word = rest.popFirst() {
            guard word.hasPrefix("--") else { words.append(word); continue }
            guard options.contains(word) else { throw Problem(message: "Unknown option \(word)") }
            guard values[word] == nil else { throw Problem(message: "\(word) is given twice") }
            guard let value = rest.popFirst(), !value.hasPrefix("--") else { throw Problem(message: "\(word) needs a value") }
            values[word] = value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let name = values["--name"], !name.isEmpty else { throw Problem(message: "--name is missing") }
        guard let time = values["--time"] else { throw Problem(message: "--time is missing") }
        let instruction = words.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !instruction.isEmpty else { throw Problem(message: "The instruction is missing") }
        let group = values["--group"].flatMap { $0.isEmpty ? nil : $0 }
        let folder = values["--folder"].map { NSString(string: $0).expandingTildeInPath } ?? currentFolder
        return AutomationRequest(id: id, name: name, group: group,
                                 folder: URL(filePath: folder, relativeTo: URL(filePath: currentFolder, directoryHint: .isDirectory)).standardizedFileURL.path,
                                 instruction: instruction,
                                 schedule: try schedule(time: time, day: values["--day"], weekdays: values["--weekdays"], now: now, calendar: calendar))
    }

    private static func schedule(time: String, day: String?, weekdays: String?, now: Date, calendar: Calendar) throws -> Schedule {
        guard let clock = Schedule.time(time) else { throw Problem(message: "\(time) is not a time such as 09:00") }
        if let day {
            guard weekdays == nil else { throw Problem(message: "Give --day or --weekdays, not both") }
            guard let date = DueDate.parse(day, now: now, calendar: calendar) else { throw Problem(message: "\(day) is not a day such as 2027-01-28") }
            let schedule = Schedule(hour: clock.hour, minute: clock.minute, day: date)
            guard schedule.next(after: now, calendar: calendar) != .distantFuture else { throw Problem(message: "\(date) \(time) has already passed") }
            return schedule
        }
        let numbers = try (weekdays?.split(separator: ",") ?? []).map { name in
            guard let index = weekdayNames.firstIndex(of: name.trimmingCharacters(in: .whitespaces).lowercased()) else {
                throw Problem(message: "\(name) is not a day of the week such as mon")
            }
            return index + 1
        }
        guard weekdays == nil || !numbers.isEmpty else { throw Problem(message: "--weekdays needs a value") }
        let days = Set(numbers)
        return Schedule(hour: clock.hour, minute: clock.minute, weekdays: days.count == 7 ? [] : days.sorted())
    }
}
