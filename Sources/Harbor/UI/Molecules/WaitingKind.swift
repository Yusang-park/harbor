import HarborCore
import SwiftUI

/// Why an item waits at the bottom, each with its own color: an answer needed is red, a finished reply green,
/// an automation report blue.
enum WaitingKind {
    case answer, finished, report

    init(_ item: WorkspaceStore.Waiting) {
        if item.id.hasPrefix(WorkspaceStore.automationPrefix) { self = .report }
        else { self = item.status == .ask ? .answer : .finished }
    }

    var color: KeyPath<Theme, NSColor> {
        switch self {
        case .answer: \.red
        case .finished: \.green
        case .report: \.blue
        }
    }

    var title: String {
        switch self {
        case .answer: Labels.needsAnswer
        case .finished: Labels.done
        case .report: Labels.report
        }
    }
}
