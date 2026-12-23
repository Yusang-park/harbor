import Foundation

/// The Mac's keys as a phone's keyboard names them: by their place, so the phone's own layout and language decide the letter.
public enum PhoneKey {
    /// Numbers of the USB keyboard page, by the Mac's key codes.
    public static let usages: [UInt16: UInt32] = [
        0: 0x04, 11: 0x05, 8: 0x06, 2: 0x07, 14: 0x08, 3: 0x09, 5: 0x0A, 4: 0x0B, 34: 0x0C, 38: 0x0D, 40: 0x0E, 37: 0x0F, 46: 0x10,
        45: 0x11, 31: 0x12, 35: 0x13, 12: 0x14, 15: 0x15, 1: 0x16, 17: 0x17, 32: 0x18, 9: 0x19, 13: 0x1A, 7: 0x1B, 16: 0x1C, 6: 0x1D,
        18: 0x1E, 19: 0x1F, 20: 0x20, 21: 0x21, 23: 0x22, 22: 0x23, 26: 0x24, 28: 0x25, 25: 0x26, 29: 0x27,
        36: 0x28, 53: 0x29, 51: 0x2A, 48: 0x2B, 49: 0x2C, 27: 0x2D, 24: 0x2E, 33: 0x2F, 30: 0x30, 42: 0x31, 41: 0x33, 39: 0x34,
        50: 0x35, 43: 0x36, 47: 0x37, 44: 0x38, 57: 0x39, 115: 0x4A, 116: 0x4B, 117: 0x4C, 119: 0x4D, 121: 0x4E,
        124: 0x4F, 123: 0x50, 125: 0x51, 126: 0x52, 75: 0x54, 67: 0x55, 78: 0x56, 69: 0x57, 76: 0x58,
        83: 0x59, 84: 0x5A, 85: 0x5B, 86: 0x5C, 87: 0x5D, 88: 0x5E, 89: 0x5F, 91: 0x60, 92: 0x61, 82: 0x62, 65: 0x63, 10: 0x64,
        59: 0xE0, 56: 0xE1, 58: 0xE2, 55: 0xE3, 62: 0xE4, 60: 0xE5, 61: 0xE6, 54: 0xE7,
    ]
    public static let capsLock: UInt16 = 57
}

/// Which modifier keys the phone holds down. The Mac says only that one of them changed, not which way.
public struct HeldModifiers {
    private var held: Set<UInt16> = []
    public init() {}

    /// The key came down or went up; `isOn` is whether its modifier is on now, on either side of the keyboard.
    public mutating func changed(_ key: UInt16, isOn: Bool) -> [(key: UInt16, isDown: Bool)] {
        // Caps Lock reports one change for a whole press.
        if key == PhoneKey.capsLock { return [(key, true), (key, false)] }
        if held.remove(key) != nil { return [(key, false)] }
        guard isOn else { return [] }
        held.insert(key)
        return [(key, true)]
    }

    /// Lets go of all of them, when the phone loses the keys while one is down.
    public mutating func releaseAll() -> [UInt16] {
        defer { held = [] }
        return held.sorted()
    }
}
