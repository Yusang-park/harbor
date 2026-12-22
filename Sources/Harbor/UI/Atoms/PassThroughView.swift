import AppKit

/// A view drawn over others that the pointer goes through, such as an underline over a terminal.
final class PassThroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
