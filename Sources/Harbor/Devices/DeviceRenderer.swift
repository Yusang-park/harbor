import AppKit
import Metal
import QuartzCore

/// A phone's picture as the renderer reads it, away from the main thread.
protocol DeviceFrames: AnyObject {
    /// Begins to tell of changes: `onChange` is called on any thread whenever the picture may have changed.
    func start(onChange: @escaping () -> Void)
    /// The picture as it is now, or nil before the first one. Asked for on the renderer's queue alone.
    func texture(on gpu: MTLDevice) -> MTLTexture?
}

/// Draws a phone's frames on the GPU from a queue of its own, so a phone in motion takes no time from typing in the sessions.
/// Frames that come while one is being drawn become one more, the newest.
final class DeviceRenderer {
    let layer = CAMetalLayer()
    /// Called on the main thread with the picture's size in pixels, first and whenever it changes.
    var onSize: (CGSize) -> Void = { _ in }
    private let frames: DeviceFrames
    private let queue = DispatchQueue(label: "harbor.device-screen", qos: .userInteractive)
    private let lock = NSLock()
    private var isWaiting = false
    private var isPaused = false
    private var size: CGSize?

    private static let gpu = MTLCreateSystemDefaultDevice()
    private static let commands = gpu?.makeCommandQueue()
    /// The screen is usually shown at a third of its size, so each point is the mean of four samples inside it: one alone leaves text ragged.
    private static let pipeline: MTLRenderPipelineState? = {
        let source = """
        #include <metal_stdlib>
        using namespace metal;
        struct Corner { float4 position [[position]]; float2 uv; };
        vertex Corner corner(uint id [[vertex_id]]) {
            float2 uv = float2(id & 1, id >> 1);
            return { float4(uv.x * 2 - 1, 1 - uv.y * 2, 0, 1), uv };
        }
        fragment float4 screen(Corner in [[stage_in]], texture2d<float> picture [[texture(0)]]) {
            constexpr sampler smooth(filter::linear, address::clamp_to_edge);
            float2 x = dfdx(in.uv) / 4, y = dfdy(in.uv) / 4;
            float3 color = picture.sample(smooth, in.uv + x + y).rgb + picture.sample(smooth, in.uv + x - y).rgb
                         + picture.sample(smooth, in.uv - x + y).rgb + picture.sample(smooth, in.uv - x - y).rgb;
            return float4(color / 4, 1);
        }
        """
        guard let gpu, let library = try? gpu.makeLibrary(source: source, options: nil) else { return nil }
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "corner")
        descriptor.fragmentFunction = library.makeFunction(name: "screen")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        return try? gpu.makeRenderPipelineState(descriptor: descriptor)
    }()

    init(frames: DeviceFrames) {
        self.frames = frames
        layer.device = Self.gpu
        layer.pixelFormat = .bgra8Unorm
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.isOpaque = true
        layer.contentsGravity = .resizeAspect
        layer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull(), "hidden": NSNull()]
        layer.isHidden = true
        frames.start { [weak self] in self?.redraw() }
    }

    /// Nothing is drawn while the screen is out of sight; what it missed is drawn when it is back.
    func pause(_ pauses: Bool) {
        let wasPaused = lock.withLock { defer { isPaused = pauses }; return isPaused }
        if wasPaused, !pauses { redraw() }
    }

    func redraw() {
        let starts = lock.withLock {
            guard !isWaiting, !isPaused else { return false }
            isWaiting = true
            return true
        }
        guard starts else { return }
        queue.async { [weak self] in
            guard let self else { return }
            lock.withLock { self.isWaiting = false }
            autoreleasepool { self.draw() }
        }
    }

    private func draw() {
        guard let gpu = Self.gpu, let pipeline = Self.pipeline, let picture = frames.texture(on: gpu) else { return }
        let size = CGSize(width: picture.width, height: picture.height)
        if size != self.size {
            self.size = size
            // The view makes room for the new shape and asks for the frame again.
            return DispatchQueue.main.async { [weak self] in self?.onSize(size) }
        }
        guard let drawable = layer.nextDrawable(), let buffer = Self.commands?.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentTexture(picture, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }
}
