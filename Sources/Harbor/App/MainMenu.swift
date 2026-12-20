import AppKit

@MainActor
enum MainMenu {
    /// Items without a key here have one the person can change on the settings screen.
    static func build(target: AppDelegate) -> NSMenu {
        let app = submenu("Harbor", [item(Labels.settings, #selector(AppDelegate.openSettings), "", target), item(Labels.quit, #selector(NSApplication.terminate(_:)), "q", nil)])
        let edit = submenu(Labels.edit, [
            item(Labels.copy, #selector(NSText.copy(_:)), "c", nil),
            item(Labels.paste, #selector(NSText.paste(_:)), "v", nil),
            item(Labels.cut, #selector(NSText.cut(_:)), "x", nil),
            item(Labels.selectAll, #selector(NSText.selectAll(_:)), "a", nil),
            item(Labels.undo, Selector(("undo:")), "z", nil),
        ])
        let session = submenu(Labels.sessions, [
            item(Labels.newSession, #selector(AppDelegate.newSession), "", target),
            item(Labels.openFolder, #selector(AppDelegate.openFolder), "o", target),
            item(Labels.newTab, #selector(AppDelegate.newTab), "", target),
            item(Labels.split, #selector(AppDelegate.split), "", target),
            item(Labels.rename, #selector(AppDelegate.renameFocused), "r", target),
            item(Labels.closeSession, #selector(AppDelegate.closeFocused), "", target),
        ])
        let view = submenu(Labels.view, [
            item("\(Labels.waiting) · \(Labels.next)", #selector(AppDelegate.nextWaiting), "", target),
            item(Labels.nextTab, #selector(AppDelegate.nextTab), "", target),
            item(Labels.previousTab, #selector(AppDelegate.previousTab), "", target),
            item(Labels.fullScreen, #selector(NSWindow.toggleFullScreen(_:)), "f", nil, [.command, .control]),
        ])
        let menu = NSMenu()
        [app, edit, session, view].forEach(menu.addItem)
        return menu
    }

    private static func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let menu = NSMenu(title: title)
        items.forEach(menu.addItem)
        parent.submenu = menu
        return parent
    }

    private static func item(_ title: String, _ action: Selector, _ key: String, _ target: AnyObject?,
                             _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: key)
        entry.keyEquivalentModifierMask = modifiers
        entry.target = target
        return entry
    }
}
