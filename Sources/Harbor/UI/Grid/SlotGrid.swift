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
    var onWordClick: (String, String) -> Void = { _, _ in }
    var onEmptyClick: () -> Void = {}

    init(engine: GhosttyEngine, store: WorkspaceStore) {
        self.engine = engine
        self.store = store
        super.init(frame: .zero)
        // Without this, the background would also be painted over the rows above.
        clipsToBounds = true
        voiceObserver = store.$voiceTargetID.sink { [weak self] target in
            self?.attached.forEach { $0.isListening = $0.sessionID == target }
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
            let view = NSHostingView(rootView: EmptySlot { [weak self] in self?.onEmptyClick() })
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
        let slot = SlotView(store: store, sessionID: id, terminal: terminal)
        addSubview(slot)
        attached.append(slot)
        slot.isListening = store.voiceTargetID == id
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
