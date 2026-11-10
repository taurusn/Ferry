import Foundation

// Ferry Code C3 (PRD-code CODE-TERM-1): a terminal emulator written here, no packages, good enough for Claude Code's
// own interface through `claude attach`. It never stops on what it does not know: unknown sequences are dropped and
// parsing goes on, because a terminal that stalls makes attach stop reading keys (spike S3).
//
// What it understands: UTF-8 (with U+FFFD for bad bytes), C0 controls, cursor movement and saving, erase in line
// and display, insert and delete, scroll regions, the alternate screen, SGR (16, 256 and true colour, bold, dim,
// italic, underline, inverse, strike), wide and combining characters, tab stops, the DEC line-drawing set, bracketed
// paste, mouse and focus reporting modes, synchronised output, the kitty keyboard protocol's flags, and answers to
// the queries attach sends (device status and cursor position, primary and secondary device attributes, XTVERSION,
// DECRQM, the kitty keyboard query, the default colours).

/// A cell's colour as the program asked for it; the view maps it onto Ferry's tokens.
public enum TermColor: Equatable, Sendable, Hashable {
    case standard
    case index(UInt8)
    case rgb(UInt8, UInt8, UInt8)
}

public struct TermAttrs: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8
    public init(rawValue: UInt8) { self.rawValue = rawValue }
    public static let bold = TermAttrs(rawValue: 1 << 0)
    public static let dim = TermAttrs(rawValue: 1 << 1)
    public static let italic = TermAttrs(rawValue: 1 << 2)
    public static let underline = TermAttrs(rawValue: 1 << 3)
    public static let inverse = TermAttrs(rawValue: 1 << 4)
    public static let hidden = TermAttrs(rawValue: 1 << 5)
    public static let strike = TermAttrs(rawValue: 1 << 6)
    public static let blink = TermAttrs(rawValue: 1 << 7)
}

/// The pen: what a printed character carries.
public struct TermStyle: Equatable, Sendable, Hashable {
    public var fg: TermColor = .standard
    public var bg: TermColor = .standard
    public var attrs: TermAttrs = []
    public init(fg: TermColor = .standard, bg: TermColor = .standard, attrs: TermAttrs = []) { self.fg = fg; self.bg = bg; self.attrs = attrs }
}

public struct TermCell: Equatable, Sendable {
    /// The grapheme drawn here ("" for a blank).
    public var text: String
    /// 1 for a normal cell, 2 for the first half of a wide character, 0 for its second half.
    public var width: UInt8
    public var style: TermStyle
    public init(text: String = "", width: UInt8 = 1, style: TermStyle = TermStyle()) { self.text = text; self.width = width; self.style = style }
    public static let blank = TermCell()
}

public final class TerminalEmulator {
    // MARK: Public state

    public private(set) var cols: Int
    public private(set) var rows: Int
    public private(set) var cursorX = 0
    public private(set) var cursorY = 0
    public private(set) var title = ""
    /// Bumped on every change to what is drawn.
    public private(set) var changes = 0

    public struct Modes: Equatable, Sendable {
        /// DECCKM: arrows send SS3 instead of CSI.
        public var applicationCursor = false
        public var bracketedPaste = false
        public var cursorVisible = true
        public var autowrap = true
        public var origin = false
        public var insert = false
        /// 1000, 1002, 1003 (0 when off).
        public var mouseTracking = 0
        public var sgrMouse = false
        public var focusEvents = false
        /// ?2026: the program is drawing a frame; the view waits for the end (or a short timeout).
        public var synchronized = false
        public var alternateScreen = false
        public var applicationKeypad = false
        /// Line feed also returns the carriage (LNM).
        public var newline = false
    }
    public private(set) var modes = Modes()
    /// The kitty keyboard protocol's flags in force (0 when off), for the key encoder.
    public var kittyFlags: Int { kittyStack.last ?? 0 }

    /// Answers to the program's queries, in order; the owner writes them back into the terminal.
    public var respond: (Data) -> Void = { _ in }
    /// Bell rung.
    public var bell: () -> Void = {}
    /// The default colours reported to OSC 10 and 11 queries, as `rgb:rrrr/gggg/bbbb`.
    public var foregroundReport = "rgb:f6f6/f3f3/ebeb"
    public var backgroundReport = "rgb:1f1f/3333/2828"

    /// Lines that scrolled off the top of the main screen, oldest first (at most `scrollbackLimit`).
    public private(set) var scrollback: [[TermCell]] = []
    public var scrollbackLimit = 1000

    // MARK: Private state

    private var main: [[TermCell]]
    private var alt: [[TermCell]]
    private var useAlt = false
    private var pen = TermStyle()
    private var pendingWrap = false
    private var top = 0
    private var bottom: Int
    private var tabs: Set<Int> = []
    private struct Saved { var x = 0, y = 0, pen = TermStyle(), origin = false, autowrap = true, g0Lines = false }
    private var savedMain = Saved()
    private var savedAlt = Saved()
    private var g0Lines = false
    private var g1Lines = false
    private var shifted = false
    private var kittyStack: [Int] = []
    private var lastPrinted: String?

