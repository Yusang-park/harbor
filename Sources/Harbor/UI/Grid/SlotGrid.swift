import AppKit
import Combine
import HarborCore
import SwiftUI

/// Lays out the selected tab's sessions. Terminals of the last few tabs stay attached for quick
/// switching; the rest keep running in tmux without using graphics memory.
@MainActor
final class SlotGrid: NSView {
    private static let attachedLimit = TabLayout.columnCount * 2
    private let engine: GhosttyEngine
    private let store: WorkspaceStore
    /// Most recently shown last.
    private var attached: [SlotView] = []
    private var empties: [NSHostingView<EmptySlot>] = []
    private var voiceObserver: AnyCancellable?
    private var focusObserver: AnyCancellable?
    /// Shows where a dragged session will land.
    private let dropMarker = NSView()
    private var dropTarget: Int?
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
        dropMarker.layer!.backgroundColor = Theme.current.blue.withAlphaComponent(0.18).cgColor
        dropMarker.layer!.borderColor = Theme.current.blue.cgColor
        dropMarker.layer!.borderWidth = 2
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
        let free = store.selectedTab.layout.slots.count - visible.count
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
        let layout = store.selectedTab.layout
        let ids = layout.sessions
        for (index, slot) in layout.slots.enumerated() {
            let frame = frame(of: slot)
            if index < ids.count { attached.first { $0.sessionID == ids[index] }?.frame = frame }
            else if index - ids.count < empties.count { empties[index - ids.count].frame = frame }
        }
    }

    // MARK: Dropping a session

    /// The slot under the pointer, by its place in the layout.
    private func slotIndex(at windowPoint: NSPoint) -> Int? {
        let point = convert(windowPoint, from: nil)
        return store.selectedTab.layout.slots.firstIndex { frame(of: $0).contains(point) }
    }

    private func showDropMarker(at index: Int?) {
        guard index != dropTarget else { return }
        dropTarget = index
        if dropMarker.superview == nil { addSubview(dropMarker, positioned: .above, relativeTo: nil) }
        let slots = store.selectedTab.layout.slots
        guard let index, index < slots.count else { return dropMarker.isHidden = true }
        dropMarker.frame = frame(of: slots[index])
        dropMarker.isHidden = false
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { draggingUpdated(sender) }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let dragged = DragPayload.sessionID(on: sender.draggingPasteboard) else { return [] }
        let index = slotIndex(at: sender.draggingLocation)
        let ids = store.selectedTab.layout.sessions
        // Its own slot, or the free slot it would only move to when it is already last, changes nothing.
        let changesNothing = index.map { $0 < ids.count ? ids[$0] == dragged : ids.last == dragged } ?? true
        showDropMarker(at: changesNothing ? nil : index)
        return changesNothing ? [] : .move
    }

    override func draggingExited(_ sender: NSDraggingInfo?) { showDropMarker(at: nil) }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let dragged = DragPayload.sessionID(on: sender.draggingPasteboard), let index = dropTarget else { return false }
        let ids = store.selectedTab.layout.sessions
        if index < ids.count { store.swap(dragged, with: ids[index]) } else { store.moveToFreeSlot(dragged) }
        // A drop over a terminal reaches here through it, and AppKit then ends the drag there, not here.
        showDropMarker(at: nil)
        return true
    }

    override func concludeDragOperation(_ sender: NSDraggingInfo?) { showDropMarker(at: nil) }

    private func frame(of slot: TabLayout.Slot) -> NSRect {
        let left = (bounds.width * CGFloat(slot.column) / CGFloat(TabLayout.columnCount)).rounded()
        let right = (bounds.width * CGFloat(slot.column + 1) / CGFloat(TabLayout.columnCount)).rounded()
        let top = (bounds.height * CGFloat(slot.row) / CGFloat(slot.rows)).rounded()
        let bottom = (bounds.height * CGFloat(slot.row + 1) / CGFloat(slot.rows)).rounded()
        // One point on the right and above lower halves is left for the divider.
        let divider: CGFloat = slot.row > 0 ? 1 : 0
        return NSRect(x: left, y: top + divider, width: right - left - 1, height: bottom - top - divider)
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.current.background.setFill()
        dirtyRect.fill()
        Theme.current.line.setFill()
        for slot in store.selectedTab.layout.slots {
            let frame = frame(of: slot)
            NSRect(x: frame.maxX, y: 0, width: 1, height: bounds.height).fill()
            if slot.row > 0 { NSRect(x: frame.minX, y: frame.minY - 1, width: frame.width, height: 1).fill() }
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
