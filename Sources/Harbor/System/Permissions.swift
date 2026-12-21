import AppKit
import AVFoundation

/// The macOS permissions Harbor asks for up front. Agents in its sessions open files all over the Mac, and
/// without Full Disk Access macOS asks about other apps' data each time; it never remembers that answer.
@MainActor
final class Permissions: ObservableObject {
    enum Kind: CaseIterable { case fullDisk, microphone }

    @Published private(set) var granted: Set<Kind> = []

    /// A file only Full Disk Access can read. Reading it fails quietly, without a prompt.
    private static let protectedFile = URL.libraryDirectory.appending(path: "Application Support/com.apple.TCC/TCC.db")
    private static let fullDiskPane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
    private static let microphonePane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")!

    init() { refresh() }

    var isComplete: Bool { granted.count == Kind.allCases.count }

    func refresh() {
        var now: Set<Kind> = []
        if (try? FileHandle(forReadingFrom: Self.protectedFile))?.closeFile() != nil { now.insert(.fullDisk) }
        if AVCaptureDevice.authorizationStatus(for: .audio) == .authorized { now.insert(.microphone) }
        if now != granted { granted = now }
    }

    func request(_ kind: Kind) {
        switch kind {
        case .fullDisk:
            NSWorkspace.shared.open(Self.fullDiskPane)
            // Harbor may be missing from the list; from Finder it can be dragged in.
            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
        case .microphone:
            guard AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined else {
                NSWorkspace.shared.open(Self.microphonePane)
                return
            }
            AVCaptureDevice.requestAccess(for: .audio) { _ in DispatchQueue.main.async { [weak self] in self?.refresh() } }
        }
    }
}
