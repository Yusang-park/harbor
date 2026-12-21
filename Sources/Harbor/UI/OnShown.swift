import SwiftUI

extension View {
    /// Runs once the window has made the overlay its first responder. Focus set any earlier, in `onAppear`
    /// itself, is taken back by the overlay's host, so a text field would not get the cursor.
    func onShown(perform action: @escaping () -> Void) -> some View {
        onAppear { DispatchQueue.main.async(execute: action) }
    }
}