    // Parser
    private enum State { case ground, escape, escapeIntermediate, csi, osc, oscEscape, dcs, dcsEscape, ignoreString, ignoreEscape }
    private var state = State.ground
    private var params: [UInt8] = []
    private var intermediates: [UInt8] = []
    private var oscBuffer: [UInt8] = []
    private var utf8: [UInt8] = []
    private var utf8Need = 0
    private static let maxString = 8192
    private static let maxParams = 256

    public init(cols: Int, rows: Int) {
        self.cols = max(1, cols)
        self.rows = max(1, rows)
        main = Self.blankScreen(self.cols, self.rows)
        alt = Self.blankScreen(self.cols, self.rows)
        bottom = self.rows - 1
        resetTabs()
    }

    private static func blankScreen(_ c: Int, _ r: Int) -> [[TermCell]] {
        Array(repeating: Array(repeating: TermCell.blank, count: c), count: r)
    }

    // MARK: Reading

    /// Row `y` of the visible screen.
    public func line(_ y: Int) -> [TermCell] { screen[y] }

    /// The visible screen as plain text, trailing blanks trimmed (for tests and witnesses).
    public func text() -> String {
        screen.map { Self.lineText($0) }.joined(separator: "\n")
    }

    public static func lineText(_ l: [TermCell]) -> String {
        var s = ""
        for c in l where c.width != 0 { s += c.text.isEmpty ? " " : c.text }
        while s.hasSuffix(" ") { s.removeLast() }
        return s
    }

    private var screen: [[TermCell]] {
        get { useAlt ? alt : main }
    }

    private func setCell(_ y: Int, _ x: Int, _ c: TermCell) {
        if useAlt { alt[y][x] = c } else { main[y][x] = c }
    }

    private func cell(_ y: Int, _ x: Int) -> TermCell { useAlt ? alt[y][x] : main[y][x] }

    private func mutateLine(_ y: Int, _ f: (inout [TermCell]) -> Void) {
        if useAlt { f(&alt[y]) } else { f(&main[y]) }
    }

    // MARK: Feeding

    public func feed(_ data: Data) {
        data.withUnsafeBytes { raw in
            for b in raw.bindMemory(to: UInt8.self) { byte(b) }
        }
        changes &+= 1
    }

    public func feed(_ s: String) { feed(Data(s.utf8)) }

    private func byte(_ b: UInt8) {
        // CAN and SUB abort any sequence; ESC starts a new one (except inside strings, where it may begin ST).
        switch state {
        case .osc, .oscEscape, .dcs, .dcsEscape, .ignoreString, .ignoreEscape:
            stringByte(b)
            return
        default: break
        }
        if b == 0x18 || b == 0x1A { state = .ground; flushUTF8Error(); return }
        if b == 0x1B { flushUTF8Error(); state = .escape; intermediates = []; return }
        switch state {
        case .ground: ground(b)
        case .escape: escape(b)
        case .escapeIntermediate: escapeIntermediate(b)
        case .csi: csi(b)
        default: break
        }
    }

    private func ground(_ b: UInt8) {
        if utf8Need > 0 {
            if b & 0xC0 == 0x80 {
                utf8.append(b)
                utf8Need -= 1
                if utf8Need == 0 {
                    let s = String(decoding: utf8, as: UTF8.self)
                    utf8 = []
                    for u in s.unicodeScalars { print(u) }
                }
                return
            }
            flushUTF8Error()
        }
        switch b {
        case 0x00..<0x20: control(b)
        case 0x7F: break
        case 0x20..<0x7F: print(Unicode.Scalar(b))
        case 0xC2...0xDF: utf8 = [b]; utf8Need = 1
        case 0xE0...0xEF: utf8 = [b]; utf8Need = 2
        case 0xF0...0xF4: utf8 = [b]; utf8Need = 3
        default: print("\u{FFFD}")
        }
    }

    private func flushUTF8Error() {
        if utf8Need > 0 {
            utf8 = []
            utf8Need = 0
            print("\u{FFFD}")
        }
    }

    private func control(_ b: UInt8) {
        switch b {
        case 0x07: bell()
        case 0x08: // BS
            if pendingWrap { pendingWrap = false } else if cursorX > 0 { cursorX -= 1 }
        case 0x09: tab(1)
        case 0x0A, 0x0B, 0x0C:
            lineFeed()
            if modes.newline { cursorX = 0 }
        case 0x0D: cursorX = 0; pendingWrap = false
        case 0x0E: shifted = true
        case 0x0F: shifted = false
        default: break
        }
    }

    // MARK: Printing

    private static let decLines: [UInt8: String] = [
        0x60: "◆", 0x61: "▒", 0x66: "°", 0x67: "±", 0x6A: "┘", 0x6B: "┐", 0x6C: "┌", 0x6D: "└", 0x6E: "┼", 0x6F: "⎺",
        0x70: "⎻", 0x71: "─", 0x72: "⎼", 0x73: "⎽", 0x74: "├", 0x75: "┤", 0x76: "┴", 0x77: "┬", 0x78: "│", 0x79: "≤",
        0x7A: "≥", 0x7B: "π", 0x7C: "≠", 0x7D: "£", 0x7E: "·",
    ]

