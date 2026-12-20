import SwiftUI

/// A key with what it does. It can also be clicked.
struct KeyAction: View {
    let keys: String?
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let keys { KeyCap(keys: keys) }
                Text(title).font(.mono(12)).foregroundStyle(Color.theme(\.muted))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
    }
}
