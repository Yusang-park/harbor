import AppKit
import SwiftUI

/// Names a session or a tab, in Harbor's own style: Enter saves, Esc or a click beside it closes.
@MainActor
final class NameDraft: ObservableObject, KeyOverlay {
    @Published var name: String
    private let onSave: (String) -> Void
    private let onClose: () -> Void

    init(_ name: String, onSave: @escaping (String) -> Void, onClose: @escaping () -> Void) {
        self.name = name
        self.onSave = onSave
        self.onClose = onClose
    }

    func save() { onSave(name.trimmingCharacters(in: .whitespacesAndNewlines)) }
    func close() { onClose() }

    func handle(_ event: NSEvent) -> Bool {
        switch Shortcut(event) {
        case Shortcut(53, []): close()
        case Shortcut(36, []), Shortcut(76, []): save()
        default: return false
        }
        return true
    }
}

struct RenamePanel: View {
    @ObservedObject var draft: NameDraft
    @FocusState private var isTyping: Bool

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).onTapGesture { draft.close() }
            VStack(alignment: .leading, spacing: 0) {
                Text(Labels.name).fontWeight(.bold).padding(.horizontal, 20).frame(height: 48)
                HorizontalLine()
                TextField("", text: $draft.name).textFieldStyle(.plain).font(.mono(15)).focused($isTyping).padding(20)
                HorizontalLine()
                HStack(spacing: 24) {
                    KeyAction(keys: "Enter", title: Labels.save) { draft.save() }
                    KeyAction(keys: "Esc", title: Labels.close) { draft.close() }
                    Spacer()
                }
                .padding(.horizontal, 20).frame(height: 48)
            }
            .frame(width: 520)
            .background(Color.theme(\.popover))
            .border(Color.theme(\.accent))
        }
        .font(.mono(14))
        .foregroundStyle(Color.theme(\.text))
        .onAppear {
            isTyping = true
            // The old name starts selected, so typing replaces it.
            DispatchQueue.main.async { NSApp.sendAction(#selector(NSResponder.selectAll(_:)), to: nil, from: nil) }
        }
    }
}
