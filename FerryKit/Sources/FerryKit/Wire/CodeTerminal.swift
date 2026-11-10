import Foundation

// Ferry Code milestone C3 (PRD-code 6.7): the real terminal of a background session. Ferry Host runs
// `claude attach <id>` in a pseudo-terminal sized by the phone; the bytes travel as `FrameType.terminal` frames,
// compact and capped (section 9). Opening, resizing and closing are JSON commands with replies.

/// The feature name a Mac lists in `Welcome.features` when it serves the terminal. A phone sends no terminal
/// command and no terminal frame to a Mac that does not list it: an older Mac closes the channel on a frame type
/// it does not know (`FrameDecoder`). The Mac sends terminal frames only to a phone that opened a terminal.
public let codeTerminalFeature = "codeTerm"

/// A terminal size in character cells. The Mac clamps it before it reaches the pseudo-terminal.
public struct CodeTermSize: Codable, Sendable, Equatable, Hashable {
    public var cols: Int
    public var rows: Int
    public init(cols: Int, rows: Int) { self.cols = cols; self.rows = rows }

    public static let minCols = 20, maxCols = 400, minRows = 6, maxRows = 200

    /// Within what a terminal can sensibly be: 20 to 400 columns, 6 to 200 rows.
    public var clamped: CodeTermSize {
        CodeTermSize(cols: min(max(cols, Self.minCols), Self.maxCols), rows: min(max(rows, Self.minRows), Self.maxRows))
    }
}

/// Open the terminal of a background session at the phone's size (CODE-TERM-1, 3).
public struct CodeTermOpen: Codable, Sendable, Equatable {
    public var session: CodeSessionRef
    public var size: CodeTermSize
    public init(session: CodeSessionRef, size: CodeTermSize) { self.session = session; self.size = size }
}

/// The Mac attached: frames for this terminal carry `id`.
public struct CodeTermOpened: Codable, Sendable, Equatable {
    public var id: UInt32
    /// The short background id it attached to (`claude attach <id>`).
    public var backgroundID: String
    public var size: CodeTermSize
    public init(id: UInt32, backgroundID: String, size: CodeTermSize) { self.id = id; self.backgroundID = backgroundID; self.size = size }
}

/// The payload of a `FrameType.terminal` frame.
public enum TerminalMessage: Sendable, Equatable {
    /// Mac to phone: what attach wrote, in order.
    case output(id: UInt32, data: Data)
    /// Phone to Mac: keys, pastes and the emulator's answers to attach's queries, written into the terminal as is.
    case input(id: UInt32, data: Data)
    /// Mac to phone: the terminal ended (attach exited, the Mac locked, the grant was turned off); in words.
    case ended(id: UInt32, reason: String)

    /// The most bytes one frame carries; longer output or input is split into several frames.
    public static let maxData = 32 * 1024

    private enum Kind: UInt8 { case output = 1, input = 2, ended = 3 }

    public var id: UInt32 {
        switch self {
        case .output(let id, _), .input(let id, _), .ended(let id, _): id
        }
    }

    public func encoded() -> Data {
        var w = ByteWriter()
        switch self {
        case let .output(id, data): w.u8(Kind.output.rawValue); w.u32(id); w.bytes(data.prefix(Self.maxData))
        case let .input(id, data): w.u8(Kind.input.rawValue); w.u32(id); w.bytes(data.prefix(Self.maxData))
        case let .ended(id, reason): w.u8(Kind.ended.rawValue); w.u32(id); w.string(String(reason.prefix(300)))
        }
        return w.data
    }

    public init(decoding data: Data) throws {
        var r = ByteReader(data)
        let raw = try r.u8()
        guard let kind = Kind(rawValue: raw) else { throw WireError.unknownSubtype(raw) }
        let id = try r.u32()
        switch kind {
        case .output, .input:
            let rest = r.rest()
            guard rest.count <= Self.maxData else { throw WireError.invalidValue("terminal data too large") }
            self = kind == .output ? .output(id: id, data: rest) : .input(id: id, data: rest)
        case .ended:
            self = .ended(id: id, reason: try r.string())
        }
    }

    /// Splits bytes into frames of at most `maxData`, keeping their order.
    public static func split(_ data: Data, id: UInt32, input: Bool) -> [TerminalMessage] {
        var out: [TerminalMessage] = []
        var start = data.startIndex
        while start < data.endIndex {
            let end = data.index(start, offsetBy: min(maxData, data.endIndex - start))
            let piece = Data(data[start..<end])
            out.append(input ? .input(id: id, data: piece) : .output(id: id, data: piece))
            start = end
        }
        return out
    }
}
