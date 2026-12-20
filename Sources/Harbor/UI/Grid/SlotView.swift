import AppKit
import SwiftUI

/// One session in the grid: a title row above its terminal.
final class SlotView: NSView {
    static let headerHeight: CGFloat = 34
    let sessionID: String
    let terminal: SurfaceView
    private let header: NSHostingView<SlotHeader>
    private let outline = CALayer()

    init(store: WorkspaceStore, sessionID: String, terminal: SurfaceView) {
        self.sessionID = sessionID
        self.terminal = terminal
        header = NSHostingView(rootView: SlotHeader(store: store, sessionID: sessionID))
        super.init(frame: .zero)
        wantsLayer = true
        addSubview(header)
        addSubview(terminal)
        outline.borderColor = Theme.current.green.cgColor
        outline.zPosition = 1
        layer!.addSublayer(outline)
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override var isFlipped: Bool { true }

    /// The slot turns green while speech is being sent to it.
    var isListening = false {
        didSet {
            outline.borderWidth = isListening ? 2 : 0
            outline.backgroundColor = isListening ? Theme.current.green.withAlphaComponent(0.1).cgColor : nil
        }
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

    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(terminal) }
}
