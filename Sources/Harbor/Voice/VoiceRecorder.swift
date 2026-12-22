import AVFoundation

/// Records the default microphone as 16 kHz mono, the format the speech model expects.
final class VoiceRecorder {
    private static let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var samples: [Float] = []

    /// Reaching the microphone the first time takes a moment, so it is done once at launch. The microphone stays off.
    func warmUp() {
        _ = engine.inputNode.outputFormat(forBus: 0)
        engine.prepare()
    }

    func start() throws {
        samples = []
        let input = engine.inputNode
        let source = input.outputFormat(forBus: 0)
        guard let converter = AVAudioConverter(from: source, to: Self.format) else { throw VoiceError.microphone }
        input.installTap(onBus: 0, bufferSize: 4096, format: source) { [weak self] buffer, _ in
            self?.convert(buffer, with: converter)
        }
        engine.prepare()
        try engine.start()
    }

    /// Stops and writes what was heard to a WAV file. Returns nil when nothing was recorded.
    func stop() throws -> (url: URL, seconds: Double)? {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        lock.lock()
        let recorded = samples
        samples = []
        lock.unlock()
        return try Self.write(recorded)
    }

    /// What was heard so far, in a WAV file, while recording goes on. Nil until `shortest` seconds were heard.
    func soFar(shortest: Double) throws -> (url: URL, seconds: Double)? {
        lock.lock()
        let recorded = samples
        lock.unlock()
        guard Double(recorded.count) / Self.format.sampleRate >= shortest else { return nil }
        return try Self.write(recorded)
    }

    private static func write(_ recorded: [Float]) throws -> (url: URL, seconds: Double)? {
        guard !recorded.isEmpty else { return nil }
        let url = FileManager.default.temporaryDirectory.appending(path: "harbor-voice-\(UUID().uuidString).wav")
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(recorded.count))!
        buffer.frameLength = buffer.frameCapacity
        recorded.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: recorded.count) }
        let file = try AVAudioFile(forWriting: url, settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: 16_000,
                                                              AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16],
                                   commonFormat: .pcmFormatFloat32, interleaved: false)
        try file.write(from: buffer)
        return (url, Double(recorded.count) / format.sampleRate)
    }

    func cancel() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        lock.lock()
        samples = []
        lock.unlock()
    }

    private func convert(_ buffer: AVAudioPCMBuffer, with converter: AVAudioConverter) {
        let ratio = Self.format.sampleRate / buffer.format.sampleRate
        guard let output = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32) else { return }
        var consumed = false
        converter.convert(to: output, error: nil) { _, status in
            if consumed { status.pointee = .noDataNow; return nil }
            consumed = true
            status.pointee = .haveData
            return buffer
        }
        let count = Int(output.frameLength)
        guard count > 0 else { return }
        lock.lock()
        samples.append(contentsOf: UnsafeBufferPointer(start: output.floatChannelData![0], count: count))
        lock.unlock()
    }
}

enum VoiceError: LocalizedError {
    case microphone, notInstalled, modelMissing, helperStopped

    var errorDescription: String? {
        switch self {
        case .microphone: Labels.voiceMicrophone
        case .notInstalled: Labels.voiceNotInstalled
        case .modelMissing: Labels.voiceModelMissing
        case .helperStopped: Labels.voiceStopped
        }
    }
}
