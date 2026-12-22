import AppKit
import Combine
import HarborCore
import SwiftUI

/// Lays out the selected tab's sessions. Terminals of the last few tabs stay attached for quick
/// switching; the rest keep running in tmux without using graphics memory.
@MainActor
final class SlotGrid: NSView {
    private static let attachedLimit = TabLayout.columnCount * 2
    /// The share of a terminal's height, at its bottom, where a drop shares the column.
    private static let splitBand: CGFloat = 0.3
    /// Width of the bar marking a drop beside a session.
    private static let barWidth: CGFloat = 6
    typealias Target = (id: String, edge: TabLayout.Edge, frame: NSRect)
    private let engine: GhosttyEngine
    private let store: WorkspaceStore
    private let row: TabRowState
    /// Most recently shown last.
    private var attached: [SlotView] = []
    private var empties: [NSHostingView<EmptySlot>] = []
    private var voiceObserver: AnyCancellable?
    private var focusObserver: AnyCancellable?
    private var arrivalObserver: AnyCancellable?
    /// Shows where a dragged session will land.
    private let dropMarker = NSView()
    /// Off while the focus keys point at the tab row or the waiting bar: no session then has the cursor.
    var showsFocus = true { didSet { paintFocus() } }
    /// A terminal took the cursor, by a click for one.
    var onTerminalFocus: () -> Void = {}
    var onWordClick: (String, String) -> Void = { _, _ in }
    var onEmptyClick: () -> Void = {}
    weak var actions: SessionActions?

