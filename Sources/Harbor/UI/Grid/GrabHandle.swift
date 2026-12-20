import AppKit

/// Ghostty's split handle: an ellipsis at the top center of a slot, shown while the pointer is near the top.
final class GrabHandle: NSView {
    static let size = NSSize(width: 80, height: 12)
    private var pressedAt: NSPoint?
    private var isHovering = false { didSet { needsDisplay = true } }
    var onDrag: (NSEvent) -> Void = { _ in }

    override init(frame: NSRect) {
        super.init(frame: frame)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override func draw(_ dirtyRect: NSRect) {
        let symbol = NSImage(systemSymbolName: "ellipsis", accessibilityDescription: nil)!
            .withSymbolConfiguration(.init(pointSize: 10, weight: .semibold))!
        let tinted = NSImage(size: symbol.size, flipped: false) { rect in
            symbol.draw(in: rect)
            Theme.current.text.withAlphaComponent(self.isHovering ? 0.8 : 0.3).set()
            rect.fill(using: .sourceAtop)
            return true
        }
        tinted.draw(at: NSPoint(x: (bounds.width - symbol.size.width) / 2, y: (bounds.height - symbol.size.height) / 2), from: .zero,
                    operation: .sourceOver, fraction: 1)
    }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func mouseEntered(with event: NSEvent) { isHovering = true }
    override func mouseExited(with event: NSEvent) { isHovering = false }
    /// Swallowed, so a press on the handle never reaches the terminal or the title row.
    override func mouseDown(with event: NSEvent) { pressedAt = event.locationInWindow }

    override func mouseDragged(with event: NSEvent) {
        guard let start = pressedAt, hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) > SessionDrag.threshold else { return }
        pressedAt = nil
        onDrag(event)
    }
}
