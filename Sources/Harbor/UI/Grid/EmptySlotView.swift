import SwiftUI

struct EmptySlot: View {
    let onAdd: () -> Void

    var body: some View {
        Button(action: onAdd) {
            VStack(spacing: 10) {
                Text(Labels.emptySlot).font(.mono(14)).foregroundStyle(Color.theme(\.muted))
                Text("⌃Space \(Labels.newSession)").font(.mono(13)).foregroundStyle(Color.theme(\.dim))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
    }
}
