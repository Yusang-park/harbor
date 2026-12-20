import Foundation
import HarborCore
import SQLite3

/// Finds which Claude Code or Codex conversation runs on each terminal. Used on one background queue.
final class ConversationFinder {
    private struct ClaudeRecord: Decodable { let sessionId: String }

    /// Reading the open files of a process is slow, so the answer is kept for a while.
    private static let codexInterval: TimeInterval = 15
    private var codex: [Int: (found: Conversation?, checked: Date)] = [:]

    /// Conversations by terminal device, such as /dev/ttys004.
    func conversations(in panes: [PaneSnapshot]) -> [String: Conversation] {
        guard !panes.isEmpty else { return [:] }
        let byTerminal = Dictionary(uniqueKeysWithValues: panes.map { ($0.terminal, $0) })
        var result: [String: Conversation] = [:]
        var liveCodex: Set<Int> = []
        for line in output("/bin/ps", ["-axo", "pid=,tty=,comm="]).split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true).map(String.init)
            guard parts.count == 3, let pid = Int(parts[0]), let pane = byTerminal["/dev/" + parts[1]] else { continue }
            let terminal = pane.terminal
            if parts[2].hasSuffix("codex") {
                liveCodex.insert(pid)
                if let found = codexConversation(titled: pane.title, in: pane.path) ?? codexConversation(pid) { result[terminal] = found }
            } else if let found = claudeConversation(pid) { result[terminal] = found }
        }
        codex = codex.filter { liveCodex.contains($0.key) }
        return result
    }

    private func claudeConversation(_ pid: Int) -> Conversation? {
        guard let data = ClaudeAccount.sessionFolders.lazy.compactMap({ try? Data(contentsOf: $0.appending(path: "\(pid).json")) }).first,
              let record = try? JSONDecoder().decode(ClaudeRecord.self, from: data) else { return nil }
        return Conversation(agent: .claude, id: record.sessionId)
    }

    /// Codex normally runs conversations in a shared background process. Its state database links the
    /// title on the terminal to the conversation.
    private func codexConversation(titled title: String, in path: String) -> Conversation? {
        let name = AgentTitle.withoutFolder(AgentTitle.clean(title), path: path)
        var database: OpaquePointer?, statement: OpaquePointer?
        defer { sqlite3_finalize(statement); sqlite3_close(database) }
        let query = "SELECT id FROM threads WHERE cwd = ?1 AND name = ?2 ORDER BY updated_at DESC LIMIT 1"
        guard sqlite3_open_v2(Paths.codexState.path, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
              sqlite3_prepare_v2(database, query, -1, &statement, nil) == SQLITE_OK else { return nil }
        let copied = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(statement, 1, path, -1, copied)
        sqlite3_bind_text(statement, 2, name, -1, copied)
        guard sqlite3_step(statement) == SQLITE_ROW, let id = sqlite3_column_text(statement, 0) else { return nil }
        return Conversation(agent: .codex, id: String(cString: id))
    }

    /// A Codex process that runs on its own keeps its conversation file open.
    private func codexConversation(_ pid: Int) -> Conversation? {
        if let known = codex[pid], Date().timeIntervalSince(known.checked) < Self.codexInterval { return known.found }
        let found = Conversation.codex(openFiles: output("/usr/sbin/lsof", ["-p", String(pid), "-Fn"]))
        codex[pid] = (found, Date())
        return found
    }

    private func output(_ path: String, _ arguments: [String]) -> String {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(filePath: path)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return "" }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
