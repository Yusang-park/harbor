import AppKit

/// A phone shown in the pane beside a session: an iOS Simulator or an Android emulator.
/// It hands over each new frame as a picture and takes touches and keys.
@MainActor
protocol Device: AnyObject {
    var id: String { get }
    /// Called whenever the screen may have changed.
    var onFrame: () -> Void { get set }
    /// The screen as it is now, or nil before the first frame.
    func picture() -> CGImage?
    /// A press, a drag or a release at a share of the screen, from its top left.
    func touch(_ type: NSEvent.EventType, at share: CGPoint)
    func key(_ event: NSEvent)
    func stop()
}

/// One entry of the pane's device tabs.
struct DeviceEntry: Identifiable {
    let url: URL
    let name: String
    var id: URL { url }

    /// Running iOS Simulators, then every Android emulator, running or not: picking one that is off starts it.
    @MainActor static func all() -> [DeviceEntry] {
        IOSSimulator.booted().map { DeviceEntry(url: PreviewItem.iOSSimulatorURL($0.udid), name: $0.name) }
            + AndroidEmulator.all().map { DeviceEntry(url: PreviewItem.androidURL($0.avd), name: $0.name) }
    }
}
