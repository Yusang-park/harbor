import AppKit

/// An Android emulator, reached through its own gRPC control service by a small Python bridge.
/// The emulator runs without a window; the bridge writes each frame into a file both sides map into memory,
/// so only a short line per frame crosses the pipe. An emulator that is off is started headless.
@MainActor
final class AndroidEmulator: Device {
    let avd: String
    var id: String { avd }
    var onFrame: () -> Void = {}
    private let bridge = Process()
    private let input = Pipe()
    private var frames: UnsafeMutableRawPointer?
    private var frame: (width: Int, height: Int, slot: Int)?
    private var lineBuffer = Data()

    private static let sdk = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Android/sdk")
    private static let avdFolder = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".android/avd")
    private static let adverts = FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Caches/TemporaryItems/avd/running")
    static let support = URL.applicationSupportDirectory.appending(path: "Harbor/android")
    /// Room for the largest frame, twice: the bridge writes one slot while Harbor reads the other.
    private static let slotSize = 2048 * 2048 * 4

    /// Every emulator set up on this Mac, by its folder name and the name it shows.
    static func all() -> [(avd: String, name: String)] {
        let files = (try? FileManager.default.contentsOfDirectory(at: avdFolder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension == "ini" }.map { file in
            let avd = file.deletingPathExtension().lastPathComponent
            let config = settings(avdFolder.appending(path: "\(avd).avd/config.ini"))
            return (avd, config["avd.ini.displayname"] ?? avd.replacingOccurrences(of: "_", with: " "))
        }
        .sorted { $0.name < $1.name }
    }

    /// The gRPC ports of the emulators running now, by emulator.
    private static func runningPorts() -> [String: Int] {
        let files = (try? FileManager.default.contentsOfDirectory(at: adverts, includingPropertiesForKeys: nil)) ?? []
        var ports: [String: Int] = [:]
        for file in files where file.lastPathComponent.hasPrefix("pid_") {
            let pid = Int32(file.deletingPathExtension().lastPathComponent.dropFirst(4)) ?? 0
            let advert = settings(file)
            guard kill(pid, 0) == 0, let avd = advert["avd.id"], let port = advert["grpc.port"].flatMap(Int.init) else { continue }
            ports[avd] = port
        }
        return ports
    }

    private static func settings(_ file: URL) -> [String: String] {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [:] }
        return Dictionary(text.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            return parts.count == 2 ? (parts[0], parts[1]) : nil
        }, uniquingKeysWith: { first, _ in first })
    }

    /// Starts the emulator without a window when it is off, and returns the port its control service listens on.
    private static func port(for avd: String) -> Int? {
        if let port = runningPorts()[avd] { return port }
        let taken = Set(runningPorts().values)
        guard let port = (8554..<8654).first(where: { !taken.contains($0) }) else { return nil }
        let emulator = Process()
        emulator.executableURL = sdk.appending(path: "emulator/emulator")
        emulator.arguments = ["-avd", avd, "-no-window", "-grpc", String(port), "-no-audio", "-no-boot-anim"]
        emulator.standardOutput = FileHandle.nullDevice
        emulator.standardError = FileHandle.nullDevice
        guard (try? emulator.run()) != nil else { return nil }
        return port
    }

    init?(avd: String) {
        let python = Self.support.appending(path: ".venv/bin/python")
        guard FileManager.default.isExecutableFile(atPath: python.path), let port = Self.port(for: avd) else { return nil }
        self.avd = avd
        let script = Self.support.appending(path: "emulator_bridge.py"), file = Self.support.appending(path: "\(avd).frames")
        try? FileManager.default.createDirectory(at: Self.support, withIntermediateDirectories: true)
        try? AndroidBridge.script.write(to: script, atomically: true, encoding: .utf8)
        guard FileManager.default.createFile(atPath: file.path, contents: nil) else { return nil }
        let handle = open(file.path, O_RDWR)
        guard handle >= 0, ftruncate(handle, off_t(Self.slotSize * 2)) == 0 else { return nil }
        let mapped = mmap(nil, Self.slotSize * 2, PROT_READ, MAP_SHARED, handle, 0)
        close(handle)
        guard let mapped, mapped != MAP_FAILED else { return nil }
        frames = mapped

        bridge.executableURL = python
        bridge.arguments = ["-I", script.path, String(port), file.path, String(Self.slotSize), Self.support.appending(path: "stubs").path,
                            Self.sdk.appending(path: "emulator/lib").path]
        bridge.standardInput = input
        let output = Pipe()
        bridge.standardOutput = output
        bridge.standardError = FileHandle.nullDevice
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            DispatchQueue.main.async { self?.read(data) }
        }
        guard (try? bridge.run()) != nil else { return nil }
    }

    /// The bridge's lines: the size and slot of each new frame.
    private func read(_ data: Data) {
        lineBuffer.append(data)
        while let end = lineBuffer.firstIndex(of: 10) {
            let line = lineBuffer[lineBuffer.startIndex..<end]
            lineBuffer.removeSubrange(lineBuffer.startIndex...end)
            guard let fields = try? JSONSerialization.jsonObject(with: line) as? [String: Int],
                  let width = fields["width"], let height = fields["height"], let slot = fields["slot"] else { continue }
            frame = (width, height, slot)
            onFrame()
        }
    }

    func picture() -> CGImage? {
        guard let frame, let frames else { return nil }
        let bytes = frame.width * frame.height * 4
        guard bytes <= Self.slotSize, let copy = CFDataCreate(nil, frames.advanced(by: frame.slot * Self.slotSize).assumingMemoryBound(to: UInt8.self), bytes),
              let provider = CGDataProvider(data: copy) else { return nil }
        return CGImage(width: frame.width, height: frame.height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: frame.width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    func touch(_ type: NSEvent.EventType, at share: CGPoint) {
        send(["touch": [share.x, share.y, type == .leftMouseUp ? 0 : 1]])
    }

    /// Typed characters go as text; Return, Delete, Tab and the arrows by their key names.
    func key(_ event: NSEvent) {
        guard event.type == .keyDown else { return }
        let named: [UInt16: String] = [36: "Enter", 51: "Backspace", 48: "Tab", 123: "ArrowLeft", 124: "ArrowRight", 125: "ArrowDown", 126: "ArrowUp", 117: "Delete"]
        if let name = named[event.keyCode] { return send(["key": name]) }
        if let text = event.characters, !text.isEmpty { send(["text": text]) }
    }

    private func send(_ command: [String: Any]) {
        guard bridge.isRunning, var line = try? JSONSerialization.data(withJSONObject: command) else { return }
        line.append(10)
        try? input.fileHandleForWriting.write(contentsOf: line)
    }

    /// Ends the bridge; the emulator keeps running, as a simulator does when its window closes.
    func stop() {
        if bridge.isRunning { bridge.terminate() }
        if let frames { munmap(frames, Self.slotSize * 2) }
        frames = nil
    }
}
