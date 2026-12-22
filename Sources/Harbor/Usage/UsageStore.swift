import Foundation
import HarborCore

/// Claude and Codex plan usage for the top row. Read every ten minutes.
@MainActor
final class UsageStore: ObservableObject {
    struct Meter: Identifiable, Equatable {
        let name: String
        /// A letter for the agent, with the week marked: C, C주, X, X주.
        let short: String
        let percent: Int
        var id: String { name }
    }

    private static let interval: TimeInterval = 15 * 60
    @Published private(set) var meters: [Meter] = []
    private var timer: Timer?

    func start() {
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer?.tolerance = 60
    }

    func refresh() {
        DispatchQueue.global(qos: .utility).async {
            let claude = ClaudeTask.output(of: Paths.claude, ["-p", "/usage", "--no-session-persistence", "--setting-sources", "",
                                                             "--strict-mcp-config"], limit: 60)
                .map(UsageMeter.claude) ?? []
            let codex = Self.codexMeters()
            let meters = claude.map { Meter(name: Labels.claude + " " + Labels.window($0.window), short: Labels.shortUsage("C", $0.window), percent: $0.percent) }
                + codex.map { Meter(name: Labels.codex + " " + Labels.window($0.window), short: Labels.shortUsage("X", $0.window), percent: $0.percent) }
            DispatchQueue.main.async { MainActor.assumeIsolated { [weak self] in self?.meters = meters } }
        }
    }

    /// Asks Codex's app server, the way its own app does, without starting a conversation.
    nonisolated private static func codexMeters() -> [UsageMeter] {
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = Paths.codex
        process.arguments = ["app-server"]
        process.environment = ClaudeTask.environment()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return [] }
        defer { process.terminate() }
        let messages: [[String: Any]] = [["id": 1, "method": "initialize", "params": ["clientInfo": ["name": "harbor", "version": "0.1"]]],
                                         ["method": "initialized"], ["id": 2, "method": "account/rateLimits/read"]]
        for message in messages {
            guard let data = try? JSONSerialization.data(withJSONObject: message) else { return [] }
            input.fileHandleForWriting.write(data + Data("\n".utf8))
        }
        let deadline = Date().addingTimeInterval(20)
        var buffer = Data()
        while Date() < deadline {
            let chunk = output.fileHandleForReading.availableData
            if chunk.isEmpty { return [] }
            buffer.append(chunk)
            while let end = buffer.firstIndex(of: 0x0A) {
                let line = buffer[buffer.startIndex..<end]
                buffer.removeSubrange(buffer.startIndex...end)
                guard let answer = try? JSONSerialization.jsonObject(with: line) as? [String: Any], answer["id"] as? Int == 2 else { continue }
                let limits = (answer["result"] as? [String: Any])?["rateLimits"] as? [String: Any]
                return ["primary", "secondary"].compactMap { key in
                    guard let window = limits?[key] as? [String: Any], let used = window["usedPercent"] as? Double,
                          let minutes = window["windowDurationMins"] as? Int else { return nil }
                    return UsageMeter.codex(usedPercent: used, windowMinutes: minutes)
                }
            }
        }
        return []
    }
}
