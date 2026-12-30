import AppKit
import HarborCore

/// Tabs, sessions and their live status.
@MainActor
final class WorkspaceStore: ObservableObject {
    struct Waiting: Identifiable, Equatable {
        let id: String
        let title: String
        let note: String
        let status: SessionStatus
        let since: Date
    }

    @Published private(set) var tabs: [WorkTab] = []
    @Published private(set) var sessions: [String: Session] = [:]
    @Published private(set) var selectedTabID = ""
    @Published private(set) var focusedID: String?
    @Published private(set) var statuses: [String: SessionStatus] = [:]
    @Published private(set) var liveTitles: [String: String] = [:]
    @Published private(set) var waiting: [Waiting] = []
    @Published var voiceTargetID: String?
    /// Finished automation runs, shown after the sessions in the waiting bar.
    @Published var automationWaiting: [Waiting] = []
    /// Sessions kept on the long-term screen, oldest first.
    @Published private(set) var longTerm: [String] = []
    /// The last line an agent wrote, for the long-term screen.
    @Published private(set) var notes: [String: String] = [:]
    /// The session the sorting just moved to another tab. Its tab and its slot light up for a moment.
    @Published private(set) var arrivedID: String?
    @Published var isTranscribing = false
    /// The session being dragged, so the tab row can show where it may go.
    /// Sessions with an open menu, such as a permission question.
    private(set) var choosing: Set<String> = []

    /// The visible sessions or their places changed.
    var onLayoutChange: () -> Void = {}
    var onFocusChange: () -> Void = {}
    /// Show a waiting session above the current tab.
    var onPeek: (String) -> Void = { _ in }
    var onRemove: (String) -> Void = { _ in }
    var onOpenAutomation: (String) -> Void = { _ in }
    var onDismissAutomation: (String) -> Void = { _ in }

    var allWaiting: [Waiting] { waiting + automationWaiting }
    nonisolated static let automationPrefix = "automation:"
    /// How long a session the sorting moved stays lit, in seconds.
    static let arrivalLight = 2.0

    /// How many sessions gather in a tab before the project gets another one.
    var sessionLimit = { TabLayout.columnCount }

    private let queue = DispatchQueue(label: "harbor.poll")
    private let finder = ConversationFinder()
    private var timer: Timer?
    /// A session joins the waiting bar only after it has waited this long, so a screen read wrong for a moment
    /// does not flash it in and out.
    static let waitingDelay: TimeInterval = 3
    /// When each session began waiting without a break.
    private var waitingStarted: [String: Date] = [:]
    private var ticks = 0
    private var readSessions: Set<String> = []
    private var agents: Set<String> = []
    private var finishLines: [String: String] = [:]
    private var readings: [String: ScreenReading] = [:]
    /// Reopened conversations show old replies first. Those are not news.
    private var reopened: Set<String> = []
    private var awake: NSObjectProtocol?

    var selectedTab: WorkTab { tabs.first { $0.id == selectedTabID }! }
    var focused: Session? { focusedID.flatMap { sessions[$0] } }
    private var selectedIndex: Int { tabs.firstIndex { $0.id == selectedTabID }! }

    func title(of id: String) -> String {
        if let name = sessions[id]?.customName { return name }
        if let title = liveTitles[id] { return title }
        return Labels.newSession
    }

    func title(of tab: WorkTab) -> String {
        if let name = tab.customName { return name }
        if let project = tab.project {
            let name = project == NSHomeDirectory() ? Labels.home : URL(filePath: project).lastPathComponent
            let number = tabs.filter { $0.project == project && $0.customName == nil }.firstIndex { $0.id == tab.id }!
            return number == 0 ? name : "\(name) \(number + 1)"
        }
        guard let first = tab.layout.sessions.first, let session = sessions[first] else { return Labels.newTab }
        return URL(filePath: session.folder).lastPathComponent
    }

    func status(of tab: WorkTab) -> SessionStatus { .summary(tab.layout.sessions.compactMap { statuses[$0] }) }

    // MARK: Tabs

    func addTab() {
        let folder = currentFolder
        let tab = WorkTab.make()
        tabs.append(tab)
        selectedTabID = tab.id
        addSession(in: folder)
    }

    func selectTab(_ id: String) {
        guard id != selectedTabID else { return }
        selectedTabID = id
        focusedID = selectedTab.layout.sessions.first
        changed()
    }

