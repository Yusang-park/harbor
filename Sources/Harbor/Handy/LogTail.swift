import Foundation

/// Follows new lines of a log file, including after the file is rotated.
@MainActor
final class LogTail {
    var onLine: (String) -> Void = { _ in }
    private let url: URL
    private var handle: FileHandle?
    private var source: DispatchSourceFileSystemObject?
    private var partial = Data()

    init(url: URL) { self.url = url }

    func start() { open(fromEnd: true) }

    private func open(fromEnd: Bool) {
        source?.cancel()
        source = nil
        partial.removeAll()
        guard let file = try? FileHandle(forReadingFrom: url) else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.open(fromEnd: false) }
            return
        }
        if fromEnd { _ = try? file.seekToEnd() }
        handle = file
        let watcher = DispatchSource.makeFileSystemObjectSource(fileDescriptor: file.fileDescriptor,
                                                                eventMask: [.extend, .write, .rename, .delete], queue: .main)
        watcher.setEventHandler { [weak self, weak watcher] in
            MainActor.assumeIsolated {
                guard let self, let watcher else { return }
                self.drain()
                if !watcher.data.isDisjoint(with: [.rename, .delete]) { self.open(fromEnd: false) }
            }
        }
        watcher.setCancelHandler { try? file.close() }
        source = watcher
        watcher.resume()
        drain()
    }

    private func drain() {
        guard let handle, let data = try? handle.readToEnd() else { return }
        partial.append(data)
        while let newline = partial.firstIndex(of: 0x0A) {
            onLine(String(decoding: partial[partial.startIndex..<newline], as: UTF8.self))
            partial.removeSubrange(partial.startIndex...newline)
        }
    }
}
