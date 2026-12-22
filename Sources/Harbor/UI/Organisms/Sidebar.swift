import SwiftUI

/// The todo queue, the automations and the long-term sessions, beside the sessions. It opens with ⌘B or F1 to F3.
struct Sidebar: View {
    @ObservedObject var app: AppState
    @ObservedObject var store: WorkspaceStore
    @ObservedObject var todos: TodoStore
    @ObservedObject var automations: AutomationStore
    let todoModel: TodoBoardModel
    let automationModel: AutomationScreenModel
    let longTermModel: LongTermModel
    let onSelect: (SidebarTab) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(SidebarTab.allCases, id: \.self) { tab in
                    SidebarTabItem(tab: tab, count: count(tab), isSelected: app.sidebar == tab,
                                   hasCursor: app.sidebar == tab && app.sidebarHasCursor && app.sidebarOnTabs) { onSelect(tab) }
                }
            }
            .frame(height: 38)
            HorizontalLine()
            content.frame(maxHeight: .infinity, alignment: .top)
            HorizontalLine()
            KeyHints(hints: hints).padding(12)
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.deep))
        .overlay(alignment: .trailing) { Color.theme(app.sidebarHasCursor ? \.accent : \.line).frame(width: 1) }
    }

    @ViewBuilder private var content: some View {
        switch app.sidebar {
        case .todo: TodoQueue(model: todoModel, todos: todos, hasCursor: listHasCursor)
        case .automations: AutomationList(model: automationModel, store: automations, hasCursor: listHasCursor)
        case .longTerm: LongTermList(model: longTermModel, store: store, hasCursor: listHasCursor)
        case nil: Color.clear
        }
    }

    private var listHasCursor: Bool { app.sidebarHasCursor && !app.sidebarOnTabs }

    private func count(_ tab: SidebarTab) -> Int {
        switch tab {
        case .todo: todos.items.count
        case .automations: automations.unread.count
        case .longTerm: store.longTerm.count
        }
    }

    private var hints: [(keys: String, title: String)] {
        let common = [("←→", Labels.switchTab), ("Esc", Labels.sessions)]
        switch app.sidebar {
        case .todo: return [("↑↓", Labels.move), ("Enter", Labels.editTodo), ("S", Labels.startSession), ("Space", Labels.done), ("P", Labels.markDoing), ("⌘N", Labels.add)] + common
        case .automations: return [("↑↓", Labels.move), ("Enter", Labels.openSession), ("R", Labels.runNow), ("E", Labels.editAutomation), ("N", Labels.newAutomation), ("Delete", Labels.delete)] + common
        case .longTerm: return [("↑↓", Labels.move), ("Enter", Labels.openSession), ("⌘L", Labels.sendBack)] + common
        case nil: return []
        }
    }
}
