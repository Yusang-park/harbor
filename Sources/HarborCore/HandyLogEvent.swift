/// The lines of Handy's log that Harbor reacts to.
public enum HandyLogEvent: Equatable {
    /// The dictation key went down. Handy logs this both when a recording starts and when it stops.
    case keyPressed
    /// Handy opened the microphone, so the last key press was a start.
    case recordingStarted
    case cancelled

    public static func parse(_ line: String) -> HandyLogEvent? {
        if line.contains("handy-keys event: binding=transcribe"), line.contains("state=Pressed") { return .keyPressed }
        if line.contains("Recording requested for binding transcribe") { return .recordingStarted }
        if line.contains("Operation cancellation completed") { return .cancelled }
        return nil
    }
}

/// Remembers which chat was on screen when a recording began.
public struct VoiceTargetTracker<Target> {
    private var candidate: Target?
    public private(set) var target: Target?

    public init() {}

    public mutating func handle(_ event: HandyLogEvent, visible: () -> Target?) {
        switch event {
        case .keyPressed: candidate = visible()
        case .recordingStarted: target = candidate
        case .cancelled: target = nil
        }
    }
}
