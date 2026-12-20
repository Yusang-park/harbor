import AppKit
import SwiftUI

/// One session in the grid: a title row above its terminal.
final class SlotView: NSView {
    static let headerHeight: CGFloat = 34
    let sessionID: String
    let terminal: SurfaceView
    private let header: SlotHeaderHost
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
        header.dragContents = { [weak self] in
            guard let self else { return nil }
            return (SlotSnapshot.image(of: self, header: self.header), sessionID)
        }
        wantsLayer = true
        addSubview(header)
        addSubview(terminal)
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
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        outline.frame = bounds
        CATransaction.commit()
    }

    override func mouseDown(with event: NSEvent) { focusTerminal() }

    private func focusTerminal() { window?.makeFirstResponder(terminal) }
}
