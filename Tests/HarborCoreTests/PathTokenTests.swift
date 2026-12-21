import XCTest
@testable import HarborCore

final class PathTokenTests: XCTestCase {
    func testWholeAbsolutePathIsReadAroundAPieceOfIt() {
        let line = "- 댓글 주소로 연 첫 화면: /private/tmp/claude-501/s/scratchpad/f-d7-cold/002-1958.jpg"
        let column = PathToken.columns(Array(line)[..<line.distance(from: line.startIndex, to: line.range(of: "cold")!.lowerBound)])
        let token = PathToken.around("cold", near: column, in: line)
        XCTAssertEqual(token?.text, "/private/tmp/claude-501/s/scratchpad/f-d7-cold/002-1958.jpg")
        XCTAssertEqual(token?.column, PathToken.columns("- 댓글 주소로 연 첫 화면: "))
    }

    func testPathStopsAtQuotesAndBrackets() {
        let token = PathToken.around("app", near: 6, in: "open (src/app.ts:12) now")
        XCTAssertEqual(token?.text, "src/app.ts:12")
    }

    func testTheOccurrenceNearestTheColumnWins() {
        let line = "a/x b/x"
        XCTAssertEqual(PathToken.around("x", near: 6, in: line)?.text, "b/x")
        XCTAssertEqual(PathToken.around("x", near: 2, in: line)?.text, "a/x")
    }

    func testWideCharactersTakeTwoColumns() {
        XCTAssertEqual(PathToken.columns("한a"), 3)
    }
}
