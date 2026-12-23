import XCTest
@testable import HarborCore

final class EditingTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "editing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: folder) }

    private func write(_ text: String, to name: String = "note.md") throws -> URL {
        let url = folder.appending(path: name)
        try Data(text.utf8).write(to: url)
        return url
    }

    private func read(_ url: URL) throws -> String { String(decoding: try Data(contentsOf: url), as: UTF8.self) }

    // MARK: Files

    func testTextOfAnyKindCanBeEdited() throws {
        for name in ["note.md", "app.ts", "main.swift", "Makefile", ".env", "data.json", "run.sh", "log.txt"] {
            XCTAssertEqual(TextFile(try write("한글 text\n", to: name))?.text, "한글 text\n", name)
        }
        XCTAssertEqual(TextFile(try write("", to: "empty.md"))?.text, "")
    }

    func testPicturesDocumentsAndBinariesCannot() throws {
        XCTAssertNil(TextFile(try write("<svg/>", to: "icon.svg")))
        XCTAssertNil(TextFile(try write("{\\rtf1}", to: "letter.rtf")))
        XCTAssertNil(TextFile(try write("a\0b", to: "tool")))
        let korean = folder.appending(path: "old.txt")
        try Data([0xB0, 0xA1]).write(to: korean)
        XCTAssertNil(TextFile(korean), "Not UTF-8: it would be written back changed")
        XCTAssertNil(TextFile(folder))
        XCTAssertNil(TextFile(folder.appending(path: "missing.md")))
    }

    func testLargeAndLockedFilesCannot() throws {
        XCTAssertNil(TextFile(try write(String(repeating: "a", count: TextFile.largest + 1))))
        let locked = try write("a", to: "locked.md")
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: locked.path)
        XCTAssertNil(TextFile(locked))
    }

    func testSaveWritesTheText() throws {
        let url = try write("one\n")
        var file = try XCTUnwrap(TextFile(url))
        try file.save("one\ntwo\n")
        XCTAssertEqual(try read(url), "one\ntwo\n")
        XCTAssertEqual(file.text, "one\ntwo\n")
        try file.save("three")
        XCTAssertEqual(try read(url), "three", "Its own save is no change from elsewhere")
    }

    func testSaveKeepsLineEndingsAndTheByteOrderMark() throws {
        let url = try write("\u{FEFF}one\r\ntwo\r\n")
        var file = try XCTUnwrap(TextFile(url))
        XCTAssertFalse(file.text.unicodeScalars.contains("\r"))
        try file.save(file.text + "three\n")
        XCTAssertEqual(try Data(contentsOf: url), Data("\u{FEFF}one\r\ntwo\r\nthree\r\n".utf8))
    }

    func testMixedLineEndingsStayAsTheyAre() throws {
        let url = try write("one\r\ntwo\n")
        var file = try XCTUnwrap(TextFile(url))
        try file.save(file.text)
        XCTAssertEqual(try Data(contentsOf: url), Data("one\r\ntwo\n".utf8))
    }

    func testSaveKeepsAScriptRunnableAndALinkALink() throws {
        let script = try write("echo a\n", to: "run.sh"), link = folder.appending(path: "link.sh")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: script)
        var file = try XCTUnwrap(TextFile(link))
        try file.save("echo b\n")
        XCTAssertEqual(try read(script), "echo b\n")
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: script.path)[.posixPermissions] as? Int, 0o755)
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: link.path)[.type] as? FileAttributeType, .typeSymbolicLink)
    }

    func testSaveDoesNotReplaceWhatAnAgentWrote() throws {
        let url = try write("one\n")
        var file = try XCTUnwrap(TextFile(url))
        _ = try write("agent\n")
        XCTAssertThrowsError(try file.save("mine\n")) { XCTAssertEqual($0 as? TextFile.Failure, .changedElsewhere) }
        XCTAssertEqual(try read(url), "agent\n")
        try file.save("mine\n", overwrites: true)
        XCTAssertEqual(try read(url), "mine\n")
    }

    func testSaveBringsBackADeletedFile() throws {
        let url = try write("one\n")
        var file = try XCTUnwrap(TextFile(url))
        try FileManager.default.removeItem(at: url)
        XCTAssertFalse(file.reload())
        try file.save("two\n")
        XCTAssertEqual(try read(url), "two\n")
    }

    func testReloadTellsOnlyOfANewText() throws {
        let url = try write("one\n")
        var file = try XCTUnwrap(TextFile(url))
        XCTAssertFalse(file.reload())
        _ = try write("one\n")
        XCTAssertFalse(file.reload(), "Written again with the same text")
        _ = try write("two, longer\n")
        XCTAssertTrue(file.reload())
        XCTAssertEqual(file.text, "two, longer\n")
        XCTAssertFalse(file.reload())
        try file.save("three\n")
        XCTAssertFalse(file.reload(), "Its own save is nothing new")
    }

    // MARK: Indentation

    func testUnitIsTheFilesOwn() {
        XCTAssertEqual(Indentation.unit(in: "a {\n  b\n    c\n}"), "  ")
        XCTAssertEqual(Indentation.unit(in: "a\n        b\n    c"), "    ")
        XCTAssertEqual(Indentation.unit(in: "all:\n\techo"), "\t")
        XCTAssertEqual(Indentation.unit(in: "/**\n * note\n */\nfunction a() {\n  b\n}"), "  ")
        XCTAssertEqual(Indentation.unit(in: "plain\ntext\n   \n"), "    ")
    }

    func testANewLineStartsLikeTheOneBefore() {
        XCTAssertEqual(Indentation.start(of: "    let a = 1"), "    ")
        XCTAssertEqual(Indentation.start(of: "\t\tb"), "\t\t")
        XCTAssertEqual(Indentation.start(of: "a  b"), "")
    }

    func testLinesMoveInAndOut() {
        XCTAssertEqual(Indentation.indent("a\n\n  b\n", by: "  "), "  a\n\n    b\n")
        XCTAssertEqual(Indentation.outdent("  a\n\n    b\n", by: "  "), "a\n\n  b\n")
        XCTAssertEqual(Indentation.outdent("  a\n b\nc\n\td", by: "    "), "a\nb\nc\nd")
    }
}