    private func print(_ u: Unicode.Scalar) {
        var text = String(u)
        if u.value < 0x80, shifted ? g1Lines : g0Lines, let m = Self.decLines[UInt8(u.value)] { text = m }
        let w = Self.width(u)
        if w == 0 {
            // A combining mark, joiner or variation selector joins the character before it.
            attachToPrevious(String(u))
            return
        }
        if pendingWrap, modes.autowrap {
            cursorX = 0
            lineFeed()
        }
        pendingWrap = false
        if w == 2, cursorX == cols - 1 {
            if modes.autowrap {
                setCell(cursorY, cursorX, TermCell(text: "", width: 1, style: pen))
                cursorX = 0
                lineFeed()
            } else {
                cursorX = max(0, cols - 2)
            }
        }
        if modes.insert { insertBlanks(w) }
        clearWide(cursorY, cursorX)
        if w == 2, cursorX + 1 < cols { clearWide(cursorY, cursorX + 1) }
        setCell(cursorY, cursorX, TermCell(text: text, width: UInt8(w), style: pen))
        if w == 2, cursorX + 1 < cols { setCell(cursorY, cursorX + 1, TermCell(text: "", width: 0, style: pen)) }
        lastPrinted = text
        let next = cursorX + w
        if next >= cols {
            cursorX = cols - 1
            pendingWrap = true
        } else {
            cursorX = next
        }
    }

    /// Writing over half of a wide character blanks its other half.
    private func clearWide(_ y: Int, _ x: Int) {
        let c = cell(y, x)
        if c.width == 0, x > 0 { setCell(y, x - 1, TermCell(text: "", width: 1, style: cell(y, x - 1).style)) }
        if c.width == 2, x + 1 < cols { setCell(y, x + 1, TermCell(text: "", width: 1, style: cell(y, x + 1).style)) }
    }

    private func attachToPrevious(_ s: String) {
        var x = pendingWrap ? cursorX : cursorX - 1
        var y = cursorY
        if x < 0 {
            guard y > 0 else { return }
            y -= 1
            x = cols - 1
        }
        if cell(y, x).width == 0, x > 0 { x -= 1 }
        var c = cell(y, x)
        guard !c.text.isEmpty else { return }
        c.text += s
        // An emoji variation selector makes the character wide when there is room (as Claude Code's layout counts it).
        setCell(y, x, c)
    }

    /// Columns a scalar takes: 0 for combining marks and format characters, 2 for East Asian wide and emoji
    /// presentation, else 1.
    public static func width(_ u: Unicode.Scalar) -> Int {
        let v = u.value
        if v < 0x300 { return 1 }
        let p = u.properties
        switch p.generalCategory {
        case .nonspacingMark, .enclosingMark, .format: return 0
        default: break
        }
        if (0x1160...0x11FF).contains(v) || (0xFE00...0xFE0F).contains(v) || (0xE0100...0xE01EF).contains(v) { return 0 }
        if p.isEmojiPresentation { return 2 }
        for r in wide where r.contains(v) { return 2 }
        return 1
    }

    private static let wide: [ClosedRange<UInt32>] = [
        0x1100...0x115F, 0x231A...0x231B, 0x2329...0x232A, 0x2E80...0x303E, 0x3041...0x33FF, 0x3400...0x4DBF,
        0x4E00...0x9FFF, 0xA000...0xA4CF, 0xA960...0xA97F, 0xAC00...0xD7A3, 0xF900...0xFAFF, 0xFE10...0xFE19,
        0xFE30...0xFE6F, 0xFF00...0xFF60, 0xFFE0...0xFFE6, 0x1F300...0x1F64F, 0x1F900...0x1F9FF, 0x20000...0x2FFFD,
        0x30000...0x3FFFD,
    ]

    // MARK: Movement and scrolling

    private func lineFeed() {
        pendingWrap = false
        if cursorY == bottom {
            scrollUp(1)
        } else if cursorY < rows - 1 {
            cursorY += 1
        }
    }

    private func reverseIndex() {
        pendingWrap = false
        if cursorY == top {
            scrollDown(1)
        } else if cursorY > 0 {
            cursorY -= 1
        }
    }

    private func blankLine() -> [TermCell] {
        Array(repeating: TermCell(text: "", width: 1, style: TermStyle(bg: pen.bg)), count: cols)
    }

    private func scrollUp(_ n: Int) {
        let n = min(n, bottom - top + 1)
        guard n > 0 else { return }
        for _ in 0..<n {
            if !useAlt, top == 0 {
                scrollback.append(main[top])
                if scrollback.count > scrollbackLimit { scrollback.removeFirst(scrollback.count - scrollbackLimit) }
            }
            if useAlt {
                alt.remove(at: top)
                alt.insert(blankLine(), at: bottom)
            } else {
                main.remove(at: top)
                main.insert(blankLine(), at: bottom)
            }
        }
    }

    private func scrollDown(_ n: Int) {
        let n = min(n, bottom - top + 1)
        guard n > 0 else { return }
        for _ in 0..<n {
            if useAlt {
                alt.remove(at: bottom)
                alt.insert(blankLine(), at: top)
            } else {
                main.remove(at: bottom)
                main.insert(blankLine(), at: top)
            }
        }
    }

