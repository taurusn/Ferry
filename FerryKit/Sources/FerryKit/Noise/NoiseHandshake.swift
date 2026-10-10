import Foundation

/// One Noise handshake (25519, ChaChaPoly, SHA256): writeMessage/readMessage in turn, then finish(); any read or DH failure kills it for good.
public final class NoiseHandshake: @unchecked Sendable {
    // A class rather than a struct: a copied handshake could encrypt two different messages under one key and nonce.
    // Every stored property below is only touched while holding `lock`, which is what makes @unchecked Sendable sound.
    private enum Phase {
        case running(NoiseHandshakeState)
        case finished
        case failed
    }

    private let lock = NSLock()
    private var phase: Phase
    private var lastHash: Data
    private var peerStatic: Data?

    /// Starts a handshake; pass `remoteStatic` only when the pattern pre-knows the peer (IK initiator) and `fixedEphemeral` only for test vectors.
    public init(
        pattern: NoisePattern,
        role: NoiseRole,
        prologue: Data = Data(),
        localStatic: NoiseKeyPair? = nil,
        remoteStatic: Data? = nil,
        fixedEphemeral: NoiseKeyPair? = nil
    ) throws {
        let state = try NoiseHandshakeState(
            pattern: pattern,
            role: role,
            prologue: prologue,
            localStatic: localStatic,
            remoteStatic: remoteStatic,
            fixedEphemeral: fixedEphemeral
        )
        phase = .running(state)
        lastHash = state.handshakeHash
        peerStatic = state.remoteStaticKey
    }

    /// Writes the next handshake message carrying `payload`; throws `messageTooLarge` (handshake still usable) past 65535 bytes.
    public func writeMessage(payload: Data = Data()) throws -> Data {
        try lock.withLock {
            var state = try runningState()
            do {
                let message = try state.writeMessage(payload: payload)
                commit(state)
                return message
            } catch let error as NoiseError where error == .invalidState || error == .messageTooLarge {
                throw error
            } catch {
                fail()
                throw NoiseError.handshakeFailed
            }
        }
    }

    /// Reads the peer's next handshake message and returns its payload; any bad input fails the handshake for good.
    public func readMessage(_ message: Data) throws -> Data {
        try lock.withLock {
            var state = try runningState()
            do {
                let payload = try state.readMessage(message)
                commit(state)
                return payload
            } catch NoiseError.invalidState {
                throw NoiseError.invalidState
            } catch NoiseError.messageTooLarge {
                fail()
                throw NoiseError.messageTooLarge
            } catch {
                fail()
                throw NoiseError.handshakeFailed
            }
        }
    }

    /// True once every handshake message has been written or read.
    public var isComplete: Bool {
        lock.withLock {
            switch phase {
            case .running(let state): state.isComplete
            case .finished: true
            case .failed: false
            }
        }
    }

    /// True when the next step is this side's writeMessage.
    public var isMyTurnToWrite: Bool {
        lock.withLock {
            if case .running(let state) = phase { return state.isMyTurnToWrite }
            return false
        }
    }

    /// The handshake hash h; final, and safe for channel binding, only once `isComplete` is true.
    public var handshakeHash: Data { lock.withLock { lastHash } }

    /// The peer's 32-byte static public key once known (pre-known for an IK initiator, received for XX and an IK responder).
    public var remoteStaticKey: Data? { lock.withLock { peerStatic } }

    /// Splits a completed handshake into its transport; callable once, so the same keys never back two transports.
    public func finish() throws -> NoiseTransport {
        try lock.withLock {
            let state = try runningState()
            guard state.isComplete else { throw NoiseError.invalidState }
            let (send, receive) = state.split()
            phase = .finished
            return NoiseTransport(
                send: send,
                receive: receive,
                handshakeHash: state.handshakeHash,
                remoteStaticKey: state.remoteStaticKey
            )
        }
    }

    // Callers hold `lock`.
    private func runningState() throws -> NoiseHandshakeState {
        switch phase {
        case .running(let state): return state
        case .finished: throw NoiseError.invalidState
        case .failed: throw NoiseError.handshakeFailed
        }
    }

    private func commit(_ state: NoiseHandshakeState) {
        phase = .running(state)
        lastHash = state.handshakeHash
        peerStatic = state.remoteStaticKey
    }

    private func fail() {
        phase = .failed
        peerStatic = nil
    }
}
