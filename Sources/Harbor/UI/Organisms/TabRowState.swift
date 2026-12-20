import AppKit
import HarborCore
import SwiftUI

/// What the tab row shows while a session or a tab is dragged, and where its tabs are.
@MainActor
final class TabRowState: ObservableObject {
    /// Where the dragged session or tab would go.
    @Published var spot: TabDropSpot?
    /// The session being dragged, if one is.
    @Published var draggedSession: String?
    /// Tab frames in the top bars, top-left origin, by tab id.
    var frames: [String: CGRect] = [:]
    /// The view the top bars are drawn in.
    weak var view: NSView?

    /// The spot under a point in the window, or nil off the tab row.
    func spot(atWindowPoint point: NSPoint, intoTabs: Bool) -> TabDropSpot? {
        guard let view, let any = frames.values.first else { return nil }
        var local = view.convert(point, from: nil)
        if !view.isFlipped { local.y = view.bounds.height - local.y }
        guard local.y >= any.minY, local.y <= any.maxY else { return nil }
        return spot(atX: local.x, intoTabs: intoTabs)
    }

    func spot(atX x: CGFloat, intoTabs: Bool) -> TabDropSpot {
        TabDropSpot.at(Double(x), in: ordered, intoTabs: intoTabs)
    }

    /// Where the bar marking a gap sits.
    func gapX(_ gap: Int, tabs: [String]) -> CGFloat? {
        guard gap < tabs.count else { return tabs.last.flatMap { frames[$0]?.maxX } }
        return frames[tabs[gap]]?.minX
    }

    private var ordered: [(id: String, minX: Double, maxX: Double)] {
        frames.map { (id: $0.key, minX: Double($0.value.minX), maxX: Double($0.value.maxX)) }.sorted { $0.minX < $1.minX }
    }
}

/// Frames of the tabs, reported to the tab row's state.
struct TabFrames: PreferenceKey {
    static let space = "topBars"
    static let defaultValue: [String: CGRect] = [:]
    static func reduce(value: inout [String: CGRect], nextValue: () -> [String: CGRect]) { value.merge(nextValue()) { $1 } }
}
