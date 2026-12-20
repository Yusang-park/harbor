import XCTest
@testable import HarborCore

final class ProjectFolderTests: XCTestCase {
    private var base: URL!

    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: base.appending(path: "app/.git"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: base.appending(path: "app/src/deep"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: base.appending(path: "tree/src"), withIntermediateDirectories: true)
        try "gitdir: \(base.path)/app/.git/worktrees/tree\n".write(to: base.appending(path: "tree/.git"), atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: base) }

    func testSubfolderBelongsToItsRepository() {
        XCTAssertEqual(ProjectFolder.root(of: base.path + "/app/src/deep"), base.path + "/app")
    }

    func testWorktreeBelongsToTheMainRepository() {
        XCTAssertEqual(ProjectFolder.root(of: base.path + "/tree/src"), base.path + "/app")
    }

    func testFolderOutsideARepositoryIsItsOwnProject() {
        XCTAssertEqual(ProjectFolder.root(of: "/usr/share"), "/usr/share")
    }
}
