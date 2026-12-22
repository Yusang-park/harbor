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
    /// Underlines the file name under the pointer.
    /// One underline for each line a hovered path takes.
    private var linkLines: [NSView] = []

    init(store: WorkspaceStore, sessionID: String, terminal: SurfaceView, actions: SessionActions?,
         onDrag: @escaping (NSEvent, NSImage) -> Void) {
        self.sessionID = sessionID
        self.terminal = terminal
        header = SlotHeaderHost(rootView: SlotHeader(store: store, sessionID: sessionID, onRename: {}, onClose: {}))
        super.init(frame: .zero)
        header.rootView = SlotHeader(store: store, sessionID: sessionID,
                                     onRename: { [weak actions] in actions?.rename(sessionID) },
                                     onClose: { [weak actions] in actions?.close(sessionID) })
        header.onClick = { [weak self] in self?.focusTerminal() }
        header.onDoubleClick = { [weak actions] in actions?.rename(sessionID) }
        let drag: (NSEvent) -> Void = { [weak self] event in
            guard let self else { return }
            onDrag(event, SlotSnapshot.image(of: self))
        }
        header.onDrag = drag
        handle.onDrag = drag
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

    /// The sorting just moved the session here: a thick border and a wash for a moment.
    var hasArrived = false { didSet { paintOutline(fades: true) } }

    /// The border jumps to its new look; only the arrival light fades in and out.
    private func paintOutline(fades: Bool = false) {
        CATransaction.begin()
        CATransaction.setDisableActions(!fades)
        defer { CATransaction.commit() }
        let color = isListening ? Theme.current.green : Theme.current.blue
        outline.borderColor = color.cgColor
        outline.borderWidth = isListening || hasArrived ? 2 : isFocused ? 1 : 0
        outline.backgroundColor = isListening || hasArrived ? color.withAlphaComponent(0.1).cgColor : nil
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

    /// `span` is in the terminal's coordinates.
    func showLink(_ spans: [NSRect]) {
        while linkLines.count < spans.count {
            let line = PassThroughView()
            line.wantsLayer = true
            line.layer!.backgroundColor = Theme.current.text.cgColor
            addSubview(line)
            linkLines.append(line)
        }
        for (index, line) in linkLines.enumerated() {
            line.isHidden = index >= spans.count
            guard index < spans.count else { continue }
            let frame = convert(spans[index], from: terminal)
            line.frame = NSRect(x: frame.minX, y: frame.maxY - 1, width: frame.width, height: 1)
        }
    }

    private static let copiedShown: TimeInterval = 1.2
    private var copiedNote: NSTextField?

    /// A short note at the top right that the whole text was copied.
    func showCopied() {
        copiedNote?.removeFromSuperview()
        let note = NSTextField(labelWithString: Labels.copied)
        note.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        note.textColor = Theme.current.background
        note.wantsLayer = true
        note.layer!.backgroundColor = Theme.current.accent.cgColor
        note.alignment = .center
        note.sizeToFit()
        let size = NSSize(width: note.frame.width + 20, height: note.frame.height + 8)
        note.frame = NSRect(x: bounds.maxX - size.width - 12, y: terminal.frame.maxY - size.height - 12, width: size.width, height: size.height)
        addSubview(note)
        copiedNote = note
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.copiedShown) { [weak self, weak note] in
            note?.removeFromSuperview()
            if self?.copiedNote === note { self?.copiedNote = nil }
        }
    }

    private func focusTerminal() { window?.makeFirstResponder(terminal) }
}
