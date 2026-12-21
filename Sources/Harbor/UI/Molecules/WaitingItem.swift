import HarborCore
import SwiftUI

struct WaitingItem: View {
    let item: WorkspaceStore.Waiting
    let number: Int
    let isFocused: Bool
    /// The focus keys point at this item: Enter opens it, Delete dismisses it.
    let hasCursor: Bool
    let now: Date
    let onOpen: () -> Void

    private var kind: WaitingKind { WaitingKind(item) }

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(kind.title).font(.mono(11)).foregroundStyle(Color.theme(kind.color)).fixedSize()
                        Text(item.title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        if number <= 9 { KeyHint(keys: "⌥\(number)") }
                    }
                    HStack(spacing: 8) {
                        Text(item.note).lineLimit(1)
                        Text(Labels.elapsed(since: item.since, now: now)).fixedSize()
                    }
                    .font(.mono(12)).foregroundStyle(Color.theme(\.muted))
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: 460, maxHeight: .infinity)
            .background(Color.theme(kind.color).opacity(isFocused ? 0.2 : 0.08))
            .overlay(alignment: .leading) { Color.theme(kind.color).frame(width: 3) }
            .overlay { if hasCursor { Rectangle().strokeBorder(Color.theme(\.accent), lineWidth: 2) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
        .help(item.note)
    }
}
