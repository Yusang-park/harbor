import SwiftUI

/// The small title that follows the pointer while a session or a tab is dragged.
struct DragLabel: View {
    let title: String

    var body: some View {
        Text(title).font(.mono(13)).foregroundStyle(Color.theme(\.text))
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(Color.theme(\.raised)).border(Color.theme(\.accent))
    }
}
