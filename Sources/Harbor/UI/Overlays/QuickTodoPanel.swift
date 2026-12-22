import AppKit
import HarborCore
import SwiftUI

/// The ⌘N window: a todo in words, by voice or with images, filed under a project, with a day if it has one.
/// The same window changes an existing todo.
@MainActor
final class TodoDraft: ObservableObject, KeyOverlay {
    enum Field: CaseIterable { case text, project, due }

    @Published var text: String
    @Published var due: String
    @Published var projectIndex: Int
    @Published var field = Field.text
    @Published private(set) var problem: String?
    let projects: [String]
    let attachments = Attachments()
    let original: TodoItem?
    private let onSave: (TodoDraft) -> Void
    private let onClose: () -> Void

    init(_ item: TodoItem?, projects: [String], onSave: @escaping (TodoDraft) -> Void, onClose: @escaping () -> Void) {
        original = item
        var projects = projects
        if let project = item?.project, !projects.contains(project) { projects.insert(project, at: 0) }
        self.projects = projects
        text = item?.title ?? ""
        due = item?.due ?? ""
        projectIndex = item?.project.flatMap(projects.firstIndex) ?? 0
        self.onSave = onSave
        self.onClose = onClose
        item?.images.forEach { attachments.add(URL(filePath: $0)) }
    }

    var title: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var project: String { projects[projectIndex] }
    /// Nil when no day was given.
    var dueDay: String? { due.trimmingCharacters(in: .whitespaces).isEmpty ? nil : DueDate.parse(due) }

    func close() { onClose() }

    /// Moves the cursor to the project field and changes the project, by key or by click.
    func stepProject(by step: Int) {
        field = .project
        projectIndex = (projectIndex + step + projects.count) % projects.count
    }

    func save() {
        guard !title.isEmpty else { return NSSound.beep() }
        guard due.trimmingCharacters(in: .whitespaces).isEmpty || dueDay != nil else { return problem = Labels.dueInvalid }
        onSave(self)
    }

    func handle(_ event: NSEvent) -> Bool {
        switch Shortcut(event) {
        case Shortcut(53, []): close(); return true
        case Shortcut(48, []):
            field = Field.allCases[(Field.allCases.firstIndex(of: field)! + 1) % Field.allCases.count]
            return true
        case Shortcut(48, .shift):
            field = Field.allCases[(Field.allCases.firstIndex(of: field)! + Field.allCases.count - 1) % Field.allCases.count]
            return true
        case Shortcut(123, []) where field == .project: stepProject(by: -1); return true
        case Shortcut(124, []) where field == .project: stepProject(by: 1); return true
        default: break
        }
        switch ComposeKeys.handle(event, attachments: attachments) {
        case .submit: save(); return true
        case .handled: return true
        case .pass: return field == .project
        }
    }
}

struct QuickTodoPanel: View {
    @ObservedObject var draft: TodoDraft
    let voiceKeys: String?
    @FocusState private var focus: TodoDraft.Field?

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).onTapGesture { draft.close() }
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(draft.original == nil ? Labels.newTodo : Labels.editTodo).fontWeight(.bold)
                    if let problem = draft.problem { Text(problem).foregroundStyle(Color.theme(\.yellow)).padding(.leading, 16) }
                }
                .padding(.horizontal, 20).frame(height: 48)
                HorizontalLine()
                VStack(alignment: .leading, spacing: 12) {
                    TextField("", text: $draft.text, prompt: Text(Labels.todoHint).foregroundStyle(Color.theme(\.dim)), axis: .vertical)
                        .textFieldStyle(.plain).font(.mono(15)).lineLimit(2...8).focused($focus, equals: .text)
                    AttachmentStrip(attachments: draft.attachments)
                }
                .padding(20)
                HorizontalLine()
                HStack(spacing: 8) {
                    ChoiceField(title: Labels.project, value: draft.project, isActive: draft.field == .project) { draft.stepProject(by: $0) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(Labels.dueDay).font(.mono(11)).foregroundStyle(Color.theme(\.dim))
                        TextField("", text: $draft.due, prompt: Text(Labels.dueHint).foregroundStyle(Color.theme(\.dim)))
                            .textFieldStyle(.plain).frame(width: 220).focused($focus, equals: .due)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .border(draft.field == .due ? Color.theme(\.accent) : Color.clear)
                    Spacer()
                }
                .padding(8)
                HorizontalLine()
                HStack(spacing: 24) {
                    KeyAction(keys: "Enter", title: Labels.save) { draft.save() }
                    KeyAction(keys: "Tab", title: Labels.todoFields) { draft.field = .project }
                    if let voiceKeys { KeyAction(keys: voiceKeys, title: Labels.voice) {} }
                    KeyAction(keys: "⌃V", title: Labels.pasteImage) { _ = draft.attachments.paste() }
                    KeyAction(keys: "Esc", title: Labels.close) { draft.close() }
                    Spacer()
                }
                .padding(.horizontal, 20).frame(height: 48)
            }
            .frame(width: 780)
            .background(Color.theme(\.popover))
            .border(Color.theme(\.accent))
        }
        .font(.mono(14))
        .foregroundStyle(Color.theme(\.text))
        .onShown { focus = .text }
        .onChange(of: draft.field) { _, field in focus = field == .project ? nil : field }
        .onChange(of: focus) { _, field in if let field { draft.field = field } }
    }
}

