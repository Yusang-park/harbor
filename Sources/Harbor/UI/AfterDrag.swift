import Foundation

/// Runs work once the drag in progress has ended. A drop is handled inside the drag's own event loop, and
/// heavy work there keeps the dragged picture under the pointer until it is done.
@MainActor
enum AfterDrag {
    static func run(_ work: @escaping @MainActor () -> Void) {
        RunLoop.main.perform(inModes: [.default]) { MainActor.assumeIsolated(work) }
    }
}
