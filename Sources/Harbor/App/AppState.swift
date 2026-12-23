import SwiftUI

/// The three lists of the sidebar, beside the sessions.
enum SidebarTab: Int, CaseIterable {
    case todo, automations, longTerm

    var title: String {
        switch self {
        case .todo: Labels.todo
        case .automations: Labels.automations
        case .longTerm: Labels.longTerm
        }
    }

    /// F1 to F3 open the sidebar on a tab. ⌘F1 and the like belong to macOS.
    var shortcut: Shortcut { Shortcut(Shortcut.functionKeys[rawValue], []) }
    var keys: String { shortcut.label }
}

@MainActor
final class AppState: ObservableObject {
    /// The tab the sidebar shows; nil while it is closed.
    @Published var sidebar: SidebarTab?
    /// The keys go to the sidebar rather than the sessions.
    @Published var sidebarHasCursor = false
    /// The sidebar's cursor is on its tab row rather than in the list.
    @Published var sidebarOnTabs = false
    /// In full screen the window buttons are gone, so the top row starts at the left edge.
    @Published var isFullScreen = false
    /// A file shown beside the sessions.
    @Published var preview: URL?
    /// Files with edits that are not saved.
    @Published var unsaved: Set<URL> = []
    /// Phones that were told to turn off and are still at it.
    @Published var turningOff: Set<URL> = []
}
