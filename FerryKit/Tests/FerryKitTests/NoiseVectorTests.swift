import Foundation
import Testing
@testable import FerryKit

/// Helpers shared by the Noise*Tests files (namespaced so they cannot clash with other test files).
enum NoiseTestSupport {
    struct BadHex: Error {}

    struct VectorFile: Decodable {
        let vectors: [Vector]
    }

    struct Vector: Decodable {
        let protocolName: String
        let initPrologue: String
        let initStatic: String?
        let initEphemeral: String
        let initRemoteStatic: String?
        let respPrologue: String
        let respStatic: String?
        let respEphemeral: String
        let respRemoteStatic: String?
        let handshakeHash: String?
        let messages: [Message]
    }

    struct Message: Decodable {
        let payload: String
        let ciphertext: String
    }

    static func data(hex: String) throws -> Data {
        let chars = Array(hex.utf8)
        guard chars.count % 2 == 0 else { throw BadHex() }
        var out = Data(capacity: chars.count / 2)
        var index = 0
        while index < chars.count {
            guard let hi = nibble(chars[index]), let lo = nibble(chars[index + 1]) else { throw BadHex() }
            out.append(hi << 4 | lo)
            index += 2
        }
        return out
    }

    static func hex(_ data: Data) -> String {
        let digits = Array("0123456789abcdef".utf8)
        var out = [UInt8]()
        out.reserveCapacity(data.count * 2)
        for byte in data {
            out.append(digits[Int(byte >> 4)])
            out.append(digits[Int(byte & 0x0F)])
        }
        return String(decoding: out, as: UTF8.self)
    }

    private static func nibble(_ c: UInt8) -> UInt8? {
        switch c {
        case UInt8(ascii: "0")...UInt8(ascii: "9"): c - UInt8(ascii: "0")
        case UInt8(ascii: "a")...UInt8(ascii: "f"): c - UInt8(ascii: "a") + 10
        case UInt8(ascii: "A")...UInt8(ascii: "F"): c - UInt8(ascii: "A") + 10
        default: nil
        }
    }

    static func loadVectors() throws -> [Vector] {
        let url = try #require(Bundle.module.url(forResource: "noise-vectors", withExtension: "json"))
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(VectorFile.self, from: Data(contentsOf: url)).vectors
    }

    static func pattern(named name: String) throws -> NoisePattern {
        switch name {
        case "NN": .NN
        case "XX": .XX
        case "IK": .IK
        default: throw BadHex()
        }
    }

    /// Runs a whole handshake between two parties and returns both transports.
    static func handshake(
        _ initiator: NoiseHandshake,
        _ responder: NoiseHandshake,
        payloads: [Data] = []
    ) throws -> (initiator: NoiseTransport, responder: NoiseTransport) {
        var index = 0
        while !initiator.isComplete || !responder.isComplete {
            let (sender, receiver) = index % 2 == 0 ? (initiator, responder) : (responder, initiator)
            let payload = index < payloads.count ? payloads[index] : Data()
            let message = try sender.writeMessage(payload: payload)
            let received = try receiver.readMessage(message)
            #expect(received == payload)
            index += 1
            guard index <= 3 else { throw NoiseError.invalidState }
        }
        return (try initiator.finish(), try responder.finish())
    }

    /// Low-order X25519 points, canonical and non-canonical encodings (with and without the masked high bit).
    static let lowOrderPoints: [String] = [
        "0000000000000000000000000000000000000000000000000000000000000000",
        "0100000000000000000000000000000000000000000000000000000000000000",
        "e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b800",
        "5f9c95bca3508c24b1d0b1559c83ef5b04445cc4581c8e86d8224eddd09f1157",
        "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
        "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
        "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff7f",
        "0000000000000000000000000000000000000000000000000000000000000080",
        "0100000000000000000000000000000000000000000000000000000000000080",
        "e0eb7a7c3b41b8ae1656e3faf19fc46ada098deb9c32b1fd866205165f49b880",
        "5f9c95bca3508c24b1d0b1559c83ef5b04445cc4581c8e86d8224eddd09f11d7",
        "ecffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
        "edffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
        "eeffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff",
    ]
}

