import Foundation

/// A web address in a terminal: "http://…", "https://…", or a local server such as "localhost:3000".
public enum WebLink {
    public static func url(_ word: String) -> URL? {
        let text = word.trimmingCharacters(in: CharacterSet(charactersIn: "'\"`()[]<>,;.").union(.whitespaces))
        if text.hasPrefix("http://") || text.hasPrefix("https://") { return URL(string: text).flatMap { $0.host == nil ? nil : $0 } }
        guard text.range(of: #"^(localhost|127\.0\.0\.1|0\.0\.0\.0)(:\d+)?(/\S*)?$"#, options: .regularExpression) != nil else { return nil }
        return URL(string: "http://" + text)
    }
}
