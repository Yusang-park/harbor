import AppKit
import SwiftUI

/// A small panel at the top of the screen while dictation listens or writes, above every app,
/// since the shortcut works in every app. A sound marks the start and the end.
@MainActor
final class RecordingIndicator: ObservableObject {
    enum State { case recording, transcribing }

    private static let startSound = NSSound(named: "Glass")
    private static let endSound = NSSound(named: "Pop")
    private static let topMargin: CGFloat = 12

    @Published private(set) var state = State.recording
    var endKeys: () -> String? = { nil }
    private lazy var panel = makePanel()

    func started() {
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

    private static func play(_ sound: NSSound?) {
        sound?.stop()
        sound?.play()
    }

    private func show(_ state: State) {
        self.state = state
        let size = panel.contentView!.fittingSize
        panel.setContentSize(size)
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.maxY - size.height - Self.topMargin))
        }
        panel.orderFrontRegardless()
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
        HStack(spacing: 10) {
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
        .font(.mono(13))
        .foregroundStyle(Color.theme(\.text))
        .padding(.horizontal, 16).frame(height: 34)
        .background(Color.theme(\.popover))
        .overlay(Rectangle().strokeBorder(Color.theme(indicator.state == .recording ? \.red : \.accent), lineWidth: 1))
        .fixedSize()
    }
}
