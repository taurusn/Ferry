import CryptoKit
import Foundation

/// The Noise HandshakeState: a small generic engine that runs any pattern built from e, s, ee, es, se, ss.
///
/// It is a value type on purpose: `NoiseHandshake` runs each step on a copy and commits only on success.
struct NoiseHandshakeState: Sendable {
    typealias PublicKey = Curve25519.KeyAgreement.PublicKey

    static let keyLength = 32

    let pattern: NoisePattern
    let role: NoiseRole
    private var symmetric: NoiseSymmetricState
    private let localStatic: NoiseKeyPair?
    private var localEphemeral: NoiseKeyPair?
    /// A caller-fixed ephemeral used at the "e" token instead of a fresh one (test vectors only).
    private var pendingEphemeral: NoiseKeyPair?
    private var remoteStatic: PublicKey?
    private var remoteEphemeral: PublicKey?
    private(set) var messageIndex = 0

    /// Noise Initialize(); checks that exactly the keys this pattern and role need were supplied.
    init(
        pattern: NoisePattern,
        role: NoiseRole,
        prologue: Data,
        localStatic: NoiseKeyPair?,
        remoteStatic: Data?,
        fixedEphemeral: NoiseKeyPair?,
        remoteEphemeral: Data? = nil
    ) throws {
        let peerPreMessage = pattern.preMessage(of: role.peer)
        guard (localStatic != nil) == pattern.usesStatic(of: role),
              (remoteStatic != nil) == peerPreMessage.contains(.s),
              (remoteEphemeral != nil) == peerPreMessage.contains(.e)
        else { throw NoiseError.keyConfigurationMismatch }

        self.pattern = pattern
        self.role = role
        self.localStatic = localStatic
        self.remoteStatic = try remoteStatic.map(Self.publicKey(from:))
        self.remoteEphemeral = try remoteEphemeral.map(Self.publicKey(from:))
        if pattern.preMessage(of: role).contains(.e) {
            guard let fixedEphemeral else { throw NoiseError.keyConfigurationMismatch }
            self.localEphemeral = fixedEphemeral
        } else {
            self.pendingEphemeral = fixedEphemeral
        }

        symmetric = NoiseSymmetricState(protocolName: pattern.protocolName)
        symmetric.mixHash(prologue)
        // Pre-message keys: the initiator's first, each list in order.
        for owner in [NoiseRole.initiator, .responder] {
            for token in pattern.preMessage(of: owner) {
                symmetric.mixHash(try preMessageKey(token, owner: owner))
            }
        }
    }

    var isComplete: Bool { messageIndex >= pattern.messages.count }

    var isMyTurnToWrite: Bool { !isComplete && pattern.sender(ofMessage: messageIndex) == role }

    var handshakeHash: Data { symmetric.handshakeHash }

    var remoteStaticKey: Data? { remoteStatic?.rawRepresentation }

    /// Noise WriteMessage: processes the next pattern's tokens, then appends the encrypted payload.
    mutating func writeMessage(payload: Data) throws -> Data {
        guard isMyTurnToWrite else { throw NoiseError.invalidState }
        guard payload.count <= NoiseTransport.maxMessageLength else { throw NoiseError.messageTooLarge }
        var message = Data()
        for token in pattern.messages[messageIndex] {
            switch token {
            case .e:
                guard localEphemeral == nil else { throw NoiseError.invalidState }
                let ephemeral = pendingEphemeral ?? NoiseKeyPair.generate()
                pendingEphemeral = nil
                localEphemeral = ephemeral
                message.append(ephemeral.publicKey)
                symmetric.mixHash(ephemeral.publicKey)
            case .s:
                guard let localStatic else { throw NoiseError.invalidState }
                message.append(try symmetric.encryptAndHash(localStatic.publicKey))
            case .ee, .es, .se, .ss:
                try mixKey(dhFor: token)
            }
        }
        message.append(try symmetric.encryptAndHash(payload))
        guard message.count <= NoiseTransport.maxMessageLength else { throw NoiseError.messageTooLarge }
        messageIndex += 1
        return message
    }

