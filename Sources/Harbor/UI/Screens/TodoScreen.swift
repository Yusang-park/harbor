import AppKit
import SwiftUI

/// The todo queue of the sidebar: one list in the order to work through, with its keys.
@MainActor
final class TodoBoardModel: ObservableObject, KeyOverlay {
    @Published var selectedID: String?
    let todos: TodoStore
    var onStart: (TodoItem) -> Void = { _ in }
    var onEdit: (TodoItem) -> Void = { _ in }

    init(todos: TodoStore) { self.todos = todos }

    /// Work in progress leads, then the nearest day; undated items keep the order they were added in.
    var queue: [TodoItem] {
        todos.items.enumerated().sorted { a, b in
            if a.element.state != b.element.state { return a.element.state == .doing }
            let left = a.element.dueDate ?? .distantFuture, right = b.element.dueDate ?? .distantFuture
            return left != right ? left < right : a.offset < b.offset
        }
        .map(\.element)
    }

    var selected: TodoItem? {
        let queue = queue
        return selectedID.flatMap { id in queue.first { $0.id == id } } ?? queue.first
    }

    /// A click picks the item and opens it to change.
    func open(_ item: TodoItem) {
        selectedID = item.id
        onEdit(item)
    }

    func handle(_ event: NSEvent) -> Bool {
        let queue = queue
        guard let item = selected, let row = queue.firstIndex(of: item) else { return false }
        switch Shortcut(event) {
        case Shortcut(126, []): if row > 0 { selectedID = queue[row - 1].id }
        case Shortcut(125, []): if row + 1 < queue.count { selectedID = queue[row + 1].id }
        case Shortcut(49, []):
            let rest = queue.filter { $0 != item }
            selectedID = rest.isEmpty ? nil : rest[min(row, rest.count - 1)].id
            todos.complete(item.id)
        case Shortcut(36, []): onEdit(item)
        case Shortcut(35, []): todos.toggleDoing(item.id)
        case Shortcut(1, []): onStart(item)
        default: return false
        }
        return true
    }
}

struct TodoQueue: View {
    @ObservedObject var model: TodoBoardModel
    @ObservedObject var todos: TodoStore
    let hasCursor: Bool

    var body: some View {
        let queue = model.queue
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if queue.isEmpty { Text(Labels.noTodos).foregroundStyle(Color.theme(\.muted)).padding(16) }
                    ForEach(Array(queue.enumerated()), id: \.element.id) { index, item in
                        row(item, number: index + 1).id(item.id)
                    }
                }
            }
            .onChange(of: model.selectedID) { _, id in id.map { proxy.scrollTo($0) } }
        }
    }

    private func row(_ item: TodoItem, number: Int) -> some View {
        let isSelected = model.selected?.id == item.id
        let isFirst = number == 1
        return HStack(alignment: .top, spacing: 10) {
            Text("\(number)").foregroundStyle(Color.theme(\.dim)).frame(width: 18, alignment: .trailing)
            VStack(alignment: .leading, spacing: 6) {
                if isFirst { Text(Labels.upNext).font(.mono(11)).fontWeight(.bold).foregroundStyle(Color.theme(\.accent)) }
                Text(item.title).font(.mono(isFirst ? 14 : 13)).lineLimit(isFirst ? 4 : 2).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    if let project = item.project { Text(project).foregroundStyle(Color.theme(\.dim)) }
                    if item.state == .doing { Text(Labels.doing).foregroundStyle(Color.theme(\.green)) }
                    if let due = item.dueDate { Text(Labels.shortDay(due)).foregroundStyle(Color.theme(due < Date() ? \.red : \.yellow)) }
                    if !item.images.isEmpty { Image(systemName: "photo").foregroundStyle(Color.theme(\.dim)) }
                }
                .font(.mono(11))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, isFirst ? 14 : 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.theme(isSelected ? \.raised : isFirst ? \.background : \.deep))
        .overlay { if isSelected && hasCursor { Rectangle().strokeBorder(Color.theme(\.accent), lineWidth: 1) } }
        .contentShape(Rectangle())
        .onTapGesture { model.open(item) }
        .hoverable()
    }
}
