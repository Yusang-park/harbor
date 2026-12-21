import Foundation

/// The speech models dictation can run, all through MLX on this Mac.
enum VoiceModel: String, Codable, CaseIterable {
    case qwen3Large, qwen3Small, whisperTurbo

    var repo: String {
        switch self {
        case .qwen3Large: "mlx-community/Qwen3-ASR-1.7B-8bit"
        case .qwen3Small: "mlx-community/Qwen3-ASR-0.6B-8bit"
        case .whisperTurbo: "mlx-community/whisper-large-v3-turbo"
        }
    }

    var title: String {
        switch self {
        case .qwen3Large: "Qwen3-ASR 1.7B"
        case .qwen3Small: "Qwen3-ASR 0.6B"
        case .whisperTurbo: "Whisper Large v3 Turbo"
        }
    }

    /// Korean, written the way each model takes it.
    var language: String {
        switch self {
        case .qwen3Large, .qwen3Small: "Korean"
        case .whisperTurbo: "ko"
        }
    }

    /// The download size, for progress.
    var bytes: Int64 {
        switch self {
        case .qwen3Large: 2_470_000_000
        case .qwen3Small: 1_010_000_000
        case .whisperTurbo: 1_610_000_000
        }
    }

    /// Where the Hugging Face cache keeps it.
    var folder: URL { Paths.voiceModels.appending(path: "models--" + repo.replacingOccurrences(of: "/", with: "--")) }
}
