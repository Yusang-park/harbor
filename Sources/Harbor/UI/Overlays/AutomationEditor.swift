import AppKit
import HarborCore
import SwiftUI

/// Adding or changing an automation.
@MainActor
final class AutomationDraft: ObservableObject, KeyOverlay {
    enum Field: CaseIterable { case name, group, folder, time, instruction }

    @Published var field = Field.name
    @Published var name: String
    @Published var group: String
    @Published var folder: String
    @Published var time: String
    @Published var weekdays: Set<Int>
    @Published var instruction: String
    @Published private(set) var problem: String?
    private let original: Automation?
    private let onSave: (Automation) -> Void
    private let onClose: () -> Void

    init(_ automation: Automation?, folder: String, onSave: @escaping (Automation) -> Void, onClose: @escaping () -> Void) {
        original = automation
        name = automation?.name ?? ""
        group = automation?.group ?? ""
        self.folder = automation?.folder ?? folder
        time = automation.map { String(format: "%02d:%02d", $0.schedule.hour, $0.schedule.minute) } ?? "09:00"
        weekdays = Set(automation?.schedule.weekdays ?? [])
        instruction = automation?.instruction ?? ""
        self.onSave = onSave
        self.onClose = onClose
    }

    var isNew: Bool { original == nil }

    func close() { onClose() }

    func toggle(_ weekday: Int) {
        if weekdays.contains(weekday) { weekdays.remove(weekday) } else { weekdays.insert(weekday) }
    }

    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        if panel.runModal() == .OK, let url = panel.url { folder = url.path }
    }

    func save() {
        let name = name.trimmingCharacters(in: .whitespaces), instruction = instruction.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !instruction.isEmpty else { return problem = Labels.nameMissing }
        guard let clock = Schedule.time(time) else { return problem = Labels.timeInvalid }
        let schedule = Schedule(hour: clock.hour, minute: clock.minute, weekdays: weekdays.count == 7 ? [] : weekdays.sorted())
        let group = group.trimmingCharacters(in: .whitespaces)
        onSave(Automation(id: original?.id ?? UUID().uuidString, name: name, group: group.isEmpty ? Labels.automations : group,
                          folder: folder, instruction: instruction, schedule: schedule, created: original?.created ?? Date(),
                          runs: original?.runs ?? []))
    }

    private func move(by step: Int) {
        let all = Field.allCases
        field = all[(all.firstIndex(of: field)! + step) % all.count]
    }

    func handle(_ event: NSEvent) -> Bool {
        switch Shortcut(event) {
        case Shortcut(53, []): close()
        case Shortcut(36, .command): save()
        case Shortcut(48, []): move(by: 1)
        case Shortcut(48, .shift): move(by: Field.allCases.count - 1)
        default: return false
        }
        return true
    }
}

struct AutomationEditor: View {
    @ObservedObject var draft: AutomationDraft
    @FocusState private var focus: AutomationDraft.Field?

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).onTapGesture { draft.close() }
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(draft.isNew ? Labels.newAutomation : Labels.editAutomation).fontWeight(.bold)
                    if let problem = draft.problem { Text(problem).foregroundStyle(Color.theme(\.yellow)).padding(.leading, 16) }
                    Spacer()
                }
                .padding(.horizontal, 24).frame(height: 52)
                HorizontalLine()
                VStack(alignment: .leading, spacing: 16) {
                    field(Labels.name) { TextField("", text: $draft.name).textFieldStyle(.plain).focused($focus, equals: .name) }
                    field(Labels.group) { TextField("", text: $draft.group, prompt: Text(Labels.automations).foregroundStyle(Color.theme(\.dim))).textFieldStyle(.plain)
                            .focused($focus, equals: .group) }
                    field(Labels.folder) {
                        HStack {
                            TextField("", text: $draft.folder).textFieldStyle(.plain).focused($focus, equals: .folder)
                            Button(Labels.otherFolder) { draft.chooseFolder() }.buttonStyle(.plain).foregroundStyle(Color.theme(\.muted))
                        }
                    }
                    field(Labels.time) { TextField("", text: $draft.time).textFieldStyle(.plain).frame(width: 80).focused($focus, equals: .time) }
                    field(Labels.days) {
                        HStack(spacing: 6) {
                            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                                let isOn = draft.weekdays.isEmpty || draft.weekdays.contains(day)
                                Button { draft.toggle(day) } label: {
                                    Text(Labels.weekdayNames[day - 1]).frame(width: 30, height: 26)
                                        .background(isOn ? Color.theme(\.raised) : .clear)
                                        .border(isOn ? Color.theme(\.accent) : Color.theme(\.line))
                                }
                                .buttonStyle(.plain)
                            }
                            Text(draft.weekdays.isEmpty ? Labels.everyDay : "").foregroundStyle(Color.theme(\.dim)).padding(.leading, 8)
                        }
                    }
                    field(Labels.instruction) {
                        TextField("", text: $draft.instruction, prompt: Text(Labels.instructionHint).foregroundStyle(Color.theme(\.dim)), axis: .vertical)
                            .textFieldStyle(.plain).lineLimit(4...12).focused($focus, equals: .instruction)
                    }
                }
                .padding(24)
                HorizontalLine()
                HStack(spacing: 24) {
                    KeyAction(keys: "⌘Enter", title: Labels.save) { draft.save() }
                    KeyAction(keys: "Esc", title: Labels.cancel) { draft.close() }
                    Spacer()
                }
                .padding(.horizontal, 24).frame(height: 52)
            }
            .frame(width: 820)
            .background(Color.theme(\.popover))
            .border(Color.theme(\.accent))
        }
        .font(.mono(14))
        .foregroundStyle(Color.theme(\.text))
        .onAppear { focus = draft.field }
        .onChange(of: draft.field) { _, field in focus = field }
        .onChange(of: focus) { _, field in if let field { draft.field = field } }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(title).foregroundStyle(Color.theme(\.muted)).frame(width: 110, alignment: .leading)
            content()
        }
    }
}