    init(engine: GhosttyEngine, store: WorkspaceStore, row: TabRowState) {
        self.engine = engine
        self.store = store
        self.row = row
        super.init(frame: .zero)
        // Without this, the background would also be painted over the rows above.
        clipsToBounds = true
        dropMarker.wantsLayer = true
        dropMarker.layer!.backgroundColor = Theme.current.blue.withAlphaComponent(0.35).cgColor
        dropMarker.isHidden = true
        voiceObserver = store.$voiceTargetID.sink { [weak self] target in
            self?.attached.forEach { $0.isListening = $0.sessionID == target }
        }
        focusObserver = store.$focusedID.sink { [weak self] focused in self?.paintFocus(focused) }
        arrivalObserver = store.$arrivedID.sink { [weak self] arrived in
            self?.attached.forEach { $0.hasArrived = $0.sessionID == arrived }
        }
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    private func paintFocus(_ focused: String? = nil) {
        let focused = focused ?? store.focusedID
        attached.forEach { $0.isFocused = showsFocus && $0.sessionID == focused }
    }

    override var isFlipped: Bool { true }

    func reload() {
        let visible = store.selectedTab.layout.sessions
        for id in visible { attach(id) }
        for slot in attached where !lent.contains(slot.sessionID) {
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

    /// Before the sessions change size all at once, such as when the sidebar opens.
    func holdPictures() {
        attached.filter { !$0.isHidden }.forEach { $0.terminal.holdPicture(for: Self.resizeHold) }
    }

    static let resizeHold: TimeInterval = 0.3

    func focusTerminal() {
        guard let slot = attached.first(where: { $0.sessionID == store.focusedID }), window?.firstResponder !== slot.terminal else { return }
        window?.makeFirstResponder(slot.terminal)
    }

    func takeSelection(of id: String) -> String? {
        attached.first { $0.sessionID == id }?.terminal.takeSelection()
    }

    /// Hands a session's view to another place on screen until `takeBack`.
    /// Sessions shown elsewhere, such as the panel of a waiting session. The grid leaves them where they are.
    private var lent: Set<String> = []

    func lend(_ id: String) -> SlotView {
        attach(id)
        lent.insert(id)
        let slot = attached.first { $0.sessionID == id }!
        slot.removeFromSuperview()
        slot.terminal.setVisible(true)
        return slot
    }

    func takeBack(_ slot: SlotView) {
        // The session may have ended in the meantime.
        lent.remove(slot.sessionID)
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
        // Terminals jump to their new size. Left to Core Animation, each one's picture would be stretched
        // over a quarter second, which reads as the whole window flickering when a session closes.
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (id, frame) in sessionFrames() where !lent.contains(id) { attached.first { $0.sessionID == id }?.frame = frame }
        empties.first?.frame = bounds
        CATransaction.commit()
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

    /// The session under the pointer and where beside it the dragged one goes. The left or right half
    /// changes the order; only the bottom of the terminal shares its column. Handles sit at the top, so a
    /// drag across never cuts a session by accident. A drop that would change nothing has no target.
    func dropTarget(at windowPoint: NSPoint, dragging dragged: String) -> Target? {
        let point = convert(windowPoint, from: nil)
        guard let (id, frame) = sessionFrames().first(where: { $0.frame.contains(point) }), id != dragged else { return nil }
        let terminalTop = frame.minY + SlotView.headerHeight
        let y = (point.y - terminalTop) / max(frame.maxY - terminalTop, 1)
        let edge: TabLayout.Edge = y > 1 - Self.splitBand ? .bottom : point.x < frame.midX ? .left : .right
        var layout = store.selectedTab.layout
        guard layout.move(dragged, beside: id, at: edge), layout != store.selectedTab.layout else { return nil }
        return (id, edge, frame)
    }

    /// A bar on the side of the target the session goes to, or the lower half when it shares the column.
    func showDropMarker(_ target: Target?) {
        if dropMarker.superview == nil { addSubview(dropMarker, positioned: .above, relativeTo: nil) }
        guard let target else { return dropMarker.isHidden = true }
        let frame = target.frame, bar = Self.barWidth
        switch target.edge {
        case .left: dropMarker.frame = NSRect(x: max(frame.minX - bar / 2, 0), y: frame.minY, width: bar, height: frame.height)
        case .right: dropMarker.frame = NSRect(x: min(frame.maxX - bar / 2, bounds.width - bar), y: frame.minY, width: bar, height: frame.height)
        case .top: dropMarker.frame = NSRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height / 2)
        case .bottom: dropMarker.frame = NSRect(x: frame.minX, y: frame.midY, width: frame.width, height: frame.height / 2)
        }
        dropMarker.layer!.backgroundColor = Theme.current.blue.withAlphaComponent(target.edge == .bottom ? 0.35 : 1).cgColor
        dropMarker.isHidden = false
    }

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
        let slot = SlotView(store: store, sessionID: id, terminal: terminal, actions: actions) { [weak self] event, image in
            guard let self else { return }
            WindowDrag.session(id, image: image, from: event, grid: self, row: self.row, store: self.store)
        }
        addSubview(slot)
        attached.append(slot)
        slot.isListening = store.voiceTargetID == id
        slot.isFocused = showsFocus && store.focusedID == id
        arrange()
        slot.layoutSubtreeIfNeeded()
        terminal.onFocus = { [weak self, store] in
            store.focus(id)
            self?.onTerminalFocus()
        }
        terminal.onWordClick = { [weak self] word in self?.onWordClick(id, word) }
        terminal.namesFile = { [store] word in
            WebLink.url(word) != nil || store.sessions[id].map { FileLink.existing(word, folder: $0.folder) != nil } == true
        }
        terminal.webPage = { [store] word in store.sessions[id].flatMap { WebLink.page(word, folder: $0.folder) } }
        terminal.pathToCopy = { [store] text in
            if CutText.isCut(text) { return store.sessions[id]?.conversation.flatMap { Transcript.complete(text, in: $0) } }
            return FileLink.absolutePath(text)
        }
        terminal.onCopied = { [weak slot] _ in slot?.showCopied() }
        terminal.onLinkHover = { [weak slot] in slot?.showLink($0) }
        terminal.readDragSelection = { Tmux.copiedText() }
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
