import AppKit
import AVFoundation
import Carbon.HIToolbox

/// Built-in dictation. The text always goes to the session that had the cursor when speaking began,
/// even if the cursor or the screen changes before it is ready.
@MainActor
final class Dictation {
    private enum Phase { case idle, recording(sessionID: String, paneID: String) }

    private static let submitDelay: TimeInterval = 0.08
    private let store: WorkspaceStore
    private let settings: SettingsStore
    private let recorder = VoiceRecorder()
    let helper = VoiceHelper()
    private var phase = Phase.idle
    private var hotKey: EventHotKeyRef?
    private var escapeMonitor: Any?
    private static var shared: Dictation?

    init(store: WorkspaceStore, settings: SettingsStore) {
        self.store = store
        self.settings = settings
    }

    func start() {
        Self.shared = self
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { Dictation.shared?.toggle() }
            return noErr
        }, 1, &spec, nil, nil)
        registerHotKey()
        // Loading takes a few seconds, so it happens before the first use.
        helper.start()
    }

    /// The shortcut works in every app, so speaking can end anywhere.
    func registerHotKey() {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = nil
        guard let shortcut = settings.shortcuts[.dictate] else { return }
        let flags = NSEvent.ModifierFlags(rawValue: shortcut.modifiers)
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        RegisterEventHotKey(UInt32(shortcut.keyCode), carbon, EventHotKeyID(signature: OSType(0x4842_5654), id: 1),
                            GetApplicationEventTarget(), 0, &hotKey)
    }

    func stop() { helper.stop() }

    private func toggle() {
        switch phase {
        case .idle: begin()
        case .recording(let sessionID, let paneID): finish(sessionID: sessionID, paneID: paneID)
        }
    }

    private func begin() {
        guard NSApp.isActive, let session = store.focusedID else { return NSSound.beep() }
        guard helper.isInstalled else { return report(VoiceError.notInstalled) }
        AVCaptureDevice.requestAccess(for: .audio) { granted in
            DispatchQueue.main.async { [weak self] in
                guard let self, case .idle = self.phase else { return }
                guard granted else { return self.report(VoiceError.microphone) }
                do { try self.recorder.start() } catch { return self.report(error) }
                self.phase = .recording(sessionID: session, paneID: Tmux.activePane(session))
                self.store.voiceTargetID = session
                self.store.isTranscribing = false
                self.watchEscape()
            }
        }
    }

    private func finish(sessionID: String, paneID: String) {
        phase = .idle
        stopWatchingEscape()
        let recording: (url: URL, seconds: Double)?
        do { recording = try recorder.stop() } catch { return report(error) }
        guard let recording, recording.seconds > 0.3 else { return store.voiceTargetID = nil }
        store.isTranscribing = true
        helper.transcribe(recording.url) { [weak self] result in
            try? FileManager.default.removeItem(at: recording.url)
            guard let self else { return }
            if self.store.voiceTargetID == sessionID { self.store.voiceTargetID = nil }
            self.store.isTranscribing = false
            switch result {
            case .failure(let error): self.report(error)
            case .success(let text): self.deliver(text, to: paneID)
            }
        }
    }

    private func cancel() {
        recorder.cancel()
        phase = .idle
        stopWatchingEscape()
        store.voiceTargetID = nil
    }

    private func deliver(_ text: String, to pane: String) {
        guard !text.isEmpty else { return }
        let submits = settings.submitsDictation
        DispatchQueue.global().async {
            guard Tmux.paste(text, into: pane) else { return DispatchQueue.main.async { NSSound.beep() } }
            guard submits else { return }
            Thread.sleep(forTimeInterval: Self.submitDelay)
            Tmux.run(["send-keys", "-t", pane, "Enter"])
        }
    }

    private func watchEscape() {
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            MainActor.assumeIsolated { self?.cancel() }
            return nil
        }
    }

    private func stopWatchingEscape() {
        escapeMonitor.map(NSEvent.removeMonitor)
        escapeMonitor = nil
    }

    private func report(_ error: Error) {
        store.voiceTargetID = nil
        let alert = NSAlert()
        alert.messageText = Labels.voiceFailed
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }
}
