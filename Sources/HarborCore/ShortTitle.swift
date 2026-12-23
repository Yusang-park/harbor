import Foundation

/// A title for a dialog, which grows with its text. The first message of a session can be its title, however long.
public enum ShortTitle {
    /// About two lines of a dialog.
    static let limit = 60

    public static func of(_ title: String) -> String {
        let line = title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard line.count > limit else { return line }
        return line.prefix(limit - 1).trimmingCharacters(in: .whitespaces) + "…"
    }
}