    /// Noise ReadMessage: consumes the next pattern's tokens, then decrypts and returns the payload.
    mutating func readMessage(_ message: Data) throws -> Data {
        guard !isComplete, pattern.sender(ofMessage: messageIndex) == role.peer else { throw NoiseError.invalidState }
        guard message.count <= NoiseTransport.maxMessageLength else { throw NoiseError.messageTooLarge }
        var cursor = message.startIndex
        func take(_ count: Int) throws -> Data {
            guard message.endIndex - cursor >= count else { throw NoiseError.handshakeFailed }
            let bytes = Data(message[cursor..<(cursor + count)])
            cursor += count
            return bytes
        }
        for token in pattern.messages[messageIndex] {
            switch token {
            case .e:
                guard remoteEphemeral == nil else { throw NoiseError.handshakeFailed }
                let raw = try take(Self.keyLength)
                remoteEphemeral = try Self.publicKey(from: raw)
                symmetric.mixHash(raw)
            case .s:
                guard remoteStatic == nil else { throw NoiseError.handshakeFailed }
                let sealed = try take(symmetric.hasKey ? Self.keyLength + NoiseCipherState.tagLength : Self.keyLength)
                remoteStatic = try Self.publicKey(from: symmetric.decryptAndHash(sealed))
            case .ee, .es, .se, .ss:
                try mixKey(dhFor: token)
            }
        }
        let payload = try symmetric.decryptAndHash(Data(message[cursor...]))
        messageIndex += 1
        return payload
    }

    /// Noise Split, assigned by role: the initiator sends with c1, the responder with c2.
    func split() -> (send: NoiseCipherState, receive: NoiseCipherState) {
        let (c1, c2) = symmetric.split()
        return role == .initiator ? (c1, c2) : (c2, c1)
    }

    private mutating func mixKey(dhFor token: NoiseToken) throws {
        let local: NoiseKeyPair?
        let remote: PublicKey?
        switch (token, role) {
        case (.ee, _):
            (local, remote) = (localEphemeral, remoteEphemeral)
        case (.ss, _):
            (local, remote) = (localStatic, remoteStatic)
        case (.es, .initiator), (.se, .responder):
            (local, remote) = (localEphemeral, remoteStatic)
        case (.es, .responder), (.se, .initiator):
            (local, remote) = (localStatic, remoteEphemeral)
        case (.e, _), (.s, _):
            throw NoiseError.invalidState
        }
        guard let local, let remote else { throw NoiseError.handshakeFailed }
        symmetric.mixKey(try Self.dh(local, remote))
    }

    private func preMessageKey(_ token: NoiseToken, owner: NoiseRole) throws -> Data {
        let key: Data?
        switch (token, owner == role) {
        case (.s, true): key = localStatic?.publicKey
        case (.e, true): key = localEphemeral?.publicKey
        case (.s, false): key = remoteStatic?.rawRepresentation
        case (.e, false): key = remoteEphemeral?.rawRepresentation
        default: key = nil
        }
        guard let key else { throw NoiseError.keyConfigurationMismatch }
        return key
    }

    /// X25519. CryptoKit throws on low-order points; the all-zero check keeps that true even if CryptoKit changes.
    private static func dh(_ local: NoiseKeyPair, _ remote: PublicKey) throws -> SharedSecret {
        let shared: SharedSecret
        do {
            shared = try local.privateKey.sharedSecretFromKeyAgreement(with: remote)
        } catch {
            throw NoiseError.handshakeFailed
        }
        let isAllZero = shared.withUnsafeBytes { bytes in bytes.reduce(UInt8(0)) { $0 | $1 } == 0 }
        guard !isAllZero else { throw NoiseError.handshakeFailed }
        return shared
    }

    private static func publicKey(from raw: Data) throws -> PublicKey {
        guard raw.count == keyLength, let key = try? PublicKey(rawRepresentation: raw) else {
            throw NoiseError.invalidKeyLength
        }
        return key
    }
}
