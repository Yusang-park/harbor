import AppKit
import HarborCore

/// Sends Handy's text to the session that had the cursor when the recording started.
///
/// Handy pastes with synthetic Cmd+V and Return key events. Harbor recognises them by the sending
/// process, takes them out of the event stream and delivers the text through tmux instead.
@MainActor
final class HandyBridge {
    private struct Destination { let sessionID: String; let paneID: String }
    private static let bundleID = "com.pais.handy"
    private static let vKey: UInt16 = 9
    private static let returnKey: UInt16 = 36
    private static let submitDelay: TimeInterval = 0.08

    private let store: WorkspaceStore
    private let log = LogTail(url: Paths.handyLog)
    private let queue = DispatchQueue(label: "harbor.voice")
    private var tracker = VoiceTargetTracker<Destination>()
    private var monitor: Any?

    init(store: WorkspaceStore) { self.store = store }

    func start() {
        log.onLine = { [weak self] line in self?.handle(line) }
        log.start()
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            return MainActor.assumeIsolated { self.intercept(event) ? nil : event }
        }
    }

    private func handle(_ line: String) {
        guard let event = HandyLogEvent.parse(line) else { return }
        tracker.handle(event) {
            guard NSApp.isActive, let session = store.focused else { return nil }
            return Destination(sessionID: session.id, paneID: Tmux.activePane(session.id))
        }
        if event != .keyPressed { store.voiceTargetID = tracker.target?.sessionID }
    }

    private func intercept(_ event: NSEvent) -> Bool {
        guard let target = tracker.target, isFromHandy(event) else { return false }
        guard event.type == .keyDown else { return true }
        if event.keyCode == Self.vKey, event.modifierFlags.contains(.command) {
            guard let text = NSPasteboard.general.string(forType: .string) else { return true }
            store.voiceTargetID = nil
            queue.async {
                if !Tmux.paste(text, into: target.paneID) { DispatchQueue.main.async { NSSound.beep() } }
            }
        } else if event.keyCode == Self.returnKey {
            queue.async {
                Thread.sleep(forTimeInterval: Self.submitDelay)
                Tmux.run(["send-keys", "-t", target.paneID, "Enter"])
            }
        }
        return true
    }

    private func isFromHandy(_ event: NSEvent) -> Bool {
        guard let pid = event.cgEvent?.getIntegerValueField(.eventSourceUnixProcessID), pid > 0 else { return false }
        return NSRunningApplication(processIdentifier: pid_t(pid))?.bundleIdentifier == Self.bundleID
    }
}
