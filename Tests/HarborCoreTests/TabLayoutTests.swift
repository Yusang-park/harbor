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

    func testDroppingOnTheLeftMakesAColumnBeforeTheTarget() {
        var layout = TabLayout(sessions: ["a", "b", "c"])
        XCTAssertTrue(layout.move("c", beside: "a", at: .left))
        XCTAssertEqual(layout.columns, [["c"], ["a"], ["b"]])
    }

    func testDroppingOnTheRightMakesAColumnAfterTheTarget() {
        var layout = TabLayout(sessions: ["a", "b", "c"])
        XCTAssertTrue(layout.move("a", beside: "b", at: .right))
        XCTAssertEqual(layout.columns, [["b"], ["a"], ["c"]])
    }

    func testDroppingOnTheBottomSharesTheTargetsColumn() {
        var layout = TabLayout(sessions: ["a", "b", "c"])
        XCTAssertTrue(layout.move("c", beside: "a", at: .bottom))
        XCTAssertEqual(layout.columns, [["a", "c"], ["b"]])
        XCTAssertEqual(layout.splits, [true, false, false, false, false])
    }

    func testDroppingOnTheTopOfACutColumnMovesTheOtherHalfOut() {
        var layout = TabLayout(columns: [["a", "b"], ["c"]])
        XCTAssertTrue(layout.move("c", beside: "b", at: .top))
        XCTAssertEqual(layout.columns, [["c", "b"], ["a"]])
    }

    func testAFullRowOfColumnsCutsTheLastSingleOnes() {
        var layout = TabLayout(sessions: ["a", "b", "c", "d", "e"])
        layout.split("a", adding: "f")
        XCTAssertTrue(layout.move("f", beside: "c", at: .right))
        XCTAssertEqual(layout.columns, [["a"], ["b"], ["c"], ["f"], ["d", "e"]])
    }

    func testMoveToNewColumnPutsTheSessionLast() {
        var layout = TabLayout(columns: [["a", "b"], ["c"]])
        XCTAssertTrue(layout.moveToNewColumn("a"))
        XCTAssertEqual(layout.columns, [["b"], ["c"], ["a"]])
    }
}
