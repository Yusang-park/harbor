import AppKit
import Combine
import HarborCore

/// Where the focus keys (⌘⇧ and an arrow, as in Ghostty) point on the sessions screen. They move between
/// sessions first; past the top they reach the tab row, past the bottom the waiting bar. There the plain
/// arrows move too, Enter opens and Esc goes back to the sessions.
@MainActor
final class KeyboardZone: ObservableObject, KeyOverlay {
    enum Place: Equatable { case sessions, tabs(Int), waiting(Int), automations }

    @Published private(set) var place = Place.sessions
    /// Past the leftmost session the focus keys go into the sidebar.
    var onPastLeft: () -> Void = {}
    /// Past the rightmost session they go into the open file.
    var onPastRight: () -> Void = {}
    /// Enter on the automation cell at the right end of the waiting bar.
    var onOpenAutomations: () -> Void = {}
    var onRenameTab: (Int) -> Void = { _ in }
    var onCloseTab: (Int) -> Void = { _ in }
    private let store: WorkspaceStore
    private let settings: SettingsStore
    private var observers: Set<AnyCancellable> = []

    init(store: WorkspaceStore, settings: SettingsStore) {
        self.store = store
        self.settings = settings
        // A click elsewhere, or a list that shrank, ends the visit.
        store.$selectedTabID.dropFirst().sink { [weak self] _ in self?.leave() }.store(in: &observers)
        store.$waiting.sink { [weak self] _ in DispatchQueue.main.async { self?.fit() } }.store(in: &observers)
        store.$automationWaiting.sink { [weak self] _ in DispatchQueue.main.async { self?.fit() } }.store(in: &observers)
    }

    func move(_ direction: TabLayout.Direction) {
        switch place {
        case .sessions:
            if let focused = store.focusedID, store.selectedTab.layout.neighbor(of: focused, direction) != nil {
                return store.moveFocus(direction)
            }
            if direction == .up, let index = store.tabs.firstIndex(where: { $0.id == store.selectedTabID }) { place = .tabs(index) }
            if direction == .down { place = store.allWaiting.isEmpty ? .automations : .waiting(0) }
            if direction == .left { onPastLeft() }
            if direction == .right { onPastRight() }
        case .tabs(let index):
            switch direction {
            case .left: place = .tabs(max(index - 1, 0))
            case .right: place = .tabs(min(index + 1, store.tabs.count - 1))
            case .down: leave()
            case .up: break
            }
        case .waiting(let index):
            switch direction {
            case .left: place = .waiting(max(index - 1, 0))
            case .right: place = index + 1 < store.allWaiting.count ? .waiting(index + 1) : .automations
            case .up: leave()
            case .down: break
            }
        case .automations:
            switch direction {
            case .left: if !store.allWaiting.isEmpty { place = .waiting(store.allWaiting.count - 1) }
            case .up: leave()
            case .right, .down: break
            }
        }
    }

    func leave() { if place != .sessions { place = .sessions } }

    func handle(_ event: NSEvent) -> Bool {
        guard place != .sessions else { return false }
        let shortcut = Shortcut(event)
        let arrows: [UInt16: TabLayout.Direction] = [123: .left, 124: .right, 126: .up, 125: .down]
        if let direction = arrows[shortcut.keyCode], shortcut == Shortcut(shortcut.keyCode, []) { move(direction); return true }
        switch (shortcut, place) {
        case (Shortcut(36, []), .tabs(let index)):
            leave()
            store.selectTab(index: index)
        case (Shortcut(36, []), .waiting(let index)):
            leave()
            store.openWaiting(index: index)
        case (Shortcut(51, []), .waiting(let index)) where store.allWaiting.indices.contains(index):
            store.dismissWaiting(store.allWaiting[index].id)
        case (Shortcut(36, []), .automations):
            leave()
            onOpenAutomations()
        case (Shortcut(15, []), .tabs(let index)): onRenameTab(index)
        case (Shortcut(51, []), .tabs(let index)): onCloseTab(index)
        case (Shortcut(53, []), _): leave()
        default:
            // Any other key goes on to its shortcut or the terminal; the focus keys stay here.
            if let action = settings.action(for: shortcut), [.focusLeft, .focusRight, .focusUp, .focusDown].contains(action) { return false }
            leave()
            return false
        }
        return true
    }

    private func fit() {
        guard case .waiting(let index) = place else { return }
        guard store.allWaiting.count > 0 else { place = .automations; return }
        let count = store.allWaiting.count
        place = count == 0 ? .sessions : .waiting(min(index, count - 1))
    }
}
