import Foundation

/// Mac virtual key codes (the physical key positions from Carbon's `Events.h`), shared by the phone and the host.
public enum KeyCode {
    public static let a: UInt16 = 0x00, s: UInt16 = 0x01, d: UInt16 = 0x02, f: UInt16 = 0x03, h: UInt16 = 0x04
    public static let g: UInt16 = 0x05, z: UInt16 = 0x06, x: UInt16 = 0x07, c: UInt16 = 0x08, v: UInt16 = 0x09
    public static let b: UInt16 = 0x0B, q: UInt16 = 0x0C, w: UInt16 = 0x0D, e: UInt16 = 0x0E, r: UInt16 = 0x0F
    public static let y: UInt16 = 0x10, t: UInt16 = 0x11, one: UInt16 = 0x12, two: UInt16 = 0x13, three: UInt16 = 0x14
    public static let four: UInt16 = 0x15, six: UInt16 = 0x16, five: UInt16 = 0x17, equal: UInt16 = 0x18, nine: UInt16 = 0x19
    public static let seven: UInt16 = 0x1A, minus: UInt16 = 0x1B, eight: UInt16 = 0x1C, zero: UInt16 = 0x1D
    public static let rightBracket: UInt16 = 0x1E, o: UInt16 = 0x1F, u: UInt16 = 0x20, leftBracket: UInt16 = 0x21
    public static let i: UInt16 = 0x22, p: UInt16 = 0x23, l: UInt16 = 0x25, j: UInt16 = 0x26, quote: UInt16 = 0x27
    public static let k: UInt16 = 0x28, semicolon: UInt16 = 0x29, backslash: UInt16 = 0x2A, comma: UInt16 = 0x2B
    public static let slash: UInt16 = 0x2C, n: UInt16 = 0x2D, m: UInt16 = 0x2E, period: UInt16 = 0x2F, grave: UInt16 = 0x32

    public static let returnKey: UInt16 = 0x24, tab: UInt16 = 0x30, space: UInt16 = 0x31, delete: UInt16 = 0x33
    public static let escape: UInt16 = 0x35, command: UInt16 = 0x37, shift: UInt16 = 0x38, capsLock: UInt16 = 0x39
    public static let option: UInt16 = 0x3A, control: UInt16 = 0x3B, rightCommand: UInt16 = 0x36, rightShift: UInt16 = 0x3C
    public static let rightOption: UInt16 = 0x3D, rightControl: UInt16 = 0x3E, function: UInt16 = 0x3F
    public static let forwardDelete: UInt16 = 0x75, home: UInt16 = 0x73, end: UInt16 = 0x77
    public static let pageUp: UInt16 = 0x74, pageDown: UInt16 = 0x79
    public static let left: UInt16 = 0x7B, right: UInt16 = 0x7C, down: UInt16 = 0x7D, up: UInt16 = 0x7E

    public static let f1: UInt16 = 0x7A, f2: UInt16 = 0x78, f3: UInt16 = 0x63, f4: UInt16 = 0x76, f5: UInt16 = 0x60
    public static let f6: UInt16 = 0x61, f7: UInt16 = 0x62, f8: UInt16 = 0x64, f9: UInt16 = 0x65, f10: UInt16 = 0x6D
    public static let f11: UInt16 = 0x67, f12: UInt16 = 0x6F

    public static let functionKeys: [UInt16] = [f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12]

    /// Keys that move the caret or leave a field: pressing one from the phone ends the typing epoch.
    public static let navigation: Set<UInt16> = [returnKey, tab, escape, left, right, up, down, home, end, pageUp, pageDown]

    /// Modifier key codes and the modifier each one holds.
    public static let modifiers: [UInt16: ModifierKeys] = [
        command: .command, rightCommand: .command, shift: .shift, rightShift: .shift,
        option: .option, rightOption: .option, control: .control, rightControl: .control, function: .function,
    ]

    /// A short label for a key code, for layout buttons and the key row.
    public static func label(for code: UInt16) -> String {
        if let s = labels[code] { return s }
        return String(format: "key %02X", code)
    }

    static let labels: [UInt16: String] = {
        var out: [UInt16: String] = [
            returnKey: "return", tab: "tab", space: "space", delete: "delete", escape: "esc",
            command: "⌘", rightCommand: "⌘", shift: "⇧", rightShift: "⇧", option: "⌥", rightOption: "⌥",
            control: "⌃", rightControl: "⌃", function: "fn", capsLock: "caps", forwardDelete: "⌦",
            home: "home", end: "end", pageUp: "pg up", pageDown: "pg dn", left: "←", right: "→", up: "↑", down: "↓",
            minus: "-", equal: "=", leftBracket: "[", rightBracket: "]", backslash: "\\", semicolon: ";",
            quote: "'", comma: ",", period: ".", slash: "/", grave: "`",
        ]
        let letters: [(UInt16, String)] = [
            (a, "A"), (b, "B"), (c, "C"), (d, "D"), (e, "E"), (f, "F"), (g, "G"), (h, "H"), (i, "I"), (j, "J"),
            (k, "K"), (l, "L"), (m, "M"), (n, "N"), (o, "O"), (p, "P"), (q, "Q"), (r, "R"), (s, "S"), (t, "T"),
            (u, "U"), (v, "V"), (w, "W"), (x, "X"), (y, "Y"), (z, "Z"),
            (zero, "0"), (one, "1"), (two, "2"), (three, "3"), (four, "4"), (five, "5"), (six, "6"),
            (seven, "7"), (eight, "8"), (nine, "9"),
        ]
        for (code, s) in letters { out[code] = s }
        for (n, code) in functionKeys.enumerated() { out[code] = "F\(n + 1)" }
        return out
    }()
}
