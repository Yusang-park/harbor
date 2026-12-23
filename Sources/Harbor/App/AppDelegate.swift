import AppKit
import HarborCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = WorkspaceStore()
    private lazy var engine = GhosttyEngine(store: store, fontSize: settings.fontSize)
    private let tabRow = TabRowState()
    private lazy var zone = KeyboardZone(store: store, settings: settings)
    private lazy var grid = SlotGrid(engine: engine, store: store, row: tabRow)
    private let settings = SettingsStore()
    private lazy var assistants = AssistantPool(settings: settings)
    private let voiceModels = VoiceModels()
    private lazy var dictation = Dictation(store: store, settings: settings, models: voiceModels)
    private lazy var shortcuts = ShortcutCenter(settings: settings, store: store) { [unowned self] in perform($0) }
    private var window: NSWindow!
    private var overlayView: NSView?
    /// The overlay is a panel beside the sidebar, not a window over everything.
    private var overlayIsDocked = false
    /// The sidebar reopens on the tab it last showed.
    private var lastSidebar = SidebarTab.todo
    private var translation: Translation?
    private var settingsScreen: SettingsScreen?
    private var peek: (view: PeekView, returnTo: String?)?
    private let app = AppState()
    private let usage = UsageStore()
    private let accounts = AccountStore()
    private let automations = AutomationStore()
    private let todos = TodoStore()
    private lazy var automationModel = AutomationScreenModel(store: automations)
    private lazy var longTermModel = LongTermModel(store: store)
    private lazy var todoModel = TodoBoardModel(todos: todos)
    private lazy var sidebarKeys = SidebarKeys(app: app, lists: [.todo: todoModel, .automations: automationModel, .longTerm: longTermModel])
    private lazy var preview = FilePreview(app: app)
    private var sidebarHost: NSView!
    private var fullScreenObservers: [Any] = []
    private var center: CenterView!
    private var draft: AnyObject?
    private var previewObserver: Any?
    private var zoneObserver: Any?
    /// The session whose file link opened the file shown beside the sessions.
    private var previewSessionID: String?
    private var fileSplit: PreviewSplit?
    private let permissions = Permissions()

    func applicationDidFinishLaunching(_ notification: Notification) {
        Theme.registerFonts()
        settings.load()
        Theme.load(from: engine.config)
        settings.ghosttyFontSize = GhosttyEngine.configuredFontSize()
        settings.onFontSizeChange = { [unowned self] in engine.setFontSize(settings.fontSize) }
        Language.current = settings.language
        accounts.load()
        accounts.onChange = { [unowned self] in
            assistants.reset()
            usage.refresh()
        }
        store.load()
        store.sessionLimit = { [settings] in settings.sessionLimit }
        NSApp.mainMenu = MainMenu.build(target: self)
        buildWindow()
        store.onLayoutChange = { [unowned self] in
            endPeek()
            grid.reload()
            closePreviewIfItsSessionLeft()
        }
        store.onPeek = { [unowned self] in showPeek($0) }
        store.onFocusChange = { [grid] in grid.focusTerminal() }
        store.onRemove = { [grid] in grid.detach($0) }
        store.onOpenAutomation = { [unowned self] id in
            openSidebar(.automations)
            automationModel.select(id)
        }
        store.onDismissAutomation = { [automations] in automations.markRead($0) }
        automations.onChange = { [unowned self] in showAutomationNews() }
        automationModel.onOpenSession = { [unowned self] in openAutomationSession($0) }
        automationModel.onEdit = { [unowned self] in editAutomation($0) }
        automationModel.onDelete = { [unowned self] in deleteAutomation($0) }
        longTermModel.onOpen = { [unowned self] in showPeek($0) }
        todoModel.onStart = { [unowned self] in startSession(for: $0) }
        todoModel.onAutomate = { [unowned self] in automate($0) }
        // The open todo, clicked or entered again, closes.
        todoModel.onEdit = { [unowned self] item in
            if overlayIsDocked, overlayView != nil, (draft as? TodoDraft)?.original?.id == item.id { return closeOverlay() }
            editTodo(item)
        }
        grid.onWordClick = { [unowned self] in showFile(named: $1, from: $0) }
        grid.onEmptyClick = { [unowned self] in openNewSession() }
        grid.actions = self
        // Opened from a waiting session's panel, the file shows inside that panel, in front.
        previewObserver = app.$preview.sink { [unowned self] url in
            let hadKeys = preview.hasKeys
            preview.show(url)
            if let peek {
                peek.view.side = url == nil ? nil : preview
                if url == nil, hadKeys { window.makeFirstResponder(peek.view.slot.terminal) }
            } else if url != nil, let id = previewSessionID {
                openSplit(with: id)
            } else if url == nil, fileSplit != nil {
                closeSplit()
                restoreFocus()
            }
            if url != nil { preview.takeKeys() }
        }
        // A clicked file closes on Esc or ⌘W by itself, without asking.
        shortcuts.first = { [unowned self] event in
            let shortcut = Shortcut(event)
            // ⌘W held down closes one thing; pressed again as a phone turns off, it does not go on to the session.
            if shortcut == settings.shortcuts[.closeSession], event.isARepeat || !preview.hasKeys,
               closeKey.ignores(at: event.timestamp, isRepeat: event.isARepeat) { return true }
            if settings.action(for: shortcut) == nil, preview.editsOnDevice(event) { return true }
            // The todo editor beside the sidebar keeps the typing keys, but not the sidebar's own keys.
            if overlayIsDocked, overlayView != nil {
                if shortcut == settings.shortcuts[.toggleSidebar] { closeSidebar(); return true }
                if let tab = SidebarTab.allCases.first(where: { $0.shortcut == shortcut }) {
                    if app.sidebar == tab { closeOverlay() } else { openSidebar(tab) }
                    return true
                }
                if shortcut == settings.shortcuts[.closeSession] { closeOverlay(); return true }
            }
            // On a phone's screen ⌘⇧← and ⌘⇧→ go along the phone tabs, as on the sidebar's tabs; left of the first is the session.
            if let shown = app.preview, PreviewItem(shown).isDevice, preview.hasKeys,
               let action = settings.action(for: shortcut), [.focusLeft, .focusRight].contains(action) {
                let devices = DeviceEntry.all(turningOff: app.turningOff).map(\.url)
                let index = devices.firstIndex(of: shown) ?? 0
                let next = index + (action == .focusRight ? 1 : -1)
                guard devices.indices.contains(next) else {
                    if next < 0 { if let peek { window.makeFirstResponder(peek.view.slot.terminal) } else { restoreFocus() } }
                    return true
                }
                app.preview = devices[next]
                DispatchQueue.main.async { [unowned self] in preview.takeKeys() }
                return true
            }
            // Beside an open file, left and right go between the file and its session; up and down move on as anywhere else,
            // to the waiting bar or the sessions above and below.
            if let fileSplit, let action = settings.action(for: shortcut), [.focusLeft, .focusRight].contains(action) {
                if action == .focusRight { preview.takeKeys() }
                if action == .focusLeft { window.makeFirstResponder(fileSplit.slot.terminal) }
                return true
            }
            guard app.preview != nil, preview.hasKeys else { return false }
            if let editor = preview.editor {
                // Esc first ends the syllable being composed.
                if shortcut == Shortcut(53, []), editor.text.hasMarkedText() { return false }
                if editor.handle(shortcut) { return true }
            }
            if shortcut == settings.shortcuts[.focusLeft] {
                if let peek { window.makeFirstResponder(peek.view.slot.terminal) } else { restoreFocus() }
                return true
            }
            if shortcut == Shortcut(15, .command) {
                preview.reload()
                return true
            }
            // On a phone ⌘W turns it off, as it closes a session; Esc only hides the pane.
            if shortcut == settings.shortcuts[.closeSession], let shown = app.preview, PreviewItem(shown).isDevice {
                turnOffDevice()
                return true
            }
            if shortcut == Shortcut(31, .command), let shown = app.preview {
                switch PreviewItem(shown) {
                case .file(let url): NSWorkspace.shared.activateFileViewerSelecting([url])
                case .web(let url): NSWorkspace.shared.open(url)
                case .iOSSimulator, .android: break
                }
                return true
            }
            guard shortcut == Shortcut(53, []) || shortcut == settings.shortcuts[.closeSession] else { return false }
            closePreview()
            return true
        }
        shortcuts.onSidebar = { [unowned self] in pressSidebarKey($0) }
        sidebarKeys.onSelect = { [unowned self] in openSidebar($0) }
        sidebarKeys.onLeave = { [unowned self] in leaveSidebar() }
        sidebarKeys.onResize = { [unowned self] in resizeSidebar(to: settings.sidebarWidth + $0, keeps: true) }
        center.edge.onResize = { [unowned self] in resizeSidebar(to: $0, keeps: false) }
        center.edge.onSettle = { [unowned self] in resizeSidebar(to: $0, keeps: true) }
        zone.onPastRight = { [unowned self] in if app.preview != nil { preview.takeKeys() } }
        zone.onPastLeft = { [unowned self] in openSidebar(app.sidebar ?? lastSidebar) }
        NotificationCenter.default.addObserver(forName: .turnOffDevice, object: nil, queue: .main) { [unowned self] _ in
            MainActor.assumeIsolated { turnOffDevice() }
        }
        NotificationCenter.default.addObserver(forName: .closePreview, object: nil, queue: .main) { [unowned self] _ in
            MainActor.assumeIsolated { closePreview() }
        }
        NotificationCenter.default.addObserver(forName: .saveFile, object: nil, queue: .main) { [unowned self] _ in
            MainActor.assumeIsolated { preview.editor?.save() }
        }
        zone.onOpenAutomations = { [unowned self] in openSidebar(.automations) }
        zone.onRenameTab = { [unowned self] in if store.tabs.indices.contains($0) { renameTab(store.tabs[$0]) } }
        zone.onCloseTab = { [unowned self] in if store.tabs.indices.contains($0) { closeTab(store.tabs[$0]) } }
        dictation.typesBackquote = { [unowned self] in overlayView == nil && window.isKeyWindow && preview.typesBackquote() }
        dictation.fieldTarget = { [unowned self] in overlayView == nil ? nil : window.firstResponder as? NSTextView }
        grid.reload()
        grid.focusTerminal()
        store.startPolling()
        shortcuts.screen = zone
        // Out on the tab row or the waiting bar, the terminal lets go of the cursor; back, it takes it again.
        grid.onTerminalFocus = { [unowned self] in
            zone.leave()
            releaseSidebarCursor()
            // A docked form lets the sessions be clicked; going there puts it away.
            if overlayIsDocked { closeOverlay() }
        }
        zoneObserver = zone.$place.sink { [unowned self] place in
            let isOut = place != .sessions
            grid.showsFocus = !isOut
            if isOut { window.makeFirstResponder(nil) } else if overlayView == nil, !app.sidebarHasCursor { grid.focusTerminal() }
        }
        shortcuts.start(window: window)
        settings.onShortcutsChange = { [unowned self] in dictation.registerHotKey() }
        settings.onVoiceModelChange = { [unowned self] in dictation.applyKeepsLoaded() }
        settings.onLanguageChange = { Relaunch.now() }
        dictation.start()
        automations.start()
        todos.load()
        usage.start()
        if !permissions.isComplete { askPermissions() }
    }

    private func askPermissions() {
        let draft = PermissionsDraft(permissions, onClose: { [unowned self] in closeOverlay() })
        show(PermissionsPanel(draft: draft), keys: draft)
        self.draft = draft
    }

    func applicationWillTerminate(_ notification: Notification) {
        window.saveFrame(usingName: Self.frameName)
        dictation.stop()
    }

    /// Edits that are not saved are asked about once for all files. One that cannot be written keeps Harbor open and is shown.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let editors = preview.unsaved.values.sorted { $0.url.path < $1.url.path }
        guard let first = editors.first else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = editors.count == 1 ? Labels.saveQuestion(first.url.lastPathComponent) : Labels.saveAllQuestion(editors.count)
        let names = editors.count == 1 ? [] : editors.map(\.url.lastPathComponent)
        alert.informativeText = (names + [Labels.saveDetail]).joined(separator: "\n")
        [Labels.save, Labels.doNotSave].forEach { alert.addButton(withTitle: $0) }
        alert.addButton(withTitle: Labels.cancel).keyEquivalent = "\u{1b}"
        let answer = alert.runModal()
        if answer == .alertSecondButtonReturn { return .terminateNow }
        // Closing the window quits too: without quitting it comes back.
        guard answer == .alertFirstButtonReturn else {
            window.makeKeyAndOrderFront(nil)
            return .terminateCancel
        }
        for editor in editors where (try? editor.write()) == nil {
            window.makeKeyAndOrderFront(nil)
            previewSessionID = store.focusedID
            app.preview = editor.url
            editor.save()
            return .terminateCancel
        }
        return .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationDidBecomeActive(_ notification: Notification) {
        engine.setFocused(true)
        store.refresh()
        // Coming back from System Settings.
        permissions.refresh()
        if permissions.isComplete, draft is PermissionsDraft { closeOverlay() }
    }
    func applicationDidResignActive(_ notification: Notification) { engine.setFocused(false) }

    private static let frameName = "harbor.grid"

    private func buildWindow() {
        let content = NSView()
        let top = NSHostingView(rootView: TopBars(app: app, store: store, usage: usage, automations: automations, todos: todos, row: tabRow, zone: zone, settings: settings, actions: self))
        tabRow.view = top
        let sidebar = NSHostingView(rootView: Sidebar(app: app, store: store, todos: todos, automations: automations, todoModel: todoModel,
                                                      automationModel: automationModel, longTermModel: longTermModel) { [unowned self] in openSidebar($0) })
        sidebar.sizingOptions = []
        sidebar.safeAreaRegions = []
        sidebarHost = sidebar
        center = CenterView(main: grid, sidebar: sidebar, preview: preview)
        center.willResizeMain = { [grid] in grid.holdPictures() }
        let bottom = NSHostingView(rootView: WaitingBar(store: store, zone: zone, automations: automations) { [unowned self] in openSidebar(.automations) })
        top.sizingOptions = []
        bottom.sizingOptions = []
        // The top rows sit in the title bar area.
        top.safeAreaRegions = []
        for view in [top, center!, bottom] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
            view.leadingAnchor.constraint(equalTo: content.leadingAnchor).isActive = true
            view.trailingAnchor.constraint(equalTo: content.trailingAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            top.topAnchor.constraint(equalTo: content.topAnchor),
            top.heightAnchor.constraint(equalToConstant: TopBars.height),
            center.topAnchor.constraint(equalTo: top.bottomAnchor),
            center.bottomAnchor.constraint(equalTo: bottom.topAnchor),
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
        // The window opens where it was left; the first time, it fills the main screen. The name alone saves
        // each move but restores nothing.
        // Restored first: naming the window saves its current frame at once, over the one left last time.
        window.isRestorable = false
        if !window.setFrameUsingName(Self.frameName, force: true) { window.setFrame(frame, display: false) }
        window.setFrameAutosaveName(Self.frameName)
        window.layoutIfNeeded()
        window.makeKeyAndOrderFront(nil)
        watchFullScreen()
    }

    private func perform(_ action: ShortcutAction) -> Bool {
        switch action {
        case .newSession: openNewSession()
        case .closeSession: closeFocused()
        case .split: store.splitFocused()
        case .newTab: store.addTab()
        case .nextTab: nextTab()
        case .previousTab: previousTab()
        case .focusLeft: moveFocus(.left)
        case .focusRight: moveFocus(.right)
        case .focusUp: moveFocus(.up)
        case .focusDown: moveFocus(.down)
        case .nextWaiting: store.openNextWaiting()
        // Only the panel of a waiting session uses it.
        case .dismissWaiting: return false
        case .settings: openSettings()
        case .translate: return translateSelection()
        // Handled by a system-wide hot key.
        case .dictate: return false
        case .newTodo: openQuickTodo()
        case .toggleLongTerm: toggleLongTerm()
        case .toggleSidebar: toggleSidebar()
        case .showSimulator: showSimulator()
        case .moveToPreviousTab: moveFocusedSession(by: -1)
        case .moveToNextTab: moveFocusedSession(by: 1)
        }
        return true
    }

    /// On the sessions screen the focus keys also reach the tab row and the waiting bar.
    private func moveFocus(_ direction: TabLayout.Direction) {
        guard app.sidebarHasCursor else { return zone.move(direction) }
        guard let event = NSApp.currentEvent, sidebarKeys.move(direction, like: event) else { return leaveSidebar() }
    }

    // MARK: Overlays

    /// A window over the sessions, or with `docked` a panel that wide beside the sidebar, leaving the rest clickable.
    private func show<Content: View>(_ content: Content, keys: KeyOverlay, docked: CGFloat? = nil) {
        closeOverlay()
        let view = NSHostingView(rootView: content)
        view.sizingOptions = []
        view.safeAreaRegions = []
        let bounds = window.contentView!.bounds
        if let docked {
            view.frame = NSRect(x: center.sidebarWidth, y: WaitingBar.height, width: docked,
                                height: bounds.height - WaitingBar.height - TopBars.height)
            view.autoresizingMask = [.height]
        } else {
            view.frame = bounds
            view.autoresizingMask = [.width, .height]
        }
        window.contentView!.addSubview(view)
        overlayView = view
        overlayIsDocked = docked != nil
        shortcuts.overlay = keys
        window.makeFirstResponder(view)
    }

    private func closeOverlay() {
        overlayView?.removeFromSuperview()
        overlayView = nil
        shortcuts.overlay = nil
        draft = nil
        restoreFocus()
    }

    /// The cursor goes back to the sessions, or to the screen shown instead of them.
    private func restoreFocus() {
        if app.sidebarHasCursor { window.makeFirstResponder(sidebarHost) } else { grid.focusTerminal() }
    }

    // MARK: Modes

    // MARK: Sidebar

    func toggleSidebar() {
        if app.sidebar == nil { openSidebar(lastSidebar) } else { closeSidebar() }
    }

    /// F1 to F3 open the sidebar on their tab; pressed again there, they close it.
    private func pressSidebarKey(_ tab: SidebarTab) {
        app.sidebarOnTabs = false
        if app.sidebar == tab, app.sidebarHasCursor { closeSidebar() } else { openSidebar(tab) }
    }

    /// Shows the tab and gives the sidebar the cursor.
    private func openSidebar(_ tab: SidebarTab) {
        if peek != nil { closePeek() }
        if app.sidebar != tab { closeOverlay() }
        zone.leave()
        app.sidebar = tab
        lastSidebar = tab
        app.sidebarHasCursor = true
        center.sidebarWidth = settings.sidebarWidth
        shortcuts.screen = sidebarKeys
        restoreFocus()
    }

    /// A drag changes the width live and keeps it when let go; ⌘+ and ⌘− keep it at once.
    private func resizeSidebar(to width: Double, keeps: Bool) {
        let width = SidebarSize.clamp(width)
        center.sidebarWidth = width
        if overlayIsDocked { overlayView?.frame.origin.x = width }
        if keeps { settings.setSidebarWidth(width) }
    }

    private func closeSidebar() {
        closeOverlay()
        app.sidebar = nil
        center.sidebarWidth = 0
        leaveSidebar()
    }

    /// The sessions take the cursor back; the sidebar stays open.
    private func leaveSidebar() {
        releaseSidebarCursor()
        restoreFocus()
    }

    private func releaseSidebarCursor() {
        app.sidebarHasCursor = false
        app.sidebarOnTabs = false
        shortcuts.screen = zone
    }

    // MARK: Full screen

    /// Full screen hides the window buttons, so the top row moves left; the bar that slides down takes the theme.
    private func watchFullScreen() {
        let center = NotificationCenter.default
        fullScreenObservers = [
            center.addObserver(forName: NSWindow.willEnterFullScreenNotification, object: window, queue: .main) { [unowned self] _ in
                MainActor.assumeIsolated { app.isFullScreen = true }
            },
            center.addObserver(forName: NSWindow.didEnterFullScreenNotification, object: window, queue: .main) { [unowned self] _ in
                MainActor.assumeIsolated { FullScreenTitlebar.paint(window) }
            },
            center.addObserver(forName: NSWindow.willExitFullScreenNotification, object: window, queue: .main) { [unowned self] _ in
                MainActor.assumeIsolated { app.isFullScreen = false }
            },
        ]
    }

    private var closeKey = CloseKeyGuard()

    /// Turns the shown phone off, and that alone: an iOS Simulator shuts down, an Android emulator saves and quits.
    /// The pane goes on to the next phone that runs, and closes after the last one.
    private func turnOffDevice() {
        guard let shown = app.preview, PreviewItem(shown).isDevice else { return }
        let next = DeviceTabs.next(after: shown, in: DeviceEntry.all(turningOff: app.turningOff).map { ($0.url, $0.isRunning) })
        app.turningOff.insert(shown)
        DispatchQueue.global().async { [weak self] in
            switch PreviewItem(shown) {
            case .iOSSimulator(let udid): IOSSimulator.shutDown(udid)
            case .android(let avd): AndroidEmulator.shutDown(avd)
            case .file, .web: break
            }
            DispatchQueue.main.async { self?.app.turningOff.remove(shown) }
        }
        app.preview = next
        closeKey.turnedOff(at: ProcessInfo.processInfo.systemUptime)
    }

    /// Moves the focused session to the tab beside its own; past the last tab it gets a new one.
    private func moveFocusedSession(by step: Int) {
        guard let id = store.focusedID, let index = store.tabs.firstIndex(where: { $0.id == store.selectedTabID }) else { return }
        let target = index + step
        if target >= store.tabs.count { store.placeInNewTab(id, at: store.tabs.count) }
        else if target >= 0 { store.place(id, in: store.tabs[target].id) }
    }

    private func toggleLongTerm() {
        if let id = peek?.view.slot.sessionID {
            closePeek()
            return store.toggleLongTerm(id)
        }
        if app.sidebar == .longTerm, app.sidebarHasCursor, let id = longTermModel.selected { return store.toggleLongTerm(id) }
        store.focusedID.map(store.toggleLongTerm)
    }

    // MARK: Windows

    func openNewSession(text: String = "", folder: String? = nil) {
        var folders = store.recentFolders
        if let folder {
            folders.removeAll { $0 == folder }
            folders.insert(folder, at: 0)
        }
        let draft = NewSessionDraft(text: text, folders: folders, slot: store.nextSlotNumber.map(Labels.slotNumber) ?? Labels.newTabSlot,
                                    onStart: { [unowned self] folder, command in
                                        closeOverlay()
                                        store.addSession(in: folder, command: command)
                                    },
                                    onClose: { [unowned self] in closeOverlay() })
        show(NewSessionPanel(draft: draft), keys: draft)
        self.draft = draft
    }

    @objc func openQuickTodo() { editTodo(nil) }

    private func editTodo(_ item: TodoItem?) {
        // The project of the current session first, then the ones with the most todos. The home folder is no project.
        let folders = store.recentFolders.filter { $0 != NSHomeDirectory() }.map { URL(filePath: $0).lastPathComponent }
        let busiest = Dictionary(grouping: todos.items.compactMap(\.project)) { $0 }.sorted { $0.value.count > $1.value.count }.map(\.key)
        let projects = Array(NSOrderedSet(array: Array(folders.prefix(1)) + busiest + folders + [Labels.noProject])) as! [String]
        let draft = TodoDraft(item, projects: projects,
                              onSave: { [unowned self] draft in
                                  if var item = draft.original {
                                      item.title = draft.title
                                      item.project = draft.project == Labels.noProject ? nil : draft.project
                                      item.due = draft.dueDay
                                      item.images = draft.attachments.files.map(\.path)
                                      todos.update(item)
                                  } else {
                                      todos.add(draft.title, project: draft.project == Labels.noProject ? nil : draft.project, due: draft.dueDay, images: draft.attachments.files)
                                  }
                                  closeOverlay()
                              },
                              onClose: { [unowned self] in closeOverlay() })
        let voiceKeys = settings.shortcuts[.dictate]?.label
        // From the open sidebar the form docks beside it; ⌘N brings it up over the sessions.
        if app.sidebar == .todo {
            let start = item.map { item in { [unowned self] in closeOverlay(); startSession(for: item) } }
            let complete = item.map { item in { [unowned self] in closeOverlay(); todos.complete(item.id) } }
            let handOver = item.map { item in { [unowned self] in closeOverlay(); automate(item) } }
            show(DockedTodoEditor(draft: draft, voiceKeys: voiceKeys, onStart: start, onComplete: complete, onAutomate: handOver),
                 keys: draft, docked: DockedTodoEditor.width)
        } else {
            show(QuickTodoPanel(draft: draft, voiceKeys: voiceKeys), keys: draft)
        }
        self.draft = draft
    }

    private func editAutomation(_ automation: Automation?) {
        let draft = AutomationDraft(automation, folder: store.recentFolders[0],
                                    onSave: { [unowned self] in
                                        automations.save($0)
                                        automationModel.selectedID = $0.id
                                        closeOverlay()
                                    },
                                    onClose: { [unowned self] in closeOverlay() })
        show(AutomationEditor(draft: draft), keys: draft)
        self.draft = draft
    }

    private func deleteAutomation(_ automation: Automation) {
        let alert = NSAlert()
        alert.messageText = Labels.deleteQuestion
        alert.informativeText = "\(ShortTitle.of(automation.name))\n\(Labels.deleteDetail)"
        alert.addButton(withTitle: Labels.delete)
        alert.addButton(withTitle: Labels.cancel).keyEquivalent = "\u{1b}"
        alert.beginSheetModal(for: window) { [unowned self] response in
            if response == .alertFirstButtonReturn { automations.delete(automation.id) }
            restoreFocus()
        }
    }

    /// Continues the latest run's conversation in a new session.
    private func openAutomationSession(_ automation: Automation) {
        automations.markRead(automation.id)
        guard let run = automation.lastRun, let id = run.conversation, let conversation = Conversation(agent: .claude, id: id) else {
            return NSSound.beep()
        }
        leaveSidebar()
        store.addSession(in: automation.folder, command: conversation.resumeCommand)
    }

    /// Finished runs wait in the automations tab and are counted in the waiting bar's automation cell,
    /// not listed with the sessions that need an answer.
    private func showAutomationNews() {
        store.automationWaiting = []
    }

    /// A todo becomes the first message of a new session in its project's folder.
    private func folder(of item: TodoItem) -> String? {
        item.project.flatMap { project in
            store.recentFolders.first { URL(filePath: $0).lastPathComponent.lowercased().filter { $0.isLetter || $0.isNumber }
                == project.lowercased().filter { $0.isLetter || $0.isNumber } }
        }
    }

    /// The todo becomes an automation that runs once; it leaves the todo list when the automation is saved.
    private func automate(_ item: TodoItem) {
        let text = ([item.title] + [item.link].compactMap { $0 }).joined(separator: "\n")
        let draft = AutomationDraft(todo: text, folder: folder(of: item) ?? store.recentFolders[0], day: item.due,
                                    onSave: { [unowned self] in
                                        automations.save($0)
                                        todos.complete(item.id)
                                        automationModel.selectedID = $0.id
                                        closeOverlay()
                                    },
                                    onClose: { [unowned self] in closeOverlay() })
        show(AutomationEditor(draft: draft), keys: draft)
        self.draft = draft
    }

    private func startSession(for item: TodoItem) {
        let text = ([item.title] + [item.link].compactMap { $0 }).joined(separator: "\n")
        openNewSession(text: text, folder: folder(of: item))
        if let draft = draft as? NewSessionDraft { item.images.forEach { draft.attachments.add(URL(filePath: $0)) } }
    }

    /// The running iOS Simulator beside the session with the cursor, live and touchable. Pressed again, it closes.
    private func showSimulator() {
        // A running iOS Simulator first, then an Android emulator; the tabs above the screen switch between them.
        let url = DeviceEntry.all(turningOff: app.turningOff).first?.url
        guard let url else {
            let alert = NSAlert()
            alert.messageText = Labels.noSimulator
            alert.addButton(withTitle: Labels.close).keyEquivalent = "\u{1b}"
            return alert.beginSheetModal(for: window) { [unowned self] _ in restoreFocus() }
        }
        let sessionID = peek?.view.slot.sessionID ?? store.focusedID
        previewSessionID = app.preview == url ? nil : sessionID
        app.preview = app.preview == url ? nil : url
    }

    /// A clicked word that names a file opens beside the sessions. Clicking it again closes it.
    private func showFile(named word: String, from sessionID: String) {
        guard let folder = store.sessions[sessionID]?.folder else { return }
        // A web address opens as a page in the same place, unless the word names a file here.
        if let page = WebLink.page(word, folder: folder) {
            previewSessionID = app.preview == page ? nil : sessionID
            app.preview = app.preview == page ? nil : page
            return
        }
        guard let found = FileLink.existing(word, folder: folder) else { return }
        let url = URL(filePath: found)
        // A web page opens in its own browser window, where it can run.
        if ["html", "htm"].contains(url.pathExtension.lowercased()) {
            NSWorkspace.shared.open(url)
            return
        }
        if app.preview == url { return closePreview() }
        previewSessionID = sessionID
        app.preview = url
    }

    /// Closes the pane as the person asked. Edits that are not saved are asked about first; a file that leaves the screen
    /// in another way, with its session or for another file, keeps them until it is opened again.
    private func closePreview() {
        guard let editor = preview.editor else {
            app.preview = nil
            return
        }
        editor.finish { [unowned self] in app.preview = nil }
    }

    private func openSplit(with id: String) {
        if let fileSplit, fileSplit.slot.sessionID == id { return }
        if fileSplit != nil { closeSplit() }
        let view = PreviewSplit(slot: grid.lend(id), preview: preview)
        fileSplit = view
        center.cover = view
    }

    private func closeSplit() {
        guard let fileSplit else { return }
        self.fileSplit = nil
        center.cover = nil
        center.reclaimPreview()
        grid.takeBack(fileSplit.slot)
        grid.reload()
    }

    /// The file stays open only while the session that opened it is on screen, in the tab or in the waiting panel.
    private func closePreviewIfItsSessionLeft() {
        guard let id = previewSessionID, !store.selectedTab.layout.sessions.contains(id), peek?.view.slot.sessionID != id else { return }
        app.preview = nil
        previewSessionID = nil
    }

    private func showPeek(_ id: String) {
        guard peek?.view.slot.sessionID != id else { return }
        closeOverlay()
        // A file open with its session closes first: the panel shows files of its own session.
        if fileSplit != nil { app.preview = nil }
        let returnTo = peek?.returnTo ?? store.focusedID
        endPeek()
        let view = PeekView(slot: grid.lend(id), store: store, settings: settings,
                            onClose: { [unowned self] in closePeek() },
                            onGoToTab: { [unowned self] in store.open(id) },
                            onEndSession: { [unowned self] in endPeekedSession(id) })
        view.onToggleLongTerm = { [unowned self] in toggleLongTerm() }
        view.onFocusRight = { [unowned self] in
            guard app.preview != nil else { return false }
            preview.takeKeys()
            return true
        }
        view.frame = center.frame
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
        restoreFocus()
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
        if peek.view.side != nil {
            peek.view.side = nil
            center.reclaimPreview()
            // A file from the peeked session goes with it; one from the sessions stays beside them.
            if previewSessionID == peek.view.slot.sessionID { app.preview = nil } else if app.preview != nil, let id = previewSessionID { openSplit(with: id) }
        }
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
        var panel = SettingsPanel(screen: screen, settings: settings, accounts: accounts, voiceModels: voiceModels)
        panel.onAddAccount = { [unowned self] in
            screen.close()
            _ = accounts.add()
            store.addSession(in: NSHomeDirectory(), command: "claude /login")
        }
        show(panel, keys: screen)
    }

    private func askName(_ current: String, then save: @escaping (String) -> Void) {
        let draft = NameDraft(current, onSave: { [unowned self] name in
            save(name)
            closeOverlay()
        }, onClose: { [unowned self] in closeOverlay() })
        show(RenamePanel(draft: draft), keys: draft)
    }
}

