import Foundation
import QuartzCore
import Synchronization

/// A JSON value whose objects keep insertion order, so every log line starts
/// with t, wall, area, type and the rest of the fields follow in a fixed order.
enum JSONValue: Sendable {
    case null
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([(String, JSONValue)])
}

extension JSONValue: ExpressibleByStringLiteral, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral,
    ExpressibleByBooleanLiteral, ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral, ExpressibleByNilLiteral
{
    init(stringLiteral value: String) { self = .string(value) }
    init(integerLiteral value: Int) { self = .int(value) }
    init(floatLiteral value: Double) { self = .double(value) }
    init(booleanLiteral value: Bool) { self = .bool(value) }
    init(arrayLiteral elements: JSONValue...) { self = .array(elements) }
    init(dictionaryLiteral elements: (String, JSONValue)...) { self = .object(elements) }
    init(nilLiteral: ()) { self = .null }
}

extension JSONValue {
    static func str(_ v: String?) -> JSONValue { v.map { .string($0) } ?? .null }
    static func num(_ v: Double) -> JSONValue { .double(v) }
    static func num(_ v: CGFloat) -> JSONValue { .double(Double(v)) }
    /// Floats go through their shortest description so 0.1 logs as 0.1, not 0.10000000149.
    static func num(_ v: Float) -> JSONValue { .double(Double("\(v)") ?? Double(v)) }
    static func int64(_ v: Int64) -> JSONValue { .int(Int(truncatingIfNeeded: v)) }

    static func point(_ p: CGPoint) -> JSONValue { ["x": .num(p.x), "y": .num(p.y)] }
    static func size(_ s: CGSize) -> JSONValue { ["w": .num(s.width), "h": .num(s.height)] }
    static func rect(_ r: CGRect) -> JSONValue {
        ["x": .num(r.minX), "y": .num(r.minY), "w": .num(r.width), "h": .num(r.height)]
    }
    static func range(_ r: NSRange) -> JSONValue {
        ["location": r.location == NSNotFound ? .null : .int(r.location), "length": .int(r.length)]
    }

    func encoded() -> String {
        var out = ""
        encode(into: &out)
        return out
    }

    func encode(into out: inout String) {
        switch self {
        case .null: out += "null"
        case .bool(let b): out += b ? "true" : "false"
        case .int(let i): out += String(i)
        case .double(let d): out += d.isFinite ? Self.format(d) : "null"
        case .string(let s): Self.encodeString(s, into: &out)
        case .array(let a):
            out += "["
            for (i, v) in a.enumerated() {
                if i > 0 { out += "," }
                v.encode(into: &out)
            }
            out += "]"
        case .object(let o):
            out += "{"
            for (i, kv) in o.enumerated() {
                if i > 0 { out += "," }
                Self.encodeString(kv.0, into: &out)
                out += ":"
                kv.1.encode(into: &out)
            }
            out += "}"
        }
    }

    static func format(_ d: Double) -> String {
        if d == d.rounded(), abs(d) < 1e15 { return String(Int64(d)) }
        return "\(d)"
    }

    static func encodeString(_ s: String, into out: inout String) {
        out += "\""
        for u in s.unicodeScalars {
            switch u {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            default:
                if u.value < 0x20 || u.value == 0x7F || u.value == 0x2028 || u.value == 0x2029 {
                    out += String(format: "\\u%04X", u.value)
                } else {
                    out.unicodeScalars.append(u)
                }
            }
        }
        out += "\""
    }
}

/// JSON Lines writer. Every line is one write(2) on an O_APPEND descriptor, so
/// readers never see half a line and nothing sits in a buffer.
final class ProbeLog: Sendable {
    static let shared = ProbeLog()

    let path: String
    private struct State {
        var fd: Int32
        var lines: Int
        var last: String
    }
    private let state: Mutex<State>
    private static let wallStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    private init() {
        // build/FerryProbe.app -> build/logs/probe.jsonl
        let logs = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("logs", isDirectory: true)
        try? FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        let p = logs.appendingPathComponent("probe.jsonl").path
        path = p
        let fd = open(p, O_WRONLY | O_CREAT | O_TRUNC | O_APPEND | O_CLOEXEC, 0o644)
        state = Mutex(State(fd: fd, lines: 0, last: ""))
    }

    /// Monotonic seconds on the same clock as NSEvent.timestamp (mach_absolute_time).
    static func now() -> Double { CACurrentMediaTime() }

    func write(_ area: String, _ type: String, _ fields: KeyValuePairs<String, JSONValue> = [:]) {
        write(area, type, fields: fields.map { ($0.key, $0.value) })
    }

    func write(_ area: String, _ type: String, fields: [(String, JSONValue)]) {
        emit(area: area, label: "\(area)/\(type)") { out in
            out += ",\"type\":"
            JSONValue.encodeString(type, into: &out)
            for (k, v) in fields {
                out += ","
                JSONValue.encodeString(k, into: &out)
                out += ":"
                v.encode(into: &out)
            }
            out += "}"
        }
    }

    /// Writes a line whose members after the header come from `body`, a JSON object
    /// produced by JSON.stringify in the web page. The caller has checked that it
    /// parses and that it starts with {"type":
    func writeBody(area: String, type: String, body: String) {
        emit(area: area, label: "\(area)/\(type)") { out in
            out += ","
            out += body.dropFirst()
        }
    }

    private func emit(area: String, label: String, _ build: (inout String) -> Void) {
        state.withLock { st in
            var out = "{\"t\":"
            out += String(format: "%.6f", Self.now())
            out += ",\"wall\":\""
            out += Date().formatted(Self.wallStyle)
            out += "\",\"area\":"
            JSONValue.encodeString(area, into: &out)
            build(&out)
            out += "\n"
            let bytes = Array(out.utf8)
            bytes.withUnsafeBytes { buf in
                guard let base = buf.baseAddress else { return }
                var off = 0
                while off < buf.count {
                    let n = Darwin.write(st.fd, base + off, buf.count - off)
                    if n <= 0 { break }
                    off += n
                }
            }
            st.lines += 1
            st.last = label
        }
    }

    func truncate() {
        state.withLock { st in
            _ = ftruncate(st.fd, 0)
            st.lines = 0
            st.last = "cleared"
        }
    }

    var stats: (lines: Int, last: String) {
        state.withLock { st in (st.lines, st.last) }
    }
}