/// The same todo form, docked beside the sidebar instead of over the sessions. It runs the full height,
/// and a todo already saved can start a session or be completed from it.
struct DockedTodoEditor: View {
    static let width: CGFloat = 480
    @ObservedObject var draft: TodoDraft
    let voiceKeys: String?
    let onStart: (() -> Void)?
    let onComplete: (() -> Void)?
    let onAutomate: (() -> Void)?
    @FocusState private var focus: TodoDraft.Field?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(draft.original == nil ? Labels.newTodo : Labels.editTodo).fontWeight(.bold)
                Spacer()
                KeyAction(keys: "Esc", title: Labels.close) { draft.close() }
            }
            .padding(.horizontal, 20).frame(height: 38)
            HorizontalLine()
            VStack(alignment: .leading, spacing: 22) {
                if let problem = draft.problem { Text(problem).foregroundStyle(Color.theme(\.yellow)) }
                field(Labels.todo, isActive: draft.field == .text) {
                    TextField("", text: $draft.text, prompt: Text(Labels.todoHint).foregroundStyle(Color.theme(\.dim)), axis: .vertical)
                        .textFieldStyle(.plain).font(.mono(15)).lineLimit(3...14).focused($focus, equals: .text)
                }
                ChoiceField(title: Labels.project, value: draft.project, isActive: draft.field == .project) { draft.stepProject(by: $0) }
                field(Labels.dueDay, isActive: draft.field == .due) {
                    TextField("", text: $draft.due, prompt: Text(Labels.dueHint).foregroundStyle(Color.theme(\.dim)))
                        .textFieldStyle(.plain).focused($focus, equals: .due)
                }
                AttachmentStrip(attachments: draft.attachments)
            }
            .padding(20)
            Spacer(minLength: 0)
            HorizontalLine()
            HStack(spacing: 18) {
                KeyAction(keys: "Enter", title: Labels.save) { draft.save() }
                KeyAction(keys: "Tab", title: Labels.todoFields) { draft.field = .project }
                if let onStart { KeyAction(keys: nil, title: Labels.startSession, action: onStart) }
                if let onComplete { KeyAction(keys: nil, title: Labels.done, action: onComplete) }
                if let onAutomate { KeyAction(keys: nil, title: Labels.toAutomation, action: onAutomate) }
                Spacer()
            }
            .padding(.horizontal, 20).frame(height: 48)
            HStack(spacing: 18) {
                if let voiceKeys { KeyAction(keys: voiceKeys, title: Labels.voice) {} }
                KeyAction(keys: "⌃V", title: Labels.pasteImage) { _ = draft.attachments.paste() }
                Spacer()
            }
            .padding(.horizontal, 20).padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .font(.mono(14))
        .foregroundStyle(Color.theme(\.text))
        .background(Color.theme(\.popover))
        .overlay(alignment: .trailing) { Color.theme(\.accent).frame(width: 1) }
        .onShown { focus = .text }
        .onChange(of: draft.field) { _, field in focus = field == .project ? nil : field }
        .onChange(of: focus) { _, field in if let field { draft.field = field } }
    }

    private func field<Content: View>(_ title: String, isActive: Bool, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.mono(11)).foregroundStyle(Color.theme(\.dim))
            content()
                .padding(.horizontal, 12).padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.theme(\.background))
                .border(isActive ? Color.theme(\.accent) : Color.theme(\.line))
        }
    }
}
