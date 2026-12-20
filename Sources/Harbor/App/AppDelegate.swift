import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = WorkspaceStore()
    private lazy var engine = GhosttyEngine(store: store)
    private lazy var grid = SlotGrid(engine: engine, store: store)
    private lazy var handy = HandyBridge(store: store)
    private let settings = SettingsStore()
    private lazy var assistants = AssistantPool(settings: settings)
    private lazy var dictation = Dictation(store: store, settings: settings)
    private lazy var shortcuts = ShortcutCenter(settings: settings, store: store) { [unowned self] in perform($0) }
    private var window: NSWindow!
    private var overlayView: NSView?
    private var translation: Translation?
    private var settingsScreen: SettingsScreen?
    private var peek: (view: PeekView, returnTo: String?)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Theme.registerFonts()
        Theme.load(from: engine.config)
        store.load()
        settings.load()
        store.sessionLimit = { [settings] in settings.sessionLimit }
        NSApp.mainMenu = MainMenu.build(target: self)
        buildWindow()
        store.onLayoutChange = { [unowned self] in
            endPeek()
            grid.reload()
        }
        store.onPeek = { [unowned self] in showPeek($0) }
        store.onFocusChange = { [grid] in grid.focusTerminal() }
        store.onRemove = { [grid] in grid.detach($0) }
        grid.reload()
        grid.focusTerminal()
        store.startPolling()
        handy.start()
        shortcuts.start(window: window)
        settings.onShortcutsChange = { [unowned self] in dictation.registerHotKey() }
        dictation.start()
    }

    func applicationWillTerminate(_ notification: Notification) { dictation.stop() }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationDidBecomeActive(_ notification: Notification) { engine.setFocused(true); store.refresh() }
    func applicationDidResignActive(_ notification: Notification) { engine.setFocused(false) }

    private func buildWindow() {
        let content = NSView()
        let top = NSHostingView(rootView: TopBars(store: store, actions: self))
        let bottom = NSHostingView(rootView: WaitingBar(store: store))
        top.sizingOptions = []
        bottom.sizingOptions = []
        // The top rows sit in the title bar area.
        top.safeAreaRegions = []
        for view in [top, grid, bottom] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
            view.leadingAnchor.constraint(equalTo: content.leadingAnchor).isActive = true
            view.trailingAnchor.constraint(equalTo: content.trailingAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            top.topAnchor.constraint(equalTo: content.topAnchor),
            top.heightAnchor.constraint(equalToConstant: TopBars.height),
            grid.topAnchor.constraint(equalTo: top.bottomAnchor),
            grid.bottomAnchor.constraint(equalTo: bottom.topAnchor),
            bottom.heightAnchor.constraint(equalToConstant: WaitingBar.height),
            bottom.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        let frame = NSScreen.screens[0].visibleFrame
        window = NSWindow(contentRect: frame, styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "Harbor"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = Theme.current.background
        window.contentView = content
        window.minSize = NSSize(width: 1000, height: 500)
        window.collectionBehavior.insert(.fullScreenPrimary)
        window.isReleasedWhenClosed = false
        window.setFrame(frame, display: false)
        window.setFrameAutosaveName("harbor.grid")
        window.layoutIfNeeded()
        window.makeKeyAndOrderFront(nil)
    }

    private func perform(_ action: ShortcutAction) -> Bool {
        switch action {
        case .newSession: store.addSession()
        case .closeSession: closeFocused()
        case .split: store.splitFocused()
        case .newTab: store.addTab()
        case .nextTab: nextTab()
        case .previousTab: previousTab()
        case .focusLeft: store.moveFocus(.left)
        case .focusRight: store.moveFocus(.right)
        case .focusUp: store.moveFocus(.up)
        case .focusDown: store.moveFocus(.down)
        case .nextWaiting: store.openNextWaiting()
        case .settings: openSettings()
        case .translate: return translateSelection()
        // Handled by a system-wide hot key.
        case .dictate: return false
        }
        return true
    }

    // MARK: Overlays

    private func show<Content: View>(_ content: Content, keys: KeyOverlay) {
        closeOverlay()
        let view = NSHostingView(rootView: content)
        view.sizingOptions = []
        view.safeAreaRegions = []
        view.frame = window.contentView!.bounds
        view.autoresizingMask = [.width, .height]
        window.contentView!.addSubview(view)
        overlayView = view
        shortcuts.overlay = keys
        window.makeFirstResponder(view)
    }

    private func closeOverlay() {
        overlayView?.removeFromSuperview()
        overlayView = nil
        shortcuts.overlay = nil
        grid.focusTerminal()
    }

    private func showPeek(_ id: String) {
        guard peek?.view.slot.sessionID != id else { return }
        closeOverlay()
        let returnTo = peek?.returnTo ?? store.focusedID
        endPeek()
        let view = PeekView(slot: grid.lend(id), store: store, settings: settings,
                            onClose: { [unowned self] in closePeek() },
                            onGoToTab: { [unowned self] in store.open(id) },
                            onEndSession: { [unowned self] in endPeekedSession(id) })
        view.frame = grid.frame
        view.autoresizingMask = [.width, .height]
        window.contentView!.addSubview(view)
        view.layoutSubtreeIfNeeded()
        peek = (view, returnTo)
        shortcuts.overlay = view
        window.makeFirstResponder(view.slot.terminal)
    }

    private func closePeek() {
        guard let peek else { return }
        endPeek()
        grid.reload()
        store.returnFocus(to: peek.returnTo)
    }

    /// A finished session closes at once. One that is busy or waits for an answer asks first.
    private func endPeekedSession(_ id: String) {
        let status = store.statuses[id, default: .idle]
        guard status != .working, status != .ask else { return close(id) }
        let returnTo = peek?.returnTo
        store.close(id)
        store.returnFocus(to: returnTo)
    }

    private func endPeek() {
        guard let peek else { return }
        self.peek = nil
        shortcuts.overlay = nil
        grid.takeBack(peek.view.slot)
        peek.view.removeFromSuperview()
    }

    /// Without selected text the key goes to the terminal, where Claude Code uses it.
    private func translateSelection() -> Bool {
        guard let sessionID = store.focusedID, let text = grid.takeSelection(of: sessionID) else { return false }
        let translation = Translation(source: text, pool: assistants,
                                      onInsert: { Tmux.paste($0, into: "=" + sessionID + ":") },
                                      onClose: { [weak self] in self?.closeOverlay() })
        self.translation = translation
        show(TranslationPanel(translation: translation, modelName: settings.assistantModel.title), keys: translation)
        translation.start()
        return true
    }

    @objc func openSettings() {
        let screen = SettingsScreen(settings: settings) { [weak self] in self?.closeOverlay() }
        settingsScreen = screen
        show(SettingsPanel(screen: screen, settings: settings), keys: screen)
    }

    private func askName(_ current: String, then save: @escaping (String) -> Void) {
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = current
        let alert = NSAlert()
        alert.messageText = Labels.name
        alert.accessoryView = field
        alert.addButton(withTitle: Labels.save)
        alert.addButton(withTitle: Labels.cancel)
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { [grid] response in
            if response == .alertFirstButtonReturn { save(field.stringValue) }
            grid.focusTerminal()
        }
    }
}

extension AppDelegate: SessionActions {
    @objc func newSession() { store.addSession() }
    @objc func newTab() { store.addTab() }
    @objc func split() { store.splitFocused() }
    @objc func nextTab() { store.stepTab(by: 1) }
    @objc func previousTab() { store.stepTab(by: -1) }
    @objc func nextWaiting() { store.openNextWaiting() }
    @objc func renameFocused() { store.focusedID.map(rename) }
    @objc func closeFocused() { store.focusedID.map(close) }

    @objc func openFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.beginSheetModal(for: window) { [store] response in
            guard response == .OK, let url = panel.url else { return }
            store.addSession(in: url.path)
        }
    }

    func rename(_ sessionID: String) { askName(store.title(of: sessionID)) { [store] in store.rename(sessionID, to: $0) } }
    func renameTab(_ tab: WorkTab) { askName(store.title(of: tab)) { [store] in store.renameTab(tab.id, to: $0) } }

    func close(_ sessionID: String) {
        let alert = NSAlert()
        alert.messageText = Labels.closeQuestion
        alert.informativeText = "\(store.title(of: sessionID))\n\(Labels.closeDetail)"
        alert.addButton(withTitle: Labels.close)
        alert.addButton(withTitle: Labels.cancel)
        alert.beginSheetModal(for: window) { [store, grid] response in
            if response == .alertFirstButtonReturn { store.close(sessionID) }
            grid.focusTerminal()
        }
    }
}