    private func tab(_ n: Int) {
        guard n > 0 else { return }
        for _ in 0..<n {
            var x = cursorX + 1
            while x < cols - 1, !tabs.contains(x) { x += 1 }
            cursorX = min(x, cols - 1)
        }
    }

    private func backTab(_ n: Int) {
        for _ in 0..<max(1, n) {
            var x = cursorX - 1
            while x > 0, !tabs.contains(x) { x -= 1 }
            cursorX = max(0, x)
        }
    }

    private func resetTabs() {
        tabs = Set(stride(from: 8, to: max(cols, 9), by: 8))
    }

    private func moveTo(_ x: Int, _ y: Int) {
        pendingWrap = false
        let minY = modes.origin ? top : 0
        let maxY = modes.origin ? bottom : rows - 1
        cursorX = min(max(0, x), cols - 1)
        cursorY = min(max(minY, y + (modes.origin ? top : 0)), maxY)
    }

    // MARK: Erasing, inserting, deleting

    private func blank() -> TermCell { TermCell(text: "", width: 1, style: TermStyle(bg: pen.bg)) }

    private func eraseInLine(_ mode: Int) {
        pendingWrap = false
        let range: Range<Int>
        switch mode {
        case 0: range = cursorX..<cols
        case 1: range = 0..<min(cols, cursorX + 1)
        case 2: range = 0..<cols
        default: return
        }
        let b = blank()
        mutateLine(cursorY) { l in for x in range { l[x] = b } }
        fixWideEdges(cursorY)
    }

    private func eraseInDisplay(_ mode: Int) {
        let b = blank()
        switch mode {
        case 0:
            eraseInLine(0)
            if cursorY + 1 < rows { for y in (cursorY + 1)..<rows { mutateLine(y) { l in for x in 0..<cols { l[x] = b } } } }
        case 1:
            eraseInLine(1)
            for y in 0..<cursorY { mutateLine(y) { l in for x in 0..<cols { l[x] = b } } }
        case 2:
            for y in 0..<rows { mutateLine(y) { l in for x in 0..<cols { l[x] = b } } }
        case 3:
            scrollback = []
        default: break
        }
    }

    /// After erasing part of a line, a wide character cut in half becomes a blank.
    private func fixWideEdges(_ y: Int) {
        mutateLine(y) { l in
            for x in 0..<l.count {
                if l[x].width == 2, x + 1 >= l.count || l[x + 1].width != 0 { l[x] = TermCell(text: "", width: 1, style: l[x].style) }
                if l[x].width == 0, x == 0 || l[x - 1].width != 2 { l[x] = TermCell(text: "", width: 1, style: l[x].style) }
            }
        }
    }

    private func insertBlanks(_ n: Int) {
        let n = min(max(1, n), cols - cursorX)
        let b = blank()
        mutateLine(cursorY) { l in
            l.insert(contentsOf: Array(repeating: b, count: n), at: cursorX)
            l.removeLast(n)
        }
        fixWideEdges(cursorY)
    }

    private func deleteChars(_ n: Int) {
        let n = min(max(1, n), cols - cursorX)
        let b = blank()
        mutateLine(cursorY) { l in
            l.removeSubrange(cursorX..<(cursorX + n))
            l.append(contentsOf: Array(repeating: b, count: n))
        }
        fixWideEdges(cursorY)
    }

    private func eraseChars(_ n: Int) {
        let n = min(max(1, n), cols - cursorX)
        let b = blank()
        mutateLine(cursorY) { l in for x in cursorX..<(cursorX + n) { l[x] = b } }
        fixWideEdges(cursorY)
    }

    private func insertLines(_ n: Int) {
        guard cursorY >= top, cursorY <= bottom else { return }
        let n = min(max(1, n), bottom - cursorY + 1)
        for _ in 0..<n {
            if useAlt { alt.remove(at: bottom); alt.insert(blankLine(), at: cursorY) }
            else { main.remove(at: bottom); main.insert(blankLine(), at: cursorY) }
        }
        cursorX = 0
        pendingWrap = false
    }

    private func deleteLines(_ n: Int) {
        guard cursorY >= top, cursorY <= bottom else { return }
        let n = min(max(1, n), bottom - cursorY + 1)
        for _ in 0..<n {
            if useAlt { alt.remove(at: cursorY); alt.insert(blankLine(), at: bottom) }
            else { main.remove(at: cursorY); main.insert(blankLine(), at: bottom) }
        }
        cursorX = 0
        pendingWrap = false
    }

    // MARK: Escape sequences

    private func escape(_ b: UInt8) {
        switch b {
        case 0x00..<0x20: control(b)
        case 0x20...0x2F:
            intermediates = [b]
            state = .escapeIntermediate
        case 0x5B: // [
            params = []
            intermediates = []
            state = .csi
        case 0x5D: // ]
            oscBuffer = []
            state = .osc
        case 0x50: // P
            oscBuffer = []
            state = .dcs
        case 0x58, 0x5E, 0x5F: // SOS, PM, APC
            state = .ignoreString
        default:
            state = .ground
            escFinal(b)
        }
    }

