import Foundation
import HarborCore

/// Carries automations added from a session to the Harbor that is running. Each waits as a file, so one added while Harbor
/// is closed joins the list when it opens.
enum AutomationInbox {
    static let arrived = Notification.Name("local.harbor.app.automationRequest")

    static func put(_ request: AutomationRequest) throws -> URL {
        try FileManager.default.createDirectory(at: Paths.automationRequests, withIntermediateDirectories: true)
        let file = Paths.automationRequests.appending(path: request.id + ".json")
        try JSONEncoder().encode(request).write(to: file, options: .atomic)
        DistributedNotificationCenter.default().postNotificationName(arrived, object: nil, userInfo: nil, deliverImmediately: true)
        return file
    }

    /// Hands over every waiting request, then removes its file. One that cannot be read is left where it is.
    static func empty(_ take: (AutomationRequest) -> Void) {
        guard let files = try? FileManager.default.contentsOfDirectory(at: Paths.automationRequests, includingPropertiesForKeys: nil) else { return }
        for file in files where file.pathExtension == "json" {
            do {
                take(try JSONDecoder().decode(AutomationRequest.self, from: Data(contentsOf: file)))
                try FileManager.default.removeItem(at: file)
            } catch { NSLog("Harbor could not take the automation in \(file.lastPathComponent): \(error)") }
        }
    }
}
