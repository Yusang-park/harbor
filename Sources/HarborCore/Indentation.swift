/// Indents as the file already does, with tabs or with its number of spaces.
public enum Indentation {
    private static let standard = "    "
    private static let blanks: Set<Character> = [" ", "\t"]

    /// One step of the text's own indentation.
    public static func unit(in text: String) -> String {
        var narrowest: Int?
        for line in text.split(separator: "\n") {
            if line.first == "\t" { return "\t" }
            let spaces = line.prefix { $0 == " " }.count
            // One space is the edge of a comment block, not a step.
            if spaces > 1, spaces < line.count { narrowest = min(narrowest ?? spaces, spaces) }
        }
        return narrowest.map { String(repeating: " ", count: $0) } ?? standard
    }

    /// What a new line begins with after this one.
    public static func start(of line: String) -> String { String(line.prefix(while: blanks.contains)) }

    /// Every line one step further in; an empty line stays empty.
    public static func indent(_ lines: String, by unit: String) -> String {
        each(lines) { $0.isEmpty ? $0 : unit + $0 }
    }

    /// Every line one step back, as far as it is indented.
    public static func outdent(_ lines: String, by unit: String) -> String {
        each(lines) { line in
            if line.hasPrefix(unit) { return String(line.dropFirst(unit.count)) }
            if line.hasPrefix("\t") { return String(line.dropFirst()) }
            return String(line.dropFirst(min(line.prefix { $0 == " " }.count, unit.count)))
        }
    }

    private static func each(_ lines: String, _ change: (String) -> String) -> String {
        lines.split(separator: "\n", omittingEmptySubsequences: false).map { change(String($0)) }.joined(separator: "\n")
    }
}
