import Foundation

/// Messages on the bulk channel: files from the phone to the Mac's Downloads (PRD FILE-1).
public enum BulkMessage: Sendable, Equatable {
    /// Phone to Mac: a file is coming.
    case offer(id: UInt32, size: UInt64, name: String)
    /// Phone to Mac: the next bytes of a file, in order.
    case chunk(id: UInt32, offset: UInt64, data: Data)
    /// Phone to Mac: the whole file has been sent; its SHA-256.
    case done(id: UInt32, sha256: Data)
    case cancel(id: UInt32)
    /// Mac to phone: saved under this name in Downloads.
    case saved(id: UInt32, name: String)
    /// Mac to phone: not saved, and why.
    case failed(id: UInt32, message: String)
    /// Mac to phone: bytes written so far, so the phone keeps only a few megabytes in flight.
    case progress(id: UInt32, received: UInt64)
    /// Mac to phone: the channel is attached and checked; offers may start (id is 0).
    case ready

    /// Largest chunk the phone sends.
    public static let chunkSize = 256 * 1024

    private enum Kind: UInt8 { case offer = 1, chunk, done, cancel, saved = 10, failed, progress, ready }

    public func encoded() -> Data {
        var w = ByteWriter()
        switch self {
        case let .offer(id, size, name): w.u8(Kind.offer.rawValue); w.u32(id); w.u64(size); w.string(name)
        case let .chunk(id, offset, data): w.u8(Kind.chunk.rawValue); w.u32(id); w.u64(offset); w.bytes(data)
        case let .done(id, sha): w.u8(Kind.done.rawValue); w.u32(id); w.bytes(sha.prefix(32))
        case let .cancel(id): w.u8(Kind.cancel.rawValue); w.u32(id)
        case let .saved(id, name): w.u8(Kind.saved.rawValue); w.u32(id); w.string(name)
        case let .failed(id, message): w.u8(Kind.failed.rawValue); w.u32(id); w.string(message)
        case let .progress(id, received): w.u8(Kind.progress.rawValue); w.u32(id); w.u64(received)
        case .ready: w.u8(Kind.ready.rawValue); w.u32(0)
        }
        return w.data
    }

    public init(decoding data: Data) throws {
        var r = ByteReader(data)
        let raw = try r.u8()
        guard let kind = Kind(rawValue: raw) else { throw WireError.unknownSubtype(raw) }
        let id = try r.u32()
        switch kind {
        case .offer: self = .offer(id: id, size: try r.u64(), name: try r.string())
        case .chunk:
            let offset = try r.u64()
            let rest = r.rest()
            guard rest.count <= BulkMessage.chunkSize else { throw WireError.invalidValue("chunk too large") }
            self = .chunk(id: id, offset: offset, data: rest)
        case .done:
            let sha = try r.bytes(32)
            self = .done(id: id, sha256: sha)
        case .cancel: self = .cancel(id: id)
        case .saved: self = .saved(id: id, name: try r.string())
        case .failed: self = .failed(id: id, message: try r.string())
        case .progress: self = .progress(id: id, received: try r.u64())
        case .ready: self = .ready
        }
    }

    /// A file name safe to create in Downloads: no paths, no leading dots, no control characters, at most 200 bytes.
    public static func safeName(_ raw: String) -> String {
        var name = (raw as NSString).lastPathComponent
        name = String(name.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && $0 != "/" && $0 != ":" })
        while name.hasPrefix(".") { name.removeFirst() }
        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { name = "From Ferry" }
        while name.utf8.count > 200 { name.removeLast() }
        return name
    }
}
