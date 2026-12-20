import HarborCore
import SwiftUI

struct WaitingItem: View {
    let item: WorkspaceStore.Waiting
    let number: Int
    let isFocused: Bool
    let now: Date
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(alignment: .top, spacing: 10) {
                StatusDot(status: item.status).padding(.top, 5)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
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
            .background(isFocused ? Color.theme(\.raised) : .clear)
            .overlay(alignment: .leading) { Color.theme(\.line).frame(width: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(item.note)
    }
}
