import SwiftUI

/// A line in the middle of the phone pane, said instead of a blank screen: while a phone starts, or why it cannot be shown.
struct DeviceMessage: View {
    let text: String

    var body: some View {
        Text(text).font(.mono(13)).foregroundStyle(Color.theme(\.muted)).multilineTextAlignment(.center)
            .padding(24).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.theme(\.background))
    }
}
