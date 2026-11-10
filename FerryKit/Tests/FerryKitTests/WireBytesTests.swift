import Foundation
import Testing
@testable import FerryKit

@Suite("Wire bytes: ByteWriter and ByteReader")
struct WireBytesTests {
    @Test("integers are little-endian and round trip")
    func integers() throws {
        var w = ByteWriter()
        w.u8(0xAB)
        w.u16(0x0102)
        w.u32(0x0304_0506)
        w.u64(0x0708_090A_0B0C_0D0E)
        #expect(w.data == Data([0xAB, 0x02, 0x01, 0x06, 0x05, 0x04, 0x03, 0x0E, 0x0D, 0x0C, 0x0B, 0x0A, 0x09, 0x08, 0x07]))
        var r = ByteReader(w.data)
        #expect(try r.u8() == 0xAB)
        #expect(try r.u16() == 0x0102)
        #expect(try r.u32() == 0x0304_0506)
        #expect(try r.u64() == 0x0708_090A_0B0C_0D0E)
        #expect(r.isAtEnd)
    }

    @Test("extreme values round trip")
    func extremes() throws {
        var w = ByteWriter()
        w.u16(.max); w.u32(.max); w.u64(.max); w.u64(0)
        var r = ByteReader(w.data)
        #expect(try r.u16() == .max)
        #expect(try r.u32() == .max)
        #expect(try r.u64() == .max)
        #expect(try r.u64() == 0)
    }

    @Test("finite floats round trip bit for bit", arguments: [Float(0), -0.0, 1.5, -123.25, .leastNonzeroMagnitude, .greatestFiniteMagnitude, -.greatestFiniteMagnitude])
    func floats(value: Float) throws {
        var w = ByteWriter()
        w.f32(value)
        var r = ByteReader(w.data)
        #expect(try r.f32().bitPattern == value.bitPattern)
    }

    @Test("non-finite floats are rejected", arguments: [Float.nan, .infinity, -.infinity, .signalingNaN])
    func nonFinite(value: Float) {
        var w = ByteWriter()
        w.f32(value)
        var r = ByteReader(w.data)
        #expect(throws: WireError.invalidValue("non-finite float")) { try r.f32() }
    }

    @Test("every read past the end throws truncated and leaves the position alone")
    func truncation() throws {
        var r = ByteReader(Data([1, 2, 3]))
        #expect(throws: WireError.truncated) { try r.u32() }
        #expect(throws: WireError.truncated) { try r.u64() }
        #expect(throws: WireError.truncated) { try r.bytes(4) }
        #expect(throws: WireError.truncated) { try r.bytes(-1) }
        #expect(r.remaining == 3)
        #expect(try r.u16() == 0x0201)
        #expect(throws: WireError.truncated) { try r.u16() }
        #expect(try r.u8() == 3)
        #expect(throws: WireError.truncated) { try r.u8() }
    }

    @Test("a reader over a slice reads the slice, not the whole buffer")
    func slices() throws {
        let whole = Data([9, 9, 0x34, 0x12, 7])
        let slice = whole[2..<4]
        #expect(slice.startIndex == 2)
        var r = ByteReader(slice)
        #expect(r.remaining == 2)
        #expect(try r.u16() == 0x1234)
        #expect(r.isAtEnd)
        #expect(throws: WireError.truncated) { try r.u8() }
    }

    @Test("rest() takes what is left")
    func rest() throws {
        var r = ByteReader(Data([1, 2, 3, 4]))
        _ = try r.u8()
        #expect(r.rest() == Data([2, 3, 4]))
        #expect(r.isAtEnd)
        #expect(r.rest().isEmpty)
    }

    @Test("strings round trip with a u16 length", arguments: ["", "ascii", "مرحبا بالعالم", "👨‍👩‍👧‍👦🇸🇦", "e\u{301}"])
    func strings(s: String) throws {
        var w = ByteWriter()
        w.string(s)
        w.u8(0xEE)
        #expect(w.data.prefix(2) == Data([UInt8(s.utf8.count & 0xFF), UInt8(s.utf8.count >> 8)]))
        var r = ByteReader(w.data)
        #expect(try r.string() == s)
        #expect(try r.u8() == 0xEE)
    }

    @Test("invalid UTF-8 and short strings are rejected")
    func badStrings() {
        var r = ByteReader(Data([2, 0, 0xC3, 0x28]))
        #expect(throws: WireError.invalidUTF8) { try r.string() }
        var short = ByteReader(Data([5, 0, 0x61]))
        #expect(throws: WireError.truncated) { try short.string() }
    }

    @Test("a string over 65,535 bytes is clamped to the length field")
    func longString() throws {
        var w = ByteWriter()
        w.string(String(repeating: "a", count: 70_000))
        #expect(w.data.count == 2 + 65_535)
        var r = ByteReader(w.data)
        #expect(try r.string().count == 65_535)
    }
}

@Suite("Wire frames: Frame and FrameDecoder")
struct WireFrameTests {
    static func sampleFrames(seed: UInt64, count: Int) -> [Frame] {
        var rng = SeededRandom(seed: seed)
        let types = FrameType.allCases
        return (0..<count).map { _ in
            let type = types[Int.random(in: 0..<types.count, using: &rng)]
            let n = Int.random(in: 0...min(type.maxPayload, 3000), using: &rng)
            return Frame(type, Data((0..<n).map { _ in UInt8.random(in: 0...255, using: &rng) }))
        }
    }

    @Test("header is u32 little-endian length then the type byte")
    func header() {
        let f = Frame(.command, Data([1, 2, 3]))
        #expect(f.encoded() == Data([3, 0, 0, 0, 0x20, 1, 2, 3]))
        #expect(Frame(.goodbye, Data()).encoded() == Data([0, 0, 0, 0, 0x7F]))
    }

