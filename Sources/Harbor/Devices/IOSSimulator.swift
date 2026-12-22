import AppKit
import IOSurface
import ObjectiveC

/// A booted iOS Simulator, reached through Xcode's own simulator frameworks: its screen is the IOSurface the simulator
/// draws into, shown without a copy, and touches and keys go to it as the Simulator app sends them.
/// These frameworks are private, so each step checks that what it needs is there.
@MainActor
final class IOSSimulator: Device {
    private static let developer = "/Applications/Xcode.app/Contents/Developer"
    private static let coreSimulator = "/Library/Developer/PrivateFrameworks/CoreSimulator.framework/CoreSimulator"
    private static let simulatorKit = "/Applications/Xcode.app/Contents/SharedFrameworks/SimulatorKit.framework/SimulatorKit"
    /// The touch screen, as the Simulator app names it to the simulated device.
    private static let digitizer: UInt32 = 0x32

    let udid: String
    var id: String { udid }
    let name: String
    private let device: AnyObject
    private let screen: AnyObject
    private let hid: AnyObject
    private let callbackID = UUID()
    var onFrame: () -> Void = {}

    private typealias MouseMessage = @convention(c) (UnsafeMutablePointer<CGPoint>, UnsafeMutablePointer<CGPoint>?, UInt32, UInt, CGSize, UInt32) -> UnsafeMutableRawPointer?
    private typealias KeyMessage = @convention(c) (NSEvent) -> UnsafeMutableRawPointer?
    private typealias Send = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer, Bool, DispatchQueue?, (@convention(block) (NSError?) -> Void)?) -> Void
    private static var kit: UnsafeMutableRawPointer?

    /// The booted simulators, newest first is not known, so in the order CoreSimulator lists them.
    static func booted() -> [(udid: String, name: String)] {
        devices().compactMap { device in
            guard (device.value(forKey: "stateString") as? String) == "Booted", let id = device.value(forKey: "UDID") as? UUID else { return nil }
            return (id.uuidString, device.value(forKey: "name") as? String ?? id.uuidString)
        }
    }

    private static func devices() -> [AnyObject] {
        guard dlopen(coreSimulator, RTLD_NOW) != nil else { return [] }
        kit = kit ?? dlopen(simulatorKit, RTLD_NOW)
        guard let context = (NSClassFromString("SimServiceContext") as? NSObject.Type)?
                .perform(NSSelectorFromString("sharedServiceContextForDeveloperDir:error:"), with: developer, with: nil)?.takeUnretainedValue(),
              let set = context.perform(NSSelectorFromString("defaultDeviceSetWithError:"), with: nil)?.takeUnretainedValue(),
              let byID = set.value(forKey: "devicesByUDID") as? [AnyHashable: AnyObject] else { return [] }
        return Array(byID.values)
    }

    init?(udid: String) {
        guard let device = Self.devices().first(where: { ($0.value(forKey: "UDID") as? UUID)?.uuidString == udid }),
              let io = device.value(forKey: "io") as AnyObject?, let ports = io.value(forKey: "ioPorts") as? [AnyObject] else { return nil }
        let surface = NSSelectorFromString("framebufferSurface")
        let screens = ports.compactMap { $0.perform(NSSelectorFromString("descriptor"))?.takeUnretainedValue() }.filter { $0.responds(to: surface) }
        guard let screen = screens.first(where: { $0.perform(surface)?.takeUnretainedValue() != nil }),
              let hidClass = NSClassFromString("SimulatorKit.SimDeviceLegacyHIDClient") as? NSObject.Type,
              let blank = hidClass.perform(NSSelectorFromString("alloc"))?.takeUnretainedValue() else { return nil }
        typealias Make = @convention(c) (AnyObject, Selector, AnyObject, UnsafeMutablePointer<NSError?>?) -> AnyObject?
        let make = NSSelectorFromString("initWithDevice:error:")
        guard let implementation = class_getMethodImplementation(hidClass, make),
              let hid = unsafeBitCast(implementation, to: Make.self)(blank, make, device, nil) else { return nil }
        self.udid = udid
        name = device.value(forKey: "name") as? String ?? udid
        self.device = device
        self.screen = screen
        self.hid = hid
        watchFrames()
    }

    /// The simulator's screen. It changes when the device rotates.
    var surface: IOSurface? { screen.perform(NSSelectorFromString("framebufferSurface"))?.takeUnretainedValue() as? IOSurface }

    /// The surface lives in the simulator's process; handed to Core Animation as it is, it shows black here,
    /// so each frame is read into a picture.
    func picture() -> CGImage? {
        guard let surface else { return nil }
        surface.lock(options: .readOnly, seed: nil)
        defer { surface.unlock(options: .readOnly, seed: nil) }
        let bitmap = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        return CGContext(data: surface.baseAddress, width: surface.width, height: surface.height, bitsPerComponent: 8,
                         bytesPerRow: surface.bytesPerRow, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: bitmap.rawValue)?.makeImage()
    }

    private func watchFrames() {
        let damage: @convention(block) (AnyObject?) -> Void = { [weak self] _ in DispatchQueue.main.async { self?.onFrame() } }
        let surfaces: @convention(block) (AnyObject?, AnyObject?) -> Void = { [weak self] _, _ in DispatchQueue.main.async { self?.onFrame() } }
        _ = screen.perform(NSSelectorFromString("registerCallbackWithUUID:damageRectanglesCallback:"), with: callbackID, with: unsafeBitCast(damage, to: AnyObject.self))
        _ = screen.perform(NSSelectorFromString("registerCallbackWithUUID:ioSurfacesChangeCallback:"), with: callbackID, with: unsafeBitCast(surfaces, to: AnyObject.self))
    }

    func stop() {
        _ = screen.perform(NSSelectorFromString("unregisterDamageRectanglesCallbackWithUUID:"), with: callbackID)
        _ = screen.perform(NSSelectorFromString("unregisterIOSurfacesChangeCallbackWithUUID:"), with: callbackID)
    }

    /// A touch at a point given as a share of the screen's width and height, from the top left.
    func touch(_ type: NSEvent.EventType, at share: CGPoint) {
        guard let kit = Self.kit, let symbol = dlsym(kit, "IndigoHIDMessageForMouseNSEvent") else { return }
        var point = share
        guard let message = unsafeBitCast(symbol, to: MouseMessage.self)(&point, nil, Self.digitizer, type.rawValue, CGSize(width: 1, height: 1), 0) else { return }
        send(message)
    }

    func key(_ event: NSEvent) {
        guard let kit = Self.kit, let symbol = dlsym(kit, "IndigoHIDMessageForKeyboardNSEvent"),
              let message = unsafeBitCast(symbol, to: KeyMessage.self)(event) else { return }
        send(message)
    }

    private func send(_ message: UnsafeMutableRawPointer) {
        let selector = NSSelectorFromString("sendWithMessage:freeWhenDone:completionQueue:completion:")
        guard let implementation = class_getMethodImplementation(object_getClass(hid), selector) else { return }
        unsafeBitCast(implementation, to: Send.self)(hid, selector, message, true, nil, nil)
    }
}
