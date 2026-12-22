import SwiftUI

struct WaitingBar: View {
    static let height: CGFloat = 60
    @ObservedObject var store: WorkspaceStore
    @ObservedObject var zone: KeyboardZone
    let automations: AutomationStore
    let onOpenAutomations: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { context in
            HStack(spacing: 0) {
                if store.allWaiting.isEmpty {
                    Text(Labels.noneWaiting).foregroundStyle(Color.theme(\.dim)).padding(.horizontal, 20)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(Labels.waiting) \(store.allWaiting.count)").foregroundStyle(Color.theme(\.yellow))
                        Text("⌘J \(Labels.next)").font(.mono(12)).foregroundStyle(Color.theme(\.muted))
                    }
                    .padding(.horizontal, 20)
                    .fixedSize()
                    ForEach(Array(store.allWaiting.enumerated()), id: \.element.id) { index, item in
                        WaitingItem(item: item, number: index + 1, isFocused: item.id == store.focusedID,
                                    hasCursor: zone.place == .waiting(index), now: context.date) { store.openWaiting(item.id) }
                            .contextMenu { Button(Labels.dismiss + "  Delete") { store.dismissWaiting(item.id) } }
                    }
                }
                Spacer(minLength: 0)
                AutomationCell(automations: automations, now: context.date, onOpen: onOpenAutomations)
                    .overlay { if zone.place == .automations { Rectangle().strokeBorder(Color.theme(\.accent), lineWidth: 1) } }
            }
        }
        .frame(height: Self.height - 1)
        .padding(.top, 1)
        .overlay(alignment: .top) { Color.theme(\.line).frame(height: 1) }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.deep))
    }
}
