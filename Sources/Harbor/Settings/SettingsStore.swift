import Foundation
import HarborCore

enum AssistantModel: String, Codable, CaseIterable {
    case haiku, sonnet, opus
    var title: String { rawValue.capitalized }
}

/// Choices made on the settings screen, kept in settings.json.
@MainActor
final class SettingsStore: ObservableObject {
    private struct Entry: Codable { let action: ShortcutAction; let shortcut: Shortcut? }
    private struct Saved: Codable { let assistantModel: AssistantModel; let shortcuts: [Entry]; let sessionLimit: Int?; let submitsDictation: Bool?; let keepsVoiceModel: Bool?; let language: Language?; let fontSize: Double?; let voiceModel: VoiceModel?; let sidebarWidth: Double? }
    static let sessionLimits = 1...(TabLayout.columnCount * 2)

    @Published private(set) var assistantModel = AssistantModel.sonnet
    @Published private(set) var submitsDictation = true
    @Published private(set) var keepsVoiceModel = false
    @Published private(set) var voiceModel = VoiceModel.qwen3Large
    /// How wide the sidebar opens, as last dragged or changed with ⌘+ and ⌘−.
    private(set) var sidebarWidth = SidebarSize.standard
    @Published private(set) var language = Language.system
    var onLanguageChange: () -> Void = {}
    var onVoiceModelChange: () -> Void = {}
    /// Called after a shortcut changes.
    var onShortcutsChange: () -> Void = {}
    @Published private(set) var sessionLimit = TabLayout.columnCount
    /// The terminal font size chosen in Harbor; without one, the Ghostty config's.
    @Published private(set) var fontSize: Double?
    static let fontSizes = 9.0...36.0
    /// The font size in the person's Ghostty config.
    var ghosttyFontSize = 0.0
    /// The size terminals are drawn at.
    var terminalFontSize: Double { fontSize ?? ghosttyFontSize }
    var onFontSizeChange: () -> Void = {}
    @Published private(set) var shortcuts = Dictionary(uniqueKeysWithValues: ShortcutAction.allCases.map { ($0, $0.standard) })

    func load() {
        guard FileManager.default.fileExists(atPath: Paths.settings.path) else { return }
        do {
            let saved = try JSONDecoder().decode(Saved.self, from: Data(contentsOf: Paths.settings))
            assistantModel = saved.assistantModel
            if let limit = saved.sessionLimit { sessionLimit = limit }
            if let submits = saved.submitsDictation { submitsDictation = submits }
            if let keeps = saved.keepsVoiceModel { keepsVoiceModel = keeps }
            if let chosen = saved.voiceModel { voiceModel = chosen }
            if let chosen = saved.language { language = chosen }
            fontSize = saved.fontSize
            if let width = saved.sidebarWidth { sidebarWidth = SidebarSize.clamp(width) }
            for entry in saved.shortcuts { shortcuts[entry.action] = entry.shortcut }
        } catch { NSLog("Harbor could not read the settings: \(error)") }
    }

    func action(for shortcut: Shortcut) -> ShortcutAction? { shortcuts.first { $0.value == shortcut }?.key }

    func choose(_ model: AssistantModel) {
        assistantModel = model
        save()
    }

    func setSubmitsDictation(_ value: Bool) {
        submitsDictation = value
        save()
    }

    func setSidebarWidth(_ value: Double) {
        sidebarWidth = SidebarSize.clamp(value)
        save()
    }

    func setVoiceModel(_ value: VoiceModel) {
        guard value != voiceModel else { return }
        voiceModel = value
        save()
        onVoiceModelChange()
    }

    func setKeepsVoiceModel(_ value: Bool) {
        keepsVoiceModel = value
        save()
        onVoiceModelChange()
    }

    func setLanguage(_ value: Language) {
        guard value != language else { return }
        language = value
        save()
        onLanguageChange()
    }

    func setFontSize(_ size: Double) {
        guard Self.fontSizes.contains(size) else { return }
        fontSize = size
        save()
        onFontSizeChange()
    }

    func limitSessions(to count: Int) {
        guard Self.sessionLimits.contains(count) else { return }
        sessionLimit = count
        save()
    }

    /// Gives the shortcut to the action. Returns the action that lost it.
    @discardableResult
    func assign(_ shortcut: Shortcut?, to action: ShortcutAction) -> ShortcutAction? {
        let previous = shortcut.flatMap { self.action(for: $0) }.flatMap { $0 == action ? nil : $0 }
        if let previous { shortcuts[previous] = nil }
        shortcuts[action] = shortcut
        save()
        onShortcutsChange()
        return previous
    }

    func restoreShortcuts() {
        shortcuts = Dictionary(uniqueKeysWithValues: ShortcutAction.allCases.map { ($0, $0.standard) })
        save()
        onShortcutsChange()
    }

    private func save() {
        let entries = ShortcutAction.allCases.map { Entry(action: $0, shortcut: shortcuts[$0]) }
        do { try JSONEncoder().encode(Saved(assistantModel: assistantModel, shortcuts: entries, sessionLimit: sessionLimit, submitsDictation: submitsDictation, keepsVoiceModel: keepsVoiceModel, language: language, fontSize: fontSize, voiceModel: voiceModel, sidebarWidth: sidebarWidth)).write(to: Paths.settings, options: .atomic) }
        catch { NSLog("Harbor could not save the settings: \(error)") }
    }
}