/// SplitMix64: a tiny seeded generator so random tests are reproducible.
struct NoiseTestRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@Suite("Noise test vectors (cacophony)")
struct NoiseVectorTests {
    typealias Support = NoiseTestSupport

    @Test("vector file holds NN, XX and IK with transport messages")
    func vectorFileShape() throws {
        let names = Set(try Support.loadVectors().map(\.protocolName))
        for pattern in [NoisePattern.NN, .XX, .IK] {
            #expect(names.contains(pattern.protocolName))
        }
    }

    @Test("handshake and transport bytes match the vector", arguments: ["NN", "XX", "IK"])
    func vector(patternName: String) throws {
        let pattern = try Support.pattern(named: patternName)
        let vector = try #require(try Support.loadVectors().first { $0.protocolName == pattern.protocolName })
        let handshakeCount = pattern.messages.count
        try #require(vector.messages.count > handshakeCount, "vector must include transport messages")

        let initiator = try NoiseHandshake(
            pattern: pattern,
            role: .initiator,
            prologue: Support.data(hex: vector.initPrologue),
            localStatic: vector.initStatic.map { try NoiseKeyPair(privateKeyRaw: Support.data(hex: $0)) },
            remoteStatic: vector.initRemoteStatic.map { try Support.data(hex: $0) },
            fixedEphemeral: NoiseKeyPair(privateKeyRaw: Support.data(hex: vector.initEphemeral))
        )
        let responder = try NoiseHandshake(
            pattern: pattern,
            role: .responder,
            prologue: Support.data(hex: vector.respPrologue),
            localStatic: vector.respStatic.map { try NoiseKeyPair(privateKeyRaw: Support.data(hex: $0)) },
            remoteStatic: vector.respRemoteStatic.map { try Support.data(hex: $0) },
            fixedEphemeral: NoiseKeyPair(privateKeyRaw: Support.data(hex: vector.respEphemeral))
        )

        // Handshake messages: even indices from the initiator, odd from the responder.
        for index in 0..<handshakeCount {
            let expected = vector.messages[index]
            let (sender, receiver) = index % 2 == 0 ? (initiator, responder) : (responder, initiator)
            #expect(sender.isMyTurnToWrite)
            #expect(!receiver.isMyTurnToWrite)
            let wire = try sender.writeMessage(payload: Support.data(hex: expected.payload))
            #expect(Support.hex(wire) == expected.ciphertext, "handshake message \(index) bytes")
            let payload = try receiver.readMessage(wire)
            #expect(Support.hex(payload) == expected.payload, "handshake message \(index) payload")
        }
        #expect(initiator.isComplete && responder.isComplete)

        let expectedHash = try #require(vector.handshakeHash)
        #expect(Support.hex(initiator.handshakeHash) == expectedHash)
        #expect(Support.hex(responder.handshakeHash) == expectedHash)

        let initiatorStatic = try vector.initStatic.map { try NoiseKeyPair(privateKeyRaw: Support.data(hex: $0)).publicKey }
        let responderStatic = try vector.respStatic.map { try NoiseKeyPair(privateKeyRaw: Support.data(hex: $0)).publicKey }
        #expect(responder.remoteStaticKey == initiatorStatic)
        #expect(initiator.remoteStaticKey == responderStatic)

        let initiatorTransport = try initiator.finish()
        let responderTransport = try responder.finish()
        #expect(Support.hex(initiatorTransport.handshakeHash) == expectedHash)
        #expect(initiatorTransport.remoteStaticKey == responderStatic)
        #expect(responderTransport.remoteStaticKey == initiatorStatic)

        // Transport messages keep alternating senders where the handshake left off (cacophony convention).
        for index in handshakeCount..<vector.messages.count {
            let expected = vector.messages[index]
            let (sender, receiver) = index % 2 == 0
                ? (initiatorTransport, responderTransport)
                : (responderTransport, initiatorTransport)
            let wire = try sender.seal(Support.data(hex: expected.payload))
            #expect(Support.hex(wire) == expected.ciphertext, "transport message \(index) bytes")
            #expect(Support.hex(try receiver.open(wire)) == expected.payload, "transport message \(index) payload")
        }
    }
}
