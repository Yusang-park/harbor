import AppKit
import SwiftUI

/// Selection and keys of the automation screen.
@MainActor
final class AutomationScreenModel: ObservableObject, KeyOverlay {
    @Published var selectedID: String?
    let store: AutomationStore
    var onOpenSession: (Automation) -> Void = { _ in }
    var onEdit: (Automation?) -> Void = { _ in }
    var onDelete: (Automation) -> Void = { _ in }

    init(store: AutomationStore) { self.store = store }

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

struct AutomationScreen: View {
    private static let widths: [CGFloat] = [260, 120, 110]
    @ObservedObject var model: AutomationScreenModel
    @ObservedObject var store: AutomationStore

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ListRow(cells: [Labels.name, Labels.result, Labels.schedule, Labels.lastRun], widths: Self.widths, isHeader: true)
                    if store.automations.isEmpty {
                        Text(Labels.noAutomations).foregroundStyle(Color.theme(\.muted)).padding(20)
                    }
                    ForEach(store.groups, id: \.name) { group in
                        Text(group.name).font(.mono(12)).foregroundStyle(Color.theme(\.dim)).padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 6)
                        ForEach(group.items) { item in row(item) }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            Color.theme(\.line).frame(width: 1)
            detail.frame(width: 560)
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.background))
    }

    private func row(_ item: Automation) -> some View {
        let isRunning = store.running.contains(item.id)
        let result = isRunning ? Labels.running : item.lastRun?.summary ?? Labels.never
        let accent: KeyPath<Theme, NSColor> = isRunning ? \.green : item.lastRun?.failed == true ? \.red
            : store.unread.contains(item.id) ? \.yellow : \.muted
        return ListRow(cells: [item.name, result, Labels.schedule(item.schedule), item.lastRun.map { Labels.when($0.started) } ?? Labels.never],
                       widths: Self.widths, isSelected: model.selected?.id == item.id, accent: accent) { model.select(item.id) }
    }

    @ViewBuilder private var detail: some View {
        if let item = model.selected {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(item.name).font(.mono(16)).fontWeight(.bold)
                    Text(subtitle(item)).font(.mono(12)).foregroundStyle(Color.theme(\.muted))
                    if let run = item.lastRun {
                        Text(run.summary).font(.mono(15)).foregroundStyle(Color.theme(run.failed ? \.red : \.text))
                        Text(run.detail).lineSpacing(4).foregroundStyle(Color.theme(\.muted)).textSelection(.enabled)
                    }
                    HStack(spacing: 20) {
                        KeyAction(keys: "Enter", title: Labels.openSession) { model.onOpenSession(item) }
                        KeyAction(keys: "X", title: Labels.dismiss) { store.markRead(item.id) }
                        KeyAction(keys: "R", title: Labels.runNow) { store.run(item.id) }
                    }
                    if item.runs.count > 1 {
                        Text(Labels.previousRuns).font(.mono(12)).foregroundStyle(Color.theme(\.dim)).padding(.top, 10)
                        ForEach(Array(item.runs.dropFirst().enumerated()), id: \.offset) { _, run in
                            HStack {
                                Text(Labels.when(run.started)).foregroundStyle(Color.theme(\.muted)).frame(width: 120, alignment: .leading)
                                Text(run.summary).lineLimit(1).foregroundStyle(Color.theme(run.failed ? \.red : \.text))
                            }
                            .font(.mono(12))
                        }
                    }
                    Text(item.instruction).font(.mono(12)).foregroundStyle(Color.theme(\.dim)).padding(.top, 10).textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(28)
            }
        } else {
            Color.clear
        }
    }

    private func subtitle(_ item: Automation) -> String {
        var parts = [Labels.schedule(item.schedule), (item.folder as NSString).abbreviatingWithTildeInPath]
        if let run = item.lastRun { parts += [Labels.when(run.started), Labels.duration(run.seconds)] }
        return parts.joined(separator: " · ")
    }
}
