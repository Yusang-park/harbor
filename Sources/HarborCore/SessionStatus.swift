public enum SessionStatus: Equatable {
    case idle
    case working
    /// Finished while the person was looking elsewhere.
    case done
    /// Waits for an answer. Stays until the session moves on.
    case ask

    public var isWaiting: Bool { self == .done || self == .ask }

    public static func next(from previous: SessionStatus, reading: ScreenReading, isFocused: Bool) -> SessionStatus {
        if reading.showsChoice { return .ask }
        if reading.isWorking { return .working }
        switch previous {
        case .working where reading.endsWithQuestion: return .ask
        case .working: return isFocused ? .idle : .done
        case .ask: return reading.endsWithQuestion ? .ask : .idle
        // Only a dismissal takes a finished session off the waiting bar, not a look at it.
        case .done: return .done
        case .idle: return .idle
        }
    }

    /// The most urgent status of a group.
    public static func summary(_ statuses: [SessionStatus]) -> SessionStatus {
        [.ask, .done, .working].first(where: statuses.contains) ?? .idle
    }
}
