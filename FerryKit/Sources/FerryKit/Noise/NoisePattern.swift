import Foundation

/// One token of a Noise message pattern.
enum NoiseToken: Sendable, Hashable {
    case e, s, ee, es, se, ss
}

/// Which side of the handshake this party plays.
public enum NoiseRole: Sendable, Hashable {
    /// Sends the first handshake message.
    case initiator
    /// Answers the initiator.
    case responder

    var peer: NoiseRole { self == .initiator ? .responder : .initiator }
}

/// A Noise handshake pattern: pre-message keys plus the token list of each handshake message.
public struct NoisePattern: Sendable, Hashable {
    /// The pattern name used inside the protocol name, for example "IK".
    public let name: String
    let initiatorPreMessage: [NoiseToken]
    let responderPreMessage: [NoiseToken]
    /// Token lists in order; even indices are sent by the initiator, odd indices by the responder.
    let messages: [[NoiseToken]]

    /// The full protocol name, for example "Noise_IK_25519_ChaChaPoly_SHA256".
    public var protocolName: String { "Noise_\(name)_25519_ChaChaPoly_SHA256" }

    /// NN: no static keys on either side; encrypted but anonymous.
    public static let NN = NoisePattern(
        name: "NN",
        initiatorPreMessage: [],
        responderPreMessage: [],
        messages: [[.e], [.e, .ee]]
    )

    /// XX: both sides send their static keys during the handshake.
    public static let XX = NoisePattern(
        name: "XX",
        initiatorPreMessage: [],
        responderPreMessage: [],
        messages: [[.e], [.e, .ee, .s, .es], [.s, .se]]
    )

    /// IK: the initiator already knows the responder's static key and sends its own in message 1.
    public static let IK = NoisePattern(
        name: "IK",
        initiatorPreMessage: [],
        responderPreMessage: [.s],
        messages: [[.e, .es, .s, .ss], [.e, .ee, .se]]
    )

    func sender(ofMessage index: Int) -> NoiseRole {
        index % 2 == 0 ? .initiator : .responder
    }

    func preMessage(of role: NoiseRole) -> [NoiseToken] {
        role == .initiator ? initiatorPreMessage : responderPreMessage
    }

    /// True when `role`'s static key appears in a pre-message or in one of its own messages.
    func usesStatic(of role: NoiseRole) -> Bool {
        if preMessage(of: role).contains(.s) { return true }
        return messages.indices.contains { sender(ofMessage: $0) == role && messages[$0].contains(.s) }
    }
}
