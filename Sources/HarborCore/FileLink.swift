import Foundation
import UniformTypeIdentifiers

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

    /// The file a word names, if it exists and there is something to see in it. A folder is no file,
    /// and neither is a program or other binary, such as /bin/ls.
    public static func existing(_ word: String, folder: String) -> String? {
        candidates(word, folder: folder).first {
            var isFolder: ObjCBool = false
            return FileManager.default.fileExists(atPath: $0, isDirectory: &isFolder) && !isFolder.boolValue && isViewable($0)
        }
    }

    private static let viewableTypes: [UTType] = [.image, .pdf, .movie, .audio, .text]

    /// A picture, a document or text. A file of no known type counts when its start reads as text.
    static func isViewable(_ path: String) -> Bool {
        let type = UTType(filenameExtension: (path as NSString).pathExtension)
        if let type, viewableTypes.contains(where: type.conforms) { return true }
        if let type, type.conforms(to: .executable) || type.conforms(to: .archive) || type.conforms(to: .diskImage) { return false }
        guard let handle = FileHandle(forReadingAtPath: path) else { return false }
        defer { try? handle.close() }
        let start = (try? handle.read(upToCount: 4096)) ?? Data()
        return !start.contains(0) && String(data: start, encoding: .utf8) != nil
    }

    /// A full path, from / or ~/, whatever is there now: such a path is worth copying even when its file is gone.
    public static func absolutePath(_ word: String) -> String? {
        let text = word.trimmingCharacters(in: wrapping.union(.whitespacesAndNewlines)).trimmingCharacters(in: CharacterSet(charactersIn: ".:"))
        guard text.hasPrefix("/") || text.hasPrefix("~/"), text.dropFirst().contains("/"), looksLikePath(text) else { return nil }
        return text
    }

    static func looksLikePath(_ text: String) -> Bool {
        guard !text.isEmpty, !text.contains("://") else { return false }
        return text.contains("/") || text.range(of: #"^[\w.-]+\.[A-Za-z0-9]{1,8}$"#, options: .regularExpression) != nil
    }
}
