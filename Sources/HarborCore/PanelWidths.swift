/// The widths in the panel of a waiting session. With a file beside the session the panel grows, so the session
/// keeps its width; in a window too narrow for that the two share the room. They never overlap.
public struct PanelWidths: Equatable {
    static let widestSession = 1200.0
    static let margin = 40.0
    static let sideShare = 0.45

    public let session: Double
    public let side: Double
    public var panel: Double { session + side }

    public init(window: Double, hasSide: Bool) {
        let room = max(0, window - Self.margin * 2)
        let alone = min(Self.widestSession, room)
        guard hasSide else {
            session = alone
            side = 0
            return
        }
        let total = min((alone / (1 - Self.sideShare)).rounded(), room)
        side = (total * Self.sideShare).rounded()
        session = total - side
    }
}
