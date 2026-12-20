/// Claude Code and Codex put a braille spinner in the terminal title while they work.
public enum AgentTitle {
    private static let braille: ClosedRange<UInt32> = 0x2801...0x28FF
    private static let idleMarks: Set<Character> = ["✳", "✻", "✶", "✢", "✽", "·"]

    public static func isWorking(_ title: String) -> Bool {
        guard let first = title.unicodeScalars.first else { return false }
        return braille.contains(first.value)
    }

    public static func hasMark(_ title: String) -> Bool {
        guard let first = title.first else { return false }
        return isWorking(title) || idleMarks.contains(first)
    }

    /// The title without its leading status mark.
    public static func clean(_ title: String) -> String {
        hasMark(title) ? String(title.dropFirst().drop { $0 == " " }) : title
    }

    /// Codex adds the folder name to its title: "Fix login | my-project".
    public static func withoutFolder(_ title: String, path: String) -> String {
        guard let folder = path.split(separator: "/").last, title.hasSuffix(" | \(folder)") else { return title }
        return String(title.dropLast(folder.count + 3))
    }
}
