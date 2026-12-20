import XCTest
@testable import HarborCore

final class HarborCoreTests: XCTestCase {
    func testParsesPaneLinesIncludingSeparatorInTitle() {
        let panes = PaneSnapshot.parse("h-1|~|%3|~|1|~|claude|~|/tmp/a b|~|/dev/ttys001|~|✳ x|~|y\nbroken line\n")
        XCTAssertEqual(panes, [PaneSnapshot(session: "h-1", paneID: "%3", isActive: true, command: "claude",
                                            path: "/tmp/a b", terminal: "/dev/ttys001", title: "✳ x|~|y")])
    }

    func testAgentTitleDetectsSpinnerAndStripsMarks() {
        XCTAssertTrue(AgentTitle.isWorking("⠹ 작업"))
        XCTAssertFalse(AgentTitle.isWorking("✳ 작업"))
        XCTAssertEqual(AgentTitle.clean("⠹ 작업"), "작업")
        XCTAssertEqual(AgentTitle.clean("✳ 작업"), "작업")
        XCTAssertEqual(AgentTitle.clean("zsh"), "zsh")
    }

    func testVoiceTargetIsTheChatVisibleWhenRecordingStarted() {
        var tracker = VoiceTargetTracker<String>()
        tracker.handle(.keyPressed) { "A" }
        tracker.handle(.recordingStarted) { "B" }
        tracker.handle(.keyPressed) { "B" }
        XCTAssertEqual(tracker.target, "A")
        tracker.handle(.cancelled) { "B" }
        XCTAssertNil(tracker.target)
    }

    func testParsesHandyLogLines() {
        let prefix = "[2026-12-20][09:09:27][handy][DEBUG] "
        XCTAssertEqual(HandyLogEvent.parse(prefix + "handy-keys event: binding=transcribe, hotkey=`, state=Pressed"), .keyPressed)
        XCTAssertNil(HandyLogEvent.parse(prefix + "handy-keys event: binding=transcribe, hotkey=`, state=Released"))
        XCTAssertEqual(HandyLogEvent.parse(prefix + "Recording requested for binding transcribe"), .recordingStarted)
    }

    func testShellQuote() {
        XCTAssertEqual(shellQuote("/a b/it's"), "'/a b/it'\\''s'")
    }
}
