import Foundation

enum Paths {
    static let support = URL.applicationSupportDirectory.appending(path: "Harbor")
    static let workspace = support.appending(path: "workspace.json")
    static let settings = support.appending(path: "settings.json")
    static let claude = URL.homeDirectory.appending(path: ".local/bin/claude")
    static let codexState = URL.homeDirectory.appending(path: ".codex/state_5.sqlite")
    static let tmuxSocket = support.appending(path: "tmux.sock")
    static let resources = Bundle.main.resourceURL!
    static let tmuxConfig = resources.appending(path: "tmux.conf")
    static let ghosttyResources = resources.appending(path: "ghostty")
    static let theme = resources.appending(path: "theme.conf")
    /// The terminal font size chosen in Harbor, laid over the Ghostty config.
    static let fontConfig = support.appending(path: "font.conf")
    static let voicePython = support.appending(path: "voice/.venv/bin/python")
    /// Downloaded speech models, in the Hugging Face cache layout.
    static let voiceModels = support.appending(path: "voice/models")
    static let voiceScript = resources.appending(path: "voice/transcribe.py")
    static let fonts = resources.appending(path: "fonts")
    static let attachments = support.appending(path: "attachments")
    static let automations = support.appending(path: "automations.json")
    /// Automations added from a session, until Harbor takes them into its list.
    static let automationRequests = support.appending(path: "automation-requests")
    static let todos = support.appending(path: "todos.json")
    static let accounts = support.appending(path: "accounts.json")
    static let claudeAccounts = support.appending(path: "claude-accounts")
    static let orcaProfiles = URL.applicationSupportDirectory.appending(path: "orca/claude-profiles")
    static let codex = URL.homeDirectory.appending(path: ".local/bin/codex")
    /// Harbor's own build: Homebrew's cuts off an image that takes more than five seconds and prints the rest as text.
    static let tmux = Bundle.main.bundleURL.appending(path: "Contents/Helpers/tmux").path
}
