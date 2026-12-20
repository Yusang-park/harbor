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

    private func drop(_ items: [String], on tabID: String?) -> Bool {
        guard let item = items.first else { return false }
        if let session = DragPayload.sessionID(in: item) {
            guard store.tabs.first(where: { $0.id == tabID })?.layout.sessions.contains(session) != true else { return false }
            store.place(session, in: tabID)
            return true
        }
        guard let tabID, let dragged = DragPayload.tabID(in: item) else { return false }
        store.moveTab(dragged, onto: tabID)
        return true
    }

    @ViewBuilder private var secondRow: some View {
        switch app.mode {
        case .sessions:
            HStack(spacing: 0) {
                ForEach(Array(store.tabs.enumerated()), id: \.element.id) { index, tab in
                    TabItem(title: store.title(of: tab), status: store.status(of: tab), number: index + 1,
                            isSelected: tab.id == store.selectedTabID) { store.selectTab(tab.id) }
                        .simultaneousGesture(TapGesture(count: 2).onEnded { actions.renameTab(tab) })
                        .draggable(DragPayload.tab(tab.id)) { DragLabel(title: store.title(of: tab)) }
                        .dropDestination(for: String.self) { items, _ in drop(items, on: tab.id) }
                        .contextMenu { Button(Labels.renameTab) { actions.renameTab(tab) } }
                }
                // A session dropped beside the tabs gets a tab of its own.
                Color.clear.contentShape(Rectangle())
                    .dropDestination(for: String.self) { items, _ in drop(items, on: nil) }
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
