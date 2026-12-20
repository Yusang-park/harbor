import Foundation

/// Two clicks count as a double-click only when they come quickly, whatever the Mac's own setting allows.
struct DoubleClick {
    static let interval: TimeInterval = 0.3
    private var last: TimeInterval?

    /// Call on every click; returns true for the second of two quick ones.
    mutating func register(at time: TimeInterval) -> Bool {
        defer { last = time }
        guard let last, time - last <= Self.interval else { return false }
        self.last = nil
        return true
    }
}
