import AppKit
import HarborCore

/// The keys while the sidebar has the cursor: ← and → change the tab, Esc goes back to the sessions,
/// and the rest belong to the list shown.
@MainActor
final class SidebarKeys: KeyOverlay {
    private let app: AppState
    private let lists: [SidebarTab: KeyOverlay]
    var onSelect: (SidebarTab) -> Void = { _ in }
    var onLeave: () -> Void = {}
    /// ⌘+ widens the sidebar a step, ⌘− narrows it.
    var onResize: (Double) -> Void = { _ in }

    init(app: AppState, lists: [SidebarTab: KeyOverlay]) {
        self.app = app
        self.lists = lists
    }

    /// The focus keys (⌘⇧ and an arrow) move through the list like the plain arrows.
    func move(_ direction: TabLayout.Direction, like event: NSEvent) {
        let codes: [TabLayout.Direction: UInt16] = [.up: 126, .down: 125]
        guard let code = codes[direction],
              let arrow = NSEvent.keyEvent(with: .keyDown, location: event.locationInWindow, modifierFlags: [], timestamp: event.timestamp,
                                           windowNumber: event.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "",
                                           isARepeat: false, keyCode: code) else { return }
        _ = handle(arrow)
    }

    func handle(_ event: NSEvent) -> Bool {
        guard let tab = app.sidebar else { return false }
        NSLog("Harbor sidebar key \(event.keyCode) on \(tab)")
        let all = SidebarTab.allCases
        switch Shortcut(event) {
        case Shortcut(53, []): onLeave()
        case Shortcut(24, .command), Shortcut(24, [.command, .shift]): onResize(SidebarSize.step)
        case Shortcut(27, .command): onResize(-SidebarSize.step)
        case Shortcut(123, []): onSelect(all[(tab.rawValue + all.count - 1) % all.count])
        case Shortcut(124, []): onSelect(all[(tab.rawValue + 1) % all.count])
        default: return lists[tab]?.handle(event) == true
        }
        return true
    }
}
