import Foundation

/// A Claude login. Each one keeps its own Claude Code settings folder, which `CLAUDE_CONFIG_DIR` points at.
struct ClaudeAccount: Codable, Identifiable, Equatable {
    let id: String
    /// The settings folder. Nil for Claude Code's own default, `~/.claude`.
    let folder: String?

    static let standard = ClaudeAccount(id: "default", folder: nil)

    /// The account new sessions, translation, automations and usage run with. Set by `AccountStore`.
    nonisolated(unsafe) static var current = standard
    /// Every account's folder of running sessions, for finding which conversation a terminal runs.
    nonisolated(unsafe) static var sessionFolders = [standard.sessionsFolder]

    var environment: [String: String] { folder.map { ["CLAUDE_CONFIG_DIR": $0] } ?? [:] }
    var sessionsFolder: URL { (folder.map { URL(filePath: $0) } ?? URL.homeDirectory.appending(path: ".claude")).appending(path: "sessions") }

    /// Claude Code keeps the signed-in account in `.claude.json`: in the folder, or in the home folder for the default.
    var signedIn: (email: String, organization: String?)? {
        let file = folder.map { URL(filePath: $0).appending(path: ".claude.json") } ?? URL.homeDirectory.appending(path: ".claude.json")
        guard let data = try? Data(contentsOf: file),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let account = json["oauthAccount"] as? [String: Any], let email = account["emailAddress"] as? String else { return nil }
        return (email, account["organizationName"] as? String)
    }
}
