import Foundation

/// JSON that keeps the order of object keys and the exact text of numbers, so Ferry can add its hook entries to
/// the owner's `settings.json` and leave everything else as he wrote it (CODE-SET-2). Foundation's
/// JSONSerialization reorders keys.
indirect enum OJSON: Equatable, Sendable {
    case object([(String, OJSON)])
    case array([OJSON])
    case string(String)
    /// The number exactly as written.
    case number(String)
    case bool(Bool)
    case null

    static func == (a: OJSON, b: OJSON) -> Bool {
        switch (a, b) {
        case let (.object(x), .object(y)): x.count == y.count && zip(x, y).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
        case let (.array(x), .array(y)): x == y
        case let (.string(x), .string(y)): x == y
        case let (.number(x), .number(y)): x == y
        case let (.bool(x), .bool(y)): x == y
        case (.null, .null): true
        default: false
        }
    }

    subscript(key: String) -> OJSON? {
        guard case .object(let pairs) = self else { return nil }
        return pairs.last(where: { $0.0 == key })?.1
    }

    var string: String? { if case .string(let s) = self { s } else { nil } }
    var array: [OJSON]? { if case .array(let a) = self { a } else { nil } }
    var bool: Bool? { if case .bool(let b) = self { b } else { nil } }

    /// Sets a key in an object, keeping its place when it exists, appending it otherwise.
    mutating func set(_ key: String, _ value: OJSON?) {
        guard case .object(var pairs) = self else { return }
        if let i = pairs.firstIndex(where: { $0.0 == key }) {
            if let value { pairs[i].1 = value } else { pairs.remove(at: i) }
        } else if let value {
            pairs.append((key, value))
        }
        self = .object(pairs)
    }

    // MARK: Parsing

    struct ParseError: Error, CustomStringConvertible {
        var offset: Int
        var reason: String
        var description: String { "JSON error at byte \(offset): \(reason)" }
    }

    static func parse(_ data: Data) throws -> OJSON {
        var p = Parser(bytes: [UInt8](data))
        p.skipSpace()
        // A UTF-8 byte order mark is allowed at the start.
        if p.bytes.starts(with: [0xEF, 0xBB, 0xBF]) { p.i = 3; p.skipSpace() }
        let v = try p.value(depth: 0)
        p.skipSpace()
        guard p.i == p.bytes.count else { throw ParseError(offset: p.i, reason: "text after the value") }
        return v
    }

    private struct Parser {
        let bytes: [UInt8]
        var i = 0

        mutating func skipSpace() {
            while i < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[i]) { i += 1 }
        }

        mutating func value(depth: Int) throws -> OJSON {
            guard depth < 200 else { throw ParseError(offset: i, reason: "nested too deep") }
            skipSpace()
            guard i < bytes.count else { throw ParseError(offset: i, reason: "unexpected end") }
            switch bytes[i] {
            case UInt8(ascii: "{"):
                i += 1
                var pairs: [(String, OJSON)] = []
                skipSpace()
                if i < bytes.count, bytes[i] == UInt8(ascii: "}") { i += 1; return .object(pairs) }
                while true {
                    skipSpace()
                    guard i < bytes.count, bytes[i] == UInt8(ascii: "\"") else { throw ParseError(offset: i, reason: "expected a key") }
                    let k = try string()
                    skipSpace()
                    guard i < bytes.count, bytes[i] == UInt8(ascii: ":") else { throw ParseError(offset: i, reason: "expected :") }
                    i += 1
                    pairs.append((k, try value(depth: depth + 1)))
                    skipSpace()
                    guard i < bytes.count else { throw ParseError(offset: i, reason: "unexpected end") }
                    if bytes[i] == UInt8(ascii: ",") { i += 1; continue }
                    if bytes[i] == UInt8(ascii: "}") { i += 1; return .object(pairs) }
                    throw ParseError(offset: i, reason: "expected , or }")
                }
            case UInt8(ascii: "["):
                i += 1
                var items: [OJSON] = []
                skipSpace()
                if i < bytes.count, bytes[i] == UInt8(ascii: "]") { i += 1; return .array(items) }
                while true {
                    items.append(try value(depth: depth + 1))
                    skipSpace()
                    guard i < bytes.count else { throw ParseError(offset: i, reason: "unexpected end") }
                    if bytes[i] == UInt8(ascii: ",") { i += 1; continue }
                    if bytes[i] == UInt8(ascii: "]") { i += 1; return .array(items) }
                    throw ParseError(offset: i, reason: "expected , or ]")
                }
            case UInt8(ascii: "\""):
                return .string(try string())
            case UInt8(ascii: "t"):
                try word("true"); return .bool(true)
            case UInt8(ascii: "f"):
                try word("false"); return .bool(false)
            case UInt8(ascii: "n"):
                try word("null"); return .null
            default:
                let start = i
                while i < bytes.count, "+-0123456789.eE".utf8.contains(bytes[i]) { i += 1 }
                let text = String(decoding: bytes[start..<i], as: UTF8.self)
                guard !text.isEmpty, Double(text) != nil else { throw ParseError(offset: start, reason: "not a value") }
                return .number(text)
            }
        }

        mutating func word(_ w: String) throws {
            let u = Array(w.utf8)
            guard i + u.count <= bytes.count, Array(bytes[i..<(i + u.count)]) == u else { throw ParseError(offset: i, reason: "expected \(w)") }
            i += u.count
        }

        mutating func string() throws -> String {
            i += 1
            var out = [UInt8]()
            while i < bytes.count {
                let c = bytes[i]
                if c == UInt8(ascii: "\"") { i += 1; return String(decoding: out, as: UTF8.self) }
                if c == UInt8(ascii: "\\") {
                    i += 1
                    guard i < bytes.count else { break }
                    let e = bytes[i]
                    i += 1
                    switch e {
                    case UInt8(ascii: "\""): out.append(0x22)
                    case UInt8(ascii: "\\"): out.append(0x5C)
                    case UInt8(ascii: "/"): out.append(0x2F)
                    case UInt8(ascii: "b"): out.append(0x08)
                    case UInt8(ascii: "f"): out.append(0x0C)
                    case UInt8(ascii: "n"): out.append(0x0A)
                    case UInt8(ascii: "r"): out.append(0x0D)
                    case UInt8(ascii: "t"): out.append(0x09)
                    case UInt8(ascii: "u"):
                        var code = try hex4()
                        if (0xD800...0xDBFF).contains(code), i + 1 < bytes.count, bytes[i] == UInt8(ascii: "\\"), bytes[i + 1] == UInt8(ascii: "u") {
                            i += 2
                            let low = try hex4()
                            code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
                        }
                        out.append(contentsOf: Array(String(UnicodeScalar(code).map { Character($0) } ?? "\u{FFFD}").utf8))
                    default: throw ParseError(offset: i - 1, reason: "bad escape")
                    }
                } else {
                    out.append(c)
                    i += 1
                }
            }
            throw ParseError(offset: i, reason: "unterminated string")
        }

        mutating func hex4() throws -> UInt32 {
            guard i + 4 <= bytes.count, let v = UInt32(String(decoding: bytes[i..<(i + 4)], as: UTF8.self), radix: 16) else {
                throw ParseError(offset: i, reason: "bad \\u escape")
            }
            i += 4
            return v
        }
    }

    // MARK: Writing

    /// Two-space indentation, as Claude Code writes settings files.
    func serialized() -> Data {
        var s = ""
        write(&s, indent: 0)
        s += "\n"
        return Data(s.utf8)
    }

    private func write(_ s: inout String, indent: Int) {
        let pad = String(repeating: "  ", count: indent + 1), close = String(repeating: "  ", count: indent)
        switch self {
        case .object(let pairs):
            if pairs.isEmpty { s += "{}"; return }
            s += "{\n"
            for (n, (k, v)) in pairs.enumerated() {
                s += pad + OJSON.quote(k) + ": "
                v.write(&s, indent: indent + 1)
                s += n < pairs.count - 1 ? ",\n" : "\n"
            }
            s += close + "}"
        case .array(let items):
            if items.isEmpty { s += "[]"; return }
            s += "[\n"
            for (n, v) in items.enumerated() {
                s += pad
                v.write(&s, indent: indent + 1)
                s += n < items.count - 1 ? ",\n" : "\n"
            }
            s += close + "]"
        case .string(let v): s += OJSON.quote(v)
        case .number(let v): s += v
        case .bool(let v): s += v ? "true" : "false"
        case .null: s += "null"
        }
    }

    static func quote(_ v: String) -> String {
        var out = "\""
        for u in v.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            default:
                if u.value < 0x20 { out += String(format: "\\u%04x", u.value) } else { out.unicodeScalars.append(u) }
            }
        }
        return out + "\""
    }
}
