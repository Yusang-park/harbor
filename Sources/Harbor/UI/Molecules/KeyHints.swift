import SwiftUI

/// Keys and what they do, two to a line, for a narrow column.
struct KeyHints: View {
    let hints: [(keys: String, title: String)]

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 6) {
            ForEach(hints, id: \.keys) { hint in
                HStack(spacing: 6) {
                    KeyHint(keys: hint.keys)
                    Text(hint.title).font(.mono(11)).foregroundStyle(Color.theme(\.muted)).lineLimit(1)
                }
            }
        }
    }
}
