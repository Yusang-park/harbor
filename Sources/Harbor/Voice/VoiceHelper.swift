import Foundation

/// The Python process that runs the speech model. It stays loaded so each answer comes quickly.
@MainActor
final class VoiceHelper {
    private struct Answer: Decodable { let id: Int?; let text: String?; let error: String?; let ready: Bool? }

    private var process: Process?
    private var input: FileHandle?
    private var buffer = Data()
    private var nextID = 1
    private var waiting: [Int: (Result<String, Error>) -> Void] = [:]
    private var queued: [(Int, URL)] = []
    private var isReady = false
    private var idleTimer: Timer?
    /// The model holds about 2.5 GB, so it leaves memory when dictation has not been used for a while.
    private static let idleLimit: TimeInterval = 20 * 60
    var keepsLoaded = false

    var isInstalled: Bool { FileManager.default.isExecutableFile(atPath: Paths.voicePython.path) }

    func start() {
        guard process == nil, isInstalled else { return }
        let process = Process(), stdin = Pipe(), stdout = Pipe()
        process.executableURL = Paths.voicePython
        process.arguments = ["-I", Paths.voiceScript.path]
        let current = ProcessInfo.processInfo.environment
        process.environment = current.filter { ["HOME", "USER", "LOGNAME", "TMPDIR"].contains($0.key) }
            .merging(["PATH": "/opt/homebrew/bin:/usr/bin:/bin", "HF_HUB_OFFLINE": "1", "TRANSFORMERS_OFFLINE": "1",
                      "PYTHONWARNINGS": "ignore"]) { $1 }
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in DispatchQueue.main.async { [weak self] in self?.stopped() } }
        stdout.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; return }
            DispatchQueue.main.async { self?.receive(data) }
        }
        do { try process.run() } catch { return NSLog("Harbor could not start the voice model: \(error)") }
        self.process = process
        input = stdin.fileHandleForWriting
    }

    func stop() {
        idleTimer?.invalidate()
        process?.terminate()
    }

    /// Restarts the countdown after which an unused model leaves memory.
    func stayLoaded() {
        idleTimer?.invalidate()
        guard !keepsLoaded else { return }
        idleTimer = Timer.scheduledTimer(withTimeInterval: Self.idleLimit, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { if self?.waiting.isEmpty == true { self?.process?.terminate() } }
        }
    }

    func transcribe(_ file: URL, then done: @escaping (Result<String, Error>) -> Void) {
        guard isInstalled else { return done(.failure(VoiceError.notInstalled)) }
        start()
        stayLoaded()
        let id = nextID
        nextID += 1
        waiting[id] = done
        if isReady { send(id, file) } else { queued.append((id, file)) }
    }

    private func send(_ id: Int, _ file: URL) {
        let line = (try? JSONSerialization.data(withJSONObject: ["id": id, "path": file.path])) ?? Data()
        do { try input?.write(contentsOf: line + Data("\n".utf8)) }
        catch { waiting.removeValue(forKey: id)?(.failure(error)) }
    }

    private func receive(_ data: Data) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: 0x0A) {
            let line = buffer[buffer.startIndex..<end]
            buffer.removeSubrange(buffer.startIndex...end)
            guard let answer = try? JSONDecoder().decode(Answer.self, from: line) else { continue }
            if answer.ready == true {
                isReady = true
                queued.forEach(send)
                queued = []
            } else if let id = answer.id, let done = waiting.removeValue(forKey: id) {
                if let text = answer.text { done(.success(text)) } else { done(.failure(VoiceError.helperStopped)) }
            }
        }
    }

    private func stopped() {
        process = nil
        input = nil
        isReady = false
        buffer = Data()
        queued = []
        waiting.values.forEach { $0(.failure(VoiceError.helperStopped)) }
        waiting = [:]
    }
}
