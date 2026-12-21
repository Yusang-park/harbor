import AppKit

/// The sidebar's right edge. Dragging it changes the sidebar's width; letting go keeps the new width.
final class SidebarEdge: NSView {
    static let width: CGFloat = 6
    /// The width the drag asks for, live.
    var onResize: (CGFloat) -> Void = { _ in }
    /// The drag ended at this width.
    var onSettle: (CGFloat) -> Void = { _ in }
    private var startX: CGFloat = 0
    private var startWidth: CGFloat = 0
    var currentWidth: () -> CGFloat = { 0 }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .resizeLeftRight) }

    override func mouseDown(with event: NSEvent) {
        startX = event.locationInWindow.x
        startWidth = currentWidth()
    }

    override func mouseDragged(with event: NSEvent) { onResize(startWidth + event.locationInWindow.x - startX) }

    override func mouseUp(with event: NSEvent) { onSettle(currentWidth()) }
}
