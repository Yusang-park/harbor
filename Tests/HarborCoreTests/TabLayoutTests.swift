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

    func testClosingHalfOfACutColumnMakesItWhole() {
        var layout = TabLayout(sessions: ["a", "b"])
        layout.split("a", adding: "x")
        layout.remove("x")
        XCTAssertEqual(layout.splits, Array(repeating: false, count: 5))
        XCTAssertEqual(layout.sessions, ["a", "b"])
        layout.split("b", adding: "y")
        layout.remove("b")
        XCTAssertEqual(layout.splits, Array(repeating: false, count: 5))
        XCTAssertEqual(layout.slots.count, 5)
    }

    func testFullTabKeepsRoomAfterClosingOne() {
        var layout = TabLayout(sessions: (1...10).map(String.init))
        layout.remove("1")
        XCTAssertEqual(layout.sessions.count, 9)
        XCTAssertGreaterThanOrEqual(layout.slots.count, 9)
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

    func testSwapTradesPlacesAndKeepsColumns() {
        var layout = TabLayout(sessions: ["a", "b", "c"])
        layout.swap("a", "c")
        XCTAssertEqual(layout.sessions, ["c", "b", "a"])
        XCTAssertEqual(layout.splits, [false, false, false, false, false])
    }

    func testMoveToEndTakesTheFirstFreeSlot() {
        var layout = TabLayout(sessions: ["a", "b", "c"])
        layout.moveToEnd("a")
        XCTAssertEqual(layout.sessions, ["b", "c", "a"])
        layout.moveToEnd("missing")
        XCTAssertEqual(layout.sessions, ["b", "c", "a"])
    }
}
