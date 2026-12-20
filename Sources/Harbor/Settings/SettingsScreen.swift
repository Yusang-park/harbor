import AppKit

/// State of the settings screen.
@MainActor
final class SettingsScreen: ObservableObject, KeyOverlay {
    let settings: SettingsStore
    @Published private(set) var recording: ShortcutAction?
    @Published private(set) var note: String?
    private let onClose: () -> Void

    init(settings: SettingsStore, onClose: @escaping () -> Void) {
        self.settings = settings
        self.onClose = onClose
    }

    func record(_ action: ShortcutAction) {
        recording = action
        note = nil
    }

    func close() { onClose() }

    func handle(_ event: NSEvent) -> Bool {
        let shortcut = Shortcut(event)
        guard let action = recording else {
            if shortcut == Shortcut(53, []) || shortcut == settings.shortcuts[.settings] { close() }
            return true
        }
        switch shortcut {
        case Shortcut(53, []): recording = nil
        case Shortcut(51, []):
            settings.assign(nil, to: action)
            recording = nil
        case _ where shortcut.canBeAssigned:
            note = settings.assign(shortcut, to: action).map { Labels.shortcutMoved(from: $0.title) }
            recording = nil
        default: note = Labels.shortcutInvalid
        }
        return true
    }
}