    private func escapeIntermediate(_ b: UInt8) {
        switch b {
        case 0x00..<0x20: control(b)
        case 0x20...0x2F: if intermediates.count < 4 { intermediates.append(b) }
        default:
            state = .ground
            if let i = intermediates.first {
                switch i {
                case 0x28: g0Lines = b == 0x30 // ( designates G0
                case 0x29: g1Lines = b == 0x30 // ) designates G1
                case 0x23 where b == 0x38: // DECALN: fill with E
                    for y in 0..<rows { mutateLine(y) { l in for x in 0..<cols { l[x] = TermCell(text: "E") } } }
                default: break
                }
            }
        }
    }

    private func escFinal(_ b: UInt8) {
        switch b {
        case 0x37: saveCursor() // 7
        case 0x38: restoreCursor() // 8
        case 0x44: lineFeed() // D IND
        case 0x45: cursorX = 0; lineFeed() // E NEL
        case 0x48: tabs.insert(cursorX) // H HTS
        case 0x4D: reverseIndex() // M RI
        case 0x63: reset() // c RIS
        case 0x3D: modes.applicationKeypad = true // =
        case 0x3E: modes.applicationKeypad = false // >
        default: break
        }
    }

    private func saveCursor() {
        let s = Saved(x: cursorX, y: cursorY, pen: pen, origin: modes.origin, autowrap: modes.autowrap, g0Lines: g0Lines)
        if useAlt { savedAlt = s } else { savedMain = s }
    }

    private func restoreCursor() {
        let s = useAlt ? savedAlt : savedMain
        cursorX = min(s.x, cols - 1)
        cursorY = min(s.y, rows - 1)
        pen = s.pen
        modes.origin = s.origin
        modes.autowrap = s.autowrap
        g0Lines = s.g0Lines
        pendingWrap = false
    }

    public func reset() {
        let c = cols, r = rows
        main = Self.blankScreen(c, r)
        alt = Self.blankScreen(c, r)
        useAlt = false
        pen = TermStyle()
        cursorX = 0; cursorY = 0
        top = 0; bottom = r - 1
        modes = Modes()
        kittyStack = []
        savedMain = Saved(); savedAlt = Saved()
        g0Lines = false; g1Lines = false; shifted = false
        pendingWrap = false
        resetTabs()
    }

    // MARK: Strings (OSC, DCS, APC)

    private func stringByte(_ b: UInt8) {
        switch state {
        case .osc:
            if b == 0x07 { osc(); state = .ground }
            else if b == 0x1B { state = .oscEscape }
            else if b == 0x18 || b == 0x1A { state = .ground }
            else if oscBuffer.count < Self.maxString { oscBuffer.append(b) }
        case .oscEscape:
            if b == 0x5C { osc(); state = .ground } else { osc(); state = .escape; escape(b) }
        case .dcs:
            if b == 0x1B { state = .dcsEscape }
            else if b == 0x18 || b == 0x1A { state = .ground }
            else if oscBuffer.count < Self.maxString { oscBuffer.append(b) }
        case .dcsEscape:
            if b == 0x5C { dcs(); state = .ground } else { state = .escape; escape(b) }
        case .ignoreString:
            if b == 0x1B { state = .ignoreEscape } else if b == 0x18 || b == 0x1A { state = .ground }
        case .ignoreEscape:
            if b == 0x5C { state = .ground } else { state = .escape; escape(b) }
        default: break
        }
    }

    private func osc() {
        let s = String(decoding: oscBuffer, as: UTF8.self)
        oscBuffer = []
        let parts = s.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
        guard let code = parts.first.flatMap({ Int($0) }) else { return }
        let arg = parts.count > 1 ? String(parts[1]) : ""
        switch code {
        case 0, 2: title = String(arg.prefix(200))
        case 10 where arg == "?": respond(Data("\u{1b}]10;\(foregroundReport)\u{1b}\\".utf8))
        case 11 where arg == "?": respond(Data("\u{1b}]11;\(backgroundReport)\u{1b}\\".utf8))
        case 12 where arg == "?": respond(Data("\u{1b}]12;\(foregroundReport)\u{1b}\\".utf8))
        default: break // icon names, hyperlinks, notifications, progress, clipboard, palette: not drawn
        }
    }

    private func dcs() {
        let s = String(decoding: oscBuffer, as: UTF8.self)
        oscBuffer = []
        // DECRQSS (`$q`): say it is not supported, so a program never waits for an answer.
        if s.hasPrefix("$q") { respond(Data("\u{1b}P0$r\u{1b}\\".utf8)) }
    }

    // MARK: CSI

    private func csi(_ b: UInt8) {
        switch b {
        case 0x00..<0x20: control(b)
        case 0x30...0x3F:
            if params.count < Self.maxParams { params.append(b) }
        case 0x20...0x2F:
            if intermediates.count < 4 { intermediates.append(b) }
        case 0x40...0x7E:
            state = .ground
            csiFinal(b)
        default:
            state = .ground
        }
    }

