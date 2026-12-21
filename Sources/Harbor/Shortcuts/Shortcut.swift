import AppKit

/// A key with exact modifiers. Matching uses key codes, so shortcuts work with the Korean layout too.
struct Shortcut: Hashable, Codable {
    static let digits: [UInt16] = [18, 19, 20, 21, 23, 22, 26, 28, 25]
    /// F1 to F4.
    static let functionKeys: [UInt16] = [122, 120, 99, 118]
    private static let usable: NSEvent.ModifierFlags = [.command, .shift, .option, .control]
    private static let names: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E",
        15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-",
        28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 36: "Enter", 37: "L", 38: "J", 39: "'",
        40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "Tab", 49: "Space", 50: "`",
        51: "Delete", 53: "Esc", 122: "F1", 120: "F2", 99: "F3", 118: "F4", 123: "←", 124: "→", 125: "↓", 126: "↑",
    ]

    let keyCode: UInt16
    let modifiers: UInt

    init(_ keyCode: UInt16, _ modifiers: NSEvent.ModifierFlags) {
        self.keyCode = keyCode
        self.modifiers = modifiers.intersection(Self.usable).rawValue
    }

    init(_ event: NSEvent) { self.init(event.keyCode, event.modifierFlags) }

    private var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }

    /// Plain and shifted letters belong to the terminal. Shift+Tab and the backquote alone, the dictation key,
    /// are the exceptions.
    var canBeAssigned: Bool {
        guard Self.names[keyCode] != nil, !isNumberRow else { return false }
        return !flags.isDisjoint(with: [.command, .option, .control]) || (keyCode == 48 && flags == .shift) || (keyCode == 50 && flags.isEmpty)
    }

    /// Command or Option with 1 to 9 opens tabs and waiting sessions.
    private var isNumberRow: Bool { Self.digits.contains(keyCode) && (flags == .command || flags == .option) }

    var label: String {
        let marks: [(NSEvent.ModifierFlags, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        let key = Self.names[keyCode].map { $0 } ?? "#\(keyCode)"
        return marks.filter { flags.contains($0.0) }.map(\.1).joined() + key
    }
}
