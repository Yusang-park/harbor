import AppKit

enum ShortcutAction: String, Codable, CaseIterable {
    case newSession, closeSession, split, newTab, nextTab, previousTab
    case focusLeft, focusRight, focusUp, focusDown
    case nextWaiting, dismissWaiting, translate, dictate, settings, newTodo, toggleLongTerm, toggleSidebar, showSimulator
    case moveToPreviousTab, moveToNextTab

    var title: String {
        switch self {
        case .newSession: Labels.newSession
        case .closeSession: Labels.closeSession
        case .split: Labels.split
        case .newTab: Labels.newTab
        case .nextTab: Labels.nextTab
        case .previousTab: Labels.previousTab
        case .focusLeft: Labels.focusLeft
        case .focusRight: Labels.focusRight
        case .focusUp: Labels.focusUp
        case .focusDown: Labels.focusDown
        case .nextWaiting: Labels.nextWaiting
        case .dismissWaiting: Labels.dismissWaiting
        case .translate: Labels.translateSelection
        case .dictate: Labels.dictate
        case .settings: Labels.settings
        case .newTodo: Labels.newTodo
        case .toggleLongTerm: Labels.toggleLongTerm
        case .toggleSidebar: Labels.toggleSidebar
        case .showSimulator: Labels.showSimulator
        case .moveToPreviousTab: Labels.moveToPreviousTab
        case .moveToNextTab: Labels.moveToNextTab
        }
    }

    var standard: Shortcut {
        switch self {
        case .newSession: Shortcut(49, .control)
        case .closeSession: Shortcut(13, .command)
        case .split: Shortcut(2, [.command, .shift])
        case .newTab: Shortcut(17, .command)
        case .nextTab: Shortcut(30, [.command, .shift])
        case .previousTab: Shortcut(33, [.command, .shift])
        case .focusLeft: Shortcut(123, [.command, .shift])
        case .focusRight: Shortcut(124, [.command, .shift])
        case .focusUp: Shortcut(126, [.command, .shift])
        case .focusDown: Shortcut(125, [.command, .shift])
        case .nextWaiting: Shortcut(38, .command)
        case .dismissWaiting: Shortcut(2, .command)
        case .translate: Shortcut(48, .shift)
        // The backquote alone. ⌥Space belongs to the ChatGPT app.
        case .dictate: Shortcut(50, [])
        case .settings: Shortcut(43, .command)
        case .newTodo: Shortcut(45, .command)
        case .toggleLongTerm: Shortcut(37, .command)
        case .toggleSidebar: Shortcut(11, .command)
        case .showSimulator: Shortcut(34, .command)
        case .moveToPreviousTab: Shortcut(123, [.command, .control])
        case .moveToNextTab: Shortcut(124, [.command, .control])
        }
    }
}
