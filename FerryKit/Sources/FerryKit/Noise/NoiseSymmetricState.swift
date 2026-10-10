import CryptoKit
import Foundation

/// The Noise HKDF, written directly on HMAC-SHA256 as the spec defines it.
enum NoiseHKDF {
    /// HKDF(chaining_key, input_key_material, 2) from Noise section 4.3.
    static func derive2<IKM: ContiguousBytes>(
        chainingKey: SymmetricKey,
        inputKeyMaterial: IKM
    ) -> (SymmetricKey, SymmetricKey) {
        var extract = HMAC<SHA256>(key: chainingKey)
        inputKeyMaterial.withUnsafeBytes { extract.update(data: $0) }
        let tempKey = SymmetricKey(data: extract.finalize())

        let output1 = HMAC<SHA256>.authenticationCode(for: [UInt8(0x01)], using: tempKey)
        var second = HMAC<SHA256>(key: tempKey)
        output1.withUnsafeBytes { second.update(data: $0) }
        second.update(data: [UInt8(0x02)])
        let output2 = second.finalize()

        return (SymmetricKey(data: output1), SymmetricKey(data: output2))
    }
}

/// Noise SymmetricState: a CipherState plus the chaining key ck and the handshake hash h.
struct NoiseSymmetricState: Sendable {
    static let hashLength = 32

    private(set) var cipher = NoiseCipherState()
    private var chainingKey: SymmetricKey
    private(set) var handshakeHash: Data

    /// InitializeSymmetric: h is the name zero-padded to 32 bytes, or SHA256(name) when the name is longer.
    init(protocolName: String) {
        let name = Data(protocolName.utf8)
        let h: Data
        if name.count <= Self.hashLength {
            h = name + Data(count: Self.hashLength - name.count)
        } else {
            h = Data(SHA256.hash(data: name))
        }
        handshakeHash = h
        chainingKey = SymmetricKey(data: h)
    }

    var hasKey: Bool { cipher.hasKey }

    mutating func mixKey<IKM: ContiguousBytes>(_ inputKeyMaterial: IKM) {
        let (newChainingKey, tempKey) = NoiseHKDF.derive2(chainingKey: chainingKey, inputKeyMaterial: inputKeyMaterial)
        chainingKey = newChainingKey
        cipher = NoiseCipherState(key: tempKey)
    }

    mutating func mixHash<D: DataProtocol>(_ data: D) {
        var hasher = SHA256()
        hasher.update(data: handshakeHash)
        hasher.update(data: data)
        handshakeHash = Data(hasher.finalize())
    }

    mutating func encryptAndHash(_ plaintext: Data) throws -> Data {
        let ciphertext = try cipher.encrypt(ad: handshakeHash, plaintext: plaintext)
        mixHash(ciphertext)
        return ciphertext
    }

    mutating func decryptAndHash(_ ciphertext: Data) throws -> Data {
        let plaintext = try cipher.decrypt(ad: handshakeHash, ciphertext: ciphertext)
        mixHash(ciphertext)
        return plaintext
    }

    /// Split: c1 carries initiator-to-responder traffic, c2 the other direction.
    func split() -> (NoiseCipherState, NoiseCipherState) {
        let (k1, k2) = NoiseHKDF.derive2(chainingKey: chainingKey, inputKeyMaterial: Data())
        return (NoiseCipherState(key: k1), NoiseCipherState(key: k2))
    }
}
