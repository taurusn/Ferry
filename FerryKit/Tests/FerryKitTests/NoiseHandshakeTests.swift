import Foundation
import Testing
@testable import FerryKit

@Suite("Noise handshake behaviour")
struct NoiseHandshakeTests {
    typealias Support = NoiseTestSupport

    /// Builds a fresh initiator/responder pair with random keys for a pattern.
    static func pair(
        _ pattern: NoisePattern,
        prologue: Data = Data("ferry/1 test".utf8)
    ) throws -> (NoiseHandshake, NoiseHandshake, initiatorStatic: NoiseKeyPair?, responderStatic: NoiseKeyPair?) {
        switch pattern {
        case .NN:
            return (try NoiseHandshake(pattern: .NN, role: .initiator, prologue: prologue),
                    try NoiseHandshake(pattern: .NN, role: .responder, prologue: prologue), nil, nil)
        case .XX:
            let i = NoiseKeyPair.generate(), r = NoiseKeyPair.generate()
            return (try NoiseHandshake(pattern: .XX, role: .initiator, prologue: prologue, localStatic: i),
                    try NoiseHandshake(pattern: .XX, role: .responder, prologue: prologue, localStatic: r), i, r)
        default:
            let i = NoiseKeyPair.generate(), r = NoiseKeyPair.generate()
            return (try NoiseHandshake(pattern: .IK, role: .initiator, prologue: prologue, localStatic: i,
                                       remoteStatic: r.publicKey),
                    try NoiseHandshake(pattern: .IK, role: .responder, prologue: prologue, localStatic: r), i, r)
        }
    }

    @Test("random-key round trip: payloads, peer keys, hash, transport both ways", arguments: ["NN", "XX", "IK"])
    func roundTrip(patternName: String) throws {
        let pattern = try Support.pattern(named: patternName)
        let (initiator, responder, iStatic, rStatic) = try Self.pair(pattern)
        let payloads = (0..<pattern.messages.count).map { Data("handshake payload \($0)".utf8) }

        #expect(!initiator.isComplete && !responder.isComplete)
        let (iT, rT) = try Support.handshake(initiator, responder, payloads: payloads)

        #expect(initiator.handshakeHash == responder.handshakeHash)
        #expect(initiator.handshakeHash.count == 32)
        #expect(iT.handshakeHash == rT.handshakeHash)
        #expect(iT.handshakeHash == initiator.handshakeHash)
        #expect(initiator.remoteStaticKey == rStatic?.publicKey)
        #expect(responder.remoteStaticKey == iStatic?.publicKey)
        #expect(iT.remoteStaticKey == rStatic?.publicKey)
        #expect(rT.remoteStaticKey == iStatic?.publicKey)

        for round in 0..<20 {
            let up = Data("phone to mac \(round)".utf8)
            let down = Data(repeating: UInt8(round), count: round * 37)
            #expect(try rT.open(iT.seal(up)) == up)
            #expect(try iT.open(rT.seal(down)) == down)
        }
        // Each direction has its own key: a party cannot open its own message.
        #expect(throws: NoiseError.decryptionFailed) { try iT.open(iT.seal(Data("loop".utf8))) }
    }

    @Test("XX: the initiator learns the responder key from message 2, the responder learns it from message 3")
    func xxRemoteStaticTiming() throws {
        let (initiator, responder, iStatic, rStatic) = try Self.pair(.XX)
        #expect(initiator.remoteStaticKey == nil && responder.remoteStaticKey == nil)
        _ = try responder.readMessage(initiator.writeMessage())
        _ = try initiator.readMessage(responder.writeMessage())
        #expect(initiator.remoteStaticKey == rStatic?.publicKey)
        #expect(responder.remoteStaticKey == nil)
        _ = try responder.readMessage(initiator.writeMessage())
        #expect(responder.remoteStaticKey == iStatic?.publicKey)
    }

    @Test("IK: the initiator knows the responder key up front, the responder learns it from message 1")
    func ikRemoteStaticTiming() throws {
        let (initiator, responder, iStatic, rStatic) = try Self.pair(.IK)
        #expect(initiator.remoteStaticKey == rStatic?.publicKey)
        #expect(responder.remoteStaticKey == nil)
        _ = try responder.readMessage(initiator.writeMessage())
        #expect(responder.remoteStaticKey == iStatic?.publicKey)
    }

    @Test("two handshakes with the same static keys get different hashes and keys (fresh ephemerals)")
    func freshEphemerals() throws {
        let i = NoiseKeyPair.generate(), r = NoiseKeyPair.generate()
        func run() throws -> (Data, Data) {
            let a = try NoiseHandshake(pattern: .IK, role: .initiator, localStatic: i, remoteStatic: r.publicKey)
            let b = try NoiseHandshake(pattern: .IK, role: .responder, localStatic: r)
            let (iT, _) = try Support.handshake(a, b)
            return (a.handshakeHash, try iT.seal(Data("same".utf8)))
        }
        let first = try run(), second = try run()
        #expect(first.0 != second.0)
        #expect(first.1 != second.1)
    }

