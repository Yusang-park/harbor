import AppKit

/// A simulator's screen inside Harbor: drawn straight from the surface the simulator renders into,
/// fitted to the view, and it takes clicks, drags and keys as touches and key presses.
@MainActor
final class DeviceScreenView: NSView {
    private let simulator: IOSSimulator
    var udid: String { simulator.udid }
    private let picture = CALayer()

    init(simulator: IOSSimulator) {
        self.simulator = simulator
        super.init(frame: .zero)
        wantsLayer = true
        layer!.backgroundColor = Theme.current.background.cgColor
        picture.contentsGravity = .resizeAspect
        picture.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        layer!.addSublayer(picture)
        simulator.onFrame = { [weak self] in self?.redraw() }
        redraw()
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    deinit { MainActor.assumeIsolated { simulator.stop() } }

    private func redraw() {
        guard let surface = simulator.surface else { return }
        // The same surface drawn anew: Core Animation is told so instead of being handed it again.
        let changed = NSSelectorFromString("setContentsChanged")
        if picture.contents as? IOSurface === surface, picture.responds(to: changed) { picture.perform(changed) } else { picture.contents = surface }
        needsLayout = true
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = screenRect
        CATransaction.commit()
    }

    /// Where the screen sits in the view, kept to its own shape.
    private var screenRect: NSRect {
        guard let surface = simulator.surface, surface.width > 0, surface.height > 0 else { return bounds }
        let size = CGSize(width: surface.width, height: surface.height)
        let scale = min(bounds.width / size.width, bounds.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        return NSRect(x: (bounds.width - fitted.width) / 2, y: (bounds.height - fitted.height) / 2, width: fitted.width, height: fitted.height).integral
    }

    private func share(of event: NSEvent) -> CGPoint? {
        let point = convert(event.locationInWindow, from: nil), rect = screenRect
        guard rect.width > 0, rect.height > 0 else { return nil }
        let x = (point.x - rect.minX) / rect.width, y = 1 - (point.y - rect.minY) / rect.height
        return CGPoint(x: min(max(x, 0), 1), y: min(max(y, 0), 1))
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        guard screenRect.contains(convert(event.locationInWindow, from: nil)), let share = share(of: event) else { return }
        simulator.touch(.leftMouseDown, at: share)
    }

    override func mouseDragged(with event: NSEvent) { share(of: event).map { simulator.touch(.leftMouseDragged, at: $0) } }
    override func mouseUp(with event: NSEvent) { share(of: event).map { simulator.touch(.leftMouseUp, at: $0) } }

    /// Keys typed while the screen has the cursor go to the device, except Harbor's own: Esc and ⌘ shortcuts.
    override func keyDown(with event: NSEvent) { simulator.key(event) }
    override func keyUp(with event: NSEvent) { simulator.key(event) }
}
