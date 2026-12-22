import Foundation
import HarborCore

/// Talks to Harbor's private tmux server.
enum Tmux {
    private static let keptVariables = ["HOME", "USER", "LOGNAME", "SHELL", "TMPDIR", "SSH_AUTH_SOCK"]
    private static let baseArguments = ["-u", "-S", Paths.tmuxSocket.path, "-f", Paths.tmuxConfig.path]

    /// Only session basics, so sessions never inherit the state of the program that launched Harbor.
    private static let environment: [String: String] = {
        var result = ProcessInfo.processInfo.environment.filter { keptVariables.contains($0.key) }
        result["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        result["LANG"] = "en_US.UTF-8"
        result["TERM"] = "xterm-256color"
        return result
    }()

    struct Result { let succeeded: Bool; let output: String }

    @discardableResult
    static func run(_ arguments: [String], input: String? = nil) -> Result {
        let process = Process()
        process.executableURL = URL(filePath: Paths.tmux)
        process.arguments = baseArguments + arguments
        process.environment = environment
        process.currentDirectoryURL = URL(filePath: NSHomeDirectory())
        let output = Pipe(), stdin = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = stdin
        do { try process.run() } catch {
            NSLog("Harbor could not run tmux: \(error)")
            return Result(succeeded: false, output: "")
        }
        if let input { stdin.fileHandleForWriting.write(Data(input.utf8)) }
        try? stdin.fileHandleForWriting.close()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Result(succeeded: process.terminationStatus == 0, output: String(decoding: data, as: UTF8.self))
    }

    static func attachCommand(_ session: String) -> String {
        (["/usr/bin/env", "-u", "TMUX", Paths.tmux] + baseArguments + ["attach-session", "-t", "=" + session])
            .map(shellQuote).joined(separator: " ")
    }

    /// What a drag in a terminal copied most recently.
    static func copiedText() -> String? {
        let result = run(["show-buffer"])
        return result.succeeded ? result.output : nil
    }

    static func exists(_ session: String) -> Bool { run(["has-session", "-t", "=" + session]).succeeded }

    static func ensure(_ session: Session) {
        guard !exists(session.id) else { return }
        let account = session.account.map { ["-e", "CLAUDE_CONFIG_DIR=" + $0] } ?? []
        run(["new-session", "-d", "-s", session.id, "-c", session.folder, "-x", "160", "-y", "48"] + account)
        // The session ended with the Mac, not by choice, so its conversation is opened again.
        guard let conversation = session.conversation else { return }
        run(["send-keys", "-t", "=" + session.id + ":", conversation.resumeCommand, "Enter"])
    }

    static func panes() -> Result { run(["list-panes", "-a", "-F", PaneSnapshot.format]) }

    /// The visible text of several panes, read with one tmux call.
    static func screens(of panes: [String]) -> [String: String] {
        guard !panes.isEmpty else { return [:] }
        let mark = "=harbor-screen="
        let commands = panes.map { ["capture-pane", "-p", "-t", $0, ";", "display-message", "-p", mark] }
        let parts = run(Array(commands.joined(separator: [";"]))).output.components(separatedBy: mark + "\n")
        return Dictionary(uniqueKeysWithValues: zip(panes, parts))
    }

    static func activePane(_ session: String) -> String {
        run(["display-message", "-p", "-t", "=" + session + ":", "#{pane_id}"]).output.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Erases `erase` characters before the cursor, then types `text` as keys, not as a paste.
    static func type(erasing erase: Int, _ text: String, into pane: String) {
        if erase > 0 { run(["send-keys", "-t", pane, "-N", String(erase), "BSpace"]) }
        if !text.isEmpty { run(["send-keys", "-t", pane, "-l", text]) }
    }

    static func paste(_ text: String, into pane: String) -> Bool {
        let buffer = "harbor-voice"
        guard run(["load-buffer", "-b", buffer, "-"], input: text).succeeded else { return false }
        return run(["paste-buffer", "-p", "-r", "-d", "-b", buffer, "-t", pane]).succeeded
    }
}
