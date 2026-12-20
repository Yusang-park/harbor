import HarborCore
import SwiftUI

@MainActor
protocol SessionActions: AnyObject {
    func renameTab(_ tab: WorkTab)
    func rename(_ sessionID: String)
    func close(_ sessionID: String)
    func setMode(_ mode: Mode)
}

struct TopBars: View {
    static let height: CGFloat = 78
    @ObservedObject var app: AppState
    @ObservedObject var store: WorkspaceStore
    @ObservedObject var usage: UsageStore
    @ObservedObject var automations: AutomationStore
    @ObservedObject var todos: TodoStore
    unowned let actions: SessionActions
    /// Where something dragged over the tab row would go.
    @State private var dropSpot: TabDropSpot?
    @State private var tabFrames: [String: CGRect] = [:]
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
    }

    /// A click selects the tab; a second quick click on the same tab renames it.
    private func click(_ tab: WorkTab) {
        let isDouble = tabClicks.register(at: ProcessInfo.processInfo.systemUptime) && clickedTab == tab.id
        clickedTab = tab.id
        store.selectTab(tab.id)
        if isDouble { actions.renameTab(tab) }
    }

    private func spot(at point: CGPoint) -> TabDropSpot {
        let frames = store.tabs.compactMap { tab in tabFrames[tab.id].map { (id: tab.id, minX: Double($0.minX), maxX: Double($0.maxX)) } }
        return TabDropSpot.at(Double(point.x), in: frames, intoTabs: store.draggedSession != nil)
    }

    private func drop(_ item: String, at spot: TabDropSpot) -> Bool {
        if let session = DragPayload.sessionID(in: item) {
            switch spot {
            case .tab(let tabID):
                guard store.tabs.first(where: { $0.id == tabID })?.layout.sessions.contains(session) == false else { return false }
                AfterDrag.run { [store] in store.place(session, in: tabID) }
            case .gap(let gap):
                AfterDrag.run { [store] in store.placeInNewTab(session, at: gap) }
            }
            return true
        }
        guard case .gap(let gap) = spot, let dragged = DragPayload.tabID(in: item) else { return false }
        AfterDrag.run { [store] in store.moveTab(dragged, to: gap) }
        return true
    }

    /// Where the bar marking a gap sits.
    private func gapX(_ gap: Int) -> CGFloat? {
        guard gap < store.tabs.count else { return store.tabs.last.flatMap { tabFrames[$0.id]?.maxX } }
        return tabFrames[store.tabs[gap].id]?.minX
    }

    @ViewBuilder private var secondRow: some View {
        switch app.mode {
        case .sessions:
            HStack(spacing: 0) {
                ForEach(Array(store.tabs.enumerated()), id: \.element.id) { index, tab in
                    TabItem(title: store.title(of: tab), status: store.status(of: tab), number: index + 1,
                            isSelected: tab.id == store.selectedTabID, isDropTarget: dropSpot == .tab(tab.id)) { click(tab) }
                        .draggable(DragPayload.tab(tab.id)) { DragLabel(title: store.title(of: tab)) }
                        .contextMenu { Button(Labels.renameTab) { actions.renameTab(tab) } }
                        .background(GeometryReader { proxy in
                            Color.clear.preference(key: TabFrames.self, value: [tab.id: proxy.frame(in: .named(TabFrames.space))])
                        })
                }
                // While a session is dragged, the rest of the row takes it into a tab of its own.
                ZStack(alignment: .leading) {
                    Color.clear
                    if store.draggedSession != nil {
                        Text("+ \(Labels.newTab)").padding(.horizontal, 14).frame(maxHeight: .infinity)
                            .foregroundStyle(Color.theme(dropSpot == .gap(store.tabs.count) ? \.text : \.muted))
                    }
                }
                .contentShape(Rectangle())
            }
            .coordinateSpace(name: TabFrames.space)
            .onPreferenceChange(TabFrames.self) { tabFrames = $0 }
            // A gap a session or tab would go into is marked with a bar, as in a browser's tab row.
            .overlay(alignment: .topLeading) {
                if case .gap(let gap) = dropSpot, let x = gapX(gap) {
                    Color.theme(\.blue).frame(width: 3).offset(x: x - 1.5)
                }
            }
            .onDrop(of: [.utf8PlainText], delegate: TabRowDrop(spot: spot(at:), show: { dropSpot = $0 }, perform: drop))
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
