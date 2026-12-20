import Foundation

/// How much of a plan's limit has been used in one time window.
public struct UsageMeter: Equatable {
    public enum Window: Equatable { case fiveHours, week }
    public let window: Window
    public let percent: Int

    public init(window: Window, percent: Int) {
        self.window = window
        self.percent = percent
    }

    /// Reads the text Claude Code prints for `/usage`.
    public static func claude(_ text: String) -> [UsageMeter] {
        let patterns: [(Window, String)] = [(.fiveHours, #"Current session[^:\n]*:\s*(\d+)% used"#),
                                            (.week, #"Current week \(all models\)[^:\n]*:\s*(\d+)% used"#)]
        return patterns.compactMap { window, pattern in
            guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
            let digits = text[range].split(separator: ":").last!.filter(\.isNumber)
            return Int(digits).map { UsageMeter(window: window, percent: $0) }
        }
    }

    /// Reads one rate limit window of Codex's `account/rateLimits/read` answer.
    public static func codex(usedPercent: Double, windowMinutes: Int) -> UsageMeter {
        UsageMeter(window: windowMinutes <= 300 ? .fiveHours : .week, percent: Int(usedPercent.rounded()))
    }
}
