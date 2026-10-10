import Foundation

/// Adds the 2-byte big-endian length prefix that carries one Noise message over TCP.
public enum NoiseFramer {
    static let headerLength = 2

    /// Returns `message` preceded by its length; `message` must be 1...65535 bytes (anything else is a programming error and traps).
    public static func frame(_ message: Data) -> Data {
        precondition(
            (1...NoiseTransport.maxMessageLength).contains(message.count),
            "a Noise message is 1...65535 bytes, got \(message.count)"
        )
        var framed = Data(capacity: headerLength + message.count)
        framed.append(UInt8(truncatingIfNeeded: message.count >> 8))
        framed.append(UInt8(truncatingIfNeeded: message.count))
        framed.append(message)
        return framed
    }
}

/// Rebuilds Noise messages from a TCP byte stream: partial reads, several messages per chunk, bad frames rejected.
public struct NoiseStreamDecoder: Sendable {
    private let maxMessageLength: Int
    private var buffer = Data()
    private var failure: NoiseError?

    /// Creates a decoder that rejects frames longer than `maxMessageLength` (clamped to 1...65535).
    public init(maxMessageLength: Int = NoiseTransport.maxMessageLength) {
        self.maxMessageLength = min(max(maxMessageLength, 1), NoiseTransport.maxMessageLength)
    }

    /// Adds received bytes and returns every message now complete; a zero-length or oversized frame fails the decoder for good.
    public mutating func append(_ bytes: Data) throws -> [Data] {
        if let failure { throw failure }
        buffer.append(bytes)
        var messages: [Data] = []
        var cursor = buffer.startIndex
        while buffer.endIndex - cursor >= NoiseFramer.headerLength {
            let length = Int(buffer[cursor]) << 8 | Int(buffer[cursor + 1])
            if length == 0 { try fail(.emptyFrame) }
            if length > maxMessageLength { try fail(.frameTooLarge) }
            let start = cursor + NoiseFramer.headerLength
            guard buffer.endIndex - start >= length else { break }
            // Copy so every returned message is its own zero-based Data.
            messages.append(Data(buffer[start..<(start + length)]))
            cursor = start + length
        }
        if cursor != buffer.startIndex {
            buffer = Data(buffer[cursor...])
        }
        return messages
    }

    private mutating func fail(_ error: NoiseError) throws -> Never {
        failure = error
        buffer = Data()
        throw error
    }
}