    /// Parameters split on `;`, each with its `:` sub-parameters; a private marker (`?`, `>`, `<`, `=`) apart.
    private struct Params {
        var marker: UInt8?
        var list: [[Int?]]
        func at(_ i: Int, _ def: Int) -> Int {
            guard i < list.count, let v = list[i].first ?? nil else { return def }
            return v
        }
        /// Like `at`, but a 0 counts as the default (movement counts).
        func count(_ i: Int, _ def: Int = 1) -> Int { let v = at(i, def); return v == 0 ? def : v }
    }

    private func parsed() -> Params {
        var marker: UInt8?
        var bytes = params[...]
        if let f = bytes.first, (0x3C...0x3F).contains(f) { marker = f; bytes = bytes.dropFirst() }
        var list: [[Int?]] = [[]]
        var cur: Int?
        func push() { list[list.count - 1].append(cur); cur = nil }
        for b in bytes {
            switch b {
            case 0x30...0x39: cur = min((cur ?? 0) * 10 + Int(b - 0x30), 99_999)
            case 0x3A: push()
            case 0x3B: push(); list.append([])
            default: break
            }
        }
        push()
        return Params(marker: marker, list: list)
    }

    private func csiFinal(_ f: UInt8) {
        let p = parsed()
        let inter = intermediates.first
        if let inter {
            switch (inter, f) {
            case (0x24, 0x70): requestMode(p) // $p DECRQM
            case (0x21, 0x70): softReset() // !p DECSTR
            default: break // DECSCUSR (` q`), DECSCA and the rest: not drawn
            }
            return
        }
        switch p.marker {
        case 0x3F: privateCSI(f, p); return // ?
        case 0x3E: // >
            switch f {
            case 0x63: respond(Data("\u{1b}[>1;10;0c".utf8)) // DA2
            case 0x71: respond(Data("\u{1b}P>|Ferry\u{1b}\\".utf8)) // XTVERSION
            case 0x75: kittyStack.append(p.at(0, 0)); if kittyStack.count > 16 { kittyStack.removeFirst() } // push
            default: break // XTMODKEYS (`>…m`) and others
            }
            return
        case 0x3C: // <
            if f == 0x75 { let n = p.count(0); kittyStack.removeLast(min(n, kittyStack.count)) } // pop
            return
        case 0x3D: // =
            if f == 0x75 { // set
                let flags = p.at(0, 0), how = p.at(1, 1)
                var cur = kittyStack.popLast() ?? 0
                switch how {
                case 2: cur |= flags
                case 3: cur &= ~flags
                default: cur = flags
                }
                kittyStack.append(cur)
            }
            return
        default: break
        }
        switch f {
        case 0x40: insertBlanks(p.count(0)) // @ ICH
        case 0x41: moveRel(0, -p.count(0)) // A CUU
        case 0x42, 0x65: moveRel(0, p.count(0)) // B CUD, e VPR
        case 0x43, 0x61: moveRel(p.count(0), 0) // C CUF, a HPR
        case 0x44: moveRel(-p.count(0), 0) // D CUB
        case 0x45: cursorX = 0; moveRel(0, p.count(0)) // E CNL
        case 0x46: cursorX = 0; moveRel(0, -p.count(0)) // F CPL
        case 0x47, 0x60: pendingWrap = false; cursorX = min(max(0, p.count(0) - 1), cols - 1) // G CHA, ` HPA
        case 0x48, 0x66: moveTo(p.count(1) - 1, p.count(0) - 1) // H CUP, f HVP
        case 0x49: tab(p.count(0)) // I CHT
        case 0x4A: eraseInDisplay(p.at(0, 0)) // J ED
        case 0x4B: eraseInLine(p.at(0, 0)) // K EL
        case 0x4C: insertLines(p.count(0)) // L IL
        case 0x4D: deleteLines(p.count(0)) // M DL
        case 0x50: deleteChars(p.count(0)) // P DCH
        case 0x53: scrollUp(p.count(0)) // S SU
        case 0x54: scrollDown(p.count(0)) // T SD
        case 0x58: eraseChars(p.count(0)) // X ECH
        case 0x5A: backTab(p.count(0)) // Z CBT
        case 0x62: // b REP
            if let l = lastPrinted { for _ in 0..<min(p.count(0), cols * rows) { for u in l.unicodeScalars { print(u) } } }
        case 0x63: if p.at(0, 0) == 0 { respond(Data("\u{1b}[?62;22c".utf8)) } // c DA1
        case 0x64: // d VPA
            pendingWrap = false
            cursorY = min(max(0, p.count(0) - 1 + (modes.origin ? top : 0)), rows - 1)
        case 0x67: // g TBC
            switch p.at(0, 0) {
            case 0: tabs.remove(cursorX)
            case 3: tabs = []
            default: break
            }
        case 0x68, 0x6C: // h SM, l RM
            for q in p.list.compactMap({ $0.first ?? nil }) {
                if q == 4 { modes.insert = f == 0x68 }
                if q == 20 { modes.newline = f == 0x68 }
            }
        case 0x6D: sgr(p) // m
        case 0x6E: // n DSR
            switch p.at(0, 0) {
            case 5: respond(Data("\u{1b}[0n".utf8))
            case 6: respond(Data("\u{1b}[\(cursorY + 1 - (modes.origin ? top : 0));\(cursorX + 1)R".utf8))
            default: break
            }
        case 0x72: // r DECSTBM
            let t = p.count(0) - 1, b = p.count(1, rows) - 1
            if t < b, b < rows {
                top = t; bottom = b
            } else if p.list.count <= 1, p.at(0, 0) == 0 {
                top = 0; bottom = rows - 1
            }
            moveTo(0, 0)
        case 0x73: saveCursor() // s SCOSC
        case 0x74: // t XTWINOPS: only the size report
            if p.at(0, 0) == 18 { respond(Data("\u{1b}[8;\(rows);\(cols)t".utf8)) }
        case 0x75: restoreCursor() // u SCORC
        default: break
        }
    }

