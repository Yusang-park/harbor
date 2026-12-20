import AppKit

/// Starts dragging a session, from its grab handle or its title row. The store knows which session is
/// in the air, so the tab row can show where it may go.
@MainActor
enum SessionDrag {
    static let threshold: CGFloat = 4

    static func begin(from view: NSView, event: NSEvent, sessionID: String, image: NSImage, store: WorkspaceStore) {
        let item = NSPasteboardItem()
        item.setData(Data(sessionID.utf8), forType: .harborSession)
        item.setString(DragPayload.session(sessionID), forType: .string)
        let draggingItem = NSDraggingItem(pasteboardWriter: item)
        // Centered on the pointer, as Ghostty does.
        let point = view.convert(event.locationInWindow, from: nil)
        let size = image.size
        draggingItem.setDraggingFrame(NSRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height),
                                      contents: image)
        let source = Source(store: store)
        store.draggedSession = sessionID
        let session = view.beginDraggingSession(with: [draggingItem], event: event, source: source)
        session.animatesToStartingPositionsOnCancelOrFail = false
    }

    private final class Source: NSObject, NSDraggingSource {
        private let store: WorkspaceStore
        init(store: WorkspaceStore) { self.store = store }

        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
            context == .withinApplication ? [.move, .copy] : []
        }

        func draggingSession(_ session: NSDraggingSession, movedTo screenPoint: NSPoint) { NSCursor.closedHand.set() }

        func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
            MainActor.assumeIsolated { store.draggedSession = nil }
        }
    }
}
