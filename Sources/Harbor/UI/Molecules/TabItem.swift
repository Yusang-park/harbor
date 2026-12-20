import HarborCore
import SwiftUI

struct TabItem: View {
    let title: String
    let status: SessionStatus
    let number: Int
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                StatusDot(status: status)
                Text(title).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                if number <= 9 { KeyHint(keys: "⌘\(number)") }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: 300, maxHeight: .infinity)
            .background(isSelected ? Color.theme(\.raised) : .clear)
            .overlay(alignment: .trailing) { Color.theme(\.line).frame(width: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.theme(isSelected ? \.text : \.muted))
    }
}
