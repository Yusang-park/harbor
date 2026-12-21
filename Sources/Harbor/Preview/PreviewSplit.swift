import AppKit

/// An opened file with the session that opened it, half and half over the sessions, until the file closes.
@MainActor
final class PreviewSplit: NSView {
    let slot: SlotView
    private let preview: FilePreview

    init(slot: SlotView, preview: FilePreview) {
        self.slot = slot
        self.preview = preview
        super.init(frame: .zero)
        wantsLayer = true
        layer!.backgroundColor = Theme.current.background.cgColor
        preview.removeFromSuperview()
        addSubview(slot)
        addSubview(preview)
        preview.isHidden = false
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let half = (bounds.width / 2).rounded()
        slot.frame = NSRect(x: 0, y: 0, width: half, height: bounds.height)
        preview.frame = NSRect(x: half, y: 0, width: bounds.width - half, height: bounds.height)
    }
}
