import AppKit
import HarborCore

/// A list in the sidebar, which says when its cursor is on the first row.
@MainActor
protocol SidebarList: KeyOverlay { var isAtTop: Bool { get } }

/// The keys while the sidebar has the cursor: ← and → change the tab, Esc goes back to the sessions,
/// and the rest belong to the list shown. The focus keys (⌘⇧ and an arrow) go up from the first row to the tab row,
/// along it from tab to tab, and down into the list again.
@MainActor
final class SidebarKeys: KeyOverlay {
    private let app: AppState
    private let lists: [SidebarTab: SidebarList]
    var onSelect: (SidebarTab) -> Void = { _ in }
    var onLeave: () -> Void = {}
    /// ⌘+ widens the sidebar a step, ⌘− narrows it.
    var onResize: (Double) -> Void = { _ in }

    init(app: AppState, lists: [SidebarTab: SidebarList]) {
        self.app = app
        self.lists = lists
    }

    /// Returns false when the key leaves the sidebar: → past the last tab, or → from the list.
    func move(_ direction: TabLayout.Direction, like event: NSEvent) -> Bool {
        guard let tab = app.sidebar else { return false }
        let all = SidebarTab.allCases
        if app.sidebarOnTabs {
            switch direction {
            case .left: if tab.rawValue > 0 { onSelect(all[tab.rawValue - 1]) }
            case .right:
                guard tab.rawValue + 1 < all.count else { return false }
                onSelect(all[tab.rawValue + 1])
            case .down: app.sidebarOnTabs = false
            case .up: break
            }
            return true
        }
        switch direction {
        case .right: return false
        case .left: return true
        case .up where lists[tab]?.isAtTop != false:
            app.sidebarOnTabs = true
            return true
        default: break
        }
        let codes: [TabLayout.Direction: UInt16] = [.up: 126, .down: 125]
        guard let code = codes[direction],
              let arrow = NSEvent.keyEvent(with: .keyDown, location: event.locationInWindow, modifierFlags: [], timestamp: event.timestamp,
                                           windowNumber: event.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "",
                                           isARepeat: false, keyCode: code) else { return true }
        _ = handle(arrow)
        return true
    }

    func handle(_ event: NSEvent) -> Bool {
        guard let tab = app.sidebar else { return false }
        let all = SidebarTab.allCases
        switch Shortcut(event) {
        case Shortcut(53, []): onLeave()
        case Shortcut(24, .command), Shortcut(24, [.command, .shift]): onResize(SidebarSize.step)
        case Shortcut(27, .command): onResize(-SidebarSize.step)
        case Shortcut(123, []): onSelect(all[(tab.rawValue + all.count - 1) % all.count])
        case Shortcut(124, []): onSelect(all[(tab.rawValue + 1) % all.count])
        // On the tab row, ↓ and Enter go into the list; nothing else applies there.
        case Shortcut(125, []) where app.sidebarOnTabs, Shortcut(36, []) where app.sidebarOnTabs: app.sidebarOnTabs = false
        case _ where app.sidebarOnTabs: return false
        default: return lists[tab]?.handle(event) == true
        }
        return true
    }
}
