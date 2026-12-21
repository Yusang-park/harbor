import AppKit

/// Images added to a window by pasting or dropping. Saved as files so agents can read them.
@MainActor
final class Attachments: ObservableObject {
    @Published private(set) var files: [URL] = []

    /// Takes images from the clipboard. Returns false when it holds none.
    func paste() -> Bool {
        let board = NSPasteboard.general
        if let urls = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] {
            let images = urls.filter { NSImage(contentsOf: $0) != nil }
            if !images.isEmpty { files += images; return true }
        }
        guard board.string(forType: .string) == nil, let url = Self.saveClipboardImage() else { return false }
        files.append(url)
        return true
    }

    /// Writes the image on the clipboard to a PNG file of its own.
    static func saveClipboardImage() -> URL? {
        guard let image = NSImage(pasteboard: NSPasteboard.general), let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return nil }
        do {
            try FileManager.default.createDirectory(at: Paths.attachments, withIntermediateDirectories: true)
            let url = Paths.attachments.appending(path: "\(stamp()).png")
            try png.write(to: url)
            return url
        } catch { return nil }
    }

    func add(_ url: URL) { if !files.contains(url) { files.append(url) } }

    func remove(_ url: URL) { files.removeAll { $0 == url } }

    private static func stamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter.string(from: Date())
    }
}
