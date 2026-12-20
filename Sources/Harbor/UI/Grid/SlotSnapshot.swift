import AppKit
import CoreImage
import IOSurface

/// A small picture of a slot for dragging: its title row over what its terminal shows.
enum SlotSnapshot {
    private static let width: CGFloat = 360
    private static let opacity: CGFloat = 0.85

    @MainActor
    static func image(of slot: SlotView, header: NSView) -> NSImage {
        let scale = min(1, width / max(slot.bounds.width, 1))
        let size = NSSize(width: (slot.bounds.width * scale).rounded(), height: (slot.bounds.height * scale).rounded())
        let headerImage = picture(of: header)
        let terminalImage = surfaceImage(in: slot.terminal.layer)
        let image = NSImage(size: size, flipped: true) { rect in
            Theme.current.background.setFill()
            rect.fill()
            let headerHeight = header.bounds.height * scale
            let terminalRect = NSRect(x: 0, y: headerHeight, width: rect.width, height: rect.height - headerHeight)
            terminalImage?.draw(in: terminalRect, from: .zero, operation: .sourceOver, fraction: opacity, respectFlipped: true, hints: nil)
            headerImage?.draw(in: NSRect(x: 0, y: 0, width: rect.width, height: headerHeight), from: .zero, operation: .sourceOver,
                              fraction: opacity, respectFlipped: true, hints: nil)
            Theme.current.blue.setStroke()
            NSBezierPath(rect: rect.insetBy(dx: 0.5, dy: 0.5)).stroke()
            return true
        }
        return image
    }

    @MainActor
    private static func picture(of view: NSView) -> NSImage? {
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(bitmap)
        return image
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
