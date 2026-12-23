import CoreGraphics
import Foundation

/// Turns scrolling over a phone's screen into a finger's drag, since a phone takes nothing but touches.
/// Points are shares of the screen's width and height, from its top left.
public struct WheelDrag {
    public enum Step: Equatable { case press(CGPoint), move(CGPoint), release(CGPoint) }

    /// The finger stays clear of the edges, where a drag means something else: the home gesture, going back, the notifications.
    static let room = 0.06...0.94
    /// How far the content must be scrolled before the finger comes down: a phone takes a shorter drag for a tap.
    static let start = CGSize(width: 0.03, height: 0.015)
    private var finger: CGPoint?
    /// What was scrolled before the finger came down.
    private var rest = CGSize.zero
    public init() {}
    public var isPressed: Bool { finger != nil }

    /// The finger comes down under the pointer and moves with the content. At an edge it lifts and comes down again under the pointer.
    public mutating func scroll(by delta: CGSize, at pointer: CGPoint) -> [Step] {
        guard delta != .zero else { return [] }
        var steps: [Step] = [], delta = delta
        let start = Self.clamp(pointer)
        if finger == nil {
            rest = CGSize(width: rest.width + delta.width, height: rest.height + delta.height)
            guard abs(rest.width) >= Self.start.width || abs(rest.height) >= Self.start.height else { return [] }
            delta = rest
            rest = .zero
        }
        if let finger, Self.clamp(finger.moved(by: delta)) != finger.moved(by: delta) {
            steps.append(.release(finger))
            self.finger = nil
        }
        if finger == nil { steps.append(.press(start)) }
        let next = Self.clamp((finger ?? start).moved(by: delta))
        steps.append(.move(next))
        finger = next
        return steps
    }

    /// The scroll is over: the finger lifts, and the phone carries on by itself.
    public mutating func end() -> [Step] {
        defer {
            finger = nil
            rest = .zero
        }
        return finger.map { [.release($0)] } ?? []
    }

    private static func clamp(_ point: CGPoint) -> CGPoint {
        CGPoint(x: min(max(point.x, room.lowerBound), room.upperBound), y: min(max(point.y, room.lowerBound), room.upperBound))
    }
}

/// Touches waiting for their turn: a phone drops a move that comes within a frame of the touch before it.
public struct TouchQueue {
    private var steps: [WheelDrag.Step] = []
    /// Where the finger was last sent.
    private var finger = CGPoint.zero
    /// Whether the finger slides to where it is going and slows down on the way. A wheel turns in jumps, and after a jump
    /// a phone carries on for screens, however long the finger rests before it lifts.
    public var glides = false
    /// The part of the way covered by each move of a glide, and how near its end the finger is simply there. With half the way,
    /// the last move is no longer than the one before it.
    static let glide = 0.5
    static let near = 0.003
    public init() {}

    /// A move that has not been sent yet gives way to the newer one.
    public mutating func add(_ new: [WheelDrag.Step]) {
        for step in new {
            if case .move = step, case .move = steps.last { steps.removeLast() }
            steps.append(step)
        }
    }

    public mutating func next() -> WheelDrag.Step? {
        guard let step = steps.first else { return nil }
        switch step {
        case .move(let end) where glides && max(abs(end.x - finger.x), abs(end.y - finger.y)) > Self.near:
            finger = finger.moved(by: CGSize(width: (end.x - finger.x) * Self.glide, height: (end.y - finger.y) * Self.glide))
            return .move(finger)
        case .press(let point), .move(let point), .release(let point): finger = point
        }
        return steps.removeFirst()
    }
}

private extension CGPoint {
    func moved(by delta: CGSize) -> CGPoint { CGPoint(x: x + delta.width, y: y + delta.height) }
}
