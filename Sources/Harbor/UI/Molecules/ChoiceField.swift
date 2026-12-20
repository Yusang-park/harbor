import SwiftUI

/// A labelled value that ← and → change while it has the cursor.
struct ChoiceField: View {
    let title: String
    let value: String
    let isActive: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.mono(11)).foregroundStyle(Color.theme(\.dim))
            HStack(spacing: 6) {
                if isActive { Text("‹").foregroundStyle(Color.theme(\.accent)) }
                Text(value).lineLimit(1)
                if isActive { Text("›").foregroundStyle(Color.theme(\.accent)) }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .border(isActive ? Color.theme(\.accent) : Color.clear)
    }
}
