import Foundation

/// Downloads and removes speech models in Harbor's own folder.
@MainActor
final class VoiceModels: ObservableObject {
    /// Models being downloaded, with the share done so far.
    @Published private(set) var progress: [VoiceModel: Double] = [:]
    @Published private(set) var downloaded: Set<VoiceModel> = []
    private var downloads: [VoiceModel: Process] = [:]
    private var timer: Timer?

    init() { refresh() }

    /// A finished download leaves the main ref and no partial files.
    func refresh() {
        downloaded = Set(VoiceModel.allCases.filter { model in
            let isComplete = FileManager.default.fileExists(atPath: model.folder.appending(path: "refs/main").path)
            let partial = (try? FileManager.default.contentsOfDirectory(atPath: model.folder.appending(path: "blobs").path))?
                .contains { $0.hasSuffix(".incomplete") } == true
            return isComplete && !partial
        })
    }

    func download(_ model: VoiceModel) {
        guard downloads[model] == nil, FileManager.default.isExecutableFile(atPath: Paths.voicePython.path) else { return }
        let process = Process()
        process.executableURL = Paths.voicePython
        process.arguments = ["-I", "-c", "import sys; from huggingface_hub import snapshot_download; snapshot_download(sys.argv[1])", model.repo]
        process.environment = VoiceModels.environment
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { _ in
            DispatchQueue.main.async { [weak self] in self?.finished(model) }
        }
        do { try process.run() } catch { return NSLog("Harbor could not download \(model.repo): \(error)") }
        downloads[model] = process
        progress[model] = 0
        timer = timer ?? Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.measure() }
        }
    }

    func delete(_ model: VoiceModel) {
        downloads[model]?.terminate()
        try? FileManager.default.removeItem(at: model.folder)
        refresh()
    }

    /// The environment the download and the helper share: the models live in Harbor's folder.
    nonisolated static var environment: [String: String] {
        let current = ProcessInfo.processInfo.environment
        return current.filter { ["HOME", "USER", "LOGNAME", "TMPDIR"].contains($0.key) }
            .merging(["PATH": "/opt/homebrew/bin:/usr/bin:/bin", "HF_HUB_CACHE": Paths.voiceModels.path, "PYTHONWARNINGS": "ignore"]) { $1 }
    }

    private func measure() {
        for model in downloads.keys {
            let blobs = model.folder.appending(path: "blobs")
            let files = (try? FileManager.default.contentsOfDirectory(at: blobs, includingPropertiesForKeys: [.fileSizeKey])) ?? []
            let size = files.reduce(Int64(0)) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
            progress[model] = min(Double(size) / Double(model.bytes), 0.99)
        }
    }

    private func finished(_ model: VoiceModel) {
        downloads[model] = nil
        progress[model] = nil
        if downloads.isEmpty {
            timer?.invalidate()
            timer = nil
        }
        refresh()
    }
}
