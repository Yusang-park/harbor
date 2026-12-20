import HarborCore
import SwiftUI

struct StatusDot: View {
    let status: SessionStatus

    var body: some View {
        switch status {
        case .working: Circle().trim(from: 0, to: 0.72).stroke(Color.theme(\.green), lineWidth: 2).frame(width: 8, height: 8)
        case .ask: dot(\.yellow)
        case .done: dot(\.green)
        case .idle: dot(\.dim).opacity(0.5)
        }
    }

    private func dot(_ color: KeyPath<Theme, NSColor>) -> some View {
        Circle().fill(Color.theme(color)).frame(width: 8, height: 8)
    }
}
