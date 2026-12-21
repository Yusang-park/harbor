import HarborCore
import SwiftUI

@MainActor
protocol SessionActions: AnyObject {
    func renameTab(_ tab: WorkTab)
    func closeTab(_ tab: WorkTab)
    func rename(_ sessionID: String)
    func close(_ sessionID: String)
    func setMode(_ mode: Mode)
    func openSettings()
}

struct TopBars: View {
    static let height: CGFloat = 78
    @ObservedObject var app: AppState
    @ObservedObject var store: WorkspaceStore
    @ObservedObject var usage: UsageStore
    @ObservedObject var automations: AutomationStore
    @ObservedObject var todos: TodoStore
    @ObservedObject var row: TabRowState
    @ObservedObject var zone: KeyboardZone
    @ObservedObject var settings: SettingsStore
    unowned let actions: SessionActions
    /// The tab being dragged along the row, and how far.
    @State private var draggedTab: String?
    @State private var dragOffset: CGFloat = 0
    @State private var tabClicks = DoubleClick()
    @State private var clickedTab: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(Mode.allCases, id: \.self) { mode in
                    ModeItem(mode: mode, isSelected: app.mode == mode, badge: mode == .automations ? automations.unread.count : 0) {
                        actions.setMode(mode)
                    }
                }
                Spacer()
                HStack(spacing: 22) { ForEach(usage.meters) { UsageGauge(meter: $0) } }.padding(.trailing, 20)
                SettingsButton(keys: settings.shortcuts[.settings]?.label) { actions.openSettings() }
            }
            .padding(.leading, 84)
            .frame(height: 40)
            .background(Color.theme(\.deep))
            secondRow.frame(height: 37)
            HorizontalLine()
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.background))
        .coordinateSpace(name: TabFrames.space)
    }

    /// A click selects the tab; a second quick click on the same tab renames it.
    private func click(_ tab: WorkTab) {
        let isDouble = tabClicks.register(at: ProcessInfo.processInfo.systemUptime) && clickedTab == tab.id
        clickedTab = tab.id
        store.selectTab(tab.id)
        if isDouble { actions.renameTab(tab) }
    }

    /// A tab follows the pointer along the row and goes into the gap marked when it is let go.
    private func tabDrag(_ tab: WorkTab) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named(TabFrames.space))
            .onChanged { value in
                draggedTab = tab.id
                dragOffset = value.translation.width
                row.spot = row.spot(atX: value.location.x, intoTabs: false)
            }
            .onEnded { _ in
                if case .gap(let gap) = row.spot { store.moveTab(tab.id, to: gap) }
                draggedTab = nil
                dragOffset = 0
                row.spot = nil
            }
    }

    @ViewBuilder private var secondRow: some View {
        switch app.mode {
        case .sessions:
            HStack(spacing: 0) {
                ForEach(Array(store.tabs.enumerated()), id: \.element.id) { index, tab in
                    TabItem(title: store.title(of: tab), status: store.status(of: tab), number: index + 1,
                            isSelected: tab.id == store.selectedTabID, isDropTarget: row.spot == .tab(tab.id),
                            hasArrival: store.arrivedID.map(tab.layout.sessions.contains) == true,
                            hasCursor: zone.place == .tabs(index)) { click(tab) }
                        .contextMenu {
                            Button(Labels.renameTab) { actions.renameTab(tab) }
                            Button(Labels.closeTab) { actions.closeTab(tab) }
                        }
                        .offset(x: draggedTab == tab.id ? dragOffset : 0)
                        .zIndex(draggedTab == tab.id ? 1 : 0)
                        .gesture(tabDrag(tab))
                        .background(GeometryReader { proxy in
                            Color.clear.preference(key: TabFrames.self, value: [tab.id: proxy.frame(in: .named(TabFrames.space))])
                        })
                }
                // While a session is dragged, the rest of the row takes it into a tab of its own.
                ZStack(alignment: .leading) {
                    Color.clear
                    if row.draggedSession != nil {
                        Text("+ \(Labels.newTab)").padding(.horizontal, 14).frame(maxHeight: .infinity)
                            .foregroundStyle(Color.theme(row.spot == .gap(store.tabs.count) ? \.text : \.muted))
                    }
                }
            }
            .onPreferenceChange(TabFrames.self) { row.frames = $0 }
            // A gap a session or tab would go into is marked with a bar, as in a browser's tab row.
            .overlay(alignment: .topLeading) {
                if case .gap(let gap) = row.spot, let x = row.gapX(gap, tabs: store.tabs.map(\.id)) {
                    Color.theme(\.blue).frame(width: 3).offset(x: x - 1.5)
                }
            }
        case .automations:
            HintBar(title: Labels.automationCount(automations.automations.count, running: automations.running.count),
                    hints: [("↑↓", Labels.move), ("Enter", Labels.openSession), ("R", Labels.runNow), ("X", Labels.dismiss),
                            ("N", Labels.newAutomation), ("E", Labels.editAutomation), ("Delete", Labels.delete)])
        case .longTerm:
            HintBar(title: Labels.longTermCount(store.longTerm.count),
                    hints: [("↑↓", Labels.move), ("Enter", Labels.openSession), ("⌘L", Labels.sendBack)])
        case .todo:
            HintBar(title: Labels.todoCount(todos.items.count),
                    hints: [("←→↑↓", Labels.move), ("Space", Labels.done), ("P", Labels.markDoing), ("Enter", Labels.editTodo),
                            ("S", Labels.startSession), ("⌘N", Labels.add)])
        }
    }
}
