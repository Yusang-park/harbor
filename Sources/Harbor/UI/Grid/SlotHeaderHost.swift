import AppKit
import SwiftUI

/// The title row of a slot. Dragging it picks the session up, as dragging a split's handle does in Ghostty.
final class SlotHeaderHost: NSHostingView<SlotHeader> {
    private static let dragThreshold: CGFloat = 4
    private var pressedAt: NSPoint?
    private let source = SlotDragSource()
    var onClick: () -> Void = {}
    var onDoubleClick: () -> Void = {}
    /// Returns the picture that follows the pointer and the session id.
    var dragContents: () -> (image: NSImage, sessionID: String)? = { nil }

    /// Clicks are handled here, not by SwiftUI gestures, which would keep the drag from starting.
    override func mouseDown(with event: NSEvent) {
        pressedAt = event.locationInWindow
        if event.clickCount == 2 { onDoubleClick() }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = pressedAt, hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) > Self.dragThreshold,
              let contents = dragContents() else { return }
        pressedAt = nil
        let item = NSPasteboardItem()
        item.setData(Data(contents.sessionID.utf8), forType: .harborSession)
        item.setString(DragPayload.session(contents.sessionID), forType: .string)
        let draggingItem = NSDraggingItem(pasteboardWriter: item)
        let point = convert(event.locationInWindow, from: nil)
        let size = contents.image.size
        draggingItem.setDraggingFrame(NSRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height),
                                      contents: contents.image)
        let session = beginDraggingSession(with: [draggingItem], event: event, source: source)
        session.animatesToStartingPositionsOnCancelOrFail = true
    }

    override func mouseUp(with event: NSEvent) {
        if pressedAt != nil, event.clickCount == 1 { onClick() }
        pressedAt = nil
    }

}

/// Sessions are dragged only within Harbor.
private final class SlotDragSource: NSObject, NSDraggingSource {
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? [.move, .copy] : []
    }
}
