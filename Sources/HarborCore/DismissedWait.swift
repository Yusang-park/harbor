/// What a session showed when the person dismissed it. Saved, so the same reply or question does not wait again
/// after Harbor restarts. Anything new on the screen does.
public struct DismissedWait: Codable, Equatable {
    private let text: String
    private let finishLine: String

    /// Nil when the screen shows nothing to wait for, such as while the agent works.
    public init?(_ reading: ScreenReading) {
        let text = Self.text(of: reading)
        guard !reading.isWorking, !text.isEmpty else { return nil }
        self.text = text
        finishLine = reading.finishLine
    }

    public func covers(_ reading: ScreenReading) -> Bool {
        guard !reading.isWorking, text == Self.text(of: reading) else { return false }
        // A reopened conversation may not print its finish line again. Two different ones are two replies.
        return finishLine.isEmpty || reading.finishLine.isEmpty || finishLine == reading.finishLine
    }

    /// Without spaces, because lines wrap elsewhere when the window changes size.
    private static func text(of reading: ScreenReading) -> String {
        (reading.showsChoice ? reading.choiceText : reading.note).filter { !$0.isWhitespace }
    }
}
