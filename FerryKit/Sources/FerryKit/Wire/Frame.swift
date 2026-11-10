import Foundation

/// The kinds of frame carried inside an encrypted channel.
public enum FrameType: UInt8, Sendable, CaseIterable {
    /// First transport message from the phone: versions, names, tokens (JSON).
    case hello = 0x01
    /// The host's answer to hello: session, permissions, capabilities (JSON).
    case welcome = 0x02
    /// Hot input from the phone: pointer, buttons, scroll, keys, text, heartbeat (binary).
    case input = 0x10
    /// A request from the phone (JSON).
    case command = 0x20
    /// The host's reply to a command (JSON).
    case reply = 0x21
    /// Something changed on the host (JSON).
    case event = 0x30
    /// Clock sync and round-trip measurement (binary).
    case ping = 0x40
    case pong = 0x41
    /// Screen stream configuration (JSON), frames (binary) and acknowledgements (binary).
    case videoConfig = 0x50
    case videoFrame = 0x51
    case videoAck = 0x52
    /// Bulk transfers: file offers, chunks, completion (binary header + data).
    case bulk = 0x60
    /// A Claude Code session's terminal (PRD-code CODE-TERM-1): output, keys and its end (`TerminalMessage`, binary).
    /// Sent only between peers whose welcome lists `codeTerminalFeature`.
    case terminal = 0x70
    /// Orderly close with a reason (JSON).
    case goodbye = 0x7F

    /// The largest payload this frame type may carry; checked before any allocation.
    public var maxPayload: Int {
        switch self {
        case .hello, .welcome, .goodbye: 16 * 1024
        case .input: 8 * 1024
        case .command, .reply: 256 * 1024
        case .event: 512 * 1024
        case .ping, .pong, .videoAck: 64
        case .videoConfig: 4 * 1024
        case .videoFrame: 8 * 1024 * 1024
        case .bulk: 1024 * 1024
        case .terminal: 1 + 4 + TerminalMessage.maxData
        }
    }
}

/// One decoded frame.
public struct Frame: Sendable, Equatable {
    public var type: FrameType
    public var payload: Data

    public init(_ type: FrameType, _ payload: Data) {
        self.type = type
        self.payload = payload
    }

    /// Header layout: u32 little-endian payload length, then u8 type.
    public static let headerSize = 5

    public func encoded() -> Data {
        var w = ByteWriter(capacity: Frame.headerSize + payload.count)
        w.u32(UInt32(payload.count))
        w.u8(type.rawValue)
        w.bytes(payload)
        return w.data
    }
}

/// Reassembles frames from the decrypted byte stream, rejecting oversized or unknown frames.
public struct FrameDecoder: Sendable {
    private var buffer = Data()
    /// Most frames one call may return; more in one chunk is treated as an attack.
    public static let maxFramesPerAppend = 4096

    public init() {}

    /// Parses with a moving offset and compacts the buffer once per call, so many small frames cost linear time.
    public mutating func append(_ bytes: Data) throws -> [Frame] {
        buffer.append(bytes)
        var frames: [Frame] = []
        var offset = buffer.startIndex
        while buffer.endIndex - offset >= Frame.headerSize {
            var r = ByteReader(buffer[offset..<(offset + Frame.headerSize)])
            let length = Int(try r.u32())
            let rawType = try r.u8()
            guard let type = FrameType(rawValue: rawType) else { throw WireError.unknownFrameType(rawType) }
            guard length <= type.maxPayload else { throw WireError.frameTooLarge(type: rawType, length: length) }
            let start = offset + Frame.headerSize
            guard buffer.endIndex - start >= length else { break }
            frames.append(Frame(type, Data(buffer[start..<(start + length)])))
            offset = start + length
            if frames.count > FrameDecoder.maxFramesPerAppend { throw WireError.invalidValue("too many frames") }
        }
        buffer = offset == buffer.endIndex ? Data() : Data(buffer[offset...])
        return frames
    }
}
