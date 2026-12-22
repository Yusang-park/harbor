import XCTest
@testable import HarborCore

final class UsageAndScheduleTests: XCTestCase {
    func testReadsClaudeUsage() {
        let text = """
        Current session: 12% used · resets 3pm
        Current week (all models): 31% used · day 5 of 7 · resets Dec 23 at 7am (Asia/Seoul)
        Current week (Fable): 0% used · resets Dec 23
        """
        XCTAssertEqual(UsageMeter.claude(text), [UsageMeter(window: .fiveHours, percent: 12), UsageMeter(window: .week, percent: 31)])
    }

    func testReadsClaudeUsageWithoutSession() {
        XCTAssertEqual(UsageMeter.claude("Current week (all models): 7% used"), [UsageMeter(window: .week, percent: 7)])
    }

    func testCodexWindow() {
        XCTAssertEqual(UsageMeter.codex(usedPercent: 29.6, windowMinutes: 10080), UsageMeter(window: .week, percent: 30))
        XCTAssertEqual(UsageMeter.codex(usedPercent: 3, windowMinutes: 300).window, .fiveHours)
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private func date(_ text: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = calendar.timeZone
        formatter.formatOptions = [.withFullDate, .withTime, .withColonSeparatorInTime, .withDashSeparatorInDate]
        return formatter.date(from: text)!
    }

    func testNextDailyRun() {
        let schedule = Schedule(hour: 9, minute: 0)
        XCTAssertEqual(schedule.next(after: date("2026-12-20T08:00:00"), calendar: calendar), date("2026-12-20T09:00:00"))
        XCTAssertEqual(schedule.next(after: date("2026-12-20T09:00:00"), calendar: calendar), date("2026-12-21T09:00:00"))
    }

    func testNextWeeklyRun() {
        // 2026-12-20 is a Sunday; 2 is Monday.
        let schedule = Schedule(hour: 8, minute: 30, weekdays: [2])
        XCTAssertEqual(schedule.next(after: date("2026-12-20T10:00:00"), calendar: calendar), date("2026-12-21T08:30:00"))
    }

    func testMissedRunIsDueOnce() {
        let schedule = Schedule(hour: 9, minute: 0)
        let created = date("2026-12-19T12:00:00")
        XCTAssertTrue(schedule.isDue(lastRun: nil, created: created, now: date("2026-12-20T11:00:00"), calendar: calendar))
        XCTAssertFalse(schedule.isDue(lastRun: date("2026-12-20T11:00:00"), created: created, now: date("2026-12-20T12:00:00"), calendar: calendar))
    }

    func testRunsOnceOnItsDay() {
        let schedule = Schedule(hour: 9, minute: 0, day: "2026-12-24")
        let created = date("2026-12-20T12:00:00")
        XCTAssertEqual(schedule.next(after: created, calendar: calendar), date("2026-12-24T09:00:00"))
        XCTAssertEqual(schedule.next(after: date("2026-12-24T10:00:00"), calendar: calendar), .distantFuture)
        XCTAssertFalse(schedule.isDue(lastRun: nil, created: created, now: date("2026-12-24T08:59:00"), calendar: calendar))
        XCTAssertTrue(schedule.isDue(lastRun: nil, created: created, now: date("2026-12-24T09:00:00"), calendar: calendar))
        XCTAssertFalse(schedule.isDue(lastRun: date("2026-12-24T09:00:00"), created: created, now: date("2026-12-25T09:00:00"), calendar: calendar))
        XCTAssertEqual(schedule.time(on: date("2026-12-24T00:00:00"), calendar: calendar), date("2026-12-24T09:00:00"))
        XCTAssertNil(schedule.time(on: date("2026-12-25T00:00:00"), calendar: calendar))
    }

    func testOldSchedulesWithoutADayStillRead() throws {
        let schedule = try JSONDecoder().decode(Schedule.self, from: Data(#"{"hour":9,"minute":0,"weekdays":[]}"#.utf8))
        XCTAssertFalse(schedule.isOnce)
    }

    func testReadsTime() {
        XCTAssertTrue(Schedule.time("9:05")! == (9, 5))
        XCTAssertNil(Schedule.time("25:00"))
    }

    func testFileLinks() {
        XCTAssertEqual(FileLink.candidates("src/app.ts:12:4", folder: "/repo"), ["/repo/src/app.ts"])
        XCTAssertEqual(FileLink.candidates("'~/Desktop/a.png'", folder: "/repo", home: "/Users/me"), ["/Users/me/Desktop/a.png"])
        XCTAssertEqual(FileLink.candidates("/tmp/x.png.", folder: "/repo"), ["/tmp/x.png"])
        XCTAssertEqual(FileLink.candidates("README.md", folder: "/repo"), ["/repo/README.md"])
        XCTAssertEqual(FileLink.candidates("https://a.com/b", folder: "/repo"), [])
        XCTAssertEqual(FileLink.candidates("hello", folder: "/repo"), [])
    }

    func testCutTextIsReadWholeFromTheRecord() {
        let record = #"{"text":"그 세션에 붙여 넣어 주십시오.\n\n/private/tmp/scratchpad/eval-notes.md\n"}"#
        XCTAssertEqual(CutText.complete("/private/tmp/scratchpad/eval…", in: record), "/private/tmp/scratchpad/eval-notes.md")
        XCTAssertNil(CutText.complete("/private/tmp/scratchpad/eval", in: record))
        XCTAssertNil(CutText.complete("/nowhere/at/all…", in: record))
    }

    func testAFullPathIsCopiedEvenWhenItsFileIsGone() {
        XCTAssertEqual(FileLink.absolutePath("`/private/tmp/gone/note.md`"), "/private/tmp/gone/note.md")
        XCTAssertEqual(FileLink.absolutePath("~/Desktop/a.png."), "~/Desktop/a.png")
        XCTAssertNil(FileLink.absolutePath("src/app.ts"))
        XCTAssertNil(FileLink.absolutePath("/usr"))
    }

    func testLiveTypingErasesOnlyWhatChanged() {
        XCTAssertTrue(LiveTyping.edit(from: "", to: "안녕") == (0, "안녕"))
        XCTAssertTrue(LiveTyping.edit(from: "안녕하세", to: "안녕하세요 오늘") == (0, "요 오늘"))
        XCTAssertTrue(LiveTyping.edit(from: "회의는 세시", to: "회의는 세 시에") == (1, " 시에"))
        XCTAssertTrue(LiveTyping.edit(from: "abc", to: "") == (3, ""))
    }

    func testWebLinks() {
        XCTAssertEqual(WebLink.url("localhost:3000")?.absoluteString, "http://localhost:3000")
        XCTAssertEqual(WebLink.url("(https://fromband.com/a).")?.absoluteString, "https://fromband.com/a")
        XCTAssertNil(WebLink.url("src/app.ts"))
        XCTAssertNil(WebLink.url("http://"))
        XCTAssertEqual(WebLink.url("app.brainl.mumuikseon.com을")?.absoluteString, "https://app.brainl.mumuikseon.com")
        XCTAssertEqual(WebLink.url("(brainl.mumuikseon.com)에")?.absoluteString, "https://brainl.mumuikseon.com")
        XCTAssertNil(WebLink.url("docs/studio.md"))
        XCTAssertNil(WebLink.url("Harbor.app"))
    }

    func testAPageIsNoFileInTheFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        XCTAssertEqual(WebLink.page("https://fromband.com/a", folder: folder.path)?.absoluteString, "https://fromband.com/a")
        XCTAssertEqual(WebLink.page("build.sh", folder: folder.path)?.absoluteString, "https://build.sh")
        try Data("echo hi".utf8).write(to: folder.appendingPathComponent("build.sh"))
        XCTAssertNil(WebLink.page("build.sh", folder: folder.path))
        XCTAssertNil(WebLink.page("docs/studio.md", folder: folder.path))
    }

    func testAProgramIsNoFileLink() throws {
        XCTAssertNil(FileLink.existing("/bin/ls", folder: "/"))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data("plain notes".utf8).write(to: folder.appendingPathComponent("NOTES"))
        XCTAssertNotNil(FileLink.existing(folder.appendingPathComponent("NOTES").path, folder: "/"))
        try Data("a.md".utf8).write(to: folder.appendingPathComponent("a.md"))
        XCTAssertNotNil(FileLink.existing("a.md", folder: folder.path))
    }
}

final class DueDateTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }()

    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 15))! }

    func testReadsDays() {
        XCTAssertEqual(DueDate.parse("12/24", now: now, calendar: calendar), "2026-12-24")
        XCTAssertEqual(DueDate.parse("1/5", now: now, calendar: calendar), "2027-01-05")
        XCTAssertEqual(DueDate.parse("2027-02-03", now: now, calendar: calendar), "2027-02-03")
        XCTAssertEqual(DueDate.parse("내일", now: now, calendar: calendar), "2026-12-21")
        XCTAssertNil(DueDate.parse("13/40", now: now, calendar: calendar))
        XCTAssertNil(DueDate.parse("", now: now, calendar: calendar))
    }

    func testTimeOnADayItRunsAndOneItDoesNot() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let monday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 8))!
        let schedule = Schedule(hour: 14, minute: 30, weekdays: [2])
        XCTAssertEqual(schedule.time(on: monday, calendar: calendar), calendar.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 14, minute: 30)))
        XCTAssertNil(schedule.time(on: calendar.date(byAdding: .day, value: 1, to: monday)!, calendar: calendar))
    }

    func testAKoreanParticleAfterAFileNameIsDropped() {
        XCTAssertEqual(FileLink.candidates("docs/studio.md에", folder: "/repo", home: "/home"), ["/repo/docs/studio.md에", "/repo/docs/studio.md"])
        XCTAssertEqual(FileLink.candidates("/tmp/a.png에서", folder: "/repo", home: "/home"), ["/tmp/a.png에서", "/tmp/a.png"])
    }
}
