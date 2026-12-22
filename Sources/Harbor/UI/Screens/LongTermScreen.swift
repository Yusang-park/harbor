import AppKit
import SwiftUI

@MainActor
final class LongTermModel: ObservableObject, SidebarList {
    @Published var selectedID: String?
    let store: WorkspaceStore
    var onOpen: (String) -> Void = { _ in }

    init(store: WorkspaceStore) { self.store = store }

    var isAtTop: Bool { selected.map { store.longTerm.first == $0 } ?? true }
    var selected: String? { selectedID.flatMap { store.longTerm.contains($0) ? $0 : nil } ?? store.longTerm.first }

    func handle(_ event: NSEvent) -> Bool {
        let list = store.longTerm
        let index = selected.flatMap(list.firstIndex)
        switch Shortcut(event) {
        case Shortcut(126, []): if let index, index > 0 { selectedID = list[index - 1] }
        case Shortcut(125, []): if let index, index + 1 < list.count { selectedID = list[index + 1] }
        case Shortcut(36, []): if let selected { onOpen(selected) }
        default: return false
        }
        return true
    }
}

/// The long-term sessions of the sidebar. A click opens the session over the others.
struct LongTermList: View {
    @ObservedObject var model: LongTermModel
    @ObservedObject var store: WorkspaceStore
    let hasCursor: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if store.longTerm.isEmpty { Text(Labels.noLongTerm).foregroundStyle(Color.theme(\.muted)).padding(16) }
                    ForEach(store.longTerm, id: \.self) { id in row(id, now: context.date) }
                }
            }
        }
    }

    private func row(_ id: String, now: Date) -> some View {
        let session = store.sessions[id]
        let isWorking = store.statuses[id] == .working
        let isSelected = model.selected == id
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Circle().fill(Color.theme(isWorking ? \.green : \.muted)).frame(width: 7, height: 7)
                Text(store.title(of: id)).lineLimit(1)
                Spacer(minLength: 4)
                Text(isWorking ? Labels.now : Labels.ago(session?.lastActive ?? session?.longTermSince, now: now))
                    .font(.mono(11)).foregroundStyle(Color.theme(\.dim))
            }
            HStack(spacing: 10) {
                if let note = store.notes[id] { Text(note).lineLimit(1) }
                if let since = session?.longTermSince { Text(Labels.daysSince(since, now: now)) }
            }
            .font(.mono(11)).foregroundStyle(Color.theme(\.muted))
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.theme(isSelected ? \.raised : \.deep))
        .overlay { if isSelected && hasCursor { Rectangle().strokeBorder(Color.theme(\.accent), lineWidth: 1) } }
        .contentShape(Rectangle())
        .onTapGesture {
            model.selectedID = id
            model.onOpen(id)
        }
        .contextMenu {
            Button(Labels.openSession + "  ↩") { model.onOpen(id) }
            Button(Labels.sendBack + "  ⌘L") { model.store.toggleLongTerm(id) }
        }
        .hoverable()
    }
}
