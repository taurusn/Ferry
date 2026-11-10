import Foundation

/// The phone's key row and keyboard, as the bytes a terminal sends (CODE-TERM-2). With the kitty keyboard protocol's
/// first flag on (attach may push it, spike S3), Esc and the control keys go as `CSI … u`; otherwise in their legacy
/// form. Spike C3 (`spikes/code-c3/out/capture/keys.json`) checked both forms of each against `claude attach`.
public enum TerminalKey: String, Sendable, CaseIterable {
    case escape, tab, backTab, up, down, left, right, controlC, controlR, enter, backspace

    public func bytes(applicationCursor: Bool = false, kittyFlags: Int = 0) -> Data {
        let kitty = kittyFlags & 1 != 0
        let s: String
        switch self {
        case .escape: s = kitty ? "\u{1b}[27u" : "\u{1b}"
        case .tab: s = "\t"
        case .backTab: s = kitty ? "\u{1b}[9;2u" : "\u{1b}[Z"
        case .up: s = applicationCursor ? "\u{1b}OA" : "\u{1b}[A"
        case .down: s = applicationCursor ? "\u{1b}OB" : "\u{1b}[B"
        case .right: s = applicationCursor ? "\u{1b}OC" : "\u{1b}[C"
        case .left: s = applicationCursor ? "\u{1b}OD" : "\u{1b}[D"
        case .controlC: s = kitty ? "\u{1b}[99;5u" : "\u{03}"
        case .controlR: s = kitty ? "\u{1b}[114;5u" : "\u{12}"
        case .enter: s = "\r"
        case .backspace: s = "\u{7f}"
        }
        return Data(s.utf8)
    }
}

public enum TerminalInput {
    /// Text from the iOS keyboard. One character goes as typed (a newline as Enter); anything longer (a paste,
    /// dictation, an autocorrected word) goes as one bracketed paste when the program asked for that mode, so it
    /// never runs line by line. Escape characters inside a paste are dropped, so pasted text cannot end the paste
    /// early or send a key of its own.
    public static func text(_ s: String, bracketedPaste: Bool) -> Data {
        if s.count <= 1 {
            if s == "\n" || s == "\r" || s == "\r\n" { return Data("\r".utf8) }
            return Data(s.utf8)
        }
        let clean = s.replacingOccurrences(of: "\r\n", with: "\r").replacingOccurrences(of: "\n", with: "\r")
            .unicodeScalars.filter { $0 != "\u{1b}" }.map(String.init).joined()
        if bracketedPaste { return Data(("\u{1b}[200~" + clean + "\u{1b}[201~").utf8) }
        return Data(clean.utf8)
    }

    /// A wheel step at a cell (0-based), when the program reports the mouse; nil when it does not. Claude Code's
    /// full-screen view scrolls its transcript with the wheel.
    public static func wheel(up: Bool, col: Int, row: Int, modes: TerminalEmulator.Modes) -> Data? {
        guard modes.mouseTracking != 0 else { return nil }
        let button = up ? 64 : 65
        if modes.sgrMouse { return Data("\u{1b}[<\(button);\(col + 1);\(row + 1)M".utf8) }
        let x = min(col + 1 + 32, 255), y = min(row + 1 + 32, 255)
        return Data([0x1b, 0x5b, 0x4d, UInt8(button + 32), UInt8(x), UInt8(y)])
    }

    /// Focus in or out, when the program asked for focus reports (?1004).
    public static func focus(_ inside: Bool, modes: TerminalEmulator.Modes) -> Data? {
        modes.focusEvents ? Data((inside ? "\u{1b}[I" : "\u{1b}[O").utf8) : nil
    }
}

/// Ferry's tokens a terminal colour is drawn with (PRD-code section 8: the Night ground, nothing new in the palette).
/// Greys and Claude's own accent run along the paper, sage and tint ladder; rust only for red, which Claude Code uses
/// for errors.
public enum TermTone: String, Sendable, CaseIterable {
    case paper, paper2, tint1, tint2, tint3, sage, ink, ink2, rust

    /// The tone for a cell's text. `standard` is paper on the Night ground.
    public static func foreground(_ c: TermColor) -> TermTone {
        switch c {
        case .standard: return .paper
        case .index(let i) where i < 16: return ansi16Foreground[Int(i)]
        case .index(let i): return classify(rgb256(i), background: false)
        case let .rgb(r, g, b): return classify((r, g, b), background: false)
        }
    }

