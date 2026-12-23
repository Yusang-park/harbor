import Foundation

/// The phone tabs above a phone's screen.
public enum DeviceTabs {
    /// The tab shown after a phone is turned off: the nearest phone still running, the one to the right first. None when it was the last.
    public static func next<ID: Equatable>(after closed: ID, in tabs: [(id: ID, isRunning: Bool)]) -> ID? {
        guard let index = tabs.firstIndex(where: { $0.id == closed }) else { return tabs.first { $0.isRunning }?.id }
        return tabs.indices.filter { $0 != index && tabs[$0].isRunning }
            .min { (abs($0 - index), $1) < (abs($1 - index), $0) }.map { tabs[$0].id }
    }
}

/// Keeps ⌘W meant for a phone from ending the session beside it: the key held down, or pressed again before the pane is seen to close.
public struct CloseKeyGuard {
    /// How long after the pane has moved on a further ⌘W still belongs to the phone, in seconds.
    static let grace = 1.0
    private var turnedOffAt: TimeInterval?
    public init() {}

    /// `time` is when the phone was gone from the pane.
    public mutating func turnedOff(at time: TimeInterval) { turnedOffAt = time }

    /// `time` is when the key was pressed, not when it is handled: on a busy Mac keys wait in line.
    public func ignores(at time: TimeInterval, isRepeat: Bool) -> Bool {
        isRepeat || turnedOffAt.map { time - $0 < Self.grace } == true
    }
}
