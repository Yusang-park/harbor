import XCTest
@testable import HarborCore

final class ScreenReadingTests: XCTestCase {
    private let rule = String(repeating: "─", count: 40)

    private func claude(_ reply: String, footer: String = "⏵⏵ auto mode on") -> String {
        "\(reply)\n\n✻ Crunched for 5m 12s · done 6:06 PM\n\n※ recap: something else.\n\(rule)\n❯ \n\(rule)\n  \(footer)\n"
    }

    func testQuestionAtTheEndOfAReply() {
        let reading = ScreenReading.read(claude("⏺ 정리했습니다.\n\n  이 두 가지도 이어서\n  처리할까요?"), title: "✳ 작업")
        XCTAssertTrue(reading.endsWithQuestion)
        XCTAssertEqual(reading.note, "이 두 가지도 이어서 처리할까요?")
    }

    func testFinishedReplyKeepsItsLastSentence() {
        let reading = ScreenReading.read(claude("⏺ 첫 문장입니다. 배포까지 끝났습니다."), title: "✳ 작업")
        XCTAssertFalse(reading.endsWithQuestion)
        XCTAssertEqual(reading.note, "배포까지 끝났습니다.")
        XCTAssertEqual(reading.finishLine, "✻ Crunched for 5m 12s · done 6:06 PM")
    }

    func testCodexReplyIsReadAboveItsTimeLine() {
        let reading = ScreenReading.read("› Check it\n\n• 확인했습니다. 이어서 할까요?\n  └ Tip: Use ^x p to open presets.\n\n  Worked for 2s • 7:13 PM\n\n› Ask Codex to do anything\n\n  Context 99% left", title: "x")
        XCTAssertEqual(reading.note, "이어서 할까요?")
        XCTAssertTrue(reading.endsWithQuestion)
    }

    func testCodexTitleLosesItsFolder() {
        XCTAssertEqual(AgentTitle.withoutFolder("Fix login | app", path: "/a/app"), "Fix login")
        XCTAssertEqual(AgentTitle.withoutFolder("Fix login | app", path: "/a/web"), "Fix login | app")
    }

    func testWorkingFromFooterOrTitle() {
        XCTAssertTrue(ScreenReading.read(claude("⏺ 보는 중", footer: "auto mode on · esc to interrupt"), title: "").isWorking)
        XCTAssertTrue(ScreenReading.read("", title: "⠹ 작업").isWorking)
    }

    func testPermissionMenuIsAChoice() {
        let reading = ScreenReading.read("Bash command\n git rm a\n\nDo you want to proceed?\n❯ 1. Yes\n  2. No\n\nEsc to cancel", title: "✳ 작업")
        XCTAssertTrue(reading.showsChoice)
        XCTAssertEqual(reading.note, "Do you want to proceed?")
    }

    func testSentMessageThatStartsWithANumberIsNoChoice() {
        let screen = "❯ 1. 모달 키보드가 안 됨\n  2. 닫을 때 깜빡임\n\n⏺ 확인하겠습니다.\n\n✻ Thinking…\n\(rule)\n❯ \n\(rule)\n  ⏵⏵ auto mode on"
        XCTAssertFalse(ScreenReading.read(screen, title: "✳ 작업").showsChoice)
        let codex = "› 1. Fix the modal\n  2. Fix the flicker\n\n• Looking.\n\n› Ask Codex to do anything"
        XCTAssertFalse(ScreenReading.read(codex, title: "x").showsChoice)
    }

    func testMenuBelowANumberedMessageIsAChoice() {
        let screen = "❯ 1. 모달 고쳐 줘\n\n⏺ Bash(git push)\n\nDo you want to proceed?\n❯ 1. Yes\n  2. No\n\nEsc to cancel"
        let reading = ScreenReading.read(screen, title: "✳ 작업")
        XCTAssertTrue(reading.showsChoice)
        XCTAssertEqual(reading.note, "Do you want to proceed?")
    }

    func testTrustScreenIsAChoice() {
        XCTAssertTrue(ScreenReading.read("Trust this folder?\n ❯ No, exit\n   Yes\n enter to confirm · esc to cancel", title: "").showsChoice)
    }

    func testAgentProcessNames() {
        XCTAssertTrue(ScreenReading.isAgent(command: "2.1.353", title: ""))
        XCTAssertTrue(ScreenReading.isAgent(command: "codex", title: ""))
        XCTAssertFalse(ScreenReading.isAgent(command: "zsh", title: "host.local"))
    }

    func testStatusTransitions() {
        var working = ScreenReading(); working.isWorking = true
        var question = ScreenReading(); question.endsWithQuestion = true
        let finished = ScreenReading()
        XCTAssertEqual(SessionStatus.next(from: .working, reading: finished, isFocused: false), .done)
        XCTAssertEqual(SessionStatus.next(from: .working, reading: finished, isFocused: true), .idle)
        XCTAssertEqual(SessionStatus.next(from: .done, reading: finished, isFocused: true), .done)
        XCTAssertEqual(SessionStatus.next(from: .working, reading: question, isFocused: true), .ask)
        XCTAssertEqual(SessionStatus.next(from: .ask, reading: question, isFocused: true), .ask)
        XCTAssertEqual(SessionStatus.next(from: .ask, reading: working, isFocused: false), .working)
        XCTAssertEqual(SessionStatus.next(from: .idle, reading: question, isFocused: false), .idle)
    }

    /// While the next message is typed, the hint under the box no longer says "esc to interrupt".
    func testSpinnerMeansWorkingWhileTheNextMessageIsTyped() {
        let screen = "  처음부터 포함할까요?\n\n✻ Churned for 1m 7s · done 6:37 AM\n\n❯ 포함해서 구현해\n\n⏺ 구현하겠습니다.\n\n"
            + "✶ Noodling… (1m 35s · ↓ 8.2k tokens · thinking)\n  ⎿  Tip: shift+enter to add a line\n\n\(rule)\n❯ 그리고, 하나더.\n\(rule)\n\n  ⏵⏵ auto mode on (shift+tab to cycle)\n"
        let reading = ScreenReading.read(screen, title: "✳ 링크")
        XCTAssertTrue(reading.isWorking)
        XCTAssertFalse(reading.endsWithQuestion)
    }
}
