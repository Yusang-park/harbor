import AppKit

/// In full screen, the title bar that slides down with the menu bar is drawn by macOS in its own gray.
/// It is painted the theme's deep color instead.
enum FullScreenTitlebar {
    @MainActor
    static func paint(_ window: NSWindow) {
        guard let titlebar = window.standardWindowButton(.closeButton)?.superview?.superview else { return }
        titlebar.wantsLayer = true
        titlebar.layer?.backgroundColor = Theme.current.deep.cgColor
        for case let effect as NSVisualEffectView in titlebar.subviews { effect.isHidden = true }
    }
}
