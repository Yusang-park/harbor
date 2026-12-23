import Foundation
import Metal

/// The frames the Android bridge writes into the memory it shares with Harbor: two slots, written in turn.
final class AndroidFrames: DeviceFrames {
    private var onChange: () -> Void = {}
    private var memory: UnsafeMutableRawPointer?
    private let slotSize: Int
    private var frame: (width: Int, height: Int, slot: Int)?
    private var textures: [Int: MTLTexture] = [:]
    private let lock = NSLock()

    init(memory: UnsafeMutableRawPointer, slotSize: Int) {
        self.memory = memory
        self.slotSize = slotSize
    }

    func start(onChange: @escaping () -> Void) { self.onChange = onChange }

    /// A new frame lies in the slot. Called on the main thread, as `start` is.
    func show(width: Int, height: Int, slot: Int) {
        guard width * height * 4 <= slotSize else { return }
        lock.withLock { frame = (width, height, slot) }
        onChange()
    }

    func texture(on gpu: MTLDevice) -> MTLTexture? {
        lock.withLock {
            guard let memory, let frame else { return nil }
            var texture = textures[frame.slot]
            if texture?.width != frame.width || texture?.height != frame.height {
                let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: frame.width, height: frame.height, mipmapped: false)
                descriptor.usage = .shaderRead
                texture = gpu.makeTexture(descriptor: descriptor)
                textures[frame.slot] = texture
            }
            texture?.replace(region: MTLRegionMake2D(0, 0, frame.width, frame.height), mipmapLevel: 0,
                             withBytes: memory + frame.slot * slotSize, bytesPerRow: frame.width * 4)
            return texture
        }
    }

    /// Gives the memory back once no frame is being read from it.
    func close() {
        lock.withLock {
            if let memory { munmap(memory, slotSize * 2) }
            memory = nil
        }
    }
}
