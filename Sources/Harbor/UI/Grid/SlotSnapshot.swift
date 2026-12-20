import AppKit
import CoreImage
import IOSurface

/// A small picture of a slot's terminal for dragging.
enum SlotSnapshot {
    private static let scale: CGFloat = 0.2

    /// A fifth of the terminal's size, fully opaque, as Ghostty's drag preview.
    @MainActor
    static func image(of slot: SlotView) -> NSImage {
        let size = NSSize(width: (slot.terminal.bounds.width * scale).rounded(), height: (slot.terminal.bounds.height * scale).rounded())
        let terminalImage = surfaceImage(in: slot.terminal.layer)
        return NSImage(size: size, flipped: true) { rect in
            Theme.current.background.setFill()
            rect.fill()
            terminalImage?.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            return true
        }
    }

    /// The terminal draws with Metal into an IOSurface; its last frame is read from there.
    private static func surfaceImage(in layer: CALayer?) -> NSImage? {
        guard let layer else { return nil }
        if let contents = layer.contents, CFGetTypeID(contents as CFTypeRef) == IOSurfaceGetTypeID() {
            let ciImage = CIImage(ioSurface: contents as! IOSurfaceRef)
            let rep = NSCIImageRep(ciImage: ciImage)
            let image = NSImage(size: rep.size)
            image.addRepresentation(rep)
            return image
        }
        return layer.sublayers?.lazy.compactMap { surfaceImage(in: $0) }.first
    }
}
