import AppKit

/// What is carried while a session or a tab is dragged. Plain text, so SwiftUI can move it without a custom type.
enum DragPayload {
    private static let sessionPrefix = "harbor-session:"
    private static let tabPrefix = "harbor-tab:"

    static func session(_ id: String) -> String { sessionPrefix + id }
    static func tab(_ id: String) -> String { tabPrefix + id }
    static func sessionID(in text: String) -> String? { text.hasPrefix(sessionPrefix) ? String(text.dropFirst(sessionPrefix.count)) : nil }
    static func tabID(in text: String) -> String? { text.hasPrefix(tabPrefix) ? String(text.dropFirst(tabPrefix.count)) : nil }

    /// The session id a drag from a slot carries, if it is one.
    static func sessionID(on board: NSPasteboard) -> String? {
        board.data(forType: .harborSession).map { String(decoding: $0, as: UTF8.self) }
    }
}

extension NSPasteboard.PasteboardType {
    /// Marks a session dragged by its title, so terminals pass it on instead of pasting it as text.
    static let harborSession = NSPasteboard.PasteboardType("local.harbor.session")
}