extension AppDelegate: SessionActions {
    @objc func newSession() { openNewSession() }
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

    func closeTab(_ tab: WorkTab) {
        let count = tab.layout.sessions.count
        guard count > 0 else { return store.closeTab(tab.id) }
        let alert = NSAlert()
        alert.messageText = Labels.closeTabQuestion
        alert.informativeText = "\(ShortTitle.of(store.title(of: tab)))\n\(Labels.closeTabDetail(count))"
        alert.addButton(withTitle: Labels.close)
        alert.addButton(withTitle: Labels.cancel).keyEquivalent = "\u{1b}"
        alert.beginSheetModal(for: window) { [store, grid] response in
            if response == .alertFirstButtonReturn { store.closeTab(tab.id) }
            grid.focusTerminal()
        }
    }

    func close(_ sessionID: String) {
        let alert = NSAlert()
        alert.messageText = Labels.closeQuestion
        alert.informativeText = "\(ShortTitle.of(store.title(of: sessionID)))\n\(Labels.closeDetail)"
        alert.addButton(withTitle: Labels.close)
        alert.addButton(withTitle: Labels.cancel).keyEquivalent = "\u{1b}"
        alert.beginSheetModal(for: window) { [store, grid] response in
            if response == .alertFirstButtonReturn { store.close(sessionID) }
            grid.focusTerminal()
        }
    }
}
