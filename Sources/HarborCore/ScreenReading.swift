import Foundation

/// What Claude Code or Codex shows on its terminal screen.
public struct ScreenReading: Equatable {
    public var isWorking = false
    /// A menu is open and waits for a choice, such as a permission prompt.
    public var showsChoice = false
    /// All that the menu asks about, without its options. Permission prompts often share the same last question.
    public var choiceText = ""
    public var endsWithQuestion = false
    /// The last sentence of the reply, or the question above a menu.
    public var note = ""
    /// The line an agent prints when a reply ends, such as "Worked for 4s · done 7:12 PM". Empty before the first reply.
    public var finishLine = ""

    public init() {}

    private static let finishPattern = #"^(✻ \S+|[─ ]*Worked) for "#
    /// The spinner line while an agent works, such as "✶ Noodling… (1m 35s · ↓ 8.2k tokens)". It stays while the person
    /// types the next message, when the "esc to interrupt" hint below it gives way to other hints.
    private static let spinnerPattern = #"^\S \S+…\s*\(\d"#
    private static let bullets = CharacterSet(charactersIn: "⏺●•■│ \u{00A0}")

    public static func isAgent(command: String, title: String) -> Bool {
        if ["claude", "codex"].contains(command) { return true }
        // Claude Code reports its version number as the process name.
        if command.range(of: #"^\d+\.\d+\.\d+$"#, options: .regularExpression) != nil { return true }
        return AgentTitle.hasMark(title)
    }

    public static func read(_ screen: String, title: String) -> ScreenReading {
        var result = ScreenReading()
        let lines = screen.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.range(of: #"^[└⎿]\s*Tip:"#, options: .regularExpression) == nil }
        let tail = Array(lines.reversed().drop { $0.isEmpty }.prefix(24).reversed())

        if let first = openMenu(in: tail) ?? tail.firstIndex(where: { $0.lowercased().hasPrefix("enter to confirm") }) {
            result.showsChoice = true
            let question = tail[..<first].last { $0.hasSuffix("?") } ?? tail[..<first].last { !$0.isEmpty }
            result.note = question.map(clean) ?? ""
            result.choiceText = textAbove(menu: first, in: tail)
            return result
        }
        if AgentTitle.isWorking(title) || tail.contains(where: {
            $0.contains("esc to interrupt") || $0.range(of: spinnerPattern, options: .regularExpression) != nil
        }) {
            result.isWorking = true
            return result
        }
        result.note = lastSentence(lines)
        result.finishLine = lines.last { $0.range(of: finishPattern, options: .regularExpression) != nil } ?? ""
        result.endsWithQuestion = result.note.hasSuffix("?")
        return result
    }

    /// The cursor line of a menu still open at the bottom. A message the person sent that starts with "1." looks
    /// the same, but the input box (a rule or an empty prompt) always follows it.
    private static func openMenu(in tail: [String]) -> Int? {
        guard let cursor = tail.lastIndex(where: { $0.range(of: #"^[❯›]\s*\d+\.\s"#, options: .regularExpression) != nil }) else { return nil }
        let isInputBox: (String) -> Bool = {
            ($0.count > 10 && $0.allSatisfy { $0 == "─" }) || $0.range(of: #"^[❯›](\s+\D|\s*$)"#, options: .regularExpression) != nil
        }
        return tail[(cursor + 1)...].contains(where: isInputBox) ? nil : cursor
    }

    /// From the rule above a menu to its first option, so moving the cursor in the menu changes nothing.
    private static func textAbove(menu cursor: Int, in tail: [String]) -> String {
        let firstOption = tail[...cursor].lastIndex { $0.range(of: #"^([❯›]\s*)?1\.\s"#, options: .regularExpression) != nil } ?? cursor
        let above = tail[..<firstOption]
        let rule = above.lastIndex { $0.count > 10 && $0.allSatisfy { $0 == "─" } }
        return above[(rule.map { $0 + 1 } ?? 0)...].joined(separator: "\n")
    }

    private static func lastSentence(_ lines: [String]) -> String {
        let isRule: (String) -> Bool = { $0.count > 10 && $0.allSatisfy { $0 == "─" } }
        let finished = lines.lastIndex { $0.range(of: finishPattern, options: .regularExpression) != nil }
        let recap = lines.lastIndex { $0.hasPrefix("※ recap") }
        let rules = lines.indices.filter { isRule(lines[$0]) }
        let prompt = lines.lastIndex { $0.hasPrefix("› ") }
        guard let end = finished ?? recap ?? rules.dropLast().last ?? prompt else { return "" }
        let paragraph = lines[..<end].reversed().drop { $0.isEmpty }.prefix { !$0.isEmpty }.reversed()
        let text = clean(paragraph.joined(separator: " "))
        let sentences = text.replacingOccurrences(of: #"(?<=[.?!])\s+"#, with: "\n", options: .regularExpression)
        return sentences.components(separatedBy: "\n").last { !$0.isEmpty } ?? ""
    }

    private static func clean(_ line: String) -> String { line.trimmingCharacters(in: bullets) }
}
