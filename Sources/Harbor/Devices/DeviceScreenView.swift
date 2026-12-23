import AppKit
import HarborCore
import SwiftUI

/// A phone's screen inside Harbor, an iOS Simulator's or an Android emulator's: each new frame is drawn fitted to the view,
/// and clicks, drags, scrolling and keys go to the device as touches and key presses.
@MainActor
final class DeviceScreenView: NSView {
    private let simulator: Device
    var deviceID: String { simulator.id }
    private var size: CGSize?
    /// Said until the first frame comes: an emulator that was off takes a while to start.
    private let waiting = NSHostingView(rootView: DeviceMessage(text: Labels.deviceStarting))
    private let renderer: DeviceRenderer

    init(device simulator: Device) {
        self.simulator = simulator
        renderer = DeviceRenderer(frames: simulator.frames)
        super.init(frame: .zero)
        wantsLayer = true
        layer!.backgroundColor = Theme.current.background.cgColor
        layer!.addSublayer(renderer.layer)
        waiting.autoresizingMask = [.width, .height]
        addSubview(waiting)
        renderer.onSize = { [weak self] size in
            guard let self else { return }
            self.size = size
            // Taken away, not hidden: a hidden SwiftUI view still takes the clicks meant for the screen.
            waiting.removeFromSuperview()
            renderer.layer.isHidden = false
            needsLayout = true
        }
        renderer.redraw()
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    deinit { MainActor.assumeIsolated { simulator.stop() } }

    // MARK: Drawing

    override func layout() {
        super.layout()
        waiting.frame = bounds
        guard size != nil else { return }
        let rect = screenRect, scale = window?.backingScaleFactor ?? 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        renderer.layer.contentsScale = scale
        renderer.layer.frame = rect
        renderer.layer.drawableSize = CGSize(width: max(rect.width * scale, 1), height: max(rect.height * scale, 1))
        CATransaction.commit()
        renderer.redraw()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }

    private var windowObservers: [NSObjectProtocol] = []

    /// Frames are drawn only while the pane can be seen.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        windowObservers.forEach(center.removeObserver)
        windowObservers = window.map { window in
            [center.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.pauseOutOfSight() }
            },
            // A modifier let go in another app is not reported here.
            center.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.simulator.releaseKeys() }
            }]
        } ?? []
        pauseOutOfSight()
    }

    override func viewDidHide() {
        super.viewDidHide()
        pauseOutOfSight()
    }

    override func viewDidUnhide() {
        super.viewDidUnhide()
        pauseOutOfSight()
    }

    private func pauseOutOfSight() {
        renderer.pause(window?.occlusionState.contains(.visible) != true || isHiddenOrHasHiddenAncestor)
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

    // MARK: Touches

    private var isPressed = false
    private var wheel = WheelDrag()
    private var wheelRest: Timer?
    private var touches = TouchQueue()
    private var touchPace: Timer?

    private func share(of event: NSEvent) -> CGPoint? {
        let point = convert(event.locationInWindow, from: nil), rect = screenRect
        guard rect.width > 0, rect.height > 0 else { return nil }
        let x = (point.x - rect.minX) / rect.width, y = 1 - (point.y - rect.minY) / rect.height
        return CGPoint(x: min(max(x, 0), 1), y: min(max(y, 0), 1))
    }

    private func isOnScreen(_ event: NSEvent) -> Bool { screenRect.contains(convert(event.locationInWindow, from: nil)) }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        guard isOnScreen(event), let share = share(of: event) else { return }
        endWheel()
        // The wheel's finger is off the screen before this one comes down.
        while sendTouch() {}
        isPressed = true
        simulator.touch(.leftMouseDown, at: share)
    }

    /// A drag goes on past the screen's edge; one that began beside the screen is no touch.
    override func mouseDragged(with event: NSEvent) {
        guard isPressed, let share = share(of: event) else { return }
        simulator.touch(.leftMouseDragged, at: share)
    }

    override func mouseUp(with event: NSEvent) {
        guard isPressed, let share = share(of: event) else { return }
        isPressed = false
        simulator.touch(.leftMouseUp, at: share)
    }

    /// One turn of a wheel, in points, and how long after the last one the finger lifts, in seconds.
    private static let wheelLine = 32.0
    private static let wheelPause = 0.12

    /// Scrolling drags a finger over the screen. A trackpad says when the fingers lift; after a wheel's last turn it is a short wait.
    override func scrollWheel(with event: NSEvent) {
        // The phone carries a flick on by itself.
        guard event.momentumPhase.isEmpty, !isPressed else { return }
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) { return endWheel() }
        guard wheel.isPressed || isOnScreen(event), let share = share(of: event) else { return }
        touches.glides = !event.hasPreciseScrollingDeltas
        let rect = screenRect, unit = event.hasPreciseScrollingDeltas ? 1 : Self.wheelLine
        touch(wheel.scroll(by: CGSize(width: event.scrollingDeltaX * unit / rect.width, height: event.scrollingDeltaY * unit / rect.height), at: share))
        guard event.phase.isEmpty else { return }
        wheelRest?.invalidate()
        wheelRest = .scheduledTimer(withTimeInterval: Self.wheelPause, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.endWheel() }
        }
    }

    private func endWheel() {
        wheelRest?.invalidate()
        touch(wheel.end())
    }

    /// Just over a frame, so no move of the wheel's finger is dropped.
    private static let touchInterval = 0.018

    private func touch(_ steps: [WheelDrag.Step]) {
        touches.add(steps)
        guard touchPace == nil, sendTouch() else { return }
        touchPace = .scheduledTimer(withTimeInterval: Self.touchInterval, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self, !self.sendTouch() else { return }
                timer.invalidate()
                self.touchPace = nil
            }
        }
    }

    /// Sends the touch that waits longest; false when none does.
    private func sendTouch() -> Bool {
        switch touches.next() {
        case .press(let point): simulator.touch(.leftMouseDown, at: point)
        case .move(let point): simulator.touch(.leftMouseDragged, at: point)
        case .release(let point): simulator.touch(.leftMouseUp, at: point)
        case nil: return false
        }
        return true
    }

    // MARK: Keys

    /// Keys typed while the screen has the cursor go to the device, except Harbor's own: Esc and its ⌘ shortcuts.
    override func keyDown(with event: NSEvent) { simulator.key(event) }
    override func keyUp(with event: NSEvent) { simulator.key(event) }
    override func flagsChanged(with event: NSEvent) { simulator.key(event) }

    /// A, C, V, X and Z.
    private static let editingKeys: Set<UInt16> = [0, 8, 9, 7, 6]

    /// With ⌘ they edit text on the phone. Asked before the window, where another view or the Edit menu would take them.
    func edit(_ event: NSEvent) -> Bool {
        guard window?.firstResponder === self, event.modifierFlags.contains(.command), Self.editingKeys.contains(event.keyCode) else { return false }
        simulator.key(event)
        // macOS keeps to itself that a key was let go while ⌘ is down.
        if let up = NSEvent.keyEvent(with: .keyUp, location: event.locationInWindow, modifierFlags: event.modifierFlags, timestamp: event.timestamp,
                                     windowNumber: event.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: event.keyCode) {
            simulator.key(up)
        }
        return true
    }

    override func resignFirstResponder() -> Bool {
        simulator.releaseKeys()
        return super.resignFirstResponder()
    }
}
