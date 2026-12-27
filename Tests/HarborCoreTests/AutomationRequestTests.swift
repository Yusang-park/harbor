import XCTest
@testable import HarborCore

final class AutomationRequestTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    /// 2026-12-27 12:00 in Seoul.
    private let now = ISO8601DateFormatter().date(from: "2026-12-27T03:00:00Z")!

    private func parse(_ arguments: String...) throws -> AutomationRequest {
        try AutomationRequest.parse(arguments, currentFolder: "/repo", id: "1", now: now, calendar: calendar)
    }

    private func assertProblem(_ message: String, _ arguments: String..., line: UInt = #line) {
        XCTAssertThrowsError(try AutomationRequest.parse(arguments, currentFolder: "/repo", now: now, calendar: calendar), line: line) {
            XCTAssertEqual(($0 as? AutomationRequest.Problem)?.message, message, line: line)
        }
    }

    func testRunsOnceOnADay() throws {
        XCTAssertEqual(try parse("--name", "Search check", "--group", "SEO", "--folder", "/site", "--time", "10:00", "--day", "2027-01-28", "Check the rank"),
                       AutomationRequest(id: "1", name: "Search check", group: "SEO", folder: "/site", instruction: "Check the rank",
                                         schedule: Schedule(hour: 10, minute: 0, day: "2027-01-28")))
        XCTAssertEqual(try parse("--name", "a", "--time", "10:00", "--day", "1/28", "b").schedule.day, "2027-01-28")
    }

    func testRepeats() throws {
        XCTAssertEqual(try parse("--name", "a", "--time", "9:00", "b").schedule, Schedule(hour: 9, minute: 0))
        XCTAssertEqual(try parse("--name", "a", "--time", "9:00", "--weekdays", "Fri, mon", "b").schedule, Schedule(hour: 9, minute: 0, weekdays: [2, 6]))
        XCTAssertEqual(try parse("--name", "a", "--time", "9:00", "--weekdays", "sun,mon,tue,wed,thu,fri,sat", "b").schedule.weekdays, [])
    }

    func testFolder() throws {
        XCTAssertEqual(try parse("--name", "a", "--time", "9:00", "b").folder, "/repo")
        XCTAssertEqual(try parse("--name", "a", "--time", "9:00", "--folder", "web", "b").folder, "/repo/web")
        XCTAssertEqual(try parse("--name", "a", "--time", "9:00", "--folder", "~/x", "b").folder, NSHomeDirectory() + "/x")
    }

    func testSaysWhatIsWrong() {
        assertProblem("--name is missing", "--time", "9:00", "b")
        assertProblem("--time is missing", "--name", "a", "b")
        assertProblem("The instruction is missing", "--name", "a", "--time", "9:00")
        assertProblem("--time needs a value", "--name", "a", "--time", "--day", "1/28", "b")
        assertProblem("--time needs a value", "--name", "a", "b", "--time")
        assertProblem("--name is given twice", "--name", "a", "--name", "b")
        assertProblem("Unknown option --when", "--when", "9:00")
        assertProblem("25:00 is not a time such as 09:00", "--name", "a", "--time", "25:00", "b")
        assertProblem("soon is not a day such as 2027-01-28", "--name", "a", "--time", "9:00", "--day", "soon", "b")
        assertProblem("2026-12-27 9:00 has already passed", "--name", "a", "--time", "9:00", "--day", "today", "b")
        assertProblem("noon is not a day of the week such as mon", "--name", "a", "--time", "9:00", "--weekdays", "noon", "b")
        assertProblem("Give --day or --weekdays, not both", "--name", "a", "--time", "9:00", "--day", "1/28", "--weekdays", "mon", "b")
    }
}