    /// The tone behind a cell, or nil for the ground itself.
    public static func background(_ c: TermColor) -> TermTone? {
        switch c {
        case .standard: return nil
        case .index(let i) where i < 16: return ansi16Background[Int(i)]
        case .index(let i): return classifyBackground(rgb256(i))
        case let .rgb(r, g, b): return classifyBackground((r, g, b))
        }
    }

    private static let ansi16Foreground: [TermTone] = [
        .ink, .rust, .sage, .tint2, .tint3, .tint3, .tint2, .paper,
        .sage, .rust, .tint2, .tint1, .tint2, .tint2, .tint1, .paper2,
    ]
    private static let ansi16Background: [TermTone?] = [
        nil, .rust, .ink, .sage, .ink, .ink, .sage, .tint2,
        .ink, .rust, .sage, .tint2, .sage, .sage, .tint2, .paper,
    ]

    /// xterm's 256-colour table.
    static func rgb256(_ i: UInt8) -> (UInt8, UInt8, UInt8) {
        let v = Int(i)
        if v < 16 {
            let base: [(UInt8, UInt8, UInt8)] = [(0, 0, 0), (205, 0, 0), (0, 205, 0), (205, 205, 0), (0, 0, 238), (205, 0, 205), (0, 205, 205), (229, 229, 229),
                                                 (127, 127, 127), (255, 0, 0), (0, 255, 0), (255, 255, 0), (92, 92, 255), (255, 0, 255), (0, 255, 255), (255, 255, 255)]
            return base[v]
        }
        if v < 232 {
            let n = v - 16
            let steps: [UInt8] = [0, 95, 135, 175, 215, 255]
            return (steps[n / 36], steps[(n / 6) % 6], steps[n % 6])
        }
        let g = UInt8(8 + (v - 232) * 10)
        return (g, g, g)
    }

    /// Hue in degrees, saturation and lightness (HSL), 0...1.
    static func hsl(_ c: (UInt8, UInt8, UInt8)) -> (h: Double, s: Double, l: Double) {
        let r = Double(c.0) / 255, g = Double(c.1) / 255, b = Double(c.2) / 255
        let mx = max(r, g, b), mn = min(r, g, b)
        let l = (mx + mn) / 2
        let d = mx - mn
        if d < 0.0001 { return (0, 0, l) }
        let s = d / (1 - abs(2 * l - 1))
        var h: Double
        if mx == r { h = 60 * ((g - b) / d).truncatingRemainder(dividingBy: 6) }
        else if mx == g { h = 60 * ((b - r) / d + 2) }
        else { h = 60 * ((r - g) / d + 4) }
        if h < 0 { h += 360 }
        return (h, s, l)
    }

    static func isRed(_ h: Double, _ s: Double, _ l: Double) -> Bool {
        s >= 0.35 && l > 0.2 && l < 0.88 && (h >= 340 || h < 10)
    }

    static func classify(_ c: (UInt8, UInt8, UInt8), background: Bool) -> TermTone {
        let (h, s, l) = hsl(c)
        if isRed(h, s, l) { return .rust }
        if s >= 0.35, h >= 10, h < 45, l > 0.3, l < 0.85 { return .sage } // Claude's own orange: quiet, as the sketch draws it
        if s < 0.25 {
            if l >= 0.85 { return .paper }
            if l >= 0.7 { return .tint1 }
            if l >= 0.3 { return .sage }
            return .ink
        }
        if l >= 0.72 { return .tint1 }
        if l >= 0.55 { return .tint2 }
        if l >= 0.4 { return .tint3 }
        return .sage
    }

    static func classifyBackground(_ c: (UInt8, UInt8, UInt8)) -> TermTone? {
        let (h, s, l) = hsl(c)
        if isRed(h, s, l) || (s >= 0.35 && (h >= 340 || h < 10) && l > 0.1) { return .rust }
        if l < 0.1 { return nil }
        if l < 0.4 { return .ink }
        if l < 0.62 { return .sage }
        if l < 0.85 { return .tint2 }
        return .paper
    }
}
