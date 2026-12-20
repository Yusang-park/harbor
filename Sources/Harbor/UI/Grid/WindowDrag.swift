import AppKit
import HarborCore

/// Drags a session inside Harbor's window without the system's drag and drop, so nothing stays under the
/// pointer after the drop. A small picture follows the pointer, the grid or the tab row shows where the
/// session will go, and letting go moves it there.
@MainActor
enum WindowDrag {
    static let threshold: CGFloat = 4

    static func session(_ id: String, image: NSImage, from event: NSEvent, grid: SlotGrid, row: TabRowState, store: WorkspaceStore) {
        guard let window = event.window, let content = window.contentView else { return }
        let preview = NSImageView(image: image)
        preview.frame.size = image.size
        preview.alphaValue = 0.85
        content.addSubview(preview, positioned: .above, relativeTo: nil)
        row.draggedSession = id
        NSCursor.closedHand.push()
        var slot: SlotGrid.Target?
        var tab: TabDropSpot?
        var current = event
        while true {
            let point = current.locationInWindow
            let local = content.convert(point, from: nil)
            preview.setFrameOrigin(NSPoint(x: local.x - image.size.width / 2, y: local.y - image.size.height / 2))
            tab = row.spot(atWindowPoint: point, intoTabs: true).flatMap { isUseful($0, for: id, store: store) ? $0 : nil }
            slot = tab == nil ? grid.dropTarget(at: point, dragging: id) : nil
            grid.showDropMarker(slot)
            row.spot = tab
            if current.type == .leftMouseUp { break }
            guard let next = window.nextEvent(matching: [.leftMouseDragged, .leftMouseUp], until: .distantFuture, inMode: .eventTracking, dequeue: true) else { break }
            current = next
        }
        preview.removeFromSuperview()
        grid.showDropMarker(nil)
        row.spot = nil
        row.draggedSession = nil
        NSCursor.pop()
        if let slot { _ = store.move(id, beside: slot.id, at: slot.edge) }
        switch tab {
        case .tab(let tabID): store.place(id, in: tabID)
        case .gap(let gap): store.placeInNewTab(id, at: gap)
        case nil: break
        }
    }

    /// A session's own tab is no place to drop it.
    private static func isUseful(_ spot: TabDropSpot, for id: String, store: WorkspaceStore) -> Bool {
        guard case .tab(let tabID) = spot else { return true }
        return store.tabs.first { $0.id == tabID }?.layout.sessions.contains(id) == false
    }
}
