import AppKit
import SwiftUI

/// The title row of a slot. Clicks are handled here, not by SwiftUI gestures, which would keep a drag from starting.
final class SlotHeaderHost: NSHostingView<SlotHeader> {
    private var pressedAt: NSPoint?
    private var clicks = DoubleClick()
    var onClick: () -> Void = {}
    var onDoubleClick: () -> Void = {}
    /// Starts dragging the session.
    var onDrag: (NSEvent) -> Void = { _ in }

    override func mouseDown(with event: NSEvent) {
        pressedAt = event.locationInWindow
        if clicks.register(at: event.timestamp) { onDoubleClick() }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = pressedAt, hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) > SessionDrag.threshold else { return }
        pressedAt = nil
        onDrag(event)
    }

    override func mouseUp(with event: NSEvent) {
        if pressedAt != nil, event.clickCount == 1 { onClick() }
        pressedAt = nil
    }
}
