import AppKit

/// The keys while the sidebar has the cursor: ← and → change the tab, Esc goes back to the sessions,
/// and the rest belong to the list shown.
@MainActor
final class SidebarKeys: KeyOverlay {
    private let app: AppState
    private let lists: [SidebarTab: KeyOverlay]
    var onSelect: (SidebarTab) -> Void = { _ in }
    var onLeave: () -> Void = {}

    init(app: AppState, lists: [SidebarTab: KeyOverlay]) {
        self.app = app
        self.lists = lists
    }

    func handle(_ event: NSEvent) -> Bool {
        guard let tab = app.sidebar else { return false }
        let all = SidebarTab.allCases
        switch Shortcut(event) {
        case Shortcut(53, []): onLeave()
        case Shortcut(123, []): onSelect(all[(tab.rawValue + all.count - 1) % all.count])
        case Shortcut(124, []): onSelect(all[(tab.rawValue + 1) % all.count])
        default: return lists[tab]?.handle(event) == true
        }
        return true
    }
}
