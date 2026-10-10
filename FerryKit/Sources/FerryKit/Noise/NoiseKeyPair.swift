import CryptoKit
import Foundation

/// An X25519 key pair for Noise: a device's long-term static key or a one-off ephemeral key.
public struct NoiseKeyPair: Sendable {
    /// The 32-byte raw public key.
    public let publicKey: Data
    let privateKey: Curve25519.KeyAgreement.PrivateKey

    /// The 32-byte raw private key, for storing in the Keychain.
    public var privateKeyRaw: Data { privateKey.rawRepresentation }

    /// Generates a new random key pair.
    public static func generate() -> NoiseKeyPair {
        NoiseKeyPair(privateKey: Curve25519.KeyAgreement.PrivateKey())
    }

    /// Restores a key pair from a 32-byte raw private key; throws `invalidKeyLength` for any other size.
    public init(privateKeyRaw: Data) throws {
        guard privateKeyRaw.count == 32,
              let key = try? Curve25519.KeyAgreement.PrivateKey(rawRepresentation: privateKeyRaw)
        else { throw NoiseError.invalidKeyLength }
        self.init(privateKey: key)
    }

    init(privateKey: Curve25519.KeyAgreement.PrivateKey) {
        self.privateKey = privateKey
        self.publicKey = privateKey.publicKey.rawRepresentation
    }
}

extension NoiseKeyPair: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    /// Shows only a public key prefix, so printing or dumping a key pair never leaks the private key.
    public var description: String {
        let prefix = publicKey.prefix(4).map { byte in
            let digits = String(byte, radix: 16)
            return digits.count == 1 ? "0" + digits : digits
        }.joined()
        return "NoiseKeyPair(public: \(prefix)…)"
    }

    /// Same as `description`.
    public var debugDescription: String { description }

    /// Reflects only the public key.
    public var customMirror: Mirror { Mirror(self, children: ["publicKey": publicKey]) }
}
