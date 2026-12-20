import SwiftUI

/// The title of a screen with its keys, in the second top row.
struct HintBar: View {
    let title: String
    let hints: [(keys: String, title: String)]

    var body: some View {
        HStack(spacing: 24) {
            Text(title)
            HStack(spacing: 16) {
                ForEach(hints, id: \.keys) { hint in
                    HStack(spacing: 6) { KeyHint(keys: hint.keys); Text(hint.title).font(.mono(12)).foregroundStyle(Color.theme(\.muted)) }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
    }
}
