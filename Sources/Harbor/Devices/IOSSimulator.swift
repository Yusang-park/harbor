import AppKit
import HarborCore
import ObjectiveC

/// A booted iOS Simulator, reached through Xcode's own simulator frameworks: its screen is read where the simulator
/// draws it, and touches and keys go to it as HID events.
/// These frameworks are private, so each step checks that what it needs is there.
@MainActor
final class IOSSimulator: Device {
    private static let developer = "/Applications/Xcode.app/Contents/Developer"
    private static let coreSimulator = "/Library/Developer/PrivateFrameworks/CoreSimulator.framework/CoreSimulator"
    private static let simulatorKit = "/Applications/Xcode.app/Contents/SharedFrameworks/SimulatorKit.framework/SimulatorKit"

    let udid: String
    var id: String { udid }
    let name: String
    private let device: AnyObject
    private let screens: SimulatorScreens
    var frames: DeviceFrames { screens }
    private var hid: AnyObject
    /// The edge the touch now down started at.
    private var edge = TouchEdge.none
    private var modifiers = HeldModifiers()

    private typealias HIDMessage = @convention(c) (UInt32, UInt32, UInt32, UInt32) -> UnsafeMutableRawPointer?
    private typealias ServiceMessage = @convention(c) (Bool) -> UnsafeMutableRawPointer?
    private typealias PointerMessage = @convention(c) () -> UnsafeMutableRawPointer?
    private typealias MouseMessage = @convention(c) (UnsafeMutablePointer<CGPoint>, UnsafeMutablePointer<CGPoint>?, UInt32, UInt, CGSize, UInt32) -> UnsafeMutableRawPointer?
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
        guard let screens = SimulatorScreens(ports: ports.compactMap { $0.perform(NSSelectorFromString("descriptor"))?.takeUnretainedValue() }),
              let hid = Self.connect(to: device) else { return nil }
        self.udid = udid
        name = device.value(forKey: "name") as? String ?? udid
        self.device = device
        self.screens = screens
        self.hid = hid
        renewInput()
    }

    private static func connect(to device: AnyObject) -> AnyObject? {
        guard let hidClass = NSClassFromString("SimulatorKit.SimDeviceLegacyHIDClient") as? NSObject.Type,
              let blank = hidClass.perform(NSSelectorFromString("alloc"))?.takeUnretainedValue() else { return nil }
        typealias Make = @convention(c) (AnyObject, Selector, AnyObject, UnsafeMutablePointer<NSError?>?) -> AnyObject?
        let make = NSSelectorFromString("initWithDevice:error:")
        guard let implementation = class_getMethodImplementation(hidClass, make) else { return nil }
        return unsafeBitCast(implementation, to: Make.self)(blank, make, device, nil)
    }

    func stop() { screens.stop() }

    /// Turns the simulator off, and returns once it is.
    nonisolated static func shutDown(_ udid: String) {
        let simctl = Process()
        simctl.executableURL = URL(filePath: "/usr/bin/xcrun")
        simctl.arguments = ["simctl", "shutdown", udid]
        guard (try? simctl.run()) != nil else { return }
        simctl.waitUntilExit()
    }

    /// With Xcode 27.3 the phone's touch screen and keyboard are cut off soon after it starts, in favor of Xcode's own input
    /// service, and what is sent to them afterwards is lost. A touch screen registered again works. The keyboard cannot be:
    /// keys go through a pointer device made for them, which belongs to no screen, so they reach the text wherever it is.
    private func renewInput() {
        for (index, screen) in screens.touchScreens.enumerated() {
            for command in [ServiceCommand.remove, ServiceCommand.create] {
                guard let message = Self.symbol("IndigoHIDMessageToCreateCarPlayService", as: ServiceMessage.self)?(true) else { return }
                // The message for a car's screen has the same shape; it is used only while it is laid out as expected.
                guard malloc_size(message) >= ServiceCommand.size, message.load(fromByteOffset: ServiceCommand.kind, as: UInt32.self) == ServiceCommand.createCarScreen
                else { return free(message) }
                message.storeBytes(of: command, toByteOffset: ServiceCommand.kind, as: UInt32.self)
                message.storeBytes(of: screen.target, toByteOffset: ServiceCommand.target, as: UInt32.self)
                // The phone has one built-in touch screen. A second one said to be built in is left unconnected, and a touch on it
                // brings the phone's input down.
                message.storeBytes(of: index == 0 ? 1 : 0, toByteOffset: ServiceCommand.isBuiltIn, as: UInt8.self)
                _ = screen.uid.withCString { strlcpy((message + ServiceCommand.uid).assumingMemoryBound(to: CChar.self), $0, ServiceCommand.uidSize) }
                send(message, reconnects: false)
            }
        }
        if let message = Self.symbol("IndigoHIDMessageToCreatePointerService", as: PointerMessage.self)?() { send(message, reconnects: false) }
    }

    /// The pointer device's name, given by the message that makes it.
    private static let keyboard: UInt32 = 0x35

    /// The message that adds or removes one of the phone's input devices: what it asks for, and where its parts lie.
    private enum ServiceCommand {
        static let create: UInt32 = 1, remove: UInt32 = 2, createCarScreen: UInt32 = 7
        static let size = 192, kind = 0x30, target = 0x40, isBuiltIn = 0x44, uid = 0x45, uidSize = 0x40
    }

    private static func symbol<T>(_ name: String, as type: T.Type) -> T? {
        kit.flatMap { dlsym($0, name) }.map { unsafeBitCast($0, to: type) }
    }

    /// A touch at a point given as a share of the screen's width and height, from the top left.
    func touch(_ type: NSEvent.EventType, at share: CGPoint) {
        if type == .leftMouseDown { edge = TouchEdge(at: share) }
        var point = share
        // Drags closer together than a frame come back as no message.
        guard let message = Self.symbol("IndigoHIDMessageForMouseNSEvent", as: MouseMessage.self)?(
            &point, nil, screens.touchTarget, type.rawValue, CGSize(width: 1, height: 1), edge.rawValue) else { return }
        send(message)
    }

    func key(_ event: NSEvent) {
        switch event.type {
        // The phone repeats a held key by itself.
        case .keyDown where !event.isARepeat: press(event.keyCode, isDown: true)
        case .keyUp: press(event.keyCode, isDown: false)
        case .flagsChanged:
            for change in modifiers.changed(event.keyCode, isOn: event.modifierFlags.contains(Self.flag(of: event.keyCode))) { press(change.key, isDown: change.isDown) }
        default: break
        }
    }

    func releaseKeys() { modifiers.releaseAll().forEach { press($0, isDown: false) } }

    private static func flag(of key: UInt16) -> NSEvent.ModifierFlags {
        switch key {
        case 56, 60: .shift
        case 59, 62: .control
        case 58, 61: .option
        default: .command
        }
    }

    private func press(_ key: UInt16, isDown: Bool) {
        let keyboardPage: UInt32 = 7
        guard let usage = PhoneKey.usages[key],
              let message = Self.symbol("IndigoHIDMessageForHIDArbitrary", as: HIDMessage.self)?(Self.keyboard, keyboardPage, usage, isDown ? 1 : 2) else { return }
        send(message)
    }

    private var isReconnecting = false

    /// The line to the phone is cut when its system restarts; it is opened again once, and what is sent next goes through.
    private func reconnect() {
        guard !isReconnecting else { return }
        isReconnecting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self else { return }
            isReconnecting = false
            guard let hid = Self.connect(to: device) else { return }
            self.hid = hid
            renewInput()
        }
    }

    private func send(_ message: UnsafeMutableRawPointer, reconnects: Bool = true) {
        let selector = NSSelectorFromString("sendWithMessage:freeWhenDone:completionQueue:completion:")
        guard let implementation = class_getMethodImplementation(object_getClass(hid), selector) else { return }
        unsafeBitCast(implementation, to: Send.self)(hid, selector, message, true, .main) { [weak self] error in
            if error != nil, reconnects { MainActor.assumeIsolated { self?.reconnect() } }
        }
    }
}
