import HarborCore
import SwiftUI

struct SlotHeader: View {
    @ObservedObject var store: WorkspaceStore
    let sessionID: String
    let onRename: () -> Void
    let onClose: () -> Void

    private var isFocused: Bool { store.focusedID == sessionID }
    private var isListening: Bool { store.voiceTargetID == sessionID }

    var body: some View {
        HStack(spacing: 10) {
            StatusDot(status: store.statuses[sessionID, default: .idle])
            Text(store.title(of: sessionID)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            if isListening {
                Image(systemName: "mic.fill")
                Text(store.isTranscribing ? Labels.transcribing : Labels.listening)
            }
        }
        .font(.mono(13))
        .foregroundStyle(Color.theme(isListening ? \.green : isFocused ? \.text : \.muted))
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isListening ? Color.theme(\.green).opacity(0.2) : .clear)
        .contentShape(Rectangle())
        .hoverable()
        .contextMenu {
            Button(Labels.rename + "  ⌘R", action: onRename)
            // ⌃⌘← and ⌃⌘→ move the focused session to the tab beside its own.
            Menu(Labels.moveToTab + "  ⌃⌘←→") {
                ForEach(store.tabs.filter { !$0.layout.sessions.contains(sessionID) }) { tab in
                    Button(store.title(of: tab)) { store.place(sessionID, in: tab.id) }
                }
                Button(Labels.newTab) { store.placeInNewTab(sessionID, at: store.tabs.count) }
            }
            Divider()
            Button(Labels.closeSession + "  ⌘W", action: onClose)
        }
    }
}
