import Foundation

/// Ghostty's word under the mouse stops at "/", "-" and the like, so a path is read whole from its line.
public enum PathToken {
    private static let stops = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "'\"`()[]{}<>,;|"))

    /// The run of path characters in `line` around the word that starts near `column`, and the column it starts at.
    public static func around(_ word: String, near column: Int, in line: String) -> (text: String, column: Int)? {
        let characters = Array(line)
        let pieces = Array(word)
        guard !pieces.isEmpty, characters.count >= pieces.count else { return nil }
        var starts: [Int] = []
        for index in 0...(characters.count - pieces.count) where Array(characters[index..<index + pieces.count]) == pieces {
            starts.append(index)
        }
        guard let start = starts.min(by: { abs(columns(characters[..<$0]) - column) < abs(columns(characters[..<$1]) - column) }) else { return nil }
        var lower = start, upper = start + pieces.count
        while lower > 0, !isStop(characters[lower - 1]) { lower -= 1 }
        while upper < characters.count, !isStop(characters[upper]) { upper += 1 }
        return (String(characters[lower..<upper]), columns(characters[..<lower]))
    }

    /// How many terminal cells the text takes: East Asian wide characters take two.
    public static func columns<S: Sequence>(_ text: S) -> Int where S.Element == Character {
        text.reduce(0) { $0 + (isWide($1) ? 2 : 1) }
    }

    private static func isStop(_ character: Character) -> Bool {
        character.unicodeScalars.allSatisfy { stops.contains($0) }
    }

    private static func isWide(_ character: Character) -> Bool {
        guard let value = character.unicodeScalars.first?.value else { return false }
        return (0x1100...0x115F).contains(value) || (0x2E80...0xA4CF).contains(value) || (0xAC00...0xD7A3).contains(value)
            || (0xF900...0xFAFF).contains(value) || (0xFE30...0xFE4F).contains(value) || (0xFF00...0xFF60).contains(value)
            || (0xFFE0...0xFFE6).contains(value) || (0x1F300...0x1FAFF).contains(value) || (0x20000...0x3FFFD).contains(value)
    }
}
