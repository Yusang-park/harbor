import SwiftUI

struct SettingsPanel: View {
    @ObservedObject var screen: SettingsScreen
    @ObservedObject var settings: SettingsStore
    @ObservedObject var accounts: AccountStore
    @ObservedObject var voiceModels: VoiceModels
    var onAddAccount: () -> Void = {}

    private static let sessionActions: [ShortcutAction] = [.newSession, .closeSession, .split, .toggleLongTerm, .focusLeft, .focusRight, .focusUp, .focusDown]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 24) {
                Text(Labels.settings)
                if let note = screen.note { Text(note).foregroundStyle(Color.theme(\.yellow)) }
                Spacer()
                KeyAction(keys: "Esc", title: Labels.close) { screen.close() }
            }
            // Room for the window buttons.
            .padding(.leading, 84).padding(.trailing, 24).frame(height: 48)
            HorizontalLine()
            ScrollView {
                HStack(alignment: .top, spacing: 100) {
                    VStack(spacing: 44) {
                        SettingSection(title: Labels.terminal) {
                            SettingRow(title: Labels.fontSize) {
                                HStack(spacing: 12) {
                                    fontStep("−", by: -1)
                                    Text("\(Int(settings.terminalFontSize))").frame(width: 24)
                                    fontStep("+", by: 1)
                                }
                            }
                        }
                        SettingSection(title: Labels.language) {
                            SettingRow(title: Labels.languageDetail) {
                                HStack(spacing: 8) {
                                    ForEach(Language.allCases, id: \.self) { language in
                                        choice(language.title, settings.language == language) { settings.setLanguage(language) }
                                    }
                                }
                            }
                        }
                        SettingSection(title: Labels.claudeAccounts) {
                            ForEach(accounts.accounts) { account in
                                SettingRow(title: accountName(account)) {
                                    HStack(spacing: 8) {
                                        if account != .standard && account.id != accounts.selected {
                                            choice(Labels.remove, false) { accounts.remove(account) }
                                        }
                                        choice(account.id == accounts.selected ? Labels.inUse : Labels.use, account.id == accounts.selected) {
                                            accounts.choose(account)
                                        }
                                    }
                                }
                            }
                            SettingRow(title: Labels.addAccountDetail) { choice(Labels.addAccount, false, onAddAccount) }
                            Text(Labels.accountDetail).font(.mono(12)).foregroundStyle(Color.theme(\.muted))
                                .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 14).padding(.top, 10)
                        }
                        SettingSection(title: Labels.translateAndRevise) {
                            SettingRow(title: Labels.model) {
                                HStack(spacing: 8) { ForEach(AssistantModel.allCases, id: \.self, content: modelButton) }
                            }
                        }
                        SettingSection(title: Labels.voice) {
                            shortcutRow(.dictate)
                            SettingRow(title: Labels.submitsDictation) {
                                HStack(spacing: 8) {
                                    choice(Labels.on, settings.submitsDictation) { settings.setSubmitsDictation(true) }
                                    choice(Labels.off, !settings.submitsDictation) { settings.setSubmitsDictation(false) }
                                }
                            }
                            SettingRow(title: Labels.keepsVoiceModel) {
                                HStack(spacing: 8) {
                                    choice(Labels.on, settings.keepsVoiceModel) { settings.setKeepsVoiceModel(true) }
                                    choice(Labels.off, !settings.keepsVoiceModel) { settings.setKeepsVoiceModel(false) }
                                }
                            }
                        }
                        SettingSection(title: Labels.voiceModel) {
                            ForEach(VoiceModel.allCases, id: \.self) { model in
                                VoiceModelRow(model: model, isInUse: settings.voiceModel == model,
                                              isDownloaded: voiceModels.downloaded.contains(model), progress: voiceModels.progress[model],
                                              onUse: { settings.setVoiceModel(model) },
                                              onDownload: { voiceModels.download(model) },
                                              onDelete: { voiceModels.delete(model) })
                            }
                        }
                        section(Labels.sessions, Self.sessionActions)
                    }
                    VStack(spacing: 44) {
                        SettingSection(title: Labels.tabs) {
                            ForEach([ShortcutAction.newTab, .nextTab, .previousTab], id: \.self, content: shortcutRow)
                            SettingRow(title: Labels.openByNumber) { fixedKeys("⌘1 – ⌘9") }
                            SettingRow(title: Labels.sessionLimit) {
                                HStack(spacing: 12) {
                                    stepButton("−", by: -1)
                                    Text("\(settings.sessionLimit)").frame(width: 24)
                                    stepButton("+", by: 1)
                                }
                            }
                        }
                        SettingSection(title: Labels.waitingSessions) {
                            shortcutRow(.nextWaiting)
                            shortcutRow(.dismissWaiting)
                            SettingRow(title: Labels.openByNumber) { fixedKeys("⌥1 – ⌥9") }
                        }
                        section(Labels.tools, [.translate, .newTodo, .settings])
                        KeyAction(keys: Labels.restore, title: Labels.restoreDetail) { settings.restoreShortcuts() }
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: 1500)
                .padding(48)
                .frame(maxWidth: .infinity)
            }
        }
        .font(.mono(14))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.background))
    }

    private func section(_ title: String, _ actions: [ShortcutAction]) -> some View {
        SettingSection(title: title) { ForEach(actions, id: \.self, content: shortcutRow) }
    }

    private func fixedKeys(_ keys: String) -> some View { Text(keys).font(.mono(12)).foregroundStyle(Color.theme(\.dim)) }

    private func fontStep(_ sign: String, by step: Double) -> some View {
        Button { settings.setFontSize(settings.terminalFontSize + step) } label: { KeyCap(keys: sign).contentShape(Rectangle()) }
            .buttonStyle(.plain)
        .hoverable()
    }

    private func stepButton(_ sign: String, by step: Int) -> some View {
        Button { settings.limitSessions(to: settings.sessionLimit + step) } label: { KeyCap(keys: sign).contentShape(Rectangle()) }
            .buttonStyle(.plain)
        .hoverable()
    }

    private func accountName(_ account: ClaudeAccount) -> String {
        guard let signedIn = account.signedIn else { return Labels.notSignedIn }
        return signedIn.organization.map { "\(signedIn.email) · \($0)" } ?? signedIn.email
    }

    private func modelButton(_ model: AssistantModel) -> some View {
        choice(model.title, settings.assistantModel == model) { settings.choose(model) }
    }

    private func choice(_ title: String, _ isChosen: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.mono(13)).padding(.horizontal, 12).padding(.vertical, 5)
                .background(isChosen ? Color.theme(\.raised) : .clear)
                .border(isChosen ? Color.theme(\.accent) : Color.theme(\.line))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
        .foregroundStyle(Color.theme(isChosen ? \.text : \.muted))
    }

    private func shortcutRow(_ action: ShortcutAction) -> some View {
        Button { screen.record(action) } label: {
            SettingRow(title: action.title) {
                if screen.recording == action {
                    Text(Labels.pressNewKeys).font(.mono(12)).foregroundStyle(Color.theme(\.accent))
                        .padding(.horizontal, 10).padding(.vertical, 4).border(Color.theme(\.accent))
                } else if let shortcut = settings.shortcuts[action] {
                    KeyCap(keys: shortcut.label)
                } else {
                    fixedKeys(Labels.none)
                }
            }
            .background(screen.recording == action ? Color.theme(\.raised) : .clear)
        }
        .buttonStyle(.plain)
        .hoverable()
    }
}
