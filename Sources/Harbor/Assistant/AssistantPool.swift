import Foundation

/// Keeps one Claude Code process ready for a few minutes after use, so the next answer starts sooner.
@MainActor
final class AssistantPool {
    private static let idleLimit: TimeInterval = 300
    private let settings: SettingsStore
    private var spare: AssistantProcess?
    private var expiry: Timer?

    init(settings: SettingsStore) { self.settings = settings }

    func take() throws -> AssistantProcess {
        let ready = spare
        spare = nil
        expiry?.invalidate()
        if let ready, ready.isRunning, ready.model == settings.assistantModel { return ready }
        return try AssistantProcess(model: settings.assistantModel)
    }

    /// Drops the ready process, such as after the account changes.
    func reset() {
        expiry?.invalidate()
        spare = nil
    }

    func prepareNext() {
        do { spare = try AssistantProcess(model: settings.assistantModel) }
        catch { return NSLog("Harbor could not start Claude Code: \(error)") }
        expiry?.invalidate()
        expiry = Timer.scheduledTimer(withTimeInterval: Self.idleLimit, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.spare = nil }
        }
    }
}
