import Foundation

/// Seals and opens Noise transport messages (no rekey); the first failed open or used-up counter disables it for good.
public final class NoiseTransport: @unchecked Sendable {
    // A class so the counters can never be copied (a copy would reuse nonces); `state` is only touched under `lock`.

    /// Largest Noise message on the wire, in bytes.
    public static let maxMessageLength = 65_535
    /// Largest plaintext one transport message can carry: 65535 minus the 16-byte tag.
    public static let maxPlaintextLength = maxMessageLength - NoiseCipherState.tagLength

    /// The handshake hash, for channel binding.
    public let handshakeHash: Data
    /// The peer's static public key, when the pattern carried one.
    public let remoteStaticKey: Data?

    private enum State {
        case active(send: NoiseCipherState, receive: NoiseCipherState)
        case failed
    }

    private let lock = NSLock()
    private var state: State

    init(send: NoiseCipherState, receive: NoiseCipherState, handshakeHash: Data, remoteStaticKey: Data?) {
        self.state = .active(send: send, receive: receive)
        self.handshakeHash = handshakeHash
        self.remoteStaticKey = remoteStaticKey
    }

    /// Encrypts one message: ciphertext followed by the 16-byte tag; throws `messageTooLarge` past 65519 bytes.
    public func seal(_ plaintext: Data) throws -> Data {
        try lock.withLock {
            guard case .active(var send, let receive) = state else { throw NoiseError.transportFailed }
            guard plaintext.count <= Self.maxPlaintextLength else { throw NoiseError.messageTooLarge }
            do {
                let message = try send.encrypt(ad: Data(), plaintext: plaintext)
                state = .active(send: send, receive: receive)
                return message
            } catch {
                state = .failed
                throw error
            }
        }
    }

    /// Decrypts one message; the first failure of any kind leaves the transport permanently failed.
    public func open(_ message: Data) throws -> Data {
        try lock.withLock {
            guard case .active(let send, var receive) = state else { throw NoiseError.transportFailed }
            do {
                guard message.count <= Self.maxMessageLength else { throw NoiseError.messageTooLarge }
                let plaintext = try receive.decrypt(ad: Data(), ciphertext: message)
                state = .active(send: send, receive: receive)
                return plaintext
            } catch {
                state = .failed
                throw error
            }
        }
    }
}
