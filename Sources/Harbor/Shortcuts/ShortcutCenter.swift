import AppKit

/// Anything shown above the sessions. It sees keys before the terminal does.
@MainActor
protocol KeyOverlay: AnyObject {
    /// Returns false to let the key continue to a text field.
    func handle(_ event: NSEvent) -> Bool
    /// Whether the focus keys move between its fields, as Tab and Shift+Tab do. A terminal shown above the
    /// sessions keeps them.
    var movesWithFocusKeys: Bool { get }
}

extension KeyOverlay {
    var movesWithFocusKeys: Bool { true }
}

@MainActor
final class ShortcutCenter {
    weak var overlay: KeyOverlay?
    /// Asked before anything else, for the file preview when it has been clicked.
    var first: (NSEvent) -> Bool = { _ in false }
    /// The keys of what has the cursor: the sessions' tab row and waiting bar, or the sidebar.
    weak var screen: KeyOverlay?
    var onSidebar: (SidebarTab) -> Void = { _ in }
    private let settings: SettingsStore
    private let store: WorkspaceStore
    /// Returns false when the action does not apply, so the terminal gets the key.
    private let perform: (ShortcutAction) -> Bool
    private var monitor: Any?

    init(settings: SettingsStore, store: WorkspaceStore, perform: @escaping (ShortcutAction) -> Bool) {
        self.settings = settings
        self.store = store
        self.perform = perform
    }

    /// `window` is the main window. Sheets and panels keep their own keys.
    func start(window: NSWindow) {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak window] event in
            guard let self, event.window === window, window?.attachedSheet == nil else { return event }
            if self.first(event) { return nil }
            if let overlay = self.overlay, overlay.movesWithFocusKeys, let tab = self.tabKey(for: event) {
                return overlay.handle(tab) ? nil : tab
            }
            let isHandled = self.overlay.map { $0.handle(event) } ?? (self.screen?.handle(event) == true || self.run(event))
            return isHandled ? nil : event
        }
    }

    /// The focus keys in a window above the sessions: down and right go to the next field, up and left back.
    private func tabKey(for event: NSEvent) -> NSEvent? {
        let forward: [ShortcutAction: Bool] = [.focusDown: true, .focusRight: true, .focusUp: false, .focusLeft: false]
        guard let action = settings.action(for: Shortcut(event)), let isForward = forward[action] else { return nil }
        return NSEvent.keyEvent(with: .keyDown, location: event.locationInWindow, modifierFlags: isForward ? [] : .shift,
                                timestamp: event.timestamp, windowNumber: event.windowNumber, context: nil,
                                characters: "\t", charactersIgnoringModifiers: "\t", isARepeat: false, keyCode: 48)
    }

    private func run(_ event: NSEvent) -> Bool {
        let shortcut = Shortcut(event)
        if let index = Shortcut.digits.firstIndex(of: shortcut.keyCode) {
            if shortcut == Shortcut(shortcut.keyCode, .command) { store.selectTab(index: index); return true }
            if shortcut == Shortcut(shortcut.keyCode, .option) { store.openWaiting(index: index); return true }
        }
        if let tab = SidebarTab.allCases.first(where: { $0.shortcut == shortcut }) { onSidebar(tab); return true }
        guard let action = settings.action(for: shortcut) else { return false }
        return event.isARepeat || perform(action)
    }
}
