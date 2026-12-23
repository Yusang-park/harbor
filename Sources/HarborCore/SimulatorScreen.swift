import CoreGraphics
import Foundation

/// Which of a simulated phone's screens is shown and touched. A phone that folds has two that are always powered,
/// and the one not in use is black all over.
public enum SimulatorScreen {
    /// The name a screen's touches go by, as Xcode names it: the main types share one, and any other goes by its number.
    public static func touchTarget(id: UInt32, type: UInt) -> UInt32 {
        [1, 2].contains(type) ? 1 : 0x4000_0000 | id
    }

    /// The screen to show: the one shown stays until it goes black while another is lit.
    public static func shown(now: Int, isLit: (Int) -> Bool, count: Int) -> Int {
        guard count > 1, !isLit(now) else { return now }
        return (0..<count).first { $0 != now && isLit($0) } ?? now
    }

    /// Whether anything shows on the screen: a grid of its pixels is looked at, each four bytes with the color in the low three.
    public static func isLit(_ pixels: UnsafeRawPointer, width: Int, height: Int, bytesPerRow: Int, grid: Int = 32) -> Bool {
        let across = max(width / grid, 1), down = max(height / grid, 1)
        for y in stride(from: down / 2, to: height, by: down) {
            for x in stride(from: across / 2, to: width, by: across)
            where pixels.loadUnaligned(fromByteOffset: y * bytesPerRow + x * 4, as: UInt32.self) & 0xFF_FFFF != 0 { return true }
        }
        return false
    }
}

/// The edge of the screen a touch starts at. A phone takes a drag from an edge as a gesture of its own, going home or back,
/// only when it is told so.
public enum TouchEdge: UInt32 {
    case none = 0, left, top, bottom, right

    /// How much of the screen's width or height counts as its edge: a few points of the pane, so the pointer can reach it.
    static let reach = 0.025

    /// `point` is a share of the screen's width and height, from its top left.
    public init(at point: CGPoint) {
        if point.y > 1 - Self.reach { self = .bottom }
        else if point.y < Self.reach { self = .top }
        else if point.x < Self.reach { self = .left }
        else if point.x > 1 - Self.reach { self = .right }
        else { self = .none }
    }
}
