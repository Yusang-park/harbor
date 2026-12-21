import SwiftUI

/// One speech model in Settings: its name and size, and what can be done with it.
struct VoiceModelRow: View {
    let model: VoiceModel
    let isInUse: Bool
    let isDownloaded: Bool
    /// The share downloaded so far, while a download runs.
    let progress: Double?
    let onUse: () -> Void
    let onDownload: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.title)
                    Text(Labels.voiceModelDetail(model)).font(.mono(12)).foregroundStyle(Color.theme(\.muted))
                }
                Spacer()
                if let progress {
                    Text(Labels.downloading(Int(progress * 100))).foregroundStyle(Color.theme(\.muted))
                } else if isInUse, isDownloaded {
                    Text(Labels.inUse).foregroundStyle(Color.theme(\.green))
                } else if isDownloaded {
                    KeyAction(keys: nil, title: Labels.delete, action: onDelete)
                    KeyAction(keys: nil, title: Labels.use, action: onUse)
                } else {
                    KeyAction(keys: nil, title: Labels.download, action: onDownload)
                }
            }
            .padding(.horizontal, 14).frame(height: 56)
            HorizontalLine()
        }
    }
}
