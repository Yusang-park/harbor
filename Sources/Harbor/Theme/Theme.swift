import AppKit
import CoreText
import GhosttyKit
import SwiftUI

/// Colors come from the person's Ghostty config, so the app and its terminals look alike. Surfaces and quiet text are
/// white laid over the background, with the same strengths claude.ai uses.
struct Theme {
    private(set) static var current: Theme!
    /// Harbor's own accent, for selections in its screens.
    private static let clay = NSColor(srgbRed: 0xD9 / 255, green: 0x77 / 255, blue: 0x57 / 255, alpha: 1)

    let background, deep, popover, raised, line, text, muted, dim: NSColor
    let accent, green, yellow, red, blue: NSColor

    static func load(from config: ghostty_config_t) {
        let background = color(config, "background")
        var palette = ghostty_config_palette_s()
        _ = "palette".withCString { ghostty_config_get(config, &palette, $0, 7) }
        let colors = withUnsafeBytes(of: &palette.colors) { Array($0.bindMemory(to: ghostty_config_color_s.self).prefix(16)) }.map(color)
        current = Theme(background: background,
                        deep: white(0.026, over: background),
                        popover: white(0.1, over: background),
                        raised: white(0.15, over: background),
                        line: white(0.12, over: background),
                        text: color(config, "foreground"),
                        muted: white(0.57, over: background),
                        dim: white(0.45, over: background),
                        accent: clay, green: colors[2], yellow: colors[3], red: colors[1], blue: colors[4])
    }

    private static func white(_ strength: CGFloat, over base: NSColor) -> NSColor {
        let mix = { (part: CGFloat) in part + (1 - part) * strength }
        return NSColor(srgbRed: mix(base.redComponent), green: mix(base.greenComponent), blue: mix(base.blueComponent), alpha: 1)
    }

    static let fontName = "JetBrainsMono Nerd Font"

    static func registerFonts() {
        let files = (try? FileManager.default.contentsOfDirectory(at: Paths.fonts, includingPropertiesForKeys: nil)) ?? []
        CTFontManagerRegisterFontURLs(files as CFArray, .process, true, nil)
    }

    private static func color(_ config: ghostty_config_t, _ key: String) -> NSColor {
        var value = ghostty_config_color_s()
        guard key.withCString({ ghostty_config_get(config, &value, $0, UInt(key.utf8.count)) }) else {
            fatalError("Ghostty has no value for \(key)")
        }
        return color(value)
    }

    private static func color(_ value: ghostty_config_color_s) -> NSColor {
        NSColor(srgbRed: Double(value.r) / 255, green: Double(value.g) / 255, blue: Double(value.b) / 255, alpha: 1)
    }
}

extension Color {
    static func theme(_ key: KeyPath<Theme, NSColor>) -> Color { Color(nsColor: Theme.current[keyPath: key]) }
}

extension Font {
    static func mono(_ size: CGFloat) -> Font { .custom(Theme.fontName, size: size) }
}
