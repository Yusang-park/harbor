import AppKit

/// A phone shown in the pane beside a session: an iOS Simulator or an Android emulator.
/// It hands over its frames and takes touches and keys.
@MainActor
protocol Device: AnyObject {
    var id: String { get }
    var frames: DeviceFrames { get }
    /// A press, a drag or a release at a share of the screen, from its top left.
    func touch(_ type: NSEvent.EventType, at share: CGPoint)
    func key(_ event: NSEvent)
    /// Lets go of the modifier keys the phone still holds, when the keys go elsewhere.
    func releaseKeys()
    func stop()
}

/// One entry of the pane's device tabs.
struct DeviceEntry: Identifiable {
    let url: URL
    let name: String
    let isRunning: Bool
    var id: URL { url }

    /// Running iOS Simulators, then every Android emulator, running or not: picking one that is off starts it.
    /// One that is turning off counts as off already.
    @MainActor static func all(turningOff: Set<URL>) -> [DeviceEntry] {
        let running = AndroidEmulator.running()
        return IOSSimulator.booted().map { DeviceEntry(url: PreviewItem.iOSSimulatorURL($0.udid), name: $0.name, isRunning: true) }
            .filter { !turningOff.contains($0.url) }
            + AndroidEmulator.all().map { emulator in
                let url = PreviewItem.androidURL(emulator.avd)
                return DeviceEntry(url: url, name: emulator.name, isRunning: running.contains(emulator.avd) && !turningOff.contains(url))
            }
    }
}
