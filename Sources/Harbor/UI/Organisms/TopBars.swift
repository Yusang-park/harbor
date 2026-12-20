import SwiftUI

@MainActor
protocol SessionActions: AnyObject {
    func renameTab(_ tab: WorkTab)
    func rename(_ sessionID: String)
    func close(_ sessionID: String)
}

struct TopBars: View {
    static let height: CGFloat = 78
    @ObservedObject var store: WorkspaceStore
    unowned let actions: SessionActions

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 10) { Text(Labels.sessions); KeyHint(keys: "⌃1") }
                    .padding(.horizontal, 18)
                    .frame(maxHeight: .infinity)
                    .background(Color.theme(\.background))
                Spacer()
            }
            .padding(.leading, 84)
            .frame(height: 40)
            .background(Color.theme(\.deep))
            HStack(spacing: 0) {
                ForEach(Array(store.tabs.enumerated()), id: \.element.id) { index, tab in
                    TabItem(title: store.title(of: tab), status: store.status(of: tab), number: index + 1,
                            isSelected: tab.id == store.selectedTabID) { store.selectTab(tab.id) }
                        .contextMenu { Button(Labels.renameTab) { actions.renameTab(tab) } }
                }
                Spacer(minLength: 0)
            }
            .frame(height: 37)
            Color.theme(\.line).frame(height: 1)
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.background))
    }
}
