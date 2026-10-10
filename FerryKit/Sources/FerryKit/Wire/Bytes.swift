import Foundation

/// Errors raised while decoding untrusted bytes from the other device.
public enum WireError: Error, Equatable, Sendable {
    case truncated
    case frameTooLarge(type: UInt8, length: Int)
    case unknownFrameType(UInt8)
    case unknownSubtype(UInt8)
    case invalidUTF8
    case invalidValue(String)
}

/// Appends little-endian values to a byte buffer.
public struct ByteWriter: Sendable {
    public private(set) var data = Data()

    public init(capacity: Int = 32) { data.reserveCapacity(capacity) }

    public mutating func u8(_ v: UInt8) { data.append(v) }
    public mutating func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    public mutating func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    public mutating func u64(_ v: UInt64) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    public mutating func f32(_ v: Float) { u32(v.bitPattern) }
    public mutating func bytes(_ d: Data) { data.append(d) }

    /// A u16 length followed by UTF-8 bytes.
    public mutating func string(_ s: String) {
        let utf8 = Data(s.utf8)
        u16(UInt16(clamping: utf8.count))
        data.append(utf8.prefix(Int(UInt16.max)))
    }
}

/// Reads little-endian values from untrusted bytes; every read is bounds-checked.
public struct ByteReader: Sendable {
    private let data: Data
    private var offset: Int

    public init(_ data: Data) {
        self.data = data
        self.offset = data.startIndex
    }

    public var remaining: Int { data.endIndex - offset }
    public var isAtEnd: Bool { remaining == 0 }

    private mutating func take(_ n: Int) throws -> Data {
        guard n >= 0, remaining >= n else { throw WireError.truncated }
        let slice = data[offset..<(offset + n)]
        offset += n
        return slice
    }

    public mutating func u8() throws -> UInt8 { try take(1).first! }

    public mutating func u16() throws -> UInt16 {
        let b = try take(2)
        return b.withUnsafeBytes { UInt16(littleEndian: $0.loadUnaligned(as: UInt16.self)) }
    }

    public mutating func u32() throws -> UInt32 {
        let b = try take(4)
        return b.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self)) }
    }

    public mutating func u64() throws -> UInt64 {
        let b = try take(8)
        return b.withUnsafeBytes { UInt64(littleEndian: $0.loadUnaligned(as: UInt64.self)) }
    }

    public mutating func f32() throws -> Float {
        let v = Float(bitPattern: try u32())
        guard v.isFinite else { throw WireError.invalidValue("non-finite float") }
        return v
    }

    public mutating func bytes(_ n: Int) throws -> Data { Data(try take(n)) }

    public mutating func rest() -> Data {
        let d = Data(data[offset..<data.endIndex])
        offset = data.endIndex
        return d
    }

    public mutating func string() throws -> String {
        let n = Int(try u16())
        guard let s = String(data: try take(n), encoding: .utf8) else { throw WireError.invalidUTF8 }
        return s
    }
}
