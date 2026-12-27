import Foundation
import HarborCore

/// `harbor automation add …`, run in a session. It prints what happened and exits without opening a window.
enum AutomationCommand {
    static func isAsked(_ arguments: [String]) -> Bool { arguments.dropFirst().first == "automation" }

    static func run(_ arguments: [String]) -> Never {
        let words = Array(arguments.dropFirst(2))
        guard words.first == "add" else { stop(AutomationRequest.usage) }
        do {
            let request = try AutomationRequest.parse(Array(words.dropFirst()), currentFolder: FileManager.default.currentDirectoryPath)
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: request.folder, isDirectory: &isFolder), isFolder.boolValue else {
                stop("There is no folder at \(request.folder)")
            }
            let file = try AutomationInbox.put(request)
            let next = request.schedule.next(after: Date()).formatted(date: .complete, time: .shortened)
            print(isTaken(file) ? "Added to Harbor: \(request.name). Next run: \(next)"
                                : "Saved: \(request.name). Harbor adds it when it is open. Next run: \(next)")
            exit(0)
        } catch let problem as AutomationRequest.Problem {
            stop(problem.message + "\n\n" + AutomationRequest.usage)
        } catch { stop("The automation could not be saved: \(error.localizedDescription)") }
    }

    /// Harbor removes the file once the automation is in its list.
    private static func isTaken(_ file: URL) -> Bool {
        let end = Date().addingTimeInterval(3)
        while Date() < end {
            if !FileManager.default.fileExists(atPath: file.path) { return true }
            usleep(100_000)
        }
        return false
    }

    private static func stop(_ message: String) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(1)
    }
}
