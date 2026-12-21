import SwiftUI

/// The four screens of the top row.
enum Mode: Int, CaseIterable {
    case sessions, automations, longTerm, todo

    var title: String {
        switch self {
        case .sessions: Labels.sessions
        case .automations: Labels.automations
        case .longTerm: Labels.longTerm
        case .todo: Labels.todo
        }
    }

    /// ⌘F1 to ⌘F4.
    var shortcut: Shortcut { Shortcut(Shortcut.functionKeys[rawValue], .command) }
    var keys: String { shortcut.label }
}

@MainActor
final class AppState: ObservableObject {
    @Published var mode = Mode.sessions
    /// A file shown beside the sessions.
    @Published var preview: URL?
}
