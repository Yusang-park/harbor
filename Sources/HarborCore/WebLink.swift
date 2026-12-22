import Foundation

/// A web address in a terminal: "http://…", "https://…", a local server such as "localhost:3000",
/// or a bare domain such as "brainl.mumuikseon.com", with a Korean particle after it dropped.
public enum WebLink {
    /// Endings that are domains, not file types: a bare "name.md" or "Harbor.app" stays a file.
    private static let domainEndings = "com|net|org|io|dev|co|kr|ai|me|so|xyz|site|cloud|tech|page|info|biz|us|uk|jp|gg|tv|ly|sh"

    public static func url(_ word: String) -> URL? {
        var text = word.trimmingCharacters(in: CharacterSet(charactersIn: "'\"`()[]<>,;.").union(.whitespaces))
        if let range = text.range(of: #"(?<=[A-Za-z0-9/)])[\p{Hangul}]+[.,)]*$"#, options: .regularExpression) { text.removeSubrange(range) }
        text = text.trimmingCharacters(in: CharacterSet(charactersIn: "().,"))
        if text.hasPrefix("http://") || text.hasPrefix("https://") { return URL(string: text).flatMap { $0.host == nil ? nil : $0 } }
        if text.range(of: #"^(localhost|127\.0\.0\.1|0\.0\.0\.0)(:\d+)?(/\S*)?$"#, options: .regularExpression) != nil { return URL(string: "http://" + text) }
        let domain = #"^([A-Za-z0-9-]+\.)+("# + domainEndings + #")(:\d+)?(/\S*)?$"#
        guard text.range(of: domain, options: [.regularExpression, .caseInsensitive]) != nil else { return nil }
        return URL(string: "https://" + text)
    }

    /// The page a word in a session names, unless it names a file in the session's folder.
    public static func page(_ word: String, folder: String) -> URL? {
        url(word).flatMap { FileLink.existing(word, folder: folder) == nil ? $0 : nil }
    }
}
