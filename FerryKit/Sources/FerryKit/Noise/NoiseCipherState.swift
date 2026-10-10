import CryptoKit
import Foundation

/// Noise CipherState: an optional ChaChaPoly key plus the 64-bit counter n.
struct NoiseCipherState: Sendable {
    static let tagLength = 16

    private var key: SymmetricKey?
    private(set) var nonce: UInt64 = 0

    init(key: SymmetricKey? = nil) {
        self.key = key
    }

    var hasKey: Bool { key != nil }

    /// Noise SetNonce.
    mutating func setNonce(_ value: UInt64) {
        nonce = value
    }

    /// Noise EncryptWithAd: ciphertext followed by the 16-byte tag, or the plaintext itself while there is no key.
    mutating func encrypt(ad: Data, plaintext: Data) throws -> Data {
        guard let key else { return plaintext }
        // n = 2^64-1 is reserved, so the last usable value is 2^64-2.
        guard nonce < UInt64.max else { throw NoiseError.nonceExhausted }
        let box: ChaChaPoly.SealedBox
        do {
            box = try ChaChaPoly.seal(plaintext, using: key, nonce: Self.chachaNonce(nonce), authenticating: ad)
        } catch {
            throw NoiseError.encryptionFailed
        }
        nonce += 1
        var out = Data(capacity: plaintext.count + Self.tagLength)
        out.append(box.ciphertext)
        out.append(box.tag)
        return out
    }

    /// Noise DecryptWithAd: on authentication failure n is left unchanged and `decryptionFailed` is thrown.
    mutating func decrypt(ad: Data, ciphertext: Data) throws -> Data {
        guard let key else { return ciphertext }
        guard nonce < UInt64.max else { throw NoiseError.nonceExhausted }
        guard ciphertext.count >= Self.tagLength else { throw NoiseError.decryptionFailed }
        let tagStart = ciphertext.endIndex - Self.tagLength
        let plaintext: Data
        do {
            let box = try ChaChaPoly.SealedBox(
                nonce: Self.chachaNonce(nonce),
                ciphertext: ciphertext[ciphertext.startIndex..<tagStart],
                tag: ciphertext[tagStart...]
            )
            plaintext = try ChaChaPoly.open(box, using: key, authenticating: ad)
        } catch {
            throw NoiseError.decryptionFailed
        }
        nonce += 1
        return plaintext
    }

    /// The 12-byte ChaChaPoly nonce for counter n: 4 zero bytes, then n as 8 little-endian bytes.
    static func nonceBytes(_ n: UInt64) -> Data {
        var bytes = Data(count: 4)
        withUnsafeBytes(of: n.littleEndian) { bytes.append(contentsOf: $0) }
        return bytes
    }

    private static func chachaNonce(_ n: UInt64) throws -> ChaChaPoly.Nonce {
        try ChaChaPoly.Nonce(data: nonceBytes(n))
    }
}
