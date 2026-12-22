import Foundation

/// Text an agent cut short on screen, such as a long path in a code block that scrolls sideways and ends in "…".
/// The whole of it is read back from the conversation's own record.
public enum CutText {
    private static let mark: Character = "…"
    /// Too short a start could match the wrong text.
    private static let shortest = 8

    public static func isCut(_ text: String) -> Bool { text.last == mark }

    /// The full text that `visible` starts, from the latest place it appears in `record`, a conversation file of JSON lines.
    public static func complete(_ visible: String, in record: String) -> String? {
        guard isCut(visible) else { return nil }
        let start = String(visible.dropLast()).trimmingCharacters(in: .whitespaces)
        guard start.count >= shortest, let found = record.range(of: start, options: .backwards) else { return nil }
        // The text ends where its JSON string or line does: at a quote, an escape such as \n, a space or a backtick.
        let end = record[found.upperBound...].firstIndex { $0 == "\"" || $0 == "\\" || $0 == "`" || $0.isWhitespace } ?? record.endIndex
        let full = String(record[found.lowerBound..<end])
        return full.count > start.count ? full : nil
    }
}
