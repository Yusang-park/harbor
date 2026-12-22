import AppKit
import SwiftUI

/// A phone's screen inside Harbor, an iOS Simulator's or an Android emulator's: each new frame is drawn
/// fitted to the view, and clicks, drags and keys go to the device as touches and key presses.
@MainActor
final class DeviceScreenView: NSView {
    private let simulator: Device
    var deviceID: String { simulator.id }
    private var size: CGSize?
    /// Said until the first frame comes: an emulator that was off takes a while to start.
    private let waiting = NSHostingView(rootView: DeviceMessage(text: Labels.deviceStarting))
    private let picture = CALayer()

    init(device simulator: Device) {
        self.simulator = simulator
        super.init(frame: .zero)
        wantsLayer = true
        layer!.backgroundColor = Theme.current.background.cgColor
        picture.contentsGravity = .resizeAspect
        picture.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        layer!.addSublayer(picture)
        waiting.autoresizingMask = [.width, .height]
        addSubview(waiting)
        simulator.onFrame = { [weak self] in self?.redraw() }
        redraw()
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    deinit { MainActor.assumeIsolated { simulator.stop() } }

    private var isDrawing = false

    /// At most one picture per turn of the main loop, however many changes come in.
    private func redraw() {
        guard !isDrawing else { return }
        isDrawing = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            isDrawing = false
            guard let picture = simulator.picture() else { return }
            let size = CGSize(width: picture.width, height: picture.height)
            self.picture.contents = picture
            waiting.isHidden = true
            if size != self.size {
                self.size = size
                needsLayout = true
            }
        }
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        picture.frame = screenRect
        waiting.frame = bounds
        CATransaction.commit()
    }

    /// Where the screen sits in the view, kept to its own shape.
    private var screenRect: NSRect {
        // The screen keeps a little room above and below, so it does not touch the pane's edges.
        let bounds = bounds.insetBy(dx: 0, dy: 24)
        guard let size, size.width > 0, size.height > 0 else { return bounds }
        let scale = min(bounds.width / size.width, bounds.height / size.height)
        let fitted = CGSize(width: size.width * scale, height: size.height * scale)
        return NSRect(x: bounds.minX + (bounds.width - fitted.width) / 2, y: bounds.minY + (bounds.height - fitted.height) / 2, width: fitted.width, height: fitted.height).integral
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