    private func moveRel(_ dx: Int, _ dy: Int) {
        pendingWrap = false
        cursorX = min(max(0, cursorX + dx), cols - 1)
        if dy != 0 {
            // Up and down stop at the scroll region's edge when the cursor is inside it.
            let lo = cursorY >= top ? top : 0
            let hi = cursorY <= bottom ? bottom : rows - 1
            cursorY = min(max(lo, cursorY + dy), hi)
        }
    }

    private func softReset() {
        modes.insert = false
        modes.origin = false
        modes.autowrap = true
        modes.cursorVisible = true
        modes.applicationCursor = false
        top = 0; bottom = rows - 1
        pen = TermStyle()
        pendingWrap = false
    }

    private func privateCSI(_ f: UInt8, _ p: Params) {
        switch f {
        case 0x68, 0x6C: // h, l
            let on = f == 0x68
            for m in p.list.compactMap({ $0.first ?? nil }) { setPrivateMode(m, on) }
        case 0x6E: // ?6n DECXCPR
            if p.at(0, 0) == 6 { respond(Data("\u{1b}[?\(cursorY + 1);\(cursorX + 1)R".utf8)) }
        case 0x75: // ?u kitty keyboard query
            respond(Data("\u{1b}[?\(kittyFlags)u".utf8))
        case 0x4A: eraseInDisplay(p.at(0, 0)) // DECSED
        case 0x4B: eraseInLine(p.at(0, 0)) // DECSEL
        default: break // ?r, ?s (save and restore modes), ?$p handled above
        }
    }

    private func setPrivateMode(_ m: Int, _ on: Bool) {
        switch m {
        case 1: modes.applicationCursor = on
        case 6: modes.origin = on; moveTo(0, 0)
        case 7: modes.autowrap = on; if !on { pendingWrap = false }
        case 25: modes.cursorVisible = on
        case 47, 1047: switchScreen(on, clear: m == 1047, saveCursor: false)
        case 1049: switchScreen(on, clear: true, saveCursor: true)
        case 1048: if on { saveCursor() } else { restoreCursor() }
        case 1000, 1002, 1003: modes.mouseTracking = on ? m : (modes.mouseTracking == m ? 0 : modes.mouseTracking)
        case 1004: modes.focusEvents = on
        case 1006: modes.sgrMouse = on
        case 2004: modes.bracketedPaste = on
        case 2026: modes.synchronized = on
        default: break // 12 (blink), 1005, 1015, 2031 (palette notices) and others: noted, not drawn
        }
    }

    private func switchScreen(_ on: Bool, clear: Bool, saveCursor save: Bool) {
        guard on != useAlt else { return }
        if on {
            if save { saveCursor() }
            useAlt = true
            modes.alternateScreen = true
            if clear { alt = Self.blankScreen(cols, rows) }
        } else {
            if clear { alt = Self.blankScreen(cols, rows) }
            useAlt = false
            modes.alternateScreen = false
            if save { restoreCursor() }
        }
        pendingWrap = false
    }

    private func requestMode(_ p: Params) {
        let m = p.at(0, 0)
        guard p.marker == 0x3F else {
            respond(Data("\u{1b}[\(m);0$y".utf8))
            return
        }
        let state: Int
        switch m {
        case 1: state = modes.applicationCursor ? 1 : 2
        case 7: state = modes.autowrap ? 1 : 2
        case 25: state = modes.cursorVisible ? 1 : 2
        case 1000, 1002, 1003: state = modes.mouseTracking == m ? 1 : 2
        case 1004: state = modes.focusEvents ? 1 : 2
        case 1006: state = modes.sgrMouse ? 1 : 2
        case 1049, 1047, 47: state = useAlt ? 1 : 2
        case 2004: state = modes.bracketedPaste ? 1 : 2
        case 2026: state = modes.synchronized ? 1 : 2
        default: state = 0
        }
        respond(Data("\u{1b}[?\(m);\(state)$y".utf8))
    }

    // MARK: SGR

