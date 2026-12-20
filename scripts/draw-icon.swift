// Draws Harbor's app icon, the paper boat of brand/harbor-symbol.svg, on the macOS icon grid.
// Run: swift scripts/draw-icon.swift <out.png>
import AppKit

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: 1)
}

let image = NSImage(size: NSSize(width: 1024, height: 1024))
image.lockFocus()
// An 824 point body, centered, with the system's soft shadow.
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let unit = body.width / 64
/// A point on the 64-unit grid of the SVG, whose y runs downwards.
func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: body.minX + x * unit, y: body.maxY - y * unit) }
func shape(_ points: [(CGFloat, CGFloat)]) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: point(points[0].0, points[0].1))
    points.dropFirst().forEach { path.line(to: point($0.0, $0.1)) }
    path.close()
    return path
}

NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor(white: 0, alpha: 0.4)
shadow.shadowBlurRadius = 24
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
color(0x191919).setFill()
NSBezierPath(roundedRect: body, xRadius: 14 * unit, yRadius: 14 * unit).fill()
NSGraphicsContext.restoreGraphicsState()

color(0x2bc6a5).setFill()
shape([(10, 36), (54, 36), (46, 50), (18, 50)]).fill()
color(0xefefef).setFill()
shape([(22, 36), (32, 14), (42, 36)]).fill()
image.unlockFocus()

let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
