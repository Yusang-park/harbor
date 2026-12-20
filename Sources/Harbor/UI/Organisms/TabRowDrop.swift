import HarborCore
import SwiftUI
import UniformTypeIdentifiers

/// Frames of the tabs in the tab row, by tab id.
struct TabFrames: PreferenceKey {
    static let space = "tabRow"
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) { value.merge(nextValue()) { $1 } }
}

/// Drops on the tab row: a session goes into a tab or into a new tab in a gap, a tab goes into a gap.
struct TabRowDrop: DropDelegate {
    let spot: (CGPoint) -> TabDropSpot
    let show: (TabDropSpot?) -> Void
    let perform: (String, TabDropSpot) -> Bool

    func dropEntered(info: DropInfo) { show(spot(info.location)) }
    func dropUpdated(info: DropInfo) -> DropProposal? {
        show(spot(info.location))
        return DropProposal(operation: .move)
    }
    func dropExited(info: DropInfo) { show(nil) }

    func performDrop(info: DropInfo) -> Bool {
        let place = spot(info.location)
        show(nil)
        guard let provider = info.itemProviders(for: [.utf8PlainText]).first else { return false }
        _ = provider.loadObject(ofClass: NSString.self) { text, _ in
            guard let text = text as? String else { return }
            DispatchQueue.main.async { _ = perform(text, place) }
        }
        return true
    }
}
