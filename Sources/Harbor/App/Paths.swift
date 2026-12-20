import Foundation

enum Paths {
    static let support = URL.applicationSupportDirectory.appending(path: "Harbor")
    static let workspace = support.appending(path: "workspace.json")
    static let settings = support.appending(path: "settings.json")
    static let claude = URL.homeDirectory.appending(path: ".local/bin/claude")
    static let claudeSessions = URL.homeDirectory.appending(path: ".claude/sessions")
    static let codexState = URL.homeDirectory.appending(path: ".codex/state_5.sqlite")
    static let tmuxSocket = support.appending(path: "tmux.sock")
    static let resources = Bundle.main.resourceURL!
    static let tmuxConfig = resources.appending(path: "tmux.conf")
    static let ghosttyResources = resources.appending(path: "ghostty")
    static let theme = resources.appending(path: "theme.conf")
    static let voicePython = support.appending(path: "voice/.venv/bin/python")
    static let voiceScript = resources.appending(path: "voice/transcribe.py")
    static let fonts = resources.appending(path: "fonts")
    static let tmux = "/opt/homebrew/bin/tmux"
    static let handyLog = URL.libraryDirectory.appending(path: "Logs/com.pais.handy/handy.log")
}
