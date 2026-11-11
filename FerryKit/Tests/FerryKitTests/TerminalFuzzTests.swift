import Foundation
import Testing
@testable import FerryKit

/// The phone draws whatever `claude attach` sends; nothing it sends, and no size the phone takes, may stop the
/// emulator (CODE-TERM-1). A seeded run over random bytes, random sequences and random sizes, so a failure repeats.
@Suite("Code terminal: fuzz (review rest)")
struct TerminalFuzzTests {
    struct Rng {
        var s: UInt64
        mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s }
        mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(1, n))) }
        mutating func pick<T>(_ a: [T]) -> T { a[int(a.count)] }
    }

    static func token(_ r: inout Rng) -> [UInt8] {
        let numbers = ["", "0", "1", "2", "5", "38", "48", "255", "65535", "99999", "4294967296", "123456789012345678901234567890"]
        func params(_ r: inout Rng) -> String {
            (0..<r.int(6)).map { _ in
                var p = r.pick(numbers)
                if r.int(5) == 0 { p += ":" + r.pick(numbers) + ":" + r.pick(numbers) }
                return p
            }.joined(separator: r.int(8) == 0 ? ":" : ";")
        }
        switch r.int(14) {
        case 0: return Array(r.pick(["a", "Hello ", "❯ ", "─│┌┐└┘", "日本語", "👍🏽", "e\u{301}", "\u{200d}", "\u{fe0f}", "⏺", " ", "\t"]).utf8)
        case 1: return [UInt8(r.int(32))]
        case 2: return [UInt8(0x80 + r.int(128))]
        case 3: return [0x1b, UInt8(0x20 + r.int(0x5f))]
        case 4, 5, 6:
            let prefix = r.pick(["", "?", ">", "=", "<", "!"])
            let inter = r.int(6) == 0 ? r.pick([" ", "$", "\"", "'"]) : ""
            let final = r.int(4) == 0 ? String(UnicodeScalar(UInt8(0x40 + r.int(0x3f)))) : r.pick(["A", "B", "C", "D", "E", "F", "G", "H", "J", "K", "L", "M", "P", "S", "T", "X", "Z", "@", "`", "d", "f", "h", "l", "m", "n", "r", "s", "u", "q", "p", "c", "t", "b", "g"])
            return Array("\u{1b}[\(prefix)\(params(&r))\(inter)\(final)".utf8)
        case 7:
            return Array("\u{1b}[\(r.pick(["38;2", "48;2", "38;5", "48;5", "58;2"]));\(params(&r))m".utf8)
        case 8:
            let body = String(repeating: r.pick(["x", ";", "0", "é"]), count: r.int(40))
            return Array("\u{1b}]\(r.pick(["0", "2", "8", "10", "11", "52", "133", "1337", "x"]));\(body)".utf8) + (r.int(2) == 0 ? [0x07] : [0x1b, 0x5c])
        case 9: return Array("\u{1b}P\(params(&r))q\(String(repeating: "#", count: r.int(30)))\u{1b}\\".utf8)
        case 10: return Array("\u{1b}[?\(r.pick(["1", "6", "7", "25", "47", "1000", "1002", "1003", "1004", "1006", "1047", "1048", "1049", "2004", "2026", "2031"]))\(r.pick(["h", "l", "$p"]))".utf8)
        case 11: return Array("\u{1b}[\(r.pick(["1", "5", "0", "99999"]));\(r.pick(["1", "3", "0", "99999"]))r".utf8)
        case 12: return Array("\u{1b}\(r.pick(["7", "8", "D", "E", "M", "c", "(0", ")0", "(B", "#8", "=", ">", "H"]))".utf8)
        default: return Array("\u{1b}[\(r.pick([">", "<", "=", "?"]))\(r.pick(["1", "31", "0"]))u".utf8)
        }
    }

    @Test("random input and sizes never stop it, and the screen keeps its shape")
    func fuzz() {
        for seed in UInt64(1)...UInt64(40) {
            var r = Rng(s: seed &* 0x9E37_79B9_7F4A_7C15 | 1)
            let t = TerminalEmulator(cols: 1 + r.int(120), rows: 1 + r.int(50))
            var answers = 0
            t.respond = { _ in answers += 1 }
            for step in 0..<6000 {
                if r.int(400) == 0 {
                    t.resize(cols: r.pick([1, 2, 3, 40, 53, 97, 200, 1 + r.int(300)]), rows: r.pick([1, 2, 20, 34, 1 + r.int(120)]))
                }
                var chunk: [UInt8] = []
                for _ in 0..<(1 + r.int(8)) { chunk += Self.token(&r) }
                // Split mid-sequence sometimes, as reads off a pty do.
                if r.int(3) == 0, chunk.count > 2 {
                    let cut = 1 + r.int(chunk.count - 1)
                    t.feed(Data(chunk[..<cut])); t.feed(Data(chunk[cut...]))
                } else {
                    t.feed(Data(chunk))
                }
                if step % 500 == 0 || step == 5999 {
                    #expect(t.cursorX >= 0 && t.cursorX < t.cols, "seed \(seed) step \(step) cursorX \(t.cursorX) cols \(t.cols)")
                    #expect(t.cursorY >= 0 && t.cursorY < t.rows, "seed \(seed) step \(step) cursorY \(t.cursorY) rows \(t.rows)")
                    for y in 0..<t.rows { #expect(t.line(y).count == t.cols, "seed \(seed) step \(step) row \(y)") }
                    _ = t.text()
                }
            }
            _ = answers
        }
    }
}
