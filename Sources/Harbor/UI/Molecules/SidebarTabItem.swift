import SwiftUI

/// One of the three tabs at the top of the sidebar.
struct SidebarTabItem: View {
    let tab: SidebarTab
    let count: Int
    let isSelected: Bool
    /// The focus keys put the cursor on this tab.
    let hasCursor: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 6) {
                Text(tab.title)
                if count > 0 { Text("\(count)").font(.mono(11)).foregroundStyle(Color.theme(\.dim)) }
                KeyHint(keys: tab.keys)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(isSelected ? Color.theme(\.background) : .clear)
            .overlay(alignment: .bottom) { if isSelected { Color.theme(\.accent).frame(height: 2) } }
            .overlay { if hasCursor { Rectangle().strokeBorder(Color.theme(\.accent), lineWidth: 1) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
        .foregroundStyle(Color.theme(isSelected ? \.text : \.muted))
    }
}
