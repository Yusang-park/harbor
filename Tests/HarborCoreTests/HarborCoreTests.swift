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

    func testImageDataIsNoTitle() {
        XCTAssertTrue(AgentTitle.isImageData("Gm=1,q=2;7KqD0mmAnsUeQKj5zI2PscU2+WSIqUm4"))
        XCTAssertTrue(AgentTitle.isImageData("Ga=T,U=1,q=2,f=100,i=108,c=8,r=8,p=1,m=1;iVBORw0KGgo"))
        XCTAssertTrue(AgentTitle.isImageData("Ga=p,U=1,q=2,i=203,c=25,r=7,p=1"))
        XCTAssertFalse(AgentTitle.isImageData("✳ Gm=1 in the title"))
        XCTAssertFalse(AgentTitle.isImageData("Go through the todos; then ship"))
        XCTAssertFalse(AgentTitle.isImageData(""))
    }

    func testShellQuote() {
        XCTAssertEqual(shellQuote("/a b/it's"), "'/a b/it'\\''s'")
    }

    private func reply(_ text: String, finish: String = "✻ Baked for 4s · done 7:12 PM") -> ScreenReading {
        let rule = String(repeating: "─", count: 40)
        return ScreenReading.read("⏺ \(text)\n\n\(finish)\n\n\(rule)\n❯ \n\(rule)\n", title: "✳ task")
    }

    private func permission(_ command: String, cursor: Int = 1) -> ScreenReading {
        let options = ["Yes", "No"].enumerated().map { ($0.offset + 1 == cursor ? "❯ " : "  ") + "\($0.offset + 1). \($0.element)" }
        let rule = String(repeating: "─", count: 40)
        return ScreenReading.read("\(rule)\nBash command\n\n\(command)\n\nDo you want to proceed?\n" + options.joined(separator: "\n"), title: "✳ task")
    }

    func testDismissedReplyStaysDismissedAfterItIsSavedAndLoaded() throws {
        let saved = try JSONEncoder().encode(XCTUnwrap(DismissedWait(reply("Shall I deploy it?"))))
        let dismissed = try JSONDecoder().decode(DismissedWait.self, from: saved)
        XCTAssertTrue(dismissed.covers(reply("Shall I deploy it?")))
        XCTAssertTrue(dismissed.covers(reply("Shall I\ndeploy it?")), "wrapped at another width")
        XCTAssertTrue(dismissed.covers(reply("Shall I deploy it?", finish: "")), "reopened without a finish line")
    }

    func testNewReplyWaitsAfterADismissal() throws {
        let dismissed = try XCTUnwrap(DismissedWait(reply("Shall I deploy it?")))
        XCTAssertFalse(dismissed.covers(reply("Shall I delete it?")))
        XCTAssertFalse(dismissed.covers(reply("Shall I deploy it?", finish: "✻ Baked for 9s · done 7:40 PM")))
    }

    func testDismissedMenuWaitsAgainOnlyForAnotherRequest() throws {
        let dismissed = try XCTUnwrap(DismissedWait(permission("ls")))
        XCTAssertTrue(dismissed.covers(permission("ls", cursor: 2)))
        XCTAssertFalse(dismissed.covers(permission("rm notes.txt")))
    }

    func testNothingToDismissWhileWorking() {
        XCTAssertNil(DismissedWait(ScreenReading.read("⏺ Reading", title: "⠹ task")))
    }

    func testLongTitlesAreCutForDialogs() {
        XCTAssertEqual(ShortTitle.of("Fix login"), "Fix login")
        XCTAssertEqual(ShortTitle.of("Fix\n\nlogin"), "Fix login")
        let cut = ShortTitle.of(String(repeating: "긴 제목 ", count: 200))
        XCTAssertLessThanOrEqual(cut.count, 60)
        XCTAssertTrue(cut.hasSuffix("…"))
        XCTAssertEqual(ShortTitle.of(String(repeating: "a", count: 60)).count, 60)
    }

    func testWaitingPanelGrowsForAFileAndKeepsTheSessionWidth() {
        let alone = PanelWidths(window: 2560, hasSide: false), beside = PanelWidths(window: 2560, hasSide: true)
        XCTAssertEqual(alone.panel, 1200)
        XCTAssertEqual(beside.session, alone.session)
        XCTAssertGreaterThan(beside.panel, alone.panel)
    }

    func testWaitingPanelSharesTheRoomInANarrowWindow() {
        for window in [900.0, 1280, 1512, 1800, 2200] {
            let widths = PanelWidths(window: window, hasSide: true)
            XCTAssertLessThanOrEqual(widths.panel, window - 80)
            XCTAssertGreaterThan(widths.session, widths.side)
            XCTAssertGreaterThan(widths.side, 0)
        }
    }
}