    @Test("every frame type at its exact maximum size decodes", arguments: FrameType.allCases)
    func maxSizes(type: FrameType) throws {
        var d = FrameDecoder()
        let f = Frame(type, Data(repeating: 0x5A, count: type.maxPayload))
        let out = try d.append(f.encoded())
        #expect(out == [f])
    }

    @Test("one byte over the maximum is rejected from the header alone", arguments: FrameType.allCases)
    func oversizeFromHeader(type: FrameType) {
        var w = ByteWriter()
        w.u32(UInt32(type.maxPayload + 1))
        w.u8(type.rawValue)
        var d = FrameDecoder()
        // Only the 5 header bytes have arrived: the decoder must not wait for (or buffer) the payload.
        #expect(throws: WireError.frameTooLarge(type: type.rawValue, length: type.maxPayload + 1)) { try d.append(w.data) }
    }

    @Test("a 4 GB length is rejected before any payload arrives")
    func hugeLength() {
        var d = FrameDecoder()
        #expect(throws: WireError.frameTooLarge(type: FrameType.videoFrame.rawValue, length: Int(UInt32.max))) {
            try d.append(Data([0xFF, 0xFF, 0xFF, 0xFF, FrameType.videoFrame.rawValue]))
        }
    }

    @Test("unknown frame types are rejected", arguments: [UInt8(0x00), 0x03, 0x11, 0x42, 0x53, 0x7E, 0x80, 0xFF])
    func unknownType(raw: UInt8) {
        var d = FrameDecoder()
        #expect(throws: WireError.unknownFrameType(raw)) { try d.append(Data([0, 0, 0, 0, raw])) }
    }

    @Test("the set of frame types is the wire schema's")
    func typeTable() {
        let raw = Dictionary(uniqueKeysWithValues: FrameType.allCases.map { ($0, $0.rawValue) })
        #expect(raw == [.hello: 0x01, .welcome: 0x02, .input: 0x10, .command: 0x20, .reply: 0x21, .event: 0x30,
                        .ping: 0x40, .pong: 0x41, .videoConfig: 0x50, .videoFrame: 0x51, .videoAck: 0x52,
                        .bulk: 0x60, .terminal: 0x70, .goodbye: 0x7F])
        #expect(Pong(id: 0, phoneSent: 0, hostReceived: 0, hostSent: 0).encoded().count <= FrameType.pong.maxPayload)
        #expect(FrameType.input.maxPayload >= 1 + 4 + 8 + 4 + 2 + 2 + InputMessage.maxTextBytes)
    }

    @Test("a partial header yields nothing until the rest arrives")
    func partialHeader() throws {
        var d = FrameDecoder()
        let bytes = Frame(.ping, Data([7, 7])).encoded()
        for i in 0..<(bytes.count - 1) {
            #expect(try d.append(bytes[i...i]).isEmpty)
        }
        #expect(try d.append(bytes.suffix(1)) == [Frame(.ping, Data([7, 7]))])
    }

    @Test("several frames in one chunk come out in order")
    func manyPerChunk() throws {
        let frames = Self.sampleFrames(seed: 7, count: 200)
        var stream = Data()
        frames.forEach { stream.append($0.encoded()) }
        var d = FrameDecoder()
        #expect(try d.append(stream) == frames)
        #expect(try d.append(Data()).isEmpty)
    }

    @Test("random split points reassemble the same frames", arguments: Array(UInt64(1)...25))
    func randomSplits(seed: UInt64) throws {
        let frames = Self.sampleFrames(seed: seed, count: 60)
        var stream = Data()
        frames.forEach { stream.append($0.encoded()) }
        var rng = SeededRandom(seed: seed &* 31)
        var d = FrameDecoder()
        var out: [Frame] = []
        var i = 0
        while i < stream.count {
            let n = min(stream.count - i, Int.random(in: 1...700, using: &rng))
            // Hand over a slice with a non-zero start index, as Data slices from a larger buffer have.
            out += try d.append(stream[i..<(i + n)])
            i += n
        }
        #expect(out == frames, "seed \(seed)")
    }

    @Test("a large frame fed in Noise-sized pieces decodes once complete")
    func largeFrame() throws {
        let payload = Data((0..<(3 * 1024 * 1024)).map { UInt8(truncatingIfNeeded: $0 &* 7) })
        let bytes = Frame(.videoFrame, payload).encoded()
        var d = FrameDecoder()
        var out: [Frame] = []
        var i = 0
        while i < bytes.count {
            let n = min(65_519, bytes.count - i)
            out += try d.append(bytes.subdata(in: i..<(i + n)))
            i += n
        }
        #expect(out.count == 1)
        #expect(out.first?.payload == payload)
    }

    @Test("random bytes never crash the decoder", arguments: Array(UInt64(100)..<120))
    func fuzz(seed: UInt64) {
        var rng = SeededRandom(seed: seed)
        var d = FrameDecoder()
        for _ in 0..<200 {
            var chunk = Data((0..<Int.random(in: 0...64, using: &rng)).map { _ in UInt8.random(in: 0...255, using: &rng) })
            // Keep lengths small most of the time, so some random frames actually complete.
            if chunk.count >= 4, Bool.random(using: &rng) { chunk[chunk.startIndex + 1] = 0; chunk[chunk.startIndex + 2] = 0; chunk[chunk.startIndex + 3] = 0 }
            do {
                let frames = try d.append(chunk)
                for f in frames { #expect(f.payload.count <= f.type.maxPayload) }
            } catch {
                #expect(error is WireError)
                d = FrameDecoder()
            }
        }
    }
}
