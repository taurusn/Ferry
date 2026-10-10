import Foundation
import Testing
@testable import FerryKit

@Suite("Noise security properties")
struct NoiseSecurityTests {
    typealias Support = NoiseTestSupport

    static func replacingKey(in message: Data, at offset: Int = 0, with point: Data) -> Data {
        var tampered = message
        tampered.replaceSubrange(offset..<(offset + 32), with: point)
        return tampered
    }

    /// Asserts the handshake is dead: every later call throws `handshakeFailed` and nothing is exposed.
    static func expectDead(_ handshake: NoiseHandshake, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(throws: NoiseError.handshakeFailed, sourceLocation: sourceLocation) { try handshake.writeMessage() }
        #expect(throws: NoiseError.handshakeFailed, sourceLocation: sourceLocation) {
            try handshake.readMessage(Data(count: 64))
        }
        #expect(throws: NoiseError.handshakeFailed, sourceLocation: sourceLocation) { try handshake.finish() }
        #expect(!handshake.isComplete, sourceLocation: sourceLocation)
        #expect(handshake.remoteStaticKey == nil, sourceLocation: sourceLocation)
    }

    // MARK: 2. Low-order public keys

    @Test("IK responder rejects a low-order ephemeral in message 1", arguments: Support.lowOrderPoints)
    func ikResponderLowOrderEphemeral(point: String) throws {
        let responderStatic = NoiseKeyPair.generate()
        let initiator = try NoiseHandshake(pattern: .IK, role: .initiator, localStatic: .generate(),
                                           remoteStatic: responderStatic.publicKey)
        let message1 = Self.replacingKey(in: try initiator.writeMessage(), with: try Support.data(hex: point))
        let responder = try NoiseHandshake(pattern: .IK, role: .responder, localStatic: responderStatic)
        #expect(throws: NoiseError.handshakeFailed) { try responder.readMessage(message1) }
        Self.expectDead(responder)
    }

    @Test("IK initiator given a low-order responder static key fails on its first write", arguments: Support.lowOrderPoints)
    func ikInitiatorLowOrderRemoteStatic(point: String) throws {
        let initiator = try NoiseHandshake(pattern: .IK, role: .initiator, localStatic: .generate(),
                                           remoteStatic: try Support.data(hex: point))
        #expect(throws: NoiseError.handshakeFailed) { try initiator.writeMessage() }
        Self.expectDead(initiator)
    }

    @Test("initiator rejects a low-order responder ephemeral in message 2", arguments: Support.lowOrderPoints)
    func initiatorLowOrderEphemeral(point: String) throws {
        for patternName in ["NN", "XX", "IK"] {
            let (initiator, responder, _, _) = try NoiseHandshakeTests.pair(Support.pattern(named: patternName))
            _ = try responder.readMessage(initiator.writeMessage())
            let message2 = Self.replacingKey(in: try responder.writeMessage(), with: try Support.data(hex: point))
            #expect(throws: NoiseError.handshakeFailed, "\(patternName)") { try initiator.readMessage(message2) }
            Self.expectDead(initiator)
        }
    }

    @Test("NN/XX responder that read a low-order ephemeral fails at its ee step", arguments: Support.lowOrderPoints)
    func responderLowOrderEphemeral(point: String) throws {
        for patternName in ["NN", "XX"] {
            let (initiator, responder, _, _) = try NoiseHandshakeTests.pair(Support.pattern(named: patternName))
            let message1 = Self.replacingKey(in: try initiator.writeMessage(), with: try Support.data(hex: point))
            // Message 1 of NN/XX carries no DH, so reading it succeeds; the DH in message 2 must not.
            _ = try responder.readMessage(message1)
            #expect(throws: NoiseError.handshakeFailed, "\(patternName)") { try responder.writeMessage() }
            Self.expectDead(responder)
        }
    }

    // MARK: 3. Tampering

    @Test("flipping the low bit of any byte of any handshake message makes the handshake fail", arguments: ["NN", "XX", "IK"])
    func tamperedHandshake(patternName: String) throws {
        let pattern = try Support.pattern(named: patternName)
        // Record one honest transcript to learn each message length.
        let (refI, refR, _, _) = try NoiseHandshakeTests.pair(pattern)
        var lengths: [Int] = []
        for index in 0..<pattern.messages.count {
            let (sender, receiver) = index % 2 == 0 ? (refI, refR) : (refR, refI)
            let message = try sender.writeMessage(payload: Data("payload \(index)".utf8))
            lengths.append(message.count)
            _ = try receiver.readMessage(message)
        }

        var cases = 0
        for target in 0..<pattern.messages.count {
            for byte in 0..<lengths[target] {
                let (initiator, responder, _, _) = try NoiseHandshakeTests.pair(pattern)
                var failedParty: NoiseHandshake?
                for index in 0..<pattern.messages.count {
                    let (sender, receiver) = index % 2 == 0 ? (initiator, responder) : (responder, initiator)
                    var message: Data
                    do {
                        message = try sender.writeMessage(payload: Data("payload \(index)".utf8))
                    } catch {
                        Issue.record("honest write failed: \(error)")
                        return
                    }
                    if index == target { message[message.startIndex + byte] ^= 0x01 }
                    do {
                        _ = try receiver.readMessage(message)
                    } catch {
                        #expect(error as? NoiseError == .handshakeFailed)
                        failedParty = receiver
                        break
                    }
                }
                let party = try #require(failedParty, "message \(target) byte \(byte) went undetected")
                Self.expectDead(party)
                #expect(!(initiator.isComplete && responder.isComplete))
                cases += 1
            }
        }
        #expect(cases == lengths.reduce(0, +))
    }

    @Test("NN message 1 is unauthenticated, but a changed payload breaks the transcript at message 2")
    func nnMessage1TamperCaughtLater() throws {
        let (initiator, responder, _, _) = try NoiseHandshakeTests.pair(.NN)
        var message1 = try initiator.writeMessage(payload: Data("hello".utf8))
        message1[message1.count - 1] ^= 0x20
        #expect(try responder.readMessage(message1) == Data("hellO".utf8))
        let message2 = try responder.writeMessage()
        #expect(throws: NoiseError.handshakeFailed) { try initiator.readMessage(message2) }
    }

    static func transports(_ patternName: String = "XX") throws -> (NoiseTransport, NoiseTransport) {
        let (initiator, responder, _, _) = try NoiseHandshakeTests.pair(Support.pattern(named: patternName))
        return try Support.handshake(initiator, responder)
    }

    static func expectFailed(_ transport: NoiseTransport, valid: Data, sourceLocation: SourceLocation = #_sourceLocation) {
        #expect(throws: NoiseError.transportFailed, sourceLocation: sourceLocation) { try transport.open(valid) }
        #expect(throws: NoiseError.transportFailed, sourceLocation: sourceLocation) { try transport.seal(Data("x".utf8)) }
        #expect(throws: NoiseError.transportFailed, sourceLocation: sourceLocation) { try transport.seal(Data()) }
    }

    @Test("a tampered transport message fails, and the transport stays failed", arguments: [0, 1, 7, 15, 16, 30, 31])
    func tamperedTransport(byte: Int) throws {
        let (iT, rT) = try Self.transports()
        let plaintext = Data("move cursor to 120, 440".utf8)  // 23 bytes, so the message is 39 bytes
        let honest = try iT.seal(plaintext)
        var tampered = honest
        tampered[byte] ^= 0x80
        #expect(throws: NoiseError.decryptionFailed) { try rT.open(tampered) }
        // The honest message would have decrypted, but the transport is now dead in both directions.
        Self.expectFailed(rT, valid: honest)
    }

    @Test("truncated, extended, replayed and reordered transport messages each fail the transport")
    func malformedTransportInputs() throws {
        let first = Data("first".utf8), second = Data("second".utf8)

        var (iT, rT) = try Self.transports()
        var message = try iT.seal(first)
        #expect(throws: NoiseError.decryptionFailed) { try rT.open(message.prefix(15)) }
        Self.expectFailed(rT, valid: message)

        (iT, rT) = try Self.transports()
        message = try iT.seal(first)
        #expect(throws: NoiseError.decryptionFailed) { try rT.open(message + Data([0])) }
        Self.expectFailed(rT, valid: message)

        (iT, rT) = try Self.transports()
        message = try iT.seal(first)
        #expect(try rT.open(message) == first)
        #expect(throws: NoiseError.decryptionFailed) { try rT.open(message) }  // replay
        Self.expectFailed(rT, valid: try iT.seal(second))

        (iT, rT) = try Self.transports()
        let m1 = try iT.seal(first), m2 = try iT.seal(second)
        #expect(throws: NoiseError.decryptionFailed) { try rT.open(m2) }  // out of order
        Self.expectFailed(rT, valid: m1)

        (iT, rT) = try Self.transports()
        #expect(throws: NoiseError.decryptionFailed) { try iT.open(Data()) }
        Self.expectFailed(iT, valid: try rT.seal(first))
    }

    // MARK: 7. IK message 1 replay

    @Test("a replayed IK message 1 is readable but buys the replayer nothing")
    func ikReplay() throws {
        let initiatorStatic = NoiseKeyPair.generate(), responderStatic = NoiseKeyPair.generate()
        let prologue = Data("ferry/1 control".utf8)
        let initiator = try NoiseHandshake(pattern: .IK, role: .initiator, prologue: prologue,
                                           localStatic: initiatorStatic, remoteStatic: responderStatic.publicKey)
        let message1 = try initiator.writeMessage(payload: Data("hello mac".utf8))

        // The genuine responder and a second, fresh responder instance that receives a recorded copy.
        let genuine = try NoiseHandshake(pattern: .IK, role: .responder, prologue: prologue, localStatic: responderStatic)
        let replayed = try NoiseHandshake(pattern: .IK, role: .responder, prologue: prologue, localStatic: responderStatic)
        #expect(try genuine.readMessage(message1) == Data("hello mac".utf8))
        // Known IK property: message 1 has no replay protection, so its payload must not trigger one-shot actions.
        #expect(try replayed.readMessage(message1) == Data("hello mac".utf8))
        #expect(replayed.remoteStaticKey == initiatorStatic.publicKey)

        let genuineMessage2 = try genuine.writeMessage(payload: Data("welcome".utf8))
        let replayedMessage2 = try replayed.writeMessage(payload: Data("welcome".utf8))
        #expect(genuineMessage2 != replayedMessage2)  // each responder answers with its own fresh ephemeral

        // The initiator accepts exactly one message 2; the second one is refused.
        #expect(try initiator.readMessage(genuineMessage2) == Data("welcome".utf8))
        #expect(throws: NoiseError.invalidState) { try initiator.readMessage(replayedMessage2) }
        #expect(throws: NoiseError.invalidState) { try initiator.readMessage(genuineMessage2) }

        // A message 2 is bound to the exact message 1 it answers: a different initiator run cannot accept it.
        let otherRun = try NoiseHandshake(pattern: .IK, role: .initiator, prologue: prologue,
                                          localStatic: initiatorStatic, remoteStatic: responderStatic.publicKey)
        _ = try otherRun.writeMessage(payload: Data("hello mac".utf8))
        #expect(throws: NoiseError.handshakeFailed) { try otherRun.readMessage(replayedMessage2) }

        let initiatorTransport = try initiator.finish()
        let genuineTransport = try genuine.finish()
        let replayedTransport = try replayed.finish()
        #expect(initiatorTransport.handshakeHash == genuineTransport.handshakeHash)
        #expect(replayedTransport.handshakeHash != initiatorTransport.handshakeHash)

        // The initiator's later traffic opens only for the responder it completed with,
        // and the replayed session cannot inject traffic the initiator would accept.
        let secret = Data("clipboard: hunter2".utf8)
        let sealed = try initiatorTransport.seal(secret)
        let injected = try replayedTransport.seal(Data("x".utf8))
        #expect(try genuineTransport.open(sealed) == secret)
        #expect(throws: NoiseError.decryptionFailed) { try replayedTransport.open(sealed) }
        #expect(throws: NoiseError.decryptionFailed) { try initiatorTransport.open(injected) }
    }

    @Test("an IK message 1 cannot be read without the responder's static private key")
    func ikWrongResponder() throws {
        let responderStatic = NoiseKeyPair.generate()
        let initiator = try NoiseHandshake(pattern: .IK, role: .initiator, localStatic: .generate(),
                                           remoteStatic: responderStatic.publicKey)
        let message1 = try initiator.writeMessage(payload: Data("for the real mac only".utf8))
        let impostor = try NoiseHandshake(pattern: .IK, role: .responder, localStatic: .generate())
        #expect(throws: NoiseError.handshakeFailed) { try impostor.readMessage(message1) }
        Self.expectDead(impostor)
    }
}
