import SwiftUI

/// One cell at the right end of the waiting bar: the automation running now, or the next one today,
/// with how many run today and how many results are unread. A click opens the automations in the sidebar.
struct AutomationCell: View {
    @ObservedObject var automations: AutomationStore
    let now: Date
    let onOpen: () -> Void

    private struct Run { let time: Date; let name: String; let hasRun: Bool }

    private var today: [Run] {
        automations.automations.compactMap { automation -> Run? in
            guard let time = automation.schedule.time(on: now) else { return nil }
            let hasRun = automation.lastRun.map { Calendar.current.isDate($0.started, inSameDayAs: now) && $0.started >= time.addingTimeInterval(-60) } ?? false
            return Run(time: time, name: automation.name, hasRun: hasRun)
        }
        .sorted { $0.time < $1.time }
    }

    var body: some View {
        let today = today
        let running = automations.automations.filter { automations.running.contains($0.id) }.map(\.name)
        let next = today.first { !$0.hasRun && $0.time > now }
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if let name = running.first {
                        Spinner().foregroundStyle(Color.theme(\.accent))
                        Text("\(Labels.automationRunning) · \(name)").lineLimit(1)
                    } else if let next {
                        Text("\(Labels.automationNext) \(next.time.formatted(date: .omitted, time: .shortened)) · \(next.name)").lineLimit(1)
                    } else {
                        Text(today.isEmpty ? Labels.automationNoneToday : Labels.automationDoneToday).foregroundStyle(Color.theme(\.muted))
                    }
                }
                HStack(spacing: 10) {
                    Text(Labels.automationsShort)
                    if !today.isEmpty { Text(Labels.automationsToday(today.count)) }
                    if !automations.unread.isEmpty {
                        Text(Labels.automationResults(automations.unread.count)).foregroundStyle(Color.theme(\.yellow))
                    }
                }
                .font(.mono(12))
                .foregroundStyle(Color.theme(\.muted))
            }
            .padding(.horizontal, 16)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverable()
        .help(today.map { "\($0.time.formatted(date: .omitted, time: .shortened))  \($0.name)\($0.hasRun ? "  ✓" : "")" }.joined(separator: "\n"))
        .overlay(alignment: .leading) { Color.theme(\.line).frame(width: 1) }
        .fixedSize(horizontal: true, vertical: false)
    }
}

/// A terminal-style spinner, as the agents draw theirs.
struct Spinner: View {
    private static let frames = Array("⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏")

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.1)) { context in
            let index = Int(context.date.timeIntervalSinceReferenceDate * 10) % Self.frames.count
            Text(String(Self.frames[index]))
        }
    }
}
