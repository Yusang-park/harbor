import Foundation
import HarborCore

struct Session: Codable, Identifiable, Equatable {
    let id: String
    /// Where the session is now. It opens here again after a restart.
    var folder: String
    var customName: String?
    var conversation: Conversation?
    /// Moved by hand, so it stays where it was put.
    var isPlaced: Bool?
    /// Set while the session sits on the long-term screen instead of a tab.
    var longTermSince: Date?
    var lastActive: Date?
    /// The Claude settings folder the session started with. Nil for the default `~/.claude`.
    var account: String?
    /// The reply or question the person dismissed. It does not wait again until the agent moves on.
    var dismissed: DismissedWait?

    static func make(in folder: String) -> Session {
        Session(id: "h-" + UUID().uuidString.prefix(8).lowercased(), folder: folder, customName: nil, conversation: nil, isPlaced: nil, longTermSince: nil, lastActive: nil,
                account: ClaudeAccount.current.folder)
    }
}

struct WorkTab: Codable, Identifiable, Equatable {
    let id: String
    var customName: String?
    var layout: TabLayout
    /// The project whose sessions gather here. A tab without one takes the project of its first agent.
    var project: String?

    static func make() -> WorkTab { WorkTab(id: UUID().uuidString, customName: nil, layout: TabLayout(), project: nil) }
}
