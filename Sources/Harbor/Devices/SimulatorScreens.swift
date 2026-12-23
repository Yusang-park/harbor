import Foundation
import HarborCore
import IOSurface
import Metal

/// A simulated phone's screens, read where the simulator draws them. A phone that folds has two, both always powered:
/// the one that is lit is shown and takes the touches.
final class SimulatorScreens: DeviceFrames {
    private final class Screen {
        let port: SimulatorPort
        let target: UInt32
        let uid: String
        var surface: IOSurface?
        var texture: MTLTexture?
        /// The simulator draws into another surface after the phone turns.
        var isStale = true
        init(port: SimulatorPort, target: UInt32, uid: String) {
            self.port = port
            self.target = target
            self.uid = uid
        }
    }

    private let screens: [Screen]
    private var shown = 0
    private let callbackID = UUID()
    private let queue = DispatchQueue(label: "harbor.simulator-frames", qos: .userInteractive)
    private let lock = NSLock()

    /// `ports` are the phone's display ports. Those without a surface are for screens it does not have, such as a car's.
    init?(ports: [AnyObject]) {
        screens = ports.filter(Self.isScreen).compactMap { object in
            let port = unsafeBitCast(object, to: SimulatorPort.self)
            guard port.framebufferSurface != nil, let object = port.screenProperties, Self.isProperties(object) else { return nil }
            let properties = unsafeBitCast(object, to: SimulatorScreenProperties.self)
            return Screen(port: port, target: SimulatorScreen.touchTarget(id: properties.screenID, type: properties.screenType),
                          uid: properties.uniqueId as String)
        }
        guard !screens.isEmpty else { return nil }
    }

    func start(onChange: @escaping () -> Void) {
        for screen in screens {
            screen.port.register(callbackID, queue, onChange, { [weak self, weak screen] _, _ in
                self?.lock.withLock { screen?.isStale = true }
                onChange()
            }, { _ in })
        }
    }

    /// Whether the port has everything used here: Xcode may change it.
    private static func isScreen(_ port: AnyObject) -> Bool {
        [#selector(getter: SimulatorPort.framebufferSurface), #selector(getter: SimulatorPort.screenProperties),
         #selector(SimulatorPort.register(_:_:_:_:_:)), #selector(SimulatorPort.unregister(_:))].allSatisfy { port.responds(to: $0) }
    }

    private static func isProperties(_ object: AnyObject) -> Bool {
        [#selector(getter: SimulatorScreenProperties.screenID), #selector(getter: SimulatorScreenProperties.screenType),
         #selector(getter: SimulatorScreenProperties.uniqueId)].allSatisfy { object.responds(to: $0) }
    }

    func stop() { screens.forEach { $0.port.unregister(callbackID) } }

    /// Where touches go now: the screen that is shown.
    var touchTarget: UInt32 { lock.withLock { screens[shown].target } }

    /// Every screen's touch target, with the id its display goes by; the main screen first.
    var touchScreens: [(target: UInt32, uid: String)] { screens.map { ($0.target, $0.uid) } }

    func texture(on gpu: MTLDevice) -> MTLTexture? {
        lock.withLock {
            screens.filter(\.isStale).forEach { refresh($0, on: gpu) }
            shown = SimulatorScreen.shown(now: shown, isLit: { isLit(screens[$0]) }, count: screens.count)
            return screens[shown].texture
        }
    }

    /// The texture is the surface's own memory, so it is made once and always holds the newest frame.
    private func refresh(_ screen: Screen, on gpu: MTLDevice) {
        screen.isStale = false
        screen.surface = screen.port.framebufferSurface as? IOSurface
        screen.texture = screen.surface.flatMap { surface in
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: surface.width, height: surface.height, mipmapped: false)
            descriptor.usage = .shaderRead
            descriptor.storageMode = .shared
            return gpu.makeTexture(descriptor: descriptor, iosurface: unsafeBitCast(surface, to: IOSurfaceRef.self), plane: 0)
        }
    }

    private func isLit(_ screen: Screen) -> Bool {
        guard let surface = screen.surface else { return false }
        surface.lock(options: .readOnly, seed: nil)
        defer { surface.unlock(options: .readOnly, seed: nil) }
        return SimulatorScreen.isLit(surface.baseAddress, width: surface.width, height: surface.height, bytesPerRow: surface.bytesPerRow)
    }
}

/// What Harbor uses of CoreSimulator's display port, which has no header.
@objc protocol SimulatorPort {
    var screenProperties: AnyObject? { get }
    var framebufferSurface: AnyObject? { get }
    @objc(registerScreenCallbacksWithUUID:callbackQueue:frameCallback:surfacesChangedCallback:propertiesChangedCallback:)
    func register(_ id: UUID, _ queue: DispatchQueue, _ frame: @escaping @convention(block) () -> Void,
                  _ surfaces: @escaping @convention(block) (AnyObject?, AnyObject?) -> Void, _ properties: @escaping @convention(block) (AnyObject?) -> Void)
    @objc(unregisterScreenCallbacksWithUUID:) func unregister(_ id: UUID)
}

@objc protocol SimulatorScreenProperties {
    var screenID: UInt32 { get }
    var screenType: UInt { get }
    var uniqueId: NSString { get }
}
