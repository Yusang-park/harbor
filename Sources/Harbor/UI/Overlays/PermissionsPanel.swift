import AppKit
import SwiftUI

/// Shown at launch while a permission is missing. Esc or a click beside it closes it until the next launch.
@MainActor
final class PermissionsDraft: ObservableObject, KeyOverlay {
    let permissions: Permissions
    private let onClose: () -> Void

    init(_ permissions: Permissions, onClose: @escaping () -> Void) {
        self.permissions = permissions
        self.onClose = onClose
    }

    func close() { onClose() }

    func handle(_ event: NSEvent) -> Bool {
        if Shortcut(event) == Shortcut(53, []) { close() }
        return true
    }
}

struct PermissionsPanel: View {
    @ObservedObject var draft: PermissionsDraft
    @ObservedObject var permissions: Permissions

    init(draft: PermissionsDraft) {
        self.draft = draft
        permissions = draft.permissions
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.5).onTapGesture { draft.close() }
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Labels.permissions).fontWeight(.bold)
                    Text(Labels.permissionsLead).foregroundStyle(Color.theme(\.muted)).fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
                HorizontalLine()
                ForEach(Permissions.Kind.allCases, id: \.self, content: row)
                Text(Labels.fullDiskHint).font(.mono(12)).foregroundStyle(Color.theme(\.muted))
                    .fixedSize(horizontal: false, vertical: true).padding(20)
                HorizontalLine()
                HStack(spacing: 24) {
                    KeyAction(keys: "Esc", title: Labels.later) { draft.close() }
                    Spacer()
                }
                .padding(.horizontal, 20).frame(height: 48)
            }
            .frame(width: 640)
            .background(Color.theme(\.popover))
            .border(Color.theme(\.accent))
        }
        .font(.mono(14))
        .foregroundStyle(Color.theme(\.text))
    }

    private func row(_ kind: Permissions.Kind) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(Labels.permissionTitle(kind))
                    Text(Labels.permissionDetail(kind)).font(.mono(12)).foregroundStyle(Color.theme(\.muted))
                }
                Spacer()
                if permissions.granted.contains(kind) {
                    Text(Labels.allowed).foregroundStyle(Color.theme(\.green))
                } else {
                    KeyAction(keys: nil, title: Labels.permissionAction(kind)) { permissions.request(kind) }
                }
            }
            .padding(.horizontal, 20).frame(height: 64)
            HorizontalLine()
        }
    }
}
