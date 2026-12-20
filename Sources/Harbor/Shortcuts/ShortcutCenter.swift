import AppKit

/// Anything shown above the sessions. It sees keys before the terminal does.
@MainActor
protocol KeyOverlay: AnyObject {
    /// Returns false to let the key continue to a text field.
    func handle(_ event: NSEvent) -> Bool
}

@MainActor
final class ShortcutCenter {
    weak var overlay: KeyOverlay?
    /// The keys of the screen shown instead of the sessions.
    weak var screen: KeyOverlay?
    var onMode: (Mode) -> Void = { _ in }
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
            let isHandled = self.overlay.map { $0.handle(event) } ?? (self.screen?.handle(event) == true || self.run(event))
            return isHandled ? nil : event
        }
    }

    private func run(_ event: NSEvent) -> Bool {
        let shortcut = Shortcut(event)
        if let index = Shortcut.digits.firstIndex(of: shortcut.keyCode) {
            if shortcut == Shortcut(shortcut.keyCode, .command) { store.selectTab(index: index); return true }
            if shortcut == Shortcut(shortcut.keyCode, .option) { store.openWaiting(index: index); return true }
            if shortcut == Shortcut(shortcut.keyCode, .control), let mode = Mode(rawValue: index) { onMode(mode); return true }
        }
        guard let action = settings.action(for: shortcut) else { return false }
        return event.isARepeat || perform(action)
    }
}
