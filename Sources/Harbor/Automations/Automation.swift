import Foundation
import HarborCore

struct Automation: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    /// What the automation is for, such as "심사" or "검색". The screen groups by it.
    var group: String
    var folder: String
    var instruction: String
    var schedule: Schedule
    let created: Date
    /// Newest first.
    var runs: [AutomationRun]

    var lastRun: AutomationRun? { runs.first }
    func nextRun(after now: Date = Date()) -> Date { schedule.next(after: max(now, lastRun?.started ?? created)) }
}

struct AutomationRun: Codable, Equatable {
    let started: Date
    let seconds: Double
    /// The first line of the report.
    let summary: String
    let detail: String
    /// The Claude Code conversation, so the run can be continued in a session.
    let conversation: String?
    let failed: Bool

    /// The report's first line is its result.
    static func from(_ output: ClaudeTask.Output, started: Date) -> AutomationRun {
        let text = output.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = text.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        let summary = lines.first.map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: "#* ")) } ?? ""
        let detail = lines.count > 1 ? String(lines[1]).trimmingCharacters(in: .whitespacesAndNewlines) : ""
        return AutomationRun(started: started, seconds: Date().timeIntervalSince(started), summary: summary, detail: detail,
                             conversation: output.sessionID, failed: output.failed)
    }
}
