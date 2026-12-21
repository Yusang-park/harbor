import HarborCore
import SwiftUI

struct TabItem: View {
    let title: String
    let status: SessionStatus
    let number: Int
    let isSelected: Bool
    let isDropTarget: Bool
    /// The sorting just moved a session into this tab.
    let hasArrival: Bool
    /// The focus keys point at this tab; Enter opens it.
    let hasCursor: Bool
    let onSelect: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            StatusDot(status: status)
            Text(title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            if number <= 9 { KeyHint(keys: "⌘\(number)") }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: 300, maxHeight: .infinity)
        .background(isDropTarget ? Color.theme(\.blue).opacity(0.3) : isSelected ? Color.theme(\.raised) : .clear)
        .overlay(alignment: .trailing) { Color.theme(\.line).frame(width: 1) }
        .overlay { if hasArrival { Rectangle().strokeBorder(Color.theme(\.blue), lineWidth: 2).background(Color.theme(\.blue).opacity(0.15)) } }
        .overlay { if hasCursor { Rectangle().strokeBorder(Color.theme(\.accent), lineWidth: 2) } }
        .animation(.easeOut(duration: 0.3), value: hasArrival)
        .contentShape(Rectangle())
        // A tap gesture rather than a button, so the tab can also be dragged.
        .onTapGesture(perform: onSelect)
        .hoverable()
        .foregroundStyle(Color.theme(isSelected ? \.text : \.muted))
    }
}
