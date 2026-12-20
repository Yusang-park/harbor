import AppKit
import HarborCore

struct TodoItem: Codable, Identifiable, Equatable {
    enum State: String, Codable { case todo, doing }
    let id: String
    var title: String
    var project: String?
    var state: State
    /// "yyyy-MM-dd".
    var due: String?
    var images: [String]
    /// Where the item came from, such as the Linear issue it was moved from.
    var link: String?
    let created: Date

    var dueDate: Date? { due.flatMap(TodoStore.dayFormatter.date) }
}

/// Harbor's own todo list, kept on this Mac.
@MainActor
final class TodoStore: ObservableObject {
    nonisolated static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    @Published private(set) var items: [TodoItem] = []

    private struct Saved: Codable { var items: [TodoItem] }

    func load() {
        if let data = try? Data(contentsOf: Paths.todos) {
            do {
                let saved = try JSONDecoder().decode(Saved.self, from: data)
                items = saved.items
            } catch { NSLog("Harbor could not read todos: \(error)") }
        }
    }

    func item(_ id: String) -> TodoItem? { items.first { $0.id == id } }

    func add(_ title: String, project: String?, due: String?, images: [URL]) {
        items.insert(TodoItem(id: UUID().uuidString, title: title, project: project, state: .todo, due: due, images: images.map(\.path),
                              link: nil, created: Date()), at: 0)
        persist()
    }

    func update(_ item: TodoItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index] = item
        persist()
    }

    func complete(_ id: String) {
        items.removeAll { $0.id == id }
        persist()
    }

    func toggleDoing(_ id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].state = items[index].state == .doing ? .todo : .doing
        persist()
    }

    private func persist() {
        do { try JSONEncoder().encode(Saved(items: items)).write(to: Paths.todos, options: .atomic) }
        catch { NSLog("Harbor could not save todos: \(error)") }
    }
}
