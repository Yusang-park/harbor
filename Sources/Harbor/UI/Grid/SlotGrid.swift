import AppKit
import Combine
import HarborCore
import SwiftUI

/// Lays out the selected tab's sessions. Terminals of the last few tabs stay attached for quick
/// switching; the rest keep running in tmux without using graphics memory.
@MainActor
final class SlotGrid: NSView {
    private static let attachedLimit = TabLayout.columnCount * 2
    /// The share of a terminal's height, at its top and at its bottom, where a drop shares the column.
    private static let splitBand: CGFloat = 0.3
    private let engine: GhosttyEngine
    private let store: WorkspaceStore
    /// Most recently shown last.
    private var attached: [SlotView] = []
    private var empties: [NSHostingView<EmptySlot>] = []
    private var voiceObserver: AnyCancellable?
    private var focusObserver: AnyCancellable?
    /// Shows where a dragged session will land.
    private let dropMarker = NSView()
    var onWordClick: (String, String) -> Void = { _, _ in }
    var onEmptyClick: () -> Void = {}
    weak var actions: SessionActions?

    init(engine: GhosttyEngine, store: WorkspaceStore) {
        self.engine = engine
        self.store = store
        super.init(frame: .zero)
        // Without this, the background would also be painted over the rows above.
        clipsToBounds = true
        registerForDraggedTypes([.harborSession])
        dropMarker.wantsLayer = true
        dropMarker.layer!.backgroundColor = Theme.current.blue.withAlphaComponent(0.3).cgColor
        dropMarker.isHidden = true
        voiceObserver = store.$voiceTargetID.sink { [weak self] target in
            self?.attached.forEach { $0.isListening = $0.sessionID == target }
        }
        focusObserver = store.$focusedID.sink { [weak self] focused in
            self?.attached.forEach { $0.isFocused = $0.sessionID == focused }
        }
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override var isFlipped: Bool { true }

    func reload() {
        let visible = store.selectedTab.layout.sessions
        for id in visible { attach(id) }
        for slot in attached {
            let isVisible = visible.contains(slot.sessionID)
            slot.isHidden = !isVisible
            slot.terminal.setVisible(isVisible)
        }
        while attached.count > Self.attachedLimit, let oldest = attached.first, !visible.contains(oldest.sessionID) {
            detach(oldest.sessionID)
        }
        // A tab without sessions shows one empty slot; sessions share the whole width otherwise.
        let free = visible.isEmpty ? 1 : 0
        while empties.count > free { empties.removeLast().removeFromSuperview() }
        while empties.count < free {
            let view = NSHostingView(rootView: EmptySlot(onAdd: { [weak self] in self?.onEmptyClick() }))
            empties.append(view)
            addSubview(view)
        }
        arrange()
        needsDisplay = true
    }

    func focusTerminal() {
        guard let slot = attached.first(where: { $0.sessionID == store.focusedID }), window?.firstResponder !== slot.terminal else { return }
        window?.makeFirstResponder(slot.terminal)
    }

    func takeSelection(of id: String) -> String? {
        attached.first { $0.sessionID == id }?.terminal.takeSelection()
    }

    /// Hands a session's view to another place on screen until `takeBack`.
    func lend(_ id: String) -> SlotView {
        attach(id)
        let slot = attached.first { $0.sessionID == id }!
        slot.removeFromSuperview()
        slot.terminal.setVisible(true)
        return slot
    }

    func takeBack(_ slot: SlotView) {
        // The session may have ended in the meantime.
        guard attached.contains(where: { $0 === slot }) else { return }
        addSubview(slot)
    }

    func detach(_ id: String) {
        guard let index = attached.firstIndex(where: { $0.sessionID == id }) else { return }
        let slot = attached.remove(at: index)
        slot.removeFromSuperview()
        slot.terminal.destroy()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        arrange()
    }

    private func arrange() {
        guard !bounds.isEmpty, window != nil else { return }
        for (id, frame) in sessionFrames() { attached.first { $0.sessionID == id }?.frame = frame }
        empties.first?.frame = bounds
    }

    /// Columns share the width equally and a cut column's two sessions share its height.
    private func sessionFrames() -> [(id: String, frame: NSRect)] {
        let columns = store.selectedTab.layout.columns
        let count = CGFloat(columns.count)
        return columns.enumerated().flatMap { column, ids in
            let left = (bounds.width * CGFloat(column) / count).rounded()
            let right = (bounds.width * CGFloat(column + 1) / count).rounded()
            // One point on the right of every column but the last is left for the divider.
            let width = right - left - (column + 1 < columns.count ? 1 : 0)
            return ids.enumerated().map { row, id in
                let top = (bounds.height * CGFloat(row) / CGFloat(ids.count)).rounded()
                let bottom = (bounds.height * CGFloat(row + 1) / CGFloat(ids.count)).rounded()
                let divider: CGFloat = row > 0 ? 1 : 0
                return (id, NSRect(x: left, y: top + divider, width: width, height: bottom - top - divider))
            }
        }
    }

    // MARK: Dropping a session

    /// The session under the pointer and where beside it the dragged one goes. Over the title row and the
    /// middle of the terminal, the left or right half decides the order; only the top or bottom of the
    /// terminal shares the column. Handles sit at the top, so a drag across stays a change of order.
    private func dropTarget(at windowPoint: NSPoint, dragging dragged: String) -> (id: String, edge: TabLayout.Edge, frame: NSRect)? {
        let point = convert(windowPoint, from: nil)
        guard let (id, frame) = sessionFrames().first(where: { $0.frame.contains(point) }), id != dragged else { return nil }
        let terminalTop = frame.minY + SlotView.headerHeight
        let y = (point.y - terminalTop) / max(frame.maxY - terminalTop, 1)
        let edge: TabLayout.Edge
        if point.y > terminalTop, y < Self.splitBand { edge = .top }
        else if y > 1 - Self.splitBand { edge = .bottom }
        else { edge = point.x < frame.midX ? .left : .right }
        return (id, edge, frame)
    }

    /// Half of the target slot, on the side the session will go.
    private func showDropMarker(_ target: (id: String, edge: TabLayout.Edge, frame: NSRect)?) {
        if dropMarker.superview == nil { addSubview(dropMarker, positioned: .above, relativeTo: nil) }
        guard let target else { return dropMarker.isHidden = true }
        let frame = target.frame
        switch target.edge {
        case .left: dropMarker.frame = NSRect(x: frame.minX, y: frame.minY, width: frame.width / 2, height: frame.height)
        case .right: dropMarker.frame = NSRect(x: frame.midX, y: frame.minY, width: frame.width / 2, height: frame.height)
        case .top: dropMarker.frame = NSRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height / 2)
        case .bottom: dropMarker.frame = NSRect(x: frame.minX, y: frame.midY, width: frame.width, height: frame.height / 2)
        }
        dropMarker.isHidden = false
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let dragged = DragPayload.sessionID(on: sender.draggingPasteboard) else { return [] }
        let target = dropTarget(at: sender.draggingLocation, dragging: dragged)
        showDropMarker(target)
        return target == nil ? [] : .move
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { showDropMarker(nil) }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        // A drop over a terminal reaches here through it, and AppKit then ends the drag there, not here.
        defer { showDropMarker(nil) }
        guard let dragged = DragPayload.sessionID(on: sender.draggingPasteboard),
              let target = dropTarget(at: sender.draggingLocation, dragging: dragged) else { return false }
        // The drag ends first, so its picture leaves the pointer at once; the slots move right after.
        DispatchQueue.main.async { [store] in _ = store.move(dragged, beside: target.id, at: target.edge) }
        return true
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) { showDropMarker(nil) }

