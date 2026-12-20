import Foundation

/// Runs Claude Code once in print mode, away from the main thread.
enum ClaudeTask {
    struct Output {
        let text: String
        let sessionID: String?
        let failed: Bool
    }

    /// Plain environment for helper processes, so they never inherit the state of whatever launched Harbor.
    static func environment(_ extra: [String: String] = [:]) -> [String: String] {
        ProcessInfo.processInfo.environment.filter { ["HOME", "USER", "LOGNAME", "TMPDIR"].contains($0.key) }
            .merging(["PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin", "LANG": "en_US.UTF-8"]) { $1 }
            .merging(ClaudeAccount.current.environment) { $1 }
            .merging(extra) { $1 }
    }

    /// Standard output of a program, or nil when it could not run. Stops it after `limit` seconds.
    static func output(of program: URL, _ arguments: [String], in folder: URL = Paths.support, extra: [String: String] = [:],
                       limit: TimeInterval) -> String? {
        let process = Process(), pipe = Pipe()
        process.executableURL = program
        process.arguments = arguments
        process.environment = environment(extra)
        process.currentDirectoryURL = folder
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let timer = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + limit, execute: timer)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timer.cancel()
        return String(decoding: data, as: UTF8.self)
    }

    /// Runs `claude -p` with JSON output. `waitsForConnections` lets MCP servers such as Linear connect first.
    static func run(_ arguments: [String], in folder: URL, waitsForConnections: Bool = false, limit: TimeInterval,
                    then done: @escaping @MainActor (Output) -> Void) {
        DispatchQueue.global(qos: .utility).async {
            let extra = waitsForConnections ? ["MCP_CONNECTION_NONBLOCKING": "false"] : [:]
            let text = output(of: Paths.claude, ["-p", "--output-format", "json"] + arguments, in: folder, extra: extra, limit: limit)
            let json = text.flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
            let result = Output(text: json?["result"] as? String ?? Labels.assistantStopped,
                                sessionID: json?["session_id"] as? String,
                                failed: json == nil || json?["is_error"] as? Bool == true)
            DispatchQueue.main.async { MainActor.assumeIsolated { done(result) } }
        }
    }
}
