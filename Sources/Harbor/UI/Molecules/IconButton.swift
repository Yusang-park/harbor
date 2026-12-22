import SwiftUI

/// A square button with only an icon, for the top row. Its name and keys show on hover.
struct IconButton: View {
    let symbol: String
    let help: String
    var isOn = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 40)
                .frame(maxHeight: .infinity)
                .background(isOn ? Color.theme(\.background) : .clear)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
        .foregroundStyle(Color.theme(isOn ? \.text : \.muted))
        .help(help)
    }
}
