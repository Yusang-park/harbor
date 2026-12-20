// Draws Harbor's icon: five piers, one lit, over still water. Run: swift scripts/draw-icon.swift <out.png>
import AppKit

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xff) / 255, green: CGFloat(hex >> 8 & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
}

image.lockFocus()
// The macOS icon grid: an 824 point body with rounded corners, centered.
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let shape = NSBezierPath(roundedRect: body, xRadius: 186, yRadius: 186)
NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = color(0x000000, 0.45)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.set()
color(0x191919).setFill()
shape.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
shape.addClip()
NSGradient(starting: color(0x2b2a28), ending: color(0x131312))!.draw(in: body, angle: -90)
// Water: a darker band below the waterline.
let waterline: CGFloat = 440
NSGradient(starting: color(0x0f1a26), ending: color(0x0b0b0b))!.draw(in: NSRect(x: body.minX, y: body.minY, width: body.width, height: waterline - body.minY), angle: -90)

// Five piers of one height, like the five columns of a tab. The fourth is the session with the cursor.
let width: CGFloat = 84, gap: CGFloat = 34, height: CGFloat = 300
let start = body.midX - (width * 5 + gap * 4) / 2
for index in 0..<5 {
    let x = start + CGFloat(index) * (width + gap)
    let lit = index == 3
    let pier = NSBezierPath(roundedRect: NSRect(x: x, y: waterline, width: width, height: height), xRadius: 20, yRadius: 20)
    (lit ? color(0xd97757) : color(0xefefef, 0.92)).setFill()
    pier.fill()
    // Its reflection, broken into ripples that drift sideways.
    for band in 0..<5 {
        let top = waterline - 26 - CGFloat(band) * 38
        let shrink = CGFloat(band) * 9
        let drift: CGFloat = band % 2 == 0 ? 6 : -6
        let piece = NSBezierPath(roundedRect: NSRect(x: x + shrink + drift, y: top - 16, width: width - shrink * 2, height: 16), xRadius: 8, yRadius: 8)
        (lit ? color(0xd97757, 0.55 - CGFloat(band) * 0.1) : color(0xefefef, 0.2 - CGFloat(band) * 0.038)).setFill()
        piece.fill()
    }
}
// The waterline itself.
color(0xefefef, 0.22).setFill()
NSRect(x: body.minX + 120, y: waterline - 6, width: body.width - 240, height: 3).fill()
NSGraphicsContext.restoreGraphicsState()

// A faint edge so the icon holds on dark docks.
color(0xffffff, 0.08).setStroke()
let edge = NSBezierPath(roundedRect: body.insetBy(dx: 1, dy: 1), xRadius: 185, yRadius: 185)
edge.lineWidth = 2
edge.stroke()
image.unlockFocus()

let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(filePath: CommandLine.arguments[1]))
