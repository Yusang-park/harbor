import AppKit
import SwiftUI

/// Selection and keys of the automation screen.
@MainActor
final class AutomationScreenModel: ObservableObject, SidebarList {
    @Published var selectedID: String?
    let store: AutomationStore
    var onOpenSession: (Automation) -> Void = { _ in }
    var onEdit: (Automation?) -> Void = { _ in }
    var onDelete: (Automation) -> Void = { _ in }

    init(store: AutomationStore) { self.store = store }

    var isAtTop: Bool { selected.map { store.ordered.first?.id == $0.id } ?? true }
    var selected: Automation? { selectedID.flatMap(store.automation) ?? store.ordered.first }

    func select(_ id: String) {
        selectedID = id
        store.markRead(id)
    }

    func handle(_ event: NSEvent) -> Bool {
        let list = store.ordered
        let index = selected.flatMap { item in list.firstIndex { $0.id == item.id } }
        switch Shortcut(event) {
        case Shortcut(126, []): if let index, index > 0 { select(list[index - 1].id) }
        case Shortcut(125, []): if let index, index + 1 < list.count { select(list[index + 1].id) } else if index == nil, let first = list.first { select(first.id) }
        case Shortcut(36, []): if let selected { onOpenSession(selected) }
        case Shortcut(15, []): if let selected { store.run(selected.id) }
        case Shortcut(7, []): if let selected { store.markRead(selected.id) }
        case Shortcut(45, []): onEdit(nil)
        case Shortcut(14, []): if let selected { onEdit(selected) }
        case Shortcut(51, []): if let selected { onDelete(selected) }
        default: return false
        }
        return true
    }
}

/// The automations of the sidebar. The picked one opens to show its latest run.
struct AutomationList: View {
    @ObservedObject var model: AutomationScreenModel
    @ObservedObject var store: AutomationStore
    let hasCursor: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if store.automations.isEmpty { Text(Labels.noAutomations).foregroundStyle(Color.theme(\.muted)).padding(16) }
                ForEach(store.groups, id: \.name) { group in
                    Text(group.name).font(.mono(11)).foregroundStyle(Color.theme(\.dim)).padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 4)
                    ForEach(group.items) { item in row(item) }
                }
            }
        }
    }

    private func row(_ item: Automation) -> some View {
        let isSelected = model.selected?.id == item.id
        let isRunning = store.running.contains(item.id)
        let accent: KeyPath<Theme, NSColor> = isRunning ? \.green : item.lastRun?.failed == true ? \.red
            : store.unread.contains(item.id) ? \.yellow : \.muted
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle().fill(Color.theme(accent)).frame(width: 7, height: 7)
                Text(item.name).lineLimit(1)
                Spacer(minLength: 4)
                Text(item.lastRun.map { Labels.when($0.started) } ?? Labels.never).font(.mono(11)).foregroundStyle(Color.theme(\.dim))
            }
            Text(isRunning ? Labels.running : item.lastRun?.summary ?? Labels.schedule(item.schedule))
                .font(.mono(11)).foregroundStyle(Color.theme(accent)).lineLimit(isSelected ? 3 : 1)
            if isSelected {
                if let run = item.lastRun {
                    Text(run.detail).font(.mono(11)).foregroundStyle(Color.theme(\.muted)).lineLimit(8).textSelection(.enabled)
                }
                HStack(spacing: 14) {
                    KeyAction(keys: "Enter", title: Labels.openSession) { model.onOpenSession(item) }
                    KeyAction(keys: "R", title: Labels.runNow) { store.run(item.id) }
                    KeyAction(keys: "E", title: Labels.editAutomation) { model.onEdit(item) }
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.theme(isSelected ? \.raised : \.deep))
        .overlay { if isSelected && hasCursor { Rectangle().strokeBorder(Color.theme(\.accent), lineWidth: 1) } }
        .contentShape(Rectangle())
        .onTapGesture { model.select(item.id) }
        .contextMenu {
            Button(Labels.openSession + "  ↩") { model.onOpenSession(item) }
            Button(Labels.runNow + "  R") { store.run(item.id) }
            Button(Labels.editAutomation + "  E") { model.onEdit(item) }
            Divider()
            Button(Labels.delete + "  Delete") { model.onDelete(item) }
        }
        .hoverable()
    }
}
