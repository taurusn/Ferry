import Foundation
import Testing
@testable import FerryKit

@Suite("Code terminal: wire (C3)")
struct CodeTerminalWireTests {
    @Test("terminal messages round trip, split in order and refuse oversize data")
    func messages() throws {
        let all: [TerminalMessage] = [.output(id: 1, data: Data("\u{1b}[2J❯ hi".utf8)), .input(id: 9, data: Data([0x1b, 0x5b, 0x41])),
                                      .ended(id: 4, reason: "The session ended."), .output(id: 2, data: Data())]
        for m in all { #expect(try TerminalMessage(decoding: m.encoded()) == m) }
        for m in all { #expect(m.encoded().count <= FrameType.terminal.maxPayload) }
        let big = Data((0..<(TerminalMessage.maxData * 2 + 5)).map { UInt8($0 % 251) })
        let parts = TerminalMessage.split(big, id: 3, input: false)
        #expect(parts.count == 3)
        var joined = Data()
        for p in parts { if case let .output(id, d) = p { #expect(id == 3); joined.append(d) } }
        #expect(joined == big)
        var w = ByteWriter()
        w.u8(1); w.u32(1); w.bytes(Data(count: TerminalMessage.maxData + 1))
        #expect(throws: WireError.self) { try TerminalMessage(decoding: w.data) }
        #expect(throws: WireError.unknownSubtype(9)) { try TerminalMessage(decoding: Data([9, 0, 0, 0, 0])) }
        #expect(throws: WireError.truncated) { try TerminalMessage(decoding: Data([1, 0])) }
    }

    @Test("the terminal needs Terminal (with Steer and Answer), never passes a locked Mac, and sizes clamp")
    func policy() {
        let open = Command.codeTermOpen(CodeTermOpen(session: CodeSessionRef(account: "a", sessionID: "s"), size: CodeTermSize(cols: 5, rows: 900)))
        #expect(open.isCode && open.changesState && !open.codeLockable && !open.allowedWhileLocked)
        #expect(open.requiredPermission == .codeTerminal)
        #expect(!Command.codeTermResize(id: 1, size: CodeTermSize(cols: 80, rows: 24)).changesState)
        #expect(!Command.codeTermClose(id: 1).codeLockable)
        #expect(CodeTermSize(cols: 5, rows: 900).clamped == CodeTermSize(cols: 20, rows: 200))
        #expect(Permissions([.codeAnswer, .codeTerminal]).normalizedForCode == [.codeAnswer])
        #expect(codeTerminalFeature != codeFeature)
    }
}

@Suite("Code terminal: emulator (C3)")
struct TerminalEmulatorTests {
    func term(_ c: Int = 20, _ r: Int = 6) -> TerminalEmulator { TerminalEmulator(cols: c, rows: r) }

    @Test("prints, wraps at the edge and scrolls into scrollback")
    func printing() {
        let t = term(5, 3)
        t.feed("abcdefgh\r\nij\r\nkl\r\nmn")
        #expect(t.text() == "ij\nkl\nmn")
        #expect(t.scrollback.map(TerminalEmulator.lineText) == ["abcde", "fgh"])
        // The last column holds the cursor until the next character (pending wrap).
        let u = term(5, 2)
        u.feed("abcde")
        #expect(u.cursorX == 4 && u.cursorY == 0)
        u.feed("\r")
        #expect(u.cursorX == 0 && u.cursorY == 0)
    }

    @Test("cursor movement, saving and restoring")
    func cursor() {
        let t = term(10, 5)
        t.feed("\u{1b}[3;4HX\u{1b}[2AY\u{1b}[10CZ\u{1b}[G!")
        #expect(TerminalEmulator.lineText(t.line(2)) == "   X")
        #expect(TerminalEmulator.lineText(t.line(0)) == "!   Y    Z")
        t.feed("\u{1b}[5;5H\u{1b}7\u{1b}[1;1H\u{1b}8Q")
        #expect(TerminalEmulator.lineText(t.line(4)) == "    Q")
        t.feed("\u{1b}[2;2H\u{1b}[s\u{1b}[H\u{1b}[uR")
        #expect(TerminalEmulator.lineText(t.line(1)) == " R")
    }

    @Test("erase in line and display, insert and delete characters and lines")
    func erase() {
        let t = term(6, 3)
        t.feed("abcdef\r\nghijkl\r\nmnopqr")
        t.feed("\u{1b}[2;3H\u{1b}[K")
        #expect(t.text() == "abcdef\ngh\nmnopqr")
        t.feed("\u{1b}[1;3H\u{1b}[1K")
        #expect(TerminalEmulator.lineText(t.line(0)) == "   def")
        t.feed("\u{1b}[3;2H\u{1b}[2P")
        #expect(TerminalEmulator.lineText(t.line(2)) == "mpqr")
        t.feed("\u{1b}[3;2H\u{1b}[2@")
        #expect(TerminalEmulator.lineText(t.line(2)) == "m  pqr")
        t.feed("\u{1b}[3;1H\u{1b}[3X")
        #expect(TerminalEmulator.lineText(t.line(2)) == "   pqr")
        t.feed("\u{1b}[1;1H\u{1b}[L")
        #expect(t.text() == "\n   def\ngh")
        t.feed("\u{1b}[M")
        #expect(t.text() == "   def\ngh\n")
        t.feed("\u{1b}[2;1H\u{1b}[J")
        #expect(t.text() == "   def\n\n")
        t.feed("\u{1b}[2J")
        #expect(t.text() == "\n\n")
    }

    @Test("a scroll region scrolls only inside itself; reverse index scrolls down")
    func scrollRegion() {
        let t = term(4, 5)
        t.feed("1\r\n2\r\n3\r\n4\r\n5")
        t.feed("\u{1b}[2;4r\u{1b}[4;1H\n")
        #expect(t.text() == "1\n3\n4\n\n5")
        #expect(t.scrollback.isEmpty)
        t.feed("\u{1b}[2;1H\u{1b}M")
        #expect(t.text() == "1\n\n3\n4\n5")
        t.feed("\u{1b}[r\u{1b}[5;1H\n")
        #expect(t.text() == "\n3\n4\n5\n")
    }

    @Test("the alternate screen keeps the main screen and the cursor")
    func alternate() {
        let t = term(8, 3)
        t.feed("main\r\nline")
        t.feed("\u{1b}[?1049h")
        #expect(t.modes.alternateScreen && t.text() == "\n\n")
        t.feed("\u{1b}[HALT")
        #expect(TerminalEmulator.lineText(t.line(0)) == "ALT")
        t.feed("\u{1b}[?1049l")
        #expect(!t.modes.alternateScreen && t.text() == "main\nline\n")
        #expect(t.cursorX == 4 && t.cursorY == 1)
    }

    @Test("SGR: 16, 256 and true colour, attributes, colon forms and reset")
    func sgr() {
        let t = term(20, 2)
        t.feed("\u{1b}[1;31ma\u{1b}[38;5;245;48;2;55;55;55mb\u{1b}[38:2::1:2:3;4mc\u{1b}[22;24;39;49md\u{1b}[7;2;9me\u{1b}[0mf")
        let l = t.line(0)
        #expect(l[0].style == TermStyle(fg: .index(1), attrs: .bold))
        #expect(l[1].style == TermStyle(fg: .index(245), bg: .rgb(55, 55, 55), attrs: .bold))
        #expect(l[2].style == TermStyle(fg: .rgb(1, 2, 3), bg: .rgb(55, 55, 55), attrs: [.bold, .underline]))
        #expect(l[3].style == TermStyle())
        #expect(l[4].style.attrs == [.inverse, .dim, .strike])
        #expect(l[5].style == TermStyle())
    }

    @Test("wide characters take two cells; combining marks join; bad UTF-8 shows U+FFFD; split UTF-8 joins")
    func unicode() {
        let t = term(6, 2)
        t.feed("a漢b")
        #expect(t.line(0)[1].width == 2 && t.line(0)[2].width == 0 && t.line(0)[3].text == "b")
        t.feed("e\u{301}")
        #expect(t.line(0)[4].text == "e\u{301}")
        t.feed(Data([0xFF]))
        #expect(t.line(0)[5].text == "\u{FFFD}")
        let u = term(6, 2)
        let bytes = Array("⏺✻".utf8)
        u.feed(Data(bytes[0..<2]))
        u.feed(Data(bytes[2...]))
        #expect(TerminalEmulator.lineText(u.line(0)) == "⏺✻")
        // A wide character at the last column wraps first.
        let w = term(3, 2)
        w.feed("ab漢")
        #expect(TerminalEmulator.lineText(w.line(1)) == "漢")
        // Claude Code's marks are one column wide, as its own layout counts them.
        for s in ["⏺", "✻", "⎿", "❯", "⏵", "─", "╭", "▐", "✳"] { #expect(TerminalEmulator.width(s.unicodeScalars.first!) == 1, "\(s)") }
    }

    @Test("answers the queries attach sends")
    func answers() {
        let t = term(30, 10)
        var out = Data()
        t.respond = { out.append($0) }
        t.feed("\u{1b}[3;7H\u{1b}[6n\u{1b}[?6n\u{1b}[5n\u{1b}[c\u{1b}[>0c\u{1b}[>0q\u{1b}[?u")
        t.feed("\u{1b}]11;?\u{07}\u{1b}]10;?\u{1b}\\\u{1b}[?2004$p\u{1b}[18t")
        let s = String(decoding: out, as: UTF8.self)
        #expect(s == "\u{1b}[3;7R\u{1b}[?3;7R\u{1b}[0n\u{1b}[?62;22c\u{1b}[>1;10;0c\u{1b}P>|Ferry\u{1b}\\\u{1b}[?0u"
                + "\u{1b}]11;rgb:1f1f/3333/2828\u{1b}\\\u{1b}]10;rgb:f6f6/f3f3/ebeb\u{1b}\\\u{1b}[?2004;2$y\u{1b}[8;10;30t")
    }

    @Test("modes: kitty flags push, set and pop; bracketed paste, mouse, focus, sync, cursor keys, title")
    func modes() {
        let t = term()
        t.feed("\u{1b}[>5u")
        #expect(t.kittyFlags == 5)
        t.feed("\u{1b}[=1;3u")
        #expect(t.kittyFlags == 4)
        t.feed("\u{1b}[<u")
        #expect(t.kittyFlags == 0)
        t.feed("\u{1b}[?2004h\u{1b}[?1000h\u{1b}[?1002h\u{1b}[?1003h\u{1b}[?1006h\u{1b}[?1004h\u{1b}[?2026h\u{1b}[?1h\u{1b}[?25l")
        #expect(t.modes.bracketedPaste && t.modes.mouseTracking == 1003 && t.modes.sgrMouse && t.modes.focusEvents)
        #expect(t.modes.synchronized && t.modes.applicationCursor && !t.modes.cursorVisible)
        t.feed("\u{1b}[?2026l\u{1b}]0;✳ ferry-c3\u{07}")
        #expect(!t.modes.synchronized && t.title == "✳ ferry-c3")
    }

    @Test("never stops on what it does not know")
    func unknown() {
        let t = term(10, 2)
        t.feed("\u{1b}[?2031h\u{1b}[>4;2m\u{1b}]9;4;3;\u{07}\u{1b}_Gkitty\u{1b}\\\u{1b}P+q544e\u{1b}\\\u{1b}[99;99;99z\u{1b}#9\u{1b}[ 2q\u{1b}%Gok")
        #expect(TerminalEmulator.lineText(t.line(0)) == "ok")
        // An endless OSC is capped, then the terminal carries on.
        t.feed("\u{1b}]0;" + String(repeating: "x", count: 50_000) + "\u{07}after")
        #expect(t.text().contains("after"))
        // A CSI cut by ESC starts over.
        t.feed("\u{1b}[12\u{1b}[2J!")
        #expect(t.text().hasPrefix("!") || t.text().contains("!"))
    }

    @Test("resize keeps the cursor's line and pushes the top into scrollback")
    func resize() {
        let t = term(10, 4)
        t.feed("1\r\n2\r\n3\r\n4")
        t.resize(cols: 5, rows: 2)
        #expect(t.text() == "3\n4")
        #expect(t.cursorY == 1)
        #expect(t.scrollback.map(TerminalEmulator.lineText) == ["1", "2"])
        t.resize(cols: 12, rows: 5)
        #expect(t.cols == 12 && t.rows == 5 && t.line(0).count == 12)
    }

    @Test("keys: legacy and kitty forms, cursor keys, pastes, wheel and focus")
    func keys() {
        #expect(TerminalKey.escape.bytes() == Data([0x1b]))
        #expect(TerminalKey.escape.bytes(kittyFlags: 5) == Data("\u{1b}[27u".utf8))
        #expect(TerminalKey.controlC.bytes(kittyFlags: 1) == Data("\u{1b}[99;5u".utf8))
        #expect(TerminalKey.controlC.bytes() == Data([3]))
        #expect(TerminalKey.backTab.bytes() == Data("\u{1b}[Z".utf8))
        #expect(TerminalKey.up.bytes(applicationCursor: true) == Data("\u{1b}OA".utf8))
        #expect(TerminalKey.enter.bytes(kittyFlags: 5) == Data("\r".utf8))
        #expect(TerminalInput.text("a", bracketedPaste: true) == Data("a".utf8))
        #expect(TerminalInput.text("\n", bracketedPaste: true) == Data("\r".utf8))
        #expect(TerminalInput.text("fix it\nnow\u{1b}[201~", bracketedPaste: true) == Data("\u{1b}[200~fix it\rnow[201~\u{1b}[201~".utf8))
        #expect(TerminalInput.text("ab", bracketedPaste: false) == Data("ab".utf8))
        var m = TerminalEmulator.Modes()
        #expect(TerminalInput.wheel(up: true, col: 0, row: 0, modes: m) == nil)
        m.mouseTracking = 1003; m.sgrMouse = true
        #expect(TerminalInput.wheel(up: true, col: 9, row: 4, modes: m) == Data("\u{1b}[<64;10;5M".utf8))
        m.focusEvents = true
        #expect(TerminalInput.focus(true, modes: m) == Data("\u{1b}[I".utf8))
    }

    @Test("colours land on Ferry's tokens: rust only for red")
    func tones() {
        #expect(TermTone.foreground(.standard) == .paper)
        #expect(TermTone.foreground(.index(1)) == .rust)
        #expect(TermTone.foreground(.rgb(255, 107, 128)) == .rust) // Claude Code's error red
        #expect(TermTone.foreground(.rgb(215, 119, 87)) == .sage) // Claude's orange
        #expect(TermTone.foreground(.rgb(153, 153, 153)) == .sage)
        #expect(TermTone.foreground(.rgb(255, 255, 255)) == .paper)
        #expect(TermTone.foreground(.rgb(177, 185, 249)) != .rust)
        #expect(TermTone.foreground(.rgb(255, 193, 7)) != .rust)
        #expect(TermTone.background(.standard) == nil)
        #expect(TermTone.background(.rgb(0, 0, 0)) == nil)
        #expect(TermTone.background(.rgb(55, 55, 55)) == .ink)
        // Nothing but red reaches rust, across the whole 256-colour table.
        for i in 0...255 {
            let c = TermTone.rgb256(UInt8(i))
            let (h, s, l) = TermTone.hsl(c)
            if TermTone.foreground(.index(UInt8(i))) == .rust { #expect(TermTone.isRed(h, s, l) || i == 1 || i == 9, "\(i)") }
        }
    }
}
