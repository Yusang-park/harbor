import Foundation
import UniformTypeIdentifiers

/// A text file open for editing. It knows what the file held when it was last read or written, so an edit never replaces,
/// unasked, what an agent wrote there in the meantime.
public struct TextFile {
    public enum Failure: Error { case changedElsewhere }

    /// Larger files are shown without editing: laying out their text would hold up typing.
    static let largest = 2_000_000
    /// Text by its bytes, but shown as what it draws.
    private static let drawnTypes: [UTType] = [.image, .pdf, .rtf]

    /// The text as it is edited, with lines ending in \n whatever the file uses.
    public private(set) var text: String
    /// The file itself: a link stays a link when its file is written.
    private let url: URL
    private var bytes: Data
    private var stamp: Stamp?
    private var usesCRLF: Bool

    /// Nil when the file is not text that can be edited here and written back the same.
    public init?(_ url: URL) {
        let file = url.resolvingSymlinksInPath()
        // By its contents, not its type: macOS takes TypeScript's .ts for a movie.
        if let type = UTType(filenameExtension: url.pathExtension), Self.drawnTypes.contains(where: type.conforms) { return nil }
        guard let stamp = Stamp(file), stamp.size <= Self.largest, FileManager.default.isWritableFile(atPath: file.path),
              let bytes = try? Data(contentsOf: file), let read = Self.read(bytes) else { return nil }
        self.url = file
        self.bytes = bytes
        self.stamp = stamp
        (text, usesCRLF) = read
    }

    /// Writes the edited text. When the file holds something else than it did, that is thrown instead, unless `overwrites`.
    public mutating func save(_ edited: String, overwrites: Bool = false) throws {
        if !overwrites, let now = try? Data(contentsOf: url), now != bytes { throw Failure.changedElsewhere }
        let new = Data((usesCRLF ? edited.replacingOccurrences(of: "\n", with: "\r\n") : edited).utf8)
        try new.write(to: url, options: .atomic)
        bytes = new
        text = edited
        stamp = Stamp(url)
    }

    /// Reads the file again. True when its text is not the one from before; a file that is gone or no longer text keeps the old one.
    public mutating func reload() -> Bool {
        guard let now = Stamp(url), now != stamp, now.size <= Self.largest, let new = try? Data(contentsOf: url) else { return false }
        stamp = now
        guard new != bytes, let read = Self.read(new) else { return false }
        bytes = new
        (text, usesCRLF) = read
        return true
    }

    private static func read(_ bytes: Data) -> (text: String, usesCRLF: Bool)? {
        let text = String(decoding: bytes, as: UTF8.self)
        // Anything that is not UTF-8 would come back changed.
        guard !bytes.contains(0), Data(text.utf8) == bytes else { return nil }
        let plain = text.replacingOccurrences(of: "\r\n", with: "\n")
        // A file that mixes both keeps each line as it is.
        let usesCRLF = plain != text && plain.replacingOccurrences(of: "\n", with: "\r\n") == text
        return (usesCRLF ? plain : text, usesCRLF)
    }

    /// Tells a changed file without reading it.
    private struct Stamp: Equatable {
        let date: Date, size: Int, number: Int

        init?(_ url: URL) {
            guard let found = try? FileManager.default.attributesOfItem(atPath: url.path), found[.type] as? FileAttributeType == .typeRegular,
                  let date = found[.modificationDate] as? Date, let size = found[.size] as? Int, let number = found[.systemFileNumber] as? Int else { return nil }
            (self.date, self.size, self.number) = (date, size, number)
        }
    }
}
