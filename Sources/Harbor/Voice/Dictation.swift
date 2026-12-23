import AppKit
import AVFoundation
import Carbon.HIToolbox
import HarborCore

/// Built-in dictation. The text always goes to the session that had the cursor when speaking began,
/// even if the cursor or the screen changes before it is ready.
@MainActor
final class Dictation {
    /// Where the text goes: a session, or the text field of an open window.
    private enum Destination { case pane(sessionID: String, paneID: String), field(NSTextView) }
    private enum Phase { case idle, recording(Destination) }

    private static let submitDelay: TimeInterval = 0.08
    /// While speaking, what was said so far is written down this often and shown in the badge.
    private static let draftInterval: TimeInterval = 1
    private static let draftShortest: Double = 0.8
    private var draftTimer: Timer?
    private var isDrafting = false
    /// What was typed into the session so far while speaking. The keys go out in order on one queue.
    private var typed = ""
    private let typing = DispatchQueue(label: "harbor.dictation.typing")
    private let store: WorkspaceStore
    private let settings: SettingsStore
    private let recorder = VoiceRecorder()
    /// The microphone takes about half a second to start, so it starts here while the sound and the badge already show.
    private let audio = DispatchQueue(label: "harbor.dictation.audio")
    let helper = VoiceHelper()
    private let indicator = RecordingIndicator()
    private var phase = Phase.idle
    /// The text field of an open window, if one has the cursor.
    var fieldTarget: () -> NSTextView? = { nil }
    /// Where the backquote is a letter, it is typed instead of starting dictation. False when it is not typed anywhere.
    var typesBackquote: () -> Bool = { false }
    private static let backquote = Shortcut(50, [])
    private var hotKey: EventHotKeyRef?
    private var escapeMonitor: Any?
    private static var shared: Dictation?

    private let models: VoiceModels

    init(store: WorkspaceStore, settings: SettingsStore, models: VoiceModels) {
        self.models = models
        self.store = store
        self.settings = settings
        indicator.endKeys = { [settings] in settings.shortcuts[.dictate]?.label }
    }

    func start() {
        Self.shared = self
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { Dictation.shared?.toggle() }
            return noErr
        }, 1, &spec, nil, nil)
        registerHotKey()
        applyKeepsLoaded()
        indicator.warmUp()
        if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized { audio.async { [recorder] in recorder.warmUp() } }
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

    /// Kept in memory on request. Otherwise the model loads while the first words are spoken.
    /// Applies the chosen model and whether it stays in memory. A new model replaces the running one.
    func applyKeepsLoaded() {
        if helper.model != settings.voiceModel {
            helper.stop()
            helper.model = settings.voiceModel
        }
        helper.keepsLoaded = settings.keepsVoiceModel
        guard models.downloaded.contains(settings.voiceModel) else { return }
        if settings.keepsVoiceModel { helper.start() }
        helper.stayLoaded()
    }

    private func toggle() {
        switch phase {
        case .idle:
            if NSApp.isActive, settings.shortcuts[.dictate] == Self.backquote, typesBackquote() { return }
            begin()
        case .recording(let destination): finish(destination)
        }
    }

    private func begin() {
        let field = NSApp.isActive ? fieldTarget() : nil
        let session = NSApp.isActive ? store.focusedID : nil
        guard field != nil || session != nil else { return NSSound.beep() }
        guard helper.isInstalled else { return report(VoiceError.notInstalled) }
        guard models.downloaded.contains(settings.voiceModel) else { return report(VoiceError.modelMissing) }
        // Already allowed, recording starts on this key press, without a round trip for permission.
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .authorized else {
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                DispatchQueue.main.async { [weak self] in
                    guard let self, case .idle = self.phase else { return }
                    guard granted else { return self.report(VoiceError.microphone) }
                    self.record(field: field, session: session)
                }
            }
            return
        }
        record(field: field, session: session)
    }

    private func record(field: NSTextView?, session: String?) {
        indicator.started()
        let pressed = Date()
        audio.async { [recorder] in
            do {
                try recorder.start()
                NSLog("Harbor dictation: microphone ready %.2fs after the key", Date().timeIntervalSince(pressed))
            } catch {
                DispatchQueue.main.async { [weak self] in
                    self?.cancel()
                    self?.report(error)
                }
            }
        }
        helper.start()
        helper.stayLoaded()
        if let field {
            phase = .recording(.field(field))
        } else if let session {
            phase = .recording(.pane(sessionID: session, paneID: Tmux.activePane(session)))
            store.voiceTargetID = session
        }
        store.isTranscribing = false
        typed = ""
        watchEscape()
        startDrafts()
    }

    /// The model writes about ten seconds of speech in half a second, so the whole recording so far is written again each time.
    /// One draft at a time: a slow one is not queued behind another.
    private func startDrafts() {
        draftTimer = Timer.scheduledTimer(withTimeInterval: Self.draftInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.draft() }
        }
    }

    private func draft() {
        guard case .recording = phase, !isDrafting, let heard = try? recorder.soFar(shortest: Self.draftShortest) else { return }
        isDrafting = true
        helper.transcribe(heard.url) { [weak self] result in
            try? FileManager.default.removeItem(at: heard.url)
            guard let self else { return }
            isDrafting = false
            guard case .recording(let destination) = phase, case .success(let text) = result else { return }
            switch destination {
            case .pane(_, let paneID): type(text, into: paneID)
            case .field: indicator.draft = text
            }
        }
    }

    /// Brings the session's input from what was typed to `text`, erasing only what changed.
    private func type(_ text: String, into pane: String) {
        let edit = LiveTyping.edit(from: typed, to: text)
        typed = text
        typing.async { Tmux.type(erasing: edit.erase, edit.insert, into: pane) }
    }

    private func stopDrafts() {
        draftTimer?.invalidate()
        draftTimer = nil
    }

    private func finish(_ destination: Destination) {
        phase = .idle
        stopDrafts()
        stopWatchingEscape()
        let recording: (url: URL, seconds: Double)?
        do { recording = try audio.sync { [recorder] in try recorder.stop() } } catch {
            indicator.cancelled()
            return report(error)
        }
        guard let recording, recording.seconds > 0.3 else {
            indicator.cancelled()
            return store.voiceTargetID = nil
        }
        indicator.ended()
        store.isTranscribing = true
        helper.transcribe(recording.url) { [weak self] result in
            try? FileManager.default.removeItem(at: recording.url)
            guard let self else { return }
            if case .pane(let sessionID, _) = destination, self.store.voiceTargetID == sessionID { self.store.voiceTargetID = nil }
            self.store.isTranscribing = false
            self.indicator.hide()
            switch result {
            case .failure(let error): self.report(error)
            case .success(let text):
                switch destination {
                case .pane(_, let paneID): self.deliver(text, to: paneID)
                case .field(let editor): editor.insertText(text, replacementRange: editor.selectedRange())
                }
            }
        }
    }

    private func cancel() {
        audio.sync { [recorder] in recorder.cancel() }
        indicator.cancelled()
        stopDrafts()
        // Cancelled, the words typed while speaking go too.
        if case .recording(.pane(_, let paneID)) = phase { type("", into: paneID) }
        phase = .idle
        stopWatchingEscape()
        store.voiceTargetID = nil
    }

    /// The final text replaces the drafts typed while speaking.
    private func deliver(_ text: String, to pane: String) {
        type(text, into: pane)
        typed = ""
        guard !text.isEmpty, settings.submitsDictation else { return }
        typing.async {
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
