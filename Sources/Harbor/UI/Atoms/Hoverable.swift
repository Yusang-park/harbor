import AppKit
import SwiftUI

/// Anything that can be clicked: a pointing hand and a light wash while the pointer is over it.
struct Hoverable: ViewModifier {
    @State private var isHovering = false

    func body(content: Content) -> some View {
        content
            .overlay(Color.theme(\.text).opacity(isHovering ? 0.06 : 0).allowsHitTesting(false))
            .onHover { inside in
                guard inside != isHovering else { return }
                isHovering = inside
                if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
            }
            .onDisappear {
                if isHovering { NSCursor.pop() }
                isHovering = false
            }
    }
}

extension View {
    func hoverable() -> some View { modifier(Hoverable()) }
}
