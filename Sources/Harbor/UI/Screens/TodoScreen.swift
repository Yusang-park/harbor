import AppKit
import Combine
import SwiftUI

/// The todo queue of the sidebar: one list in the order to work through, with its keys.
@MainActor
final class TodoBoardModel: ObservableObject, SidebarList {
    @Published var selectedID: String?
    /// Work in progress leads, then the nearest day; undated items keep the order they were added in.
    /// Sorted once per change of the list, not each time a row is drawn.
    @Published private(set) var queue: [TodoItem] = []
    let todos: TodoStore
    var onStart: (TodoItem) -> Void = { _ in }
    var onEdit: (TodoItem) -> Void = { _ in }
    var onAutomate: (TodoItem) -> Void = { _ in }
    private var observer: AnyCancellable?

    init(todos: TodoStore) {
        self.todos = todos
        observer = todos.$items.sink { [weak self] in self?.queue = Self.order($0) }
    }

    private static func order(_ items: [TodoItem]) -> [TodoItem] {
        items.enumerated().map { (offset: $0.offset, item: $0.element, day: $0.element.dueDate ?? .distantFuture) }
            .sorted { a, b in
                if a.item.state != b.item.state { return a.item.state == .doing }
                return a.day != b.day ? a.day < b.day : a.offset < b.offset
            }
            .map(\.item)
    }

    var isAtTop: Bool { selected.map { item in queue.first?.id == item.id } ?? true }
    var selected: TodoItem? { selectedID.flatMap { id in queue.first { $0.id == id } } ?? queue.first }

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
        case Shortcut(0, []): onAutomate(item)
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
        let queue = model.queue, selectedID = model.selected?.id
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if queue.isEmpty { Text(Labels.noTodos).foregroundStyle(Color.theme(\.muted)).padding(16) }
                    ForEach(Array(queue.enumerated()), id: \.element.id) { index, item in
                        row(item, number: index + 1, isSelected: item.id == selectedID).id(item.id)
                    }
                }
            }
            .onChange(of: model.selectedID) { _, id in id.map { proxy.scrollTo($0) } }
        }
    }

    private func row(_ item: TodoItem, number: Int, isSelected: Bool) -> some View {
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
        .contextMenu {
            Button(Labels.editTodo + "  ↩") { model.open(item) }
            Button(Labels.startSession + "  S") { model.onStart(item) }
            Button((item.state == .doing ? Labels.stopDoing : Labels.markDoing) + "  P") { todos.toggleDoing(item.id) }
            Button(Labels.toAutomation + "  A") { model.onAutomate(item) }
            Divider()
            Button(Labels.done + "  Space") { todos.complete(item.id) }
        }
        .hoverable()
    }
}
