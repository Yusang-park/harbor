import Foundation

/// The Claude accounts Harbor can run with, and the one chosen. Kept in accounts.json.
@MainActor
final class AccountStore: ObservableObject {
    private struct Saved: Codable { var accounts: [ClaudeAccount]; var selected: String }

    /// Files and folders every account shares with `~/.claude`, so skills, history and settings stay one set.
    private static let shared = ["CLAUDE.md", "settings.json", "keybindings.json", "agents", "commands", "hooks", "skills", "plugins",
                                 "projects", "plans", "todos", "tasks", "file-history", "shell-snapshots", "session-env",
                                 "transcripts", "history.jsonl"]

    @Published private(set) var accounts: [ClaudeAccount] = [.standard]
    @Published private(set) var selected = ClaudeAccount.standard.id
    /// Called after the chosen account changes.
    var onChange: () -> Void = {}

    var current: ClaudeAccount { accounts.first { $0.id == selected } ?? .standard }

    func load() {
        if let data = try? Data(contentsOf: Paths.accounts), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            accounts = saved.accounts
            selected = saved.selected
        } else {
            importFromOrca()
        }
        publish()
    }

    func choose(_ account: ClaudeAccount) {
        guard account.id != selected else { return }
        selected = account.id
        save()
        publish()
        onChange()
    }

    /// Makes a new settings folder that shares everything but the login. Returns it so a session can sign in there.
    func add() -> ClaudeAccount {
        let id = UUID().uuidString.lowercased()
        let folder = Paths.claudeAccounts.appending(path: id)
        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let home = URL.homeDirectory.appending(path: ".claude")
        for name in Self.shared where manager.fileExists(atPath: home.appending(path: name).path) {
            try? manager.createSymbolicLink(at: folder.appending(path: name), withDestinationURL: home.appending(path: name))
        }
        let account = ClaudeAccount(id: id, folder: folder.path)
        accounts.append(account)
        selected = id
        save()
        publish()
        onChange()
        return account
    }

    /// Takes away an account Harbor made. Its folder stays on disk, so signing in again is not needed if it comes back.
    func remove(_ account: ClaudeAccount) {
        guard account != .standard else { return }
        accounts.removeAll { $0 == account }
        if selected == account.id { selected = ClaudeAccount.standard.id }
        save()
        publish()
        onChange()
    }

    /// The first time, the accounts Orca kept are used where they are, so nobody has to sign in again.
    private func importFromOrca() {
        let profiles = Paths.orcaProfiles
        let manager = FileManager.default
        let found = ((try? manager.contentsOfDirectory(atPath: profiles.path)) ?? []).sorted().compactMap { name -> ClaudeAccount? in
            let home = profiles.appending(path: name).appending(path: "home")
            let account = ClaudeAccount(id: name, folder: home.path)
            return account.signedIn == nil ? nil : account
        }
        // Orca's own default is the plain `~/.claude`, which is already listed.
        let standardEmail = ClaudeAccount.standard.signedIn?.email
        accounts = [.standard] + found.filter { $0.signedIn?.email != standardEmail }
        let chosen = (try? String(contentsOf: profiles.appending(path: "selected-host"), encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        selected = accounts.first { $0.folder == chosen }?.id ?? ClaudeAccount.standard.id
        save()
    }

    private func publish() {
        ClaudeAccount.current = current
        ClaudeAccount.sessionFolders = accounts.map(\.sessionsFolder)
    }

    private func save() {
        do { try JSONEncoder().encode(Saved(accounts: accounts, selected: selected)).write(to: Paths.accounts, options: .atomic) }
        catch { NSLog("Harbor could not save the accounts: \(error)") }
    }
}
