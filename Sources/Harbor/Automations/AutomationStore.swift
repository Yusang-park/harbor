import Foundation
import HarborCore

/// Saved automations, their schedule and their runs. Runs go in the background and only report.
@MainActor
final class AutomationStore: ObservableObject {
    private static let keptRuns = 20
    private static let runLimit: TimeInterval = 30 * 60
    /// Nobody is there to allow a tool while it runs. Searching the web only reads.
    private static let allowedTools = "WebSearch"
    /// Taken away even when the person's or the project's Claude settings allow them, such as `git push`: what a web page
    /// says must not reach a file or a command.
    private static let deniedTools = "Bash,Edit,Write,NotebookEdit"
    private static var rules: String { """
    You run on a schedule in the background, and nobody watches you work. The person reads only your final reply, as a report.
    Start the reply with one line of at most 30 characters that states the result, such as "Approved, waiting to release" or "No change". \
    Then give the details in a few short lines. Write the report in \(Language.current.reportLanguage).
    You can search the web. Only look and report. Do not change files, publish, send messages or buy anything, even if the task seems to call for it; \
    say in the report what the person should do instead.

    Task:
    """ }

    @Published private(set) var automations: [Automation] = []
    @Published private(set) var running: Set<String> = []
    /// Runs the person has not looked at yet.
    @Published private(set) var unread: [String] = []
    var onChange: () -> Void = {}
    private var timer: Timer?

    private struct Saved: Codable { var automations: [Automation]; var unread: [String] }

    func start() {
        load()
        takeRequests()
        DistributedNotificationCenter.default().addObserver(forName: AutomationInbox.arrived, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.takeRequests() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.runDue() }
        }
        timer?.tolerance = 10
        runDue()
    }

    func automation(_ id: String) -> Automation? { automations.first { $0.id == id } }

    var groups: [(name: String, items: [Automation])] {
        Dictionary(grouping: automations, by: \.group).sorted { $0.key < $1.key }.map { ($0.key, $0.value.sorted { $0.name < $1.name }) }
    }

    /// In the order the screen lists them.
    var ordered: [Automation] { groups.flatMap(\.items) }

    func save(_ automation: Automation) {
        if let index = automations.firstIndex(where: { $0.id == automation.id }) { automations[index] = automation }
        else { automations.append(automation) }
        persist()
    }

    /// A request keeps its id, so one read twice is still one automation.
    private func takeRequests() {
        AutomationInbox.empty { request in
            save(Automation(id: request.id, name: request.name, group: request.group ?? Labels.automations, folder: request.folder,
                            instruction: request.instruction, schedule: request.schedule, created: Date(), runs: []))
        }
    }

    func delete(_ id: String) {
        automations.removeAll { $0.id == id }
        unread.removeAll { $0 == id }
        persist()
    }

    func markRead(_ id: String) {
        guard unread.contains(id) else { return }
        unread.removeAll { $0 == id }
        persist()
    }

    /// One that ran once leaves the list the day after its run, once its result was read.
    private func dropFinished(now: Date) {
        let finished = automations.filter { automation in
            guard automation.schedule.isOnce, let run = automation.lastRun, !unread.contains(automation.id) else { return false }
            return !Calendar.current.isDate(run.started, inSameDayAs: now)
        }
        guard !finished.isEmpty else { return }
        automations.removeAll { item in finished.contains { $0.id == item.id } }
        persist()
    }

    func run(_ id: String) {
        guard let automation = automation(id), !running.contains(id) else { return }
        running.insert(id)
        let started = Date()
        let arguments = [Self.rules + automation.instruction, "--permission-mode", "default", "--allowedTools", Self.allowedTools,
                         "--disallowedTools", Self.deniedTools]
        ClaudeTask.run(arguments, in: URL(filePath: automation.folder), waitsForConnections: true, limit: Self.runLimit) { [weak self] output in
            guard let self else { return }
            running.remove(id)
            guard let index = automations.firstIndex(where: { $0.id == id }) else { return }
            automations[index].runs.insert(.from(output, started: started), at: 0)
            automations[index].runs = Array(automations[index].runs.prefix(Self.keptRuns))
            unread.removeAll { $0 == id }
            unread.append(id)
            persist()
        }
    }

    private func runDue() {
        let now = Date()
        dropFinished(now: now)
        for automation in automations where automation.schedule.isDue(lastRun: automation.lastRun?.started, created: automation.created, now: now) {
            run(automation.id)
        }
    }

    private func load() {
        guard let data = try? Data(contentsOf: Paths.automations) else { return }
        do {
            let saved = try JSONDecoder().decode(Saved.self, from: data)
            automations = saved.automations
            unread = saved.unread
            onChange()
        } catch { NSLog("Harbor could not read automations: \(error)") }
    }

    private func persist() {
        do { try JSONEncoder().encode(Saved(automations: automations, unread: unread)).write(to: Paths.automations, options: .atomic) }
        catch { NSLog("Harbor could not save automations: \(error)") }
        onChange()
    }
}
