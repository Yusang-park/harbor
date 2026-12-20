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

    var keys: String { "⌃\(rawValue + 1)" }
}

@MainActor
final class AppState: ObservableObject {
    @Published var mode = Mode.sessions
    /// A file shown beside the sessions.
    @Published var preview: URL?
}
