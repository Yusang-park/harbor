import AppKit
import HarborCore
import SwiftUI

/// The ⌃Space window: a first message, images, a folder and an agent for a new session.
@MainActor
final class NewSessionDraft: ObservableObject, KeyOverlay {
    enum Field: CaseIterable { case message, folder, agent }

    @Published var text: String
    @Published var field = Field.message
    @Published var folderIndex = 0
    enum Starter: CaseIterable {
        case claude, codex, shell
        var title: String {
            switch self {
            case .claude: Labels.claudeCode
            case .codex: Labels.codex
            case .shell: Labels.shell
            }
        }
    }

    @Published var agent = Starter.claude
    @Published private(set) var folders: [String]
    let attachments = Attachments()
    let slot: String
    private let onStart: (String, String?) -> Void
    private let onClose: () -> Void

    init(text: String = "", folders: [String], slot: String, onStart: @escaping (String, String?) -> Void, onClose: @escaping () -> Void) {
        self.text = text
        self.folders = folders
        self.slot = slot
        self.onStart = onStart
        self.onClose = onClose
    }

    var folder: String { folders[folderIndex] }

    func handle(_ event: NSEvent) -> Bool {
        let shortcut = Shortcut(event)
        if shortcut == Shortcut(53, []) { onClose(); return true }
        if shortcut == Shortcut(48, []) || shortcut == Shortcut(48, .shift) {
            let all = Field.allCases, step = shortcut == Shortcut(48, []) ? 1 : all.count - 1
            field = all[(all.firstIndex(of: field)! + step) % all.count]
            return true
        }
        if field != .message, shortcut == Shortcut(123, []) || shortcut == Shortcut(124, []) {
            step(field, by: shortcut == Shortcut(124, []) ? 1 : -1)
            return true
        }
        switch ComposeKeys.handle(event, attachments: attachments) {
        case .submit: start(); return true
        case .handled: return true
        case .pass: return field != .message
        }
    }

    func close() { onClose() }

    /// Moves the cursor to a folder or agent field and changes its value, by key or by click.
    func step(_ field: Field, by step: Int) {
        self.field = field
        if field == .folder { stepFolder(step) } else {
            let all = Starter.allCases
            agent = all[(all.firstIndex(of: agent)! + step + all.count) % all.count]
        }
    }

    /// Past the last folder comes the folder picker.
    private func stepFolder(_ step: Int) {
        let next = folderIndex + step
        guard next == folders.count else { return folderIndex = (next + folders.count) % folders.count }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        folders.removeAll { $0 == url.path }
        folders.insert(url.path, at: 0)
        folderIndex = 0
    }

    func start() {
        let message = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let images = attachments.files.map(\.path)
        let command: String?
        switch agent {
        case .shell: command = message.isEmpty ? nil : message
        case .claude:
            let prompt = ([message] + images).filter { !$0.isEmpty }.joined(separator: "\n")
            command = prompt.isEmpty ? "claude" : "claude " + shellQuote(prompt)
        case .codex:
            command = (["codex"] + images.map { "-i " + shellQuote($0) } + (message.isEmpty ? [] : [shellQuote(message)])).joined(separator: " ")
        }
        onStart(folder, command)
    }
}

struct NewSessionPanel: View {
    @ObservedObject var draft: NewSessionDraft
    @FocusState private var isTyping: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.5).onTapGesture { draft.close() }
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    TextField("", text: $draft.text, prompt: Text(Labels.firstMessage).foregroundStyle(Color.theme(\.dim)), axis: .vertical)
                        .textFieldStyle(.plain).font(.mono(15)).lineLimit(2...10).focused($isTyping)
                    AttachmentStrip(attachments: draft.attachments)
                }
                .padding(20)
                .border(draft.field == .message ? Color.theme(\.accent) : Color.clear)
                HorizontalLine()
                HStack(spacing: 8) {
                    ChoiceField(title: Labels.folder + "  ←→ · " + Labels.otherFolder, value: (draft.folder as NSString).abbreviatingWithTildeInPath, isActive: draft.field == .folder) { draft.step(.folder, by: $0) }
                    ChoiceField(title: Labels.agent, value: draft.agent.title, isActive: draft.field == .agent) { draft.step(.agent, by: $0) }
                    ChoiceField(title: Labels.slot, value: draft.slot, isActive: false)
                    Spacer()
                }
                .padding(.horizontal, 8).padding(.vertical, 6)
                HorizontalLine()
                HStack(spacing: 24) {
                    KeyAction(keys: "Enter", title: Labels.start) { draft.start() }
                    KeyAction(keys: "Tab", title: Labels.change) { draft.field = draft.field == .message ? .folder : .message }
                    KeyAction(keys: "⌃V", title: Labels.pasteImage) { _ = draft.attachments.paste() }
                    KeyAction(keys: "Esc", title: Labels.close) { draft.close() }
                    Spacer()
                }
                .padding(.horizontal, 20).frame(height: 48)
            }
            .frame(width: 960)
            .background(Color.theme(\.popover))
            .border(Color.theme(\.accent))
            .padding(.bottom, 80)
        }
        .font(.mono(14))
        .foregroundStyle(Color.theme(\.text))
        .onShown { isTyping = true }
        .onChange(of: draft.field) { _, field in isTyping = field == .message }
        .onChange(of: isTyping) { _, typing in if typing { draft.field = .message } }
    }
}
