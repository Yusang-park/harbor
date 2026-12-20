import Foundation

/// The agent conversation running in a session. Saved so it can be opened again after a restart of the Mac.
public struct Conversation: Codable, Equatable {
    public enum Agent: String, Codable { case claude, codex }
    public let agent: Agent
    public let id: String

    /// Ids are typed into a shell, so anything that is not a UUID is refused.
    public init?(agent: Agent, id: String) {
        guard UUID(uuidString: id) != nil else { return nil }
        self.agent = agent
        self.id = id
    }

    public var resumeCommand: String {
        switch agent {
        case .claude: "claude --resume \(id)"
        case .codex: "codex resume \(id)"
        }
    }

    /// Codex keeps each conversation in a file named `rollout-<time>-<id>.jsonl`.
    public static func codex(openFiles: String) -> Conversation? {
        let pattern = #"rollout-[0-9T-]+-([0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})\.jsonl"#
        guard let range = openFiles.range(of: pattern, options: .regularExpression) else { return nil }
        return Conversation(agent: .codex, id: String(openFiles[range].dropLast(".jsonl".count).suffix(36)))
    }
}
