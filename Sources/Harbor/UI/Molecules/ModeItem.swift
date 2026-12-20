import SwiftUI

struct ModeItem: View {
    let mode: Mode
    let isSelected: Bool
    let badge: Int
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                Text(mode.title)
                if badge > 0 { Text("\(badge)").font(.mono(11)).foregroundStyle(Color.theme(\.yellow)) }
                KeyHint(keys: mode.keys)
            }
            .padding(.horizontal, 18)
            .frame(maxHeight: .infinity)
            .background(isSelected ? Color.theme(\.background) : .clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
        .foregroundStyle(Color.theme(isSelected ? \.text : \.muted))
    }
}
