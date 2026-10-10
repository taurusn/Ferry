import Foundation
import Testing
@testable import FerryKit

@Suite("Noise TCP framing")
struct NoiseFramerTests {
    static func randomBytes(_ count: Int, _ rng: inout NoiseTestRNG) -> Data {
        Data((0..<count).map { _ in UInt8.random(in: 0...255, using: &rng) })
    }

    @Test("frames carry a 2-byte big-endian length")
    func frameFormat() {
        #expect(NoiseFramer.frame(Data([1, 2, 3])) == Data([0x00, 0x03, 1, 2, 3]))
        let threeHundred = NoiseFramer.frame(Data(count: 300))
        #expect(threeHundred.prefix(2) == Data([0x01, 0x2C]) && threeHundred.count == 302)
        let biggest = NoiseFramer.frame(Data(repeating: 7, count: 65_535))
        #expect(biggest.prefix(2) == Data([0xFF, 0xFF]) && biggest.count == 65_537)
        #expect(NoiseFramer.frame(Data([9]).dropFirst(0)) == Data([0, 1, 9]))
    }

    @Test("random split points reassemble every message in order", arguments: Array(UInt64(1)...25))
    func randomSplits(seed: UInt64) throws {
        var rng = NoiseTestRNG(seed: seed)
        var messages: [Data] = []
        for index in 0..<120 {
            let length = index % 40 == 0 ? 65_535 : Int.random(in: 1...700, using: &rng)
            messages.append(Self.randomBytes(length, &rng))
        }
        let stream = messages.reduce(into: Data()) { $0.append(NoiseFramer.frame($1)) }

        var decoder = NoiseStreamDecoder()
        var received: [Data] = []
        var offset = 0
        while offset < stream.count {
            // Mix empty chunks, single bytes, header-splitting chunks and large chunks spanning many frames.
            let size = switch Int.random(in: 0..<6, using: &rng) {
            case 0: 0
            case 1: 1
            case 2: Int.random(in: 2...5, using: &rng)
            case 3: Int.random(in: 1...300, using: &rng)
            default: Int.random(in: 1...20_000, using: &rng)
            }
            let end = min(offset + size, stream.count)
            // Hand over a slice with a non-zero start index, like a real receive buffer would.
            received += try decoder.append(stream[offset..<end])
            offset = end
        }
        #expect(received == messages)
        #expect(received.allSatisfy { $0.startIndex == 0 })
        #expect(try decoder.append(Data()).isEmpty)
    }

    @Test("many messages in one chunk, then byte at a time")
    func manyPerChunkAndByteAtATime() throws {
        var rng = NoiseTestRNG(seed: 99)
        let messages = (0..<1_000).map { _ in Self.randomBytes(Int.random(in: 1...40, using: &rng), &rng) }
        let stream = messages.reduce(into: Data()) { $0.append(NoiseFramer.frame($1)) }

        var oneChunk = NoiseStreamDecoder()
        #expect(try oneChunk.append(stream) == messages)

        var trickle = NoiseStreamDecoder()
        var received: [Data] = []
        for byte in stream { received += try trickle.append(Data([byte])) }
        #expect(received == messages)
    }

    @Test("a partial frame waits for more bytes")
    func partialFrame() throws {
        var decoder = NoiseStreamDecoder()
        let framed = NoiseFramer.frame(Data("hello".utf8))
        #expect(try decoder.append(framed.prefix(1)).isEmpty)
        #expect(try decoder.append(framed.dropFirst().prefix(3)).isEmpty)
        #expect(try decoder.append(framed.dropFirst(4)) == [Data("hello".utf8)])
    }

    @Test("a zero-length frame is rejected and the decoder stays failed")
    func zeroLengthFrame() throws {
        var decoder = NoiseStreamDecoder()
        #expect(try decoder.append(NoiseFramer.frame(Data([1]))) == [Data([1])])
        #expect(throws: NoiseError.emptyFrame) { try decoder.append(Data([0x00, 0x00])) }
        #expect(throws: NoiseError.emptyFrame) { try decoder.append(NoiseFramer.frame(Data([2]))) }

        // Also when the bad frame follows good ones inside a single chunk.
        var mixed = NoiseStreamDecoder()
        #expect(throws: NoiseError.emptyFrame) {
            try mixed.append(NoiseFramer.frame(Data([1])) + Data([0, 0]) + NoiseFramer.frame(Data([2])))
        }
    }

    @Test("a frame over the limit is rejected from its header alone, and the decoder stays failed")
    func oversizedFrame() throws {
        var decoder = NoiseStreamDecoder(maxMessageLength: 100)
        #expect(try decoder.append(NoiseFramer.frame(Data(count: 100))).count == 1)
        #expect(throws: NoiseError.frameTooLarge) { try decoder.append(Data([0x00, 0x65])) }  // 101, no body sent
        #expect(throws: NoiseError.frameTooLarge) { try decoder.append(NoiseFramer.frame(Data([1]))) }

        // The default limit is the Noise maximum, which is also the largest 2-byte length.
        var standard = NoiseStreamDecoder()
        #expect(try standard.append(NoiseFramer.frame(Data(count: 65_535))).first?.count == 65_535)
        // Out-of-range limits are clamped to 1...65535.
        var clamped = NoiseStreamDecoder(maxMessageLength: 1_000_000)
        #expect(try clamped.append(NoiseFramer.frame(Data(count: 65_535))).count == 1)
        var tiny = NoiseStreamDecoder(maxMessageLength: 0)
        #expect(try tiny.append(NoiseFramer.frame(Data([5]))) == [Data([5])])
        #expect(throws: NoiseError.frameTooLarge) { try tiny.append(NoiseFramer.frame(Data([5, 6]))) }
    }

    @Test("framing an empty or oversized message is a programming error that traps")
    func frameTrapsOnInvalidSize() async {
        await #expect(processExitsWith: .failure) {
            _ = NoiseFramer.frame(Data())
        }
        await #expect(processExitsWith: .failure) {
            _ = NoiseFramer.frame(Data(count: 65_536))
        }
    }

    @Test("end to end: a full XX session over a chopped-up byte stream")
    func sessionOverStream() throws {
        let (initiator, responder, _, _) = try NoiseHandshakeTests.pair(.XX)
        var rng = NoiseTestRNG(seed: 2026)
        var toResponder = NoiseStreamDecoder(), toInitiator = NoiseStreamDecoder()

        func deliver(_ wire: Data, into decoder: inout NoiseStreamDecoder) throws -> [Data] {
            var out: [Data] = []
            var offset = 0
            while offset < wire.count {
                let end = min(wire.count, offset + Int.random(in: 1...9, using: &rng))
                out += try decoder.append(wire[offset..<end])
                offset = end
            }
            return out
        }

        let m1 = try deliver(NoiseFramer.frame(initiator.writeMessage()), into: &toResponder)
        _ = try responder.readMessage(#require(m1.first))
        let m2 = try deliver(NoiseFramer.frame(responder.writeMessage()), into: &toInitiator)
        _ = try initiator.readMessage(#require(m2.first))
        let m3 = try deliver(NoiseFramer.frame(initiator.writeMessage()), into: &toResponder)
        _ = try responder.readMessage(#require(m3.first))
        let iT = try initiator.finish(), rT = try responder.finish()

        let notes = (0..<50).map { Data("keystroke \($0)".utf8) }
        let wire = try notes.reduce(into: Data()) { $0.append(NoiseFramer.frame(try iT.seal($1))) }
        let opened = try deliver(wire, into: &toResponder).map { try rT.open($0) }
        #expect(opened == notes)
    }
}
