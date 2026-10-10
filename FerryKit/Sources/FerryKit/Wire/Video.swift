import Foundation

/// One encoded screen frame on the video channel (PRD SCR-1, section 9 "Screen").
///
/// Layout: u32 number · u8 flags · u8 codec · u64 captureTime (host monotonic ns, the frame's display time) ·
/// u32 display · f32 region x, y, w, h (what part of the display this frame shows, 0...1) · u16 width · u16 height ·
/// f32 cursor x, y (0...1 within the display, negative when off this display) ·
/// [keyframes: u8 count, then per parameter set u16 length + bytes] · the rest: AVCC NAL units (4-byte lengths).
public struct VideoFrame: Sendable, Equatable {
    public enum Codec: UInt8, Sendable { case h264 = 1, hevc = 2 }

    public var number: UInt32
    public var isKeyframe: Bool
    public var codec: Codec
    public var captureTime: UInt64
    public var display: UInt32
    public var region: NormalizedRect
    public var width: UInt16
    public var height: UInt16
    public var cursorX: Float
    public var cursorY: Float
    /// VPS, SPS, PPS (HEVC) or SPS, PPS (H.264); present on keyframes only.
    public var parameterSets: [Data]
    public var payload: Data

    public init(number: UInt32, isKeyframe: Bool, codec: Codec, captureTime: UInt64, display: UInt32, region: NormalizedRect,
                width: UInt16, height: UInt16, cursorX: Float, cursorY: Float, parameterSets: [Data], payload: Data) {
        self.number = number; self.isKeyframe = isKeyframe; self.codec = codec; self.captureTime = captureTime
        self.display = display; self.region = region; self.width = width; self.height = height
        self.cursorX = cursorX; self.cursorY = cursorY; self.parameterSets = parameterSets; self.payload = payload
    }

    public func encoded() -> Data {
        var w = ByteWriter(capacity: 64 + payload.count)
        w.u32(number)
        w.u8(isKeyframe ? 1 : 0)
        w.u8(codec.rawValue)
        w.u64(captureTime)
        w.u32(display)
        w.f32(Float(region.x)); w.f32(Float(region.y)); w.f32(Float(region.width)); w.f32(Float(region.height))
        w.u16(width); w.u16(height)
        w.f32(cursorX); w.f32(cursorY)
        if isKeyframe {
            w.u8(UInt8(min(parameterSets.count, 4)))
            for ps in parameterSets.prefix(4) {
                w.u16(UInt16(clamping: ps.count))
                w.bytes(ps.prefix(Int(UInt16.max)))
            }
        }
        w.bytes(payload)
        return w.data
    }

    public init(decoding data: Data) throws {
        var r = ByteReader(data)
        number = try r.u32()
        isKeyframe = try r.u8() & 1 == 1
        guard let c = Codec(rawValue: try r.u8()) else { throw WireError.invalidValue("codec") }
        codec = c
        captureTime = try r.u64()
        display = try r.u32()
        let x = try r.f32(), y = try r.f32(), rw = try r.f32(), rh = try r.f32()
        guard (0...1).contains(x), (0...1).contains(y), rw > 0, rh > 0, rw <= 1, rh <= 1 else { throw WireError.invalidValue("region") }
        region = NormalizedRect(x: Double(x), y: Double(y), width: Double(rw), height: Double(rh))
        width = try r.u16()
        height = try r.u16()
        cursorX = try r.f32()
        cursorY = try r.f32()
        var sets: [Data] = []
        if isKeyframe {
            let n = Int(try r.u8())
            guard n <= 4 else { throw WireError.invalidValue("parameter sets") }
            for _ in 0..<n { sets.append(try r.bytes(Int(try r.u16()))) }
        }
        parameterSets = sets
        payload = r.rest()
    }
}

/// The phone tells the host it has shown a frame, so at most two are ever in flight.
public struct VideoAck: Sendable, Equatable {
    public var number: UInt32
    /// Phone monotonic ns when the frame was handed to the display layer.
    public var shownAt: UInt64

    public init(number: UInt32, shownAt: UInt64) { self.number = number; self.shownAt = shownAt }

    public func encoded() -> Data {
        var w = ByteWriter(); w.u32(number); w.u64(shownAt); return w.data
    }

    public init(decoding data: Data) throws {
        var r = ByteReader(data)
        number = try r.u32(); shownAt = try r.u64()
        guard r.isAtEnd else { throw WireError.invalidValue("ack") }
    }
}
