import AppKit
import SwiftUI

/// One session in the grid: a title row above its terminal.
final class SlotView: NSView {
    static let headerHeight: CGFloat = 34
    let sessionID: String
    let terminal: SurfaceView
    private let header: SlotHeaderHost
    private let handle = GrabHandle()
    private let outline = CALayer()

    init(store: WorkspaceStore, sessionID: String, terminal: SurfaceView, actions: SessionActions?) {
        self.sessionID = sessionID
        self.terminal = terminal
        header = SlotHeaderHost(rootView: SlotHeader(store: store, sessionID: sessionID, onRename: {}, onClose: {}))
        super.init(frame: .zero)
        header.rootView = SlotHeader(store: store, sessionID: sessionID,
                                     onRename: { [weak actions] in actions?.rename(sessionID) },
                                     onClose: { [weak actions] in actions?.close(sessionID) })
        header.onClick = { [weak self] in self?.focusTerminal() }
        header.onDoubleClick = { [weak actions] in actions?.rename(sessionID) }
        let drag: (NSEvent, NSView) -> Void = { [weak self, weak store] event, view in
            guard let self, let store else { return }
            SessionDrag.begin(from: view, event: event, sessionID: sessionID, image: SlotSnapshot.image(of: self), store: store)
        }
        header.onDrag = { [weak header] event in header.map { drag(event, $0) } }
        handle.onDrag = { [weak handle] event in handle.map { drag(event, $0) } }
        handle.isHidden = true
        wantsLayer = true
        addSubview(header)
        addSubview(terminal)
        addSubview(handle)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInActiveApp, .inVisibleRect], owner: self))
        outline.zPosition = 1
        layer!.addSublayer(outline)
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override var isFlipped: Bool { true }

    /// The slot turns green while speech is being sent to it.
    var isListening = false { didSet { paintOutline() } }
    /// The slot with the cursor has a blue border.
    var isFocused = false { didSet { paintOutline() } }

    private func paintOutline() {
        let color = isListening ? Theme.current.green : Theme.current.blue
        outline.borderColor = color.cgColor
        outline.borderWidth = isListening ? 2 : isFocused ? 1 : 0
        outline.backgroundColor = isListening ? Theme.current.green.withAlphaComponent(0.1).cgColor : nil
    }

    override func layout() {
        super.layout()
        header.frame = NSRect(x: 0, y: 0, width: bounds.width, height: Self.headerHeight)
        terminal.frame = NSRect(x: 0, y: Self.headerHeight, width: bounds.width, height: bounds.height - Self.headerHeight)
        handle.frame = NSRect(x: ((bounds.width - GrabHandle.size.width) / 2).rounded(), y: 0, width: GrabHandle.size.width, height: GrabHandle.size.height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        outline.frame = bounds
        CATransaction.commit()
    }

    override func mouseDown(with event: NSEvent) { focusTerminal() }

    /// As in Ghostty, the handle shows while the pointer is in the top fifth of the slot.
    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let band = min(bounds.height, max(GrabHandle.size.height, bounds.height * 0.2))
        handle.isHidden = point.y > band
    }

    override func mouseExited(with event: NSEvent) { handle.isHidden = true }

    private func focusTerminal() { window?.makeFirstResponder(terminal) }
}
