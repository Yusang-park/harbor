import AppKit

/// Opens Harbor again. Sessions keep running on tmux, so nothing is lost.
@MainActor
enum Relaunch {
    static func now() {
        let task = Process()
        task.executableURL = URL(filePath: "/bin/sh")
        task.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", Bundle.main.bundleURL.path]
        try? task.run()
        NSApp.terminate(nil)
    }
}
