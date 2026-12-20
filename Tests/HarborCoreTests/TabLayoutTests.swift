import XCTest
@testable import HarborCore

final class TabLayoutTests: XCTestCase {
    func testStartsWithFiveWholeColumns() {
        XCTAssertEqual(TabLayout().slots.map(\.column), [0, 1, 2, 3, 4])
    }

    func testClosingMovesLaterSessionsForward() {
        var layout = TabLayout(sessions: ["a", "b", "c"])
        layout.remove("a")
        XCTAssertEqual(layout.sessions, ["b", "c"])
        XCTAssertEqual(layout.slots.count, 5)
    }

    func testSplitPutsNewSessionBelowAndShiftsTheRest() {
        var layout = TabLayout(sessions: ["a", "b", "c"])
        XCTAssertTrue(layout.split("a", adding: "x"))
        XCTAssertEqual(layout.sessions, ["a", "x", "b", "c"])
        XCTAssertEqual(layout.slots[1], .init(column: 0, row: 1, rows: 2))
        XCTAssertFalse(layout.split("a", adding: "y"))
    }

    func testSplitShapeStaysAfterClosingUntilTheColumnIsEmpty() {
        var layout = TabLayout(sessions: ["a", "b"])
        layout.split("a", adding: "x")
        layout.remove("x")
        XCTAssertEqual(layout.splits.first, true)
        XCTAssertEqual(layout.sessions, ["a", "b"])
        layout.remove("a")
        layout.remove("b")
        XCTAssertEqual(layout.splits, Array(repeating: false, count: 5))
    }

    func testSixthSessionCutsTheLastColumnAndTenIsTheLimit() {
        var layout = TabLayout(sessions: (1...6).map(String.init))
        XCTAssertEqual(layout.splits, [false, false, false, false, true])
        (7...10).forEach { XCTAssertTrue(layout.append(String($0))) }
        XCTAssertFalse(layout.append("11"))
    }

    func testNeighbors() {
        var layout = TabLayout(sessions: ["a", "b", "c"])
        layout.split("b", adding: "x")
        XCTAssertEqual(layout.neighbor(of: "a", .right), "b")
        XCTAssertEqual(layout.neighbor(of: "b", .down), "x")
        XCTAssertEqual(layout.neighbor(of: "x", .right), "c")
        XCTAssertNil(layout.neighbor(of: "c", .right))
        XCTAssertNil(layout.neighbor(of: "a", .left))
    }
}