    func selectTab(index: Int) {
        guard tabs.indices.contains(index) else { return }
        selectTab(tabs[index].id)
    }

    func stepTab(by offset: Int) { selectTab(index: (selectedIndex + offset + tabs.count) % tabs.count) }

    func renameTab(_ id: String, to name: String) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[index].customName = name.isEmpty ? nil : name
        save()
    }

    // MARK: Sessions

    private var currentFolder: String { focused?.folder ?? NSHomeDirectory() }

    /// Fills the first free slot of this tab. When the tab is full, the project's next tab takes it.
    func addSession(in folder: String? = nil, command: String? = nil) {
        let session = Session.make(in: folder ?? currentFolder)
        sessions[session.id] = session
        if let command {
            Tmux.ensure(session)
            Tmux.run(["send-keys", "-t", "=" + session.id + ":", "-l", command])
            Tmux.run(["send-keys", "-t", "=" + session.id + ":", "Enter"])
        }
        let index = hasRoom(selectedTab) ? selectedIndex : indexOfTab(for: ProjectFolder.root(of: session.folder))
        tabs[index].layout.append(session.id)
        selectedTabID = tabs[index].id
        focusedID = session.id
        changed()
    }

    /// Where the next new session goes, counted from 1.
    var nextSlotNumber: Int? { hasRoom(selectedTab) ? selectedTab.layout.sessions.count + 1 : nil }

    /// Folders of open sessions and project tabs, the current one first.
    var recentFolders: [String] {
        var seen: [String] = []
        for folder in [currentFolder] + tabs.compactMap(\.project) + sessions.values.map(\.folder) + [NSHomeDirectory()]
        where !seen.contains(folder) { seen.append(folder) }
        return seen
    }

    // MARK: Long-term

    func toggleLongTerm(_ id: String) {
        guard sessions[id] != nil else { return }
        if let index = longTerm.firstIndex(of: id) {
            longTerm.remove(at: index)
            sessions[id]!.longTermSince = nil
            let tab = hasRoom(selectedTab) ? selectedIndex : indexOfTab(for: ProjectFolder.root(of: sessions[id]!.folder))
            tabs[tab].layout.append(id)
            selectedTabID = tabs[tab].id
            focusedID = id
        } else {
            takeOutOfTab(id)
            sessions[id]!.longTermSince = Date()
            longTerm.append(id)
            onRemove(id)
        }
        changed()
    }

    /// Closes every session of a tab. The tab goes with its last session, unless it is the only tab.
    func closeTab(_ tabID: String) {
        guard let tab = tabs.first(where: { $0.id == tabID }) else { return }
        tab.layout.sessions.forEach(close)
        guard tab.layout.sessions.isEmpty, tabs.count > 1, let index = tabs.firstIndex(where: { $0.id == tabID }) else { return }
        tabs.remove(at: index)
        if selectedTabID == tabID { selectTab(tabs[min(index, tabs.count - 1)].id) } else { changed() }
    }

    private func takeOutOfTab(_ id: String) {
        guard let tabIndex = tabs.firstIndex(where: { $0.layout.sessions.contains(id) }) else { return }
        let position = tabs[tabIndex].layout.sessions.firstIndex(of: id)!
        tabs[tabIndex].layout.remove(id)
        let left = tabs[tabIndex].layout.sessions
        if focusedID == id { focusedID = left.isEmpty ? nil : left[min(position, left.count - 1)] }
        if left.isEmpty, tabs.count > 1 {
            let wasSelected = tabs[tabIndex].id == selectedTabID
            tabs.remove(at: tabIndex)
            if wasSelected {
                selectedTabID = tabs[min(tabIndex, tabs.count - 1)].id
                focusedID = selectedTab.layout.sessions.first
            }
        }
    }

    // MARK: Sorting by project

    private func hasRoom(_ tab: WorkTab) -> Bool { tab.layout.sessions.count < sessionLimit() }

    /// The project's tab with room, or a new one placed after the project's other tabs.
    private func indexOfTab(for project: String) -> Int {
        if let index = tabs.firstIndex(where: { $0.project == project && hasRoom($0) }) { return index }
        var tab = WorkTab.make()
        tab.project = project
        let position = tabs.lastIndex { $0.project == project }.map { $0 + 1 } ?? tabs.count
        tabs.insert(tab, at: position)
        return position
    }

    /// Called when an agent starts. Sessions moved by hand and tabs named by hand are left alone.
    private func sort(_ id: String) {
        guard let session = sessions[id], session.isPlaced != true,
              let current = tabs.firstIndex(where: { $0.layout.sessions.contains(id) }), tabs[current].customName == nil else { return }
        let project = ProjectFolder.root(of: session.folder)
        guard tabs[current].project != project else { return }
        let isAlone = tabs[current].layout.sessions.count == 1
        if tabs[current].project == nil || isAlone, !tabs.contains(where: { $0.project == project && hasRoom($0) }) {
            tabs[current].project = project
            return save()
        }
        move(id, to: tabs[indexOfTab(for: project)].id)
        light(id)
    }

    private func light(_ id: String) {
        arrivedID = id
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.arrivalLight) { [weak self] in
            if self?.arrivedID == id { self?.arrivedID = nil }
        }
    }

    /// Moves a session by hand into another tab.
    func place(_ id: String, in tabID: String) {
        sessions[id]!.isPlaced = true
        move(id, to: tabID)
    }

    /// Moves a session by hand into a new tab at this place in the row.
    func placeInNewTab(_ id: String, at position: Int) {
        sessions[id]!.isPlaced = true
        let tab = WorkTab.make()
        tabs.insert(tab, at: min(position, tabs.count))
        move(id, to: tab.id)
    }

    /// Dropped on an edge of another session's slot in the same tab, as in Ghostty.
    func move(_ id: String, beside target: String, at edge: TabLayout.Edge) -> Bool {
        guard let index = tabs.firstIndex(where: { $0.layout.sessions.contains(id) && $0.layout.sessions.contains(target) }),
              tabs[index].layout.move(id, beside: target, at: edge) else { return false }
        sessions[id]!.isPlaced = true
        changed()
        return true
    }

    /// A tab dropped into a gap of the row; the gap is counted before the tab leaves its place.
    func moveTab(_ id: String, to gap: Int) {
        guard let from = tabs.firstIndex(where: { $0.id == id }) else { return }
        let to = gap > from ? gap - 1 : gap
        guard to != from else { return }
        tabs.insert(tabs.remove(at: from), at: to)
        changed()
    }

    private func move(_ id: String, to tabID: String) {
        guard let source = tabs.firstIndex(where: { $0.layout.sessions.contains(id) }), tabs[source].id != tabID,
              let target = tabs.firstIndex(where: { $0.id == tabID }), tabs[target].layout.append(id) else { return NSSound.beep() }
        let wasShown = focusedID == id
        tabs[source].layout.remove(id)
        if tabs[source].layout.sessions.isEmpty {
            if tabs[source].id == selectedTabID { selectedTabID = tabID }
            tabs.remove(at: source)
        }
        // The cursor follows the session it was in.
        if wasShown { selectedTabID = tabID }
        changed()
    }

    func splitFocused() {
        guard let focused else { return addSession() }
        let session = Session.make(in: focused.folder)
        guard tabs[selectedIndex].layout.split(focused.id, adding: session.id) else { return NSSound.beep() }
        sessions[session.id] = session
        focusedID = session.id
        changed()
    }

    func rename(_ id: String, to name: String) {
        sessions[id]?.customName = name.isEmpty ? nil : name
        save()
    }

    /// Ends the session's processes and frees its slot.
    func close(_ id: String) {
        // The terminal goes first, so it never draws its program ending.
        remove(id)
        Tmux.run(["kill-session", "-t", "=" + id])
    }

    func remove(_ id: String) {
        guard sessions[id] != nil else { return }
        takeOutOfTab(id)
        longTerm.removeAll { $0 == id }
        sessions[id] = nil
        statuses[id] = nil
        liveTitles[id] = nil
        notes[id] = nil
        readings[id] = nil
        waiting.removeAll { $0.id == id }
        onRemove(id)
        changed()
    }

    // MARK: Focus

    func focus(_ id: String) {
        guard id != focusedID else { return }
        focusedID = id
        save()
        onFocusChange()
    }

    func moveFocus(_ direction: TabLayout.Direction) {
        guard let focusedID, let next = selectedTab.layout.neighbor(of: focusedID, direction) else { return }
        focus(next)
    }

    /// Shows a session wherever it is.
    func open(_ id: String) {
        guard let tab = tabs.first(where: { $0.layout.sessions.contains(id) }) else {
            if longTerm.contains(id) { toggleLongTerm(id) }
            return
        }
        selectedTabID = tab.id
        focusedID = id
        changed()
    }

    func openWaiting(index: Int) {
        guard allWaiting.indices.contains(index) else { return }
        openWaiting(allWaiting[index].id)
    }

    func openWaiting(_ id: String) {
        if id.hasPrefix(Self.automationPrefix) { return onOpenAutomation(String(id.dropFirst(Self.automationPrefix.count))) }
        onPeek(id)
    }

    /// Puts the cursor back after a waiting session was shown.
    func returnFocus(to id: String?) {
        focusedID = id.flatMap { selectedTab.layout.sessions.contains($0) ? $0 : nil } ?? selectedTab.layout.sessions.first
        save()
        onFocusChange()
    }

    func openNextWaiting() {
        guard !allWaiting.isEmpty else { return }
        let current = allWaiting.firstIndex { $0.id == focusedID }
        openWaiting(index: current.map { ($0 + 1) % allWaiting.count } ?? 0)
    }

    func dismissWaiting(_ id: String) {
        if id.hasPrefix(Self.automationPrefix) { return onDismissAutomation(String(id.dropFirst(Self.automationPrefix.count))) }
        statuses[id] = .idle
        waiting.removeAll { $0.id == id }
        if let reading = readings[id], let dismissed = DismissedWait(reading) {
            sessions[id]?.dismissed = dismissed
            save()
        }
    }

    private func changed() {
        save()
        onLayoutChange()
        onFocusChange()
    }

    // MARK: Live state

    private struct Live { let pane: PaneSnapshot; let reading: ScreenReading; let conversation: Conversation?; let isAgent: Bool }

    func startPolling() {
        // macOS slows down apps whose windows are covered, which would delay the waiting bar.
        awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Watching agent sessions")
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                // While another app is in front, every other look is enough. Replies that end in between are still caught.
                self.ticks += 1
                if NSApp.isActive || self.ticks % 2 == 0 { self.refresh() }
            }
        }
        timer?.tolerance = 0.3
    }

    func refresh() {
        queue.async { [weak self, finder] in
            let panes = PaneSnapshot.parse(Tmux.panes().output).filter(\.isActive)
            let agents = panes.filter { ScreenReading.isAgent(command: $0.command, title: $0.title) }
            let screens = Tmux.screens(of: agents.map(\.paneID))
            let conversations = finder.conversations(in: agents)
            let live = panes.map { pane in
                Live(pane: pane, reading: screens[pane.paneID].map { ScreenReading.read($0, title: pane.title) } ?? ScreenReading(),
                     conversation: conversations[pane.terminal],
                     isAgent: screens[pane.paneID] != nil)
            }
            DispatchQueue.main.async { self?.apply(live) }
        }
    }

    private func apply(_ live: [Live]) {
        var nextStatuses: [String: SessionStatus] = [:]
        choosing = Set(live.filter(\.reading.showsChoice).map(\.pane.session))
        var nextTitles: [String: String] = [:]
        var nextNotes: [String: String] = [:]
        var nextWaiting = waiting
        var nextSessions = sessions
        var started: [String] = []
        for item in live where sessions[item.pane.session] != nil {
            let id = item.pane.session
            nextSessions[id]!.folder = item.pane.path
            if item.isAgent, agents.insert(id).inserted { started.append(id) }
            if !item.isAgent { agents.remove(id) }
            // An agent that is still starting has no conversation yet. Keep the saved one until it does.
            if item.conversation != nil || !item.isAgent { nextSessions[id]!.conversation = item.conversation }
            // A question already on screen when Harbor opens still waits for its answer.
            let isFirstLook = !item.reading.note.isEmpty && readSessions.insert(id).inserted
            readings[id] = item.reading
            if item.reading.isWorking { nextSessions[id]!.dismissed = nil }
            let read: SessionStatus = isFirstLook && item.reading.endsWithQuestion ? .ask : .next(from: finishedSinceLastLook(id, item) ? .working : statuses[id, default: .idle], reading: item.reading,
                                            isFocused: NSApp.isActive && focusedID == id)
            let isDismissed = read.isWaiting && nextSessions[id]!.dismissed?.covers(item.reading) == true
            let status = isDismissed ? .idle : read
            nextStatuses[id] = status
            // The title before it stays until the agent sets a new one.
            nextTitles[id] = AgentTitle.isImageData(item.pane.title) ? liveTitles[id] ?? Labels.agent : displayTitle(item.pane)
            if !item.reading.note.isEmpty { nextNotes[id] = item.reading.note }
            // Saved at most once a minute.
            if status == .working, Date().timeIntervalSince(sessions[id]?.lastActive ?? .distantPast) > 60 { nextSessions[id]!.lastActive = Date() }
            let position = nextWaiting.firstIndex { $0.id == id }
            guard status.isWaiting else {
                waitingStarted[id] = nil
                position.map { _ = nextWaiting.remove(at: $0) }
                continue
            }
            let waitingSince = waitingStarted[id] ?? Date()
            waitingStarted[id] = waitingSince
            if position == nil, Date().timeIntervalSince(waitingSince) < Self.waitingDelay { continue }
            let since = position.map { nextWaiting[$0].since } ?? Date()
            let entry = Waiting(id: id, title: sessions[id]?.customName ?? nextTitles[id]!, note: item.reading.note, status: status, since: since)
            if let position { nextWaiting[position] = entry } else { nextWaiting.append(entry) }
        }
        nextWaiting.removeAll { nextStatuses[$0.id] == nil }
        if nextSessions != sessions { sessions = nextSessions; save() }
        if nextStatuses != statuses { statuses = nextStatuses }
        if nextTitles != liveTitles { liveTitles = nextTitles }
        if nextNotes != notes { notes = nextNotes }
        if nextWaiting != waiting { waiting = nextWaiting }
        started.forEach(sort)
    }

    /// Catches replies that started and ended between two looks at the screen.
    private func finishedSinceLastLook(_ id: String, _ item: Live) -> Bool {
        let line = item.reading.finishLine
        // A line that is hidden for a moment, such as behind a menu, is not a new one when it shows again.
        guard item.isAgent, !item.reading.isWorking, !item.reading.showsChoice, !line.isEmpty, line != finishLines[id] else { return false }
        if reopened.contains(id) {
            reopened.remove(id)
            finishLines[id] = line
            return false
        }
        finishLines[id] = line
        return true
    }

    /// tmux reports the host name until a program sets a title.
    private func displayTitle(_ pane: PaneSnapshot) -> String {
        let title = AgentTitle.withoutFolder(AgentTitle.clean(pane.title), path: pane.path)
        let isHostName = title == ProcessInfo.processInfo.hostName || title.hasSuffix(".local")
        guard title.isEmpty || isHostName else { return title }
        return ScreenReading.isAgent(command: pane.command, title: pane.title) ? Labels.agent : pane.command
    }

    // MARK: Storage

    private struct Saved: Codable { var tabs: [WorkTab]; var sessions: [Session]; var selectedTabID: String; var focusedID: String?; var longTerm: [String]? }

    func load() {
        do {
            try FileManager.default.createDirectory(at: Paths.support, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: Paths.workspace.path) {
                let saved = try JSONDecoder().decode(Saved.self, from: Data(contentsOf: Paths.workspace))
                tabs = saved.tabs
                for index in tabs.indices { tabs[index].layout.tidy() }
                sessions = Dictionary(uniqueKeysWithValues: saved.sessions.map { ($0.id, $0) })
                selectedTabID = saved.selectedTabID
                focusedID = saved.focusedID
                longTerm = (saved.longTerm ?? []).filter { sessions[$0] != nil }
                reopened = Set(saved.sessions.filter { $0.conversation != nil }.map(\.id))
            }
        } catch { NSLog("Harbor could not read the saved workspace: \(error)") }
        if !tabs.contains(where: { $0.id == selectedTabID }) { addTab() }
    }

    private func save() {
        let saved = Saved(tabs: tabs, sessions: Array(sessions.values), selectedTabID: selectedTabID, focusedID: focusedID, longTerm: longTerm)
        do { try JSONEncoder().encode(saved).write(to: Paths.workspace, options: .atomic) }
        catch { NSLog("Harbor could not save the workspace: \(error)") }
    }
}