    private func sgr(_ p: Params) {
        if p.marker != nil { return }
        var i = 0
        let list = p.list
        while i < list.count {
            let group = list[i]
            let code = (group.first ?? nil) ?? 0
            switch code {
            case 0: pen = TermStyle()
            case 1: pen.attrs.insert(.bold)
            case 2: pen.attrs.insert(.dim)
            case 3: pen.attrs.insert(.italic)
            case 4: if (group.count > 1 ? group[1] ?? 1 : 1) == 0 { pen.attrs.remove(.underline) } else { pen.attrs.insert(.underline) }
            case 5, 6: pen.attrs.insert(.blink)
            case 7: pen.attrs.insert(.inverse)
            case 8: pen.attrs.insert(.hidden)
            case 9: pen.attrs.insert(.strike)
            case 21: pen.attrs.insert(.underline)
            case 22: pen.attrs.remove([.bold, .dim])
            case 23: pen.attrs.remove(.italic)
            case 24: pen.attrs.remove(.underline)
            case 25: pen.attrs.remove(.blink)
            case 27: pen.attrs.remove(.inverse)
            case 28: pen.attrs.remove(.hidden)
            case 29: pen.attrs.remove(.strike)
            case 30...37: pen.fg = .index(UInt8(code - 30))
            case 39: pen.fg = .standard
            case 40...47: pen.bg = .index(UInt8(code - 40))
            case 49: pen.bg = .standard
            case 90...97: pen.fg = .index(UInt8(code - 90 + 8))
            case 100...107: pen.bg = .index(UInt8(code - 100 + 8))
            case 38, 48, 58:
                var color: TermColor?
                if group.count > 1 {
                    // Colon form: 38:5:n or 38:2:[space]:r:g:b
                    let sub = group.dropFirst().map { $0 ?? 0 }
                    if sub.first == 5, sub.count >= 2 { color = .index(UInt8(clamping: sub[1])) }
                    if sub.first == 2 {
                        let rgb = sub.count >= 5 ? Array(sub.suffix(3)) : Array(sub.dropFirst())
                        if rgb.count == 3 { color = .rgb(UInt8(clamping: rgb[0]), UInt8(clamping: rgb[1]), UInt8(clamping: rgb[2])) }
                    }
                } else if i + 1 < list.count {
                    let kind = (list[i + 1].first ?? nil) ?? 0
                    if kind == 5, i + 2 < list.count {
                        color = .index(UInt8(clamping: (list[i + 2].first ?? nil) ?? 0))
                        i += 2
                    } else if kind == 2, i + 4 < list.count {
                        func v(_ k: Int) -> UInt8 { UInt8(clamping: (list[i + k].first ?? nil) ?? 0) }
                        color = .rgb(v(2), v(3), v(4))
                        i += 4
                    } else {
                        i += 1
                    }
                }
                if let color {
                    if code == 38 { pen.fg = color } else if code == 48 { pen.bg = color }
                }
            case 59: break
            default: break
            }
            i += 1
        }
    }

    // MARK: Size

    /// The phone's view changed size: keep what fits, push lines off the top of the main screen into scrollback
    /// so the cursor stays on screen (the program redraws on SIGWINCH anyway).
    public func resize(cols newCols: Int, rows newRows: Int) {
        let c = max(1, newCols), r = max(1, newRows)
        guard c != cols || r != rows else { return }
        func fit(_ lines: [[TermCell]], keepBottom: Int) -> [[TermCell]] {
            var out = lines.map { l -> [TermCell] in
                var l = l
                if l.count > c {
                    l.removeLast(l.count - c)
                    if l.last?.width == 2 { l[c - 1] = TermCell(text: "", width: 1, style: l[c - 1].style) }
                } else if l.count < c {
                    l.append(contentsOf: Array(repeating: TermCell.blank, count: c - l.count))
                }
                return l
            }
            if out.count > r {
                let cut = min(out.count - r, keepBottom)
                out.removeFirst(cut)
                if out.count > r { out.removeLast(out.count - r) }
            }
            while out.count < r { out.append(Array(repeating: TermCell.blank, count: c)) }
            return out
        }
        // Lines below the cursor on the main screen go first; then lines from the top into scrollback.
        var lines = main
        if lines.count > r {
            let below = max(0, lines.count - 1 - cursorYMain)
            let dropBottom = min(below, lines.count - r)
            if dropBottom > 0 { lines.removeLast(dropBottom) }
            if lines.count > r {
                let n = lines.count - r
                if !useAlt { scrollback.append(contentsOf: lines.prefix(n)) }
                if scrollback.count > scrollbackLimit { scrollback.removeFirst(scrollback.count - scrollbackLimit) }
                if !useAlt { cursorY -= n }
            }
        }
        main = fit(lines, keepBottom: Int.max)
        alt = fit(alt, keepBottom: 0)
        cols = c
        rows = r
        top = 0
        bottom = r - 1
        cursorX = min(cursorX, c - 1)
        cursorY = min(max(0, cursorY), r - 1)
        savedMain.x = min(savedMain.x, c - 1); savedMain.y = min(savedMain.y, r - 1)
        savedAlt.x = min(savedAlt.x, c - 1); savedAlt.y = min(savedAlt.y, r - 1)
        pendingWrap = false
        resetTabs()
        changes &+= 1
    }

    private var cursorYMain: Int { useAlt ? savedMain.y : cursorY }
}
