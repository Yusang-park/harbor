import AppKit
import SwiftUI

/// Columns, selection and keys of the todo board.
@MainActor
final class TodoBoardModel: ObservableObject, KeyOverlay {
    struct Column: Identifiable { let name: String; let items: [TodoItem]; var id: String { name } }
    struct Planned: Identifiable { let id: String; let date: Date; let time: String; let title: String }

    @Published var selectedID: String?
    let todos: TodoStore
    let automations: AutomationStore
    var onStart: (TodoItem) -> Void = { _ in }
    var onEdit: (TodoItem) -> Void = { _ in }

    init(todos: TodoStore, automations: AutomationStore) {
        self.todos = todos
        self.automations = automations
    }

    /// One column per project, the busiest first. Work in progress leads, then dated items.
    var columns: [Column] {
        Dictionary(grouping: todos.items) { $0.project ?? Labels.noProject }
            .map { Column(name: $0.key, items: $0.value.sorted {
                $0.state != $1.state ? $0.state == .doing : ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture)
            }) }
            .sorted { $0.items.count != $1.items.count ? $0.items.count > $1.items.count : $0.name < $1.name }
    }

    /// Only things with a date: dated issues and automation runs in the coming week.
    var planned: [Planned] {
        let now = Date(), week = now.addingTimeInterval(7 * 24 * 3600)
        let issues = todos.items.compactMap { item in item.dueDate.map { Planned(id: item.id, date: $0, time: Labels.allDay, title: item.title) } }
        let runs = automations.automations.map { ($0, $0.nextRun(after: now)) }.filter { $0.1 < week }
            .map { Planned(id: $0.0.id, date: $0.1, time: Labels.clock($0.1), title: $0.0.name) }
        return (issues + runs).sorted { $0.date < $1.date }
    }

    var selected: TodoItem? {
        let all = columns.flatMap(\.items)
        return selectedID.flatMap { id in all.first { $0.id == id } } ?? all.first
    }

    func handle(_ event: NSEvent) -> Bool {
        let columns = columns
        guard let item = selected,
              let column = columns.firstIndex(where: { $0.items.contains(item) }),
              let row = columns[column].items.firstIndex(of: item) else {
            return false
        }
        switch Shortcut(event) {
        case Shortcut(126, []): if row > 0 { selectedID = columns[column].items[row - 1].id }
        case Shortcut(125, []): if row + 1 < columns[column].items.count { selectedID = columns[column].items[row + 1].id }
        case Shortcut(123, []): if column > 0 { selectedID = columns[column - 1].items[min(row, columns[column - 1].items.count - 1)].id }
        case Shortcut(124, []): if column + 1 < columns.count { selectedID = columns[column + 1].items[min(row, columns[column + 1].items.count - 1)].id }
        case Shortcut(49, []): complete(item, in: columns[column], at: row)
        case Shortcut(36, []): onEdit(item)
        case Shortcut(35, []): todos.toggleDoing(item.id)
        case Shortcut(1, []): onStart(item)
        default: return false
        }
        return true
    }

    private func complete(_ item: TodoItem, in column: Column, at row: Int) {
        let rest = column.items.filter { $0 != item }
        selectedID = rest.isEmpty ? nil : rest[min(row, rest.count - 1)].id
        todos.complete(item.id)
    }
}

struct TodoScreen: View {
    @ObservedObject var model: TodoBoardModel
    @ObservedObject var todos: TodoStore

    var body: some View {
        let columns = model.columns, planned = model.planned
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    if columns.isEmpty { Text(Labels.noTodos).foregroundStyle(Color.theme(\.muted)).padding(20) }
                    ForEach(columns) { column in
                        board(column).frame(width: 300)
                        Color.theme(\.line).frame(width: 1)
                    }
                    if !planned.isEmpty { schedule(planned).frame(width: 320) }
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.background))
    }

    private func heading(_ title: String, _ count: Int) -> some View {
        HStack { Text(title).fontWeight(.bold); Text("\(count)").foregroundStyle(Color.theme(\.dim)); Spacer() }
            .padding(.horizontal, 16).frame(height: 44)
    }

    private func board(_ column: TodoBoardModel.Column) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                heading(column.name, column.items.count)
                ForEach(column.items) { item in card(item).padding(.horizontal, 12) }
            }
            .padding(.bottom, 16)
        }
    }

    private func card(_ item: TodoItem) -> some View {
        let isSelected = model.selected?.id == item.id
        return VStack(alignment: .leading, spacing: 8) {
            Text(item.title).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if let link = item.link { Text(link).foregroundStyle(Color.theme(\.dim)) }
                if item.state == .doing { Text(Labels.doing).foregroundStyle(Color.theme(\.green)) }
                if let due = item.dueDate { Text(Labels.shortDay(due)).foregroundStyle(Color.theme(due < Date() ? \.red : \.yellow)) }
                if !item.images.isEmpty { Image(systemName: "photo").foregroundStyle(Color.theme(\.dim)) }
            }
            .font(.mono(11))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.theme(isSelected ? \.raised : \.deep))
        .border(isSelected ? Color.theme(\.accent) : Color.theme(\.line))
        .contentShape(Rectangle())
        .onTapGesture { model.selectedID = item.id }
    }

    private func schedule(_ planned: [TodoBoardModel.Planned]) -> some View {
        let days = Dictionary(grouping: planned) { Calendar.current.startOfDay(for: $0.date) }.sorted { $0.key < $1.key }
        return ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                heading(Labels.scheduled, planned.count)
                ForEach(days, id: \.key) { day, entries in
                    Text(Labels.day(day)).font(.mono(12)).foregroundStyle(Color.theme(day < Calendar.current.startOfDay(for: Date()) ? \.red : \.muted))
                        .padding(.horizontal, 16).padding(.top, 10)
                    ForEach(entries) { entry in
                        HStack(spacing: 12) {
                            Text(entry.time).foregroundStyle(Color.theme(\.dim)).lineLimit(1).frame(width: 64, alignment: .leading)
                            Text(entry.title).lineLimit(1)
                        }
                        .font(.mono(12)).padding(.horizontal, 16)
                    }
                }
            }
        }
    }
}
