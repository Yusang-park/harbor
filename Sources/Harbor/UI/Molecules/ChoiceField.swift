import SwiftUI

/// A labelled value that ← and → change while it has the cursor. Clicking ‹ or › changes it too,
/// and clicking the value moves to the next one. Without `onStep` it only shows its value.
struct ChoiceField: View {
    let title: String
    let value: String
    let isActive: Bool
    var onStep: ((Int) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.mono(11)).foregroundStyle(Color.theme(\.dim))
            if let onStep {
                HStack(spacing: 6) {
                    arrow("‹") { onStep(-1) }
                    Text(value).lineLimit(1)
                        .contentShape(Rectangle())
                        .onTapGesture { onStep(1) }
                        .hoverable()
                    arrow("›") { onStep(1) }
                }
            } else {
                Text(value).lineLimit(1)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .border(isActive ? Color.theme(\.accent) : Color.clear)
    }

    private func arrow(_ symbol: String, action: @escaping () -> Void) -> some View {
        Text(symbol)
            .foregroundStyle(isActive ? Color.theme(\.accent) : Color.theme(\.dim))
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .hoverable()
    }
}
