import Foundation

/// Turns a word clicked in a terminal into the file path it may name.
public enum FileLink {
    private static let wrapping = CharacterSet(charactersIn: "'\"`()[]{}<>,;")

    /// Paths to try, most likely first. Relative paths count from `folder`.
    public static func candidates(_ word: String, folder: String, home: String = NSHomeDirectory()) -> [String] {
        var text = word.trimmingCharacters(in: wrapping.union(.whitespacesAndNewlines))
        if text.hasPrefix("file://") { text = URL(string: text)?.path ?? text }
        // "src/app.ts:12:4" names a line.
        if let range = text.range(of: #"(:\d+)+$"#, options: .regularExpression) { text.removeSubrange(range) }
        while text.hasSuffix(".") || text.hasSuffix(":") { text.removeLast() }
        // Korean writes its particle straight after a name: "docs/studio.md에" means docs/studio.md.
        var texts = [text]
        if let range = text.range(of: #"(?<=[A-Za-z0-9])[\p{Hangul}]+[.,]?$"#, options: .regularExpression) {
            texts.append(String(text[..<range.lowerBound]))
        }
        return texts.filter(looksLikePath).map { text in
            if text.hasPrefix("~/") { return home + text.dropFirst() }
            if text.hasPrefix("/") { return text }
            let relative = text.hasPrefix("./") ? String(text.dropFirst(2)) : text
            return (folder as NSString).appendingPathComponent(relative)
        }
    }

    /// The file a word names, if it exists. A folder is no file.
    public static func existing(_ word: String, folder: String) -> String? {
        candidates(word, folder: folder).first {
            var isFolder: ObjCBool = false
            return FileManager.default.fileExists(atPath: $0, isDirectory: &isFolder) && !isFolder.boolValue
        }
    }

    static func looksLikePath(_ text: String) -> Bool {
        guard !text.isEmpty, !text.contains("://") else { return false }
        return text.contains("/") || text.range(of: #"^[\w.-]+\.[A-Za-z0-9]{1,8}$"#, options: .regularExpression) != nil
    }
}
