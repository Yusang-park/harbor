import AppKit
import GhosttyKit

enum Clipboard {
    static var holdsOnlyImage: Bool {
        let board = NSPasteboard.general
        return board.string(forType: .string) == nil && board.availableType(from: [.png, .tiff]) != nil && board.availableType(from: [.fileURL]) == nil
    }

    static func pasteText() -> String? {
        let board = NSPasteboard.general
        if let files = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !files.isEmpty {
            return files.map { $0.path.replacingOccurrences(of: " ", with: "\\ ") }.joined(separator: " ")
        }
        return board.string(forType: .string)
    }

    static func write(_ contents: UnsafePointer<ghostty_clipboard_content_s>, count: Int) {
        for index in 0..<count where String(cString: contents[index].mime).hasPrefix("text/plain") {
            let entry = contents[index]
            let text = String(decoding: UnsafeRawBufferPointer(start: entry.data, count: entry.len), as: UTF8.self)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        }
    }

    /// Answers a pending read with plain text.
    static func complete(_ surface: ghostty_surface_t, text: String, state: UnsafeMutableRawPointer?, confirmed: Bool) {
        let bytes = Array(text.utf8CString)
        "text/plain".withCString { mime in
            bytes.withUnsafeBufferPointer { data in
                var content = ghostty_clipboard_content_s(mime: mime, data: data.baseAddress, len: data.count - 1)
                var available: UnsafePointer<CChar>? = mime
                withUnsafePointer(to: &content) { contentPointer in
                    withUnsafePointer(to: &available) { availablePointer in
                        var answer = ghostty_clipboard_complete_s(contents: contentPointer, contents_len: 1,
                                                                  available: availablePointer, available_len: 1,
                                                                  confirmed: confirmed, remember: false)
                        ghostty_surface_complete_clipboard_request(surface, &answer, state)
                    }
                }
            }
        }
    }
}
