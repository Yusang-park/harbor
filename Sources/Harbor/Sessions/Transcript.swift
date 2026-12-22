import Foundation
import HarborCore

/// The record Claude Code keeps of a conversation, in each account's settings folder.
enum Transcript {
    /// The end of the record is enough: what is on screen was written lately.
    private static let readBytes = 4 << 20

    static func file(of conversation: Conversation) -> URL? {
        guard conversation.agent == .claude else { return nil }
        let name = conversation.id + ".jsonl"
        for sessions in ClaudeAccount.sessionFolders {
            let projects = sessions.deletingLastPathComponent().appending(path: "projects")
            guard let folders = try? FileManager.default.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil) else { continue }
            if let found = folders.lazy.map({ $0.appending(path: name) }).first(where: { FileManager.default.fileExists(atPath: $0.path) }) {
                return found
            }
        }
        return nil
    }

    static func complete(_ visible: String, in conversation: Conversation) -> String? {
        guard CutText.isCut(visible), let url = file(of: conversation), let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        try? handle.seek(toOffset: size > UInt64(readBytes) ? size - UInt64(readBytes) : 0)
        guard let data = try? handle.readToEnd() else { return nil }
        return CutText.complete(visible, in: String(decoding: data, as: UTF8.self))
    }
}
