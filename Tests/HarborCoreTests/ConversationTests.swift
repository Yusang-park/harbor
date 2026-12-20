import XCTest
@testable import HarborCore

final class ConversationTests: XCTestCase {
    private let id = "01a27f29-1f88-71e3-a234-f72d7b705189"

    func testCodexIdComesFromItsOpenRolloutFile() {
        let files = "p45044\nn/dev/ttys001\nn/Users/a/.codex/sessions/2026/12/16/rollout-2026-12-16T23-02-11-\(id).jsonl\n"
        XCTAssertEqual(Conversation.codex(openFiles: files)?.resumeCommand, "codex resume \(id)")
        XCTAssertNil(Conversation.codex(openFiles: "n/dev/null"))
    }

    func testOnlyUUIDsAreAccepted() {
        XCTAssertNil(Conversation(agent: .claude, id: "x; rm -rf ~"))
        XCTAssertEqual(Conversation(agent: .claude, id: id)?.resumeCommand, "claude --resume \(id)")
    }
}
