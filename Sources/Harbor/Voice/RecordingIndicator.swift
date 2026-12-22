import AppKit
import AVFoundation
import SwiftUI

/// A small panel at the bottom of the screen while dictation listens or writes, above every app,
/// since the shortcut works in every app. A sound marks the start and the end.
@MainActor
final class RecordingIndicator: ObservableObject {
    enum State { case recording, transcribing }

    /// Loaded ahead, so the sound plays the moment the key is pressed.
    private static let startSound = player("Glass")
    private static let endSound = player("Pop")

    private static func player(_ name: String) -> AVAudioPlayer? {
        let player = try? AVAudioPlayer(contentsOf: URL(filePath: "/System/Library/Sounds/\(name).aiff"))
        player?.prepareToPlay()
        return player
    }

    /// Loads the sounds and the panel before the first use.
    func warmUp() {
        _ = Self.startSound
        _ = Self.endSound
        _ = panel
    }
    private static let bottomMargin: CGFloat = 24

    @Published private(set) var state = State.recording
    /// What was said so far, written down while speaking goes on.
    @Published var draft = "" { didSet { if panel.isVisible { fitAfterUpdate() } } }
    var endKeys: () -> String? = { nil }
    private lazy var panel = makePanel()

    func started() {
        draft = ""
        Self.play(Self.startSound)
        show(.recording)
    }

    /// Speaking ended; the text is being written.
    func ended() {
        Self.play(Self.endSound)
        show(.transcribing)
    }

    /// Speaking ended without text to write, or was cancelled.
    func cancelled() {
        Self.play(Self.endSound)
        hide()
    }

    func hide() { panel.orderOut(nil) }

    private static func play(_ sound: AVAudioPlayer?) {
        sound?.currentTime = 0
        sound?.play()
    }

    private func show(_ state: State) {
        self.state = state
        fit()
        fitAfterUpdate()
        panel.orderFrontRegardless()
    }

    /// The text is drawn on the next pass; measured before it, the panel would keep the old height and cut it off.
    private func fitAfterUpdate() { DispatchQueue.main.async { [weak self] in self?.fit() } }

    private func fit() {
        let size = panel.contentView!.fittingSize
        panel.setContentSize(size)
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.minY + Self.bottomMargin))
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.contentView = NSHostingView(rootView: RecordingBadge(indicator: self))
        return panel
    }
}

/// "● 녹음 중 · ` 끝내기", then "받아쓰는 중".
private struct RecordingBadge: View {
    @ObservedObject var indicator: RecordingIndicator

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) { status }
            if !indicator.draft.isEmpty {
                Text(indicator.draft).lineLimit(2).truncationMode(.head)
                    .fixedSize(horizontal: false, vertical: true).frame(width: 560, alignment: .leading)
                    .foregroundStyle(Color.theme(indicator.state == .recording ? \.text : \.muted))
            }
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .padding(.horizontal, 16).padding(.vertical, 9)
        .background(Color.theme(\.popover))
        .overlay(Rectangle().strokeBorder(Color.theme(indicator.state == .recording ? \.red : \.accent), lineWidth: 1))
        .fixedSize()
    }

    @ViewBuilder private var status: some View {
            if indicator.state == .recording {
                TimelineView(.periodic(from: .now, by: 0.5)) { context in
                    Circle().fill(Color.theme(\.red)).frame(width: 9, height: 9)
                        .opacity(Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? 1 : 0.35)
                }
                Text(Labels.recording)
                if let keys = indicator.endKeys() { Text("\(keys) \(Labels.recordingEnd)").foregroundStyle(Color.theme(\.muted)) }
            } else {
                Spinner().foregroundStyle(Color.theme(\.accent))
                Text(Labels.transcribing)
            }
    }
}
