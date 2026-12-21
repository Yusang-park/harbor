import SwiftUI

/// Opens the settings, at the right end of the top row.
struct SettingsButton: View {
    let keys: String?
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                Image(systemName: "gearshape")
                Text(Labels.settings)
                if let keys { KeyHint(keys: keys) }
            }
            .padding(.horizontal, 18)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
        .foregroundStyle(Color.theme(\.muted))
    }
}
