import AppKit
import SwiftUI

@MainActor
final class LongTermModel: ObservableObject, KeyOverlay {
    @Published var selectedID: String?
    let store: WorkspaceStore
    var onOpen: (String) -> Void = { _ in }

    init(store: WorkspaceStore) { self.store = store }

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

struct LongTermScreen: View {
    private static let widths: [CGFloat] = [420, 90, 110]
    @ObservedObject var model: LongTermModel
    @ObservedObject var store: WorkspaceStore

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            ScrollView {
                VStack(spacing: 0) {
                    ListRow(cells: [Labels.name, Labels.state, Labels.period, Labels.lastActivity], widths: Self.widths, isHeader: true)
                    if store.longTerm.isEmpty {
                        Text(Labels.noLongTerm).foregroundStyle(Color.theme(\.muted)).padding(20).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(store.longTerm, id: \.self) { id in
                        let session = store.sessions[id]
                        let isWorking = store.statuses[id] == .working
                        ListRow(cells: [store.title(of: id), store.notes[id] ?? "", session?.longTermSince.map { Labels.daysSince($0, now: context.date) } ?? "",
                                        isWorking ? Labels.now : Labels.ago(session?.lastActive ?? session?.longTermSince, now: context.date)],
                                widths: Self.widths, isSelected: model.selected == id, accent: isWorking ? \.green : \.muted) {
                            model.selectedID = id
                            model.onOpen(id)
                        }
                    }
                }
            }
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.background))
    }
}
