import AppKit
import HarborCore
import SwiftUI

/// Shows one live session above the current tab, without leaving that tab.
@MainActor
final class PeekView: NSView, KeyOverlay {
    private static let footerHeight: CGFloat = 48
    let slot: SlotView
    private let store: WorkspaceStore
    private let settings: SettingsStore
    private let onClose: () -> Void
    private let onGoToTab: () -> Void
    private let onEndSession: () -> Void
    var onToggleLongTerm: () -> Void = {}
    /// The focus key to the right, into the file beside the session.
    var onFocusRight: () -> Bool = { false }
    private let panel = NSView()
    /// A file opened from this session, shown in the panel beside it rather than behind the panel.
    var side: NSView? {
        didSet {
            if let oldValue, oldValue !== side, oldValue.superview === panel { oldValue.removeFromSuperview() }
            if let side {
                panel.addSubview(side)
                side.isHidden = false
            }
            needsLayout = true
        }
    }
    private let footer: NSHostingView<PeekFooter>

    init(slot: SlotView, store: WorkspaceStore, settings: SettingsStore, onClose: @escaping () -> Void, onGoToTab: @escaping () -> Void,
         onEndSession: @escaping () -> Void) {
        self.slot = slot
        self.store = store
        self.settings = settings
        self.onClose = onClose
        self.onGoToTab = onGoToTab
        self.onEndSession = onEndSession
        let id = slot.sessionID
        footer = NSHostingView(rootView: PeekFooter(endKeys: settings.shortcuts[.closeSession]?.label, nextKeys: settings.shortcuts[.nextWaiting]?.label,
                                                    dismissKeys: settings.shortcuts[.dismissWaiting]?.label,
                                                    onEndSession: onEndSession, onNext: { store.openNextWaiting() },
                                                    onDismiss: {
                                                        store.dismissWaiting(id)
                                                        onClose()
                                                    },
                                                    onGoToTab: onGoToTab, onClose: onClose))
        super.init(frame: .zero)
        wantsLayer = true
        layer!.backgroundColor = NSColor.black.withAlphaComponent(0.6).cgColor
        panel.wantsLayer = true
        panel.layer!.backgroundColor = Theme.current.background.cgColor
        panel.layer!.borderColor = Theme.current.accent.cgColor
        panel.layer!.borderWidth = 1
        addSubview(panel)
        panel.addSubview(slot)
        panel.addSubview(footer)
        slot.isHidden = false
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override func layout() {
        super.layout()
        let widths = PanelWidths(window: bounds.width, hasSide: side != nil)
        let size = NSSize(width: widths.panel, height: bounds.height - 80)
        panel.frame = NSRect(x: (bounds.width - size.width) / 2, y: 40, width: size.width, height: size.height).integral
        let inner = panel.bounds.insetBy(dx: 1, dy: 1)
        footer.frame = NSRect(x: inner.minX, y: inner.minY, width: inner.width, height: Self.footerHeight)
        let height = inner.height - Self.footerHeight
        // The panel's border comes off the session alone or with a file, so its width stays the same.
        let sessionWidth = side == nil ? inner.width : widths.session - 2
        slot.frame = NSRect(x: inner.minX, y: footer.frame.maxY, width: sessionWidth, height: height)
        side?.frame = NSRect(x: slot.frame.maxX, y: footer.frame.maxY, width: inner.maxX - slot.frame.maxX, height: height)
    }

    /// A click beside the panel closes it.
    override func mouseDown(with event: NSEvent) {
        if !panel.frame.contains(convert(event.locationInWindow, from: nil)) { onClose() }
    }

    var movesWithFocusKeys: Bool { false }

    func handle(_ event: NSEvent) -> Bool {
        let shortcut = Shortcut(event)
        if let index = Shortcut.digits.firstIndex(of: shortcut.keyCode), shortcut == Shortcut(shortcut.keyCode, .option) {
            store.openWaiting(index: index)
            return true
        }
        switch shortcut {
        case settings.shortcuts[.nextWaiting]: store.openNextWaiting()
        case settings.shortcuts[.closeSession]: if !event.isARepeat { onEndSession() }
        case settings.shortcuts[.dismissWaiting]:
            store.dismissWaiting(slot.sessionID)
            onClose()
        case settings.shortcuts[.toggleLongTerm]: onToggleLongTerm()
        case settings.shortcuts[.focusRight]: return onFocusRight()
        case Shortcut(36, .command): onGoToTab()
        case Shortcut(53, []) where !agentNeedsEscape: onClose()
        default: return false
        }
        return true
    }

    /// Escape interrupts a working agent and answers an open question, so the session keeps it then.
    private var agentNeedsEscape: Bool {
        if slot.terminal.hasMarkedText() { return true }
        return store.statuses[slot.sessionID] == .working || store.choosing.contains(slot.sessionID)
    }
}

struct PeekFooter: View {
    let endKeys: String?
    let nextKeys: String?
    let dismissKeys: String?
    let onEndSession: () -> Void
    let onNext: () -> Void
    let onDismiss: () -> Void
    let onGoToTab: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HorizontalLine()
            HStack(spacing: 24) {
                KeyAction(keys: endKeys, title: Labels.closeSession, action: onEndSession)
                KeyAction(keys: nextKeys, title: Labels.nextWaiting, action: onNext)
                KeyAction(keys: dismissKeys, title: Labels.dismiss, action: onDismiss)
                KeyAction(keys: "⌘Enter", title: Labels.goToTab, action: onGoToTab)
                KeyAction(keys: "Esc", title: Labels.back, action: onClose)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(maxHeight: .infinity)
        }
    }
}
