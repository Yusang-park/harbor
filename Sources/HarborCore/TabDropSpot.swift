/// Where something dragged over the tab row goes: into a gap between tabs, or into a tab.
public enum TabDropSpot: Equatable, Sendable {
    /// Before the tab at this index; the number of tabs means after the last one.
    case gap(Int)
    case tab(String)

    /// The tab's outer quarters are the gaps beside it; its middle half takes a session into the tab.
    /// Tabs themselves only go into gaps.
    public static func at(_ x: Double, in tabs: [(id: String, minX: Double, maxX: Double)], intoTabs: Bool) -> TabDropSpot {
        for (index, tab) in tabs.enumerated() where x < tab.maxX {
            let share = (x - tab.minX) / max(tab.maxX - tab.minX, 1)
            if intoTabs, share >= 0.25, share <= 0.75 { return .tab(tab.id) }
            return .gap(share < 0.5 ? index : index + 1)
        }
        return .gap(tabs.count)
    }
}