    @Test("missing, unexpected or malformed keys are rejected at init")
    func keyConfiguration() throws {
        let key = NoiseKeyPair.generate()
        let mismatch = NoiseError.keyConfigurationMismatch
        #expect(throws: mismatch) { try NoiseHandshake(pattern: .IK, role: .initiator, localStatic: key) }
        #expect(throws: mismatch) { try NoiseHandshake(pattern: .IK, role: .initiator, remoteStatic: key.publicKey) }
        #expect(throws: mismatch) { try NoiseHandshake(pattern: .IK, role: .responder) }
        #expect(throws: mismatch) {
            try NoiseHandshake(pattern: .IK, role: .responder, localStatic: key, remoteStatic: key.publicKey)
        }
        #expect(throws: mismatch) { try NoiseHandshake(pattern: .XX, role: .initiator) }
        // XX never pre-knows the peer key; silently ignoring one would look like pinning that never happens.
        #expect(throws: mismatch) {
            try NoiseHandshake(pattern: .XX, role: .initiator, localStatic: key, remoteStatic: key.publicKey)
        }
        #expect(throws: mismatch) { try NoiseHandshake(pattern: .NN, role: .initiator, localStatic: key) }
        #expect(throws: NoiseError.invalidKeyLength) {
            try NoiseHandshake(pattern: .IK, role: .initiator, localStatic: key, remoteStatic: Data(count: 31))
        }
        #expect(throws: NoiseError.invalidKeyLength) { try NoiseKeyPair(privateKeyRaw: Data(count: 31)) }
        #expect(throws: NoiseError.invalidKeyLength) { try NoiseKeyPair(privateKeyRaw: Data(count: 33)) }
    }

    @Test("key pairs restore from raw bytes and never print the private key")
    func keyPairs() throws {
        let key = NoiseKeyPair.generate()
        #expect(key.publicKey.count == 32 && key.privateKeyRaw.count == 32)
        let restored = try NoiseKeyPair(privateKeyRaw: key.privateKeyRaw)
        #expect(restored.publicKey == key.publicKey)
        // The raw input may be a slice with a non-zero start index.
        let padded = Data([0xAA]) + key.privateKeyRaw
        #expect(try NoiseKeyPair(privateKeyRaw: padded.dropFirst()).publicKey == key.publicKey)

        let secretHex = Support.hex(key.privateKeyRaw)
        var dumped = ""
        dump(key, to: &dumped)
        for text in [key.description, key.debugDescription, String(describing: key), String(reflecting: key), dumped] {
            #expect(!text.contains(secretHex))
            #expect(!text.contains(secretHex.prefix(8)))
        }
    }

    @Test("calls out of turn throw invalidState and leave the handshake usable")
    func turnOrder() throws {
        let (initiator, responder, _, _) = try Self.pair(.XX)
        #expect(initiator.isMyTurnToWrite && !responder.isMyTurnToWrite)
        #expect(throws: NoiseError.invalidState) { try responder.writeMessage() }
        #expect(throws: NoiseError.invalidState) { try initiator.readMessage(Data(count: 48)) }
        #expect(throws: NoiseError.invalidState) { try initiator.finish() }
        let (iT, rT) = try Support.handshake(initiator, responder)
        #expect(try rT.open(iT.seal(Data("still fine".utf8))) == Data("still fine".utf8))
    }

    @Test("a completed handshake refuses more messages, and finish() works exactly once")
    func finishOnce() throws {
        let (initiator, responder, _, _) = try Self.pair(.NN)
        _ = try responder.readMessage(initiator.writeMessage())
        let last = try responder.writeMessage()
        _ = try initiator.readMessage(last)
        #expect(throws: NoiseError.invalidState) { try initiator.writeMessage() }
        #expect(throws: NoiseError.invalidState) { try initiator.readMessage(last) }
        #expect(!initiator.isMyTurnToWrite)

        let hash = initiator.handshakeHash
        _ = try initiator.finish()
        #expect(throws: NoiseError.invalidState) { try initiator.finish() }
        #expect(initiator.isComplete)
        #expect(initiator.handshakeHash == hash)
    }

    @Test("different prologues make the handshake fail", arguments: ["NN", "XX", "IK"])
    func prologueMismatch(patternName: String) throws {
        let pattern = try Support.pattern(named: patternName)
        let (initiator, _, _, rStatic) = try Self.pair(pattern, prologue: Data("ferry/1 control".utf8))
        let responder = try NoiseHandshake(pattern: pattern, role: .responder, prologue: Data("ferry/1 screen".utf8),
                                           localStatic: rStatic)
        #expect(throws: NoiseError.handshakeFailed) {
            _ = try Support.handshake(initiator, responder)
        }
    }

    @Test("handshake messages are capped at 65535 bytes; an oversized payload leaves the handshake usable")
    func handshakeSizeLimit() throws {
        let (initiator, responder, _, _) = try Self.pair(.NN)
        // NN message 1 is e (32 bytes) plus the unencrypted payload.
        let maxPayload = NoiseTransport.maxMessageLength - 32
        #expect(throws: NoiseError.messageTooLarge) { try initiator.writeMessage(payload: Data(count: maxPayload + 1)) }
        #expect(initiator.isMyTurnToWrite)
        let message1 = try initiator.writeMessage(payload: Data(count: maxPayload))
        #expect(message1.count == NoiseTransport.maxMessageLength)
        #expect(try responder.readMessage(message1).count == maxPayload)

        // NN message 2 is e plus an encrypted payload: 65535 - 32 - 16 bytes of payload at most.
        let maxPayload2 = NoiseTransport.maxMessageLength - 32 - 16
        #expect(throws: NoiseError.messageTooLarge) { try responder.writeMessage(payload: Data(count: maxPayload2 + 1)) }
        let message2 = try responder.writeMessage(payload: Data(count: maxPayload2))
        #expect(message2.count == NoiseTransport.maxMessageLength)
        #expect(try initiator.readMessage(message2).count == maxPayload2)
        #expect(initiator.isComplete && responder.isComplete)
    }

    @Test("an incoming handshake message over 65535 bytes fails the handshake for good")
    func oversizedIncomingHandshakeMessage() throws {
        let (initiator, responder, _, _) = try Self.pair(.NN)
        #expect(throws: NoiseError.messageTooLarge) {
            _ = try responder.readMessage(Data(count: NoiseTransport.maxMessageLength + 1))
        }
        #expect(throws: NoiseError.handshakeFailed) { try responder.readMessage(initiator.writeMessage()) }
        #expect(throws: NoiseError.handshakeFailed) { try responder.writeMessage() }
    }

    @Test("engine: pre-message ephemeral keys are hashed in and used by DH tokens")
    func preMessageEphemeral() throws {
        // A one-way test pattern where the initiator already knows the responder's ephemeral.
        let pattern = NoisePattern(name: "NNpre", initiatorPreMessage: [], responderPreMessage: [.e],
                                   messages: [[.e, .ee]])
        let responderEphemeral = NoiseKeyPair.generate()
        #expect(throws: NoiseError.keyConfigurationMismatch) {
            try NoiseHandshakeState(pattern: pattern, role: .initiator, prologue: Data(), localStatic: nil,
                                    remoteStatic: nil, fixedEphemeral: nil)
        }
        #expect(throws: NoiseError.keyConfigurationMismatch) {
            try NoiseHandshakeState(pattern: pattern, role: .responder, prologue: Data(), localStatic: nil,
                                    remoteStatic: nil, fixedEphemeral: nil)
        }
        var initiator = try NoiseHandshakeState(pattern: pattern, role: .initiator, prologue: Data(), localStatic: nil,
                                                remoteStatic: nil, fixedEphemeral: nil,
                                                remoteEphemeral: responderEphemeral.publicKey)
        var responder = try NoiseHandshakeState(pattern: pattern, role: .responder, prologue: Data(), localStatic: nil,
                                                remoteStatic: nil, fixedEphemeral: responderEphemeral)
        #expect(initiator.handshakeHash == responder.handshakeHash)
        #expect(initiator.handshakeHash != NoiseSymmetricState(protocolName: pattern.protocolName).handshakeHash)

        let message = try initiator.writeMessage(payload: Data("one way".utf8))
        #expect(message.count == 32 + 7 + 16)  // ee already ran, so the payload is encrypted
        #expect(try responder.readMessage(message) == Data("one way".utf8))
        #expect(initiator.isComplete && responder.isComplete)
        var send = initiator.split().send, receive = responder.split().receive
        #expect(try receive.decrypt(ad: Data(), ciphertext: send.encrypt(ad: Data(), plaintext: Data([1, 2]))) == Data([1, 2]))
    }

    @Test("truncated handshake messages fail cleanly", arguments: ["NN", "XX", "IK"])
    func truncatedMessages(patternName: String) throws {
        let pattern = try Support.pattern(named: patternName)
        let (initiator, _, _, rStatic) = try Self.pair(pattern)
        let message1 = try initiator.writeMessage(payload: Data("x".utf8))
        for length in [0, 1, 31, 32, 33, message1.count - 1] where length < message1.count {
            let responder = try NoiseHandshake(pattern: pattern, role: .responder, prologue: Data("ferry/1 test".utf8),
                                               localStatic: rStatic)
            let truncated = message1.prefix(length)
            do {
                let payload = try responder.readMessage(truncated)
                // Only NN/XX message 1 is unauthenticated, so a cut payload can read as a shorter payload.
                #expect(pattern != .IK && length >= 32, "length \(length) should not read")
                #expect(payload.count == length - 32)
            } catch {
                #expect(error as? NoiseError == .handshakeFailed, "length \(length)")
            }
        }
    }
}