    override func draw(_ dirtyRect: NSRect) {
        Theme.current.background.setFill()
        dirtyRect.fill()
        Theme.current.line.setFill()
        for (_, frame) in sessionFrames() {
            if frame.maxX < bounds.maxX { NSRect(x: frame.maxX, y: 0, width: 1, height: bounds.height).fill() }
            if frame.minY > 0 { NSRect(x: frame.minX, y: frame.minY - 1, width: frame.width, height: 1).fill() }
        }
    }

    private func attach(_ id: String) {
        if let index = attached.firstIndex(where: { $0.sessionID == id }) {
            attached.append(attached.remove(at: index))
            return
        }
        let session = store.sessions[id]!
        Tmux.ensure(session)
        let terminal = SurfaceView(sessionID: id, frame: .zero)
        terminal.sessionDrop = self
        let slot = SlotView(store: store, sessionID: id, terminal: terminal, actions: actions)
        addSubview(slot)
        attached.append(slot)
        slot.isListening = store.voiceTargetID == id
        slot.isFocused = store.focusedID == id
        arrange()
        slot.layoutSubtreeIfNeeded()
        terminal.onFocus = { [store] in store.focus(id) }
        terminal.onWordClick = { [weak self] word in self?.onWordClick(id, word) }
        terminal.onClose = { [weak self] isAlive in self?.closeRequested(id, isAlive: isAlive) }
        terminal.create(app: engine.app, command: Tmux.attachCommand(id), folder: session.folder)
    }

    private func closeRequested(_ id: String, isAlive: Bool) {
        if isAlive {
            (NSApp.delegate as! AppDelegate).close(id)
        } else if Tmux.exists(id) {
            detach(id)
        } else {
            store.remove(id)
        }
    }
}
