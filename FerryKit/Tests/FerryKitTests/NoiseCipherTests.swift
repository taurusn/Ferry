import CryptoKit
import Foundation
import Testing
@testable import FerryKit

@Suite("Noise cipher, hash and size rules")
struct NoiseCipherTests {
    typealias Support = NoiseTestSupport

    static let key = SymmetricKey(data: Data((0..<32).map { UInt8($0) }))

    // MARK: 4. Nonce format

    @Test("ChaChaPoly nonce is 4 zero bytes then n little-endian; output is ciphertext then tag",
          arguments: [UInt64(0), 1, 255, 256, 0x0102_0304_0506_0708, UInt64.max - 1])
    func nonceFormat(n: UInt64) throws {
        let plaintext = Data("ferry nonce check".utf8)
        let ad = Data("associated".utf8)

        var cipher = NoiseCipherState(key: Self.key)
        cipher.setNonce(n)
        let ours = try cipher.encrypt(ad: ad, plaintext: plaintext)

        var nonce = Data(count: 4)
        for shift in stride(from: 0, to: 64, by: 8) { nonce.append(UInt8(truncatingIfNeeded: n >> UInt64(shift))) }
        #expect(nonce.count == 12)
        #expect(NoiseCipherState.nonceBytes(n) == nonce)
        let reference = try ChaChaPoly.seal(plaintext, using: Self.key, nonce: ChaChaPoly.Nonce(data: nonce),
                                            authenticating: ad)
        #expect(ours == reference.ciphertext + reference.tag)
        #expect(ours.count == plaintext.count + 16)
        #expect(ours != reference.combined)  // never the nonce-prefixed form

        var receiver = NoiseCipherState(key: Self.key)
        receiver.setNonce(n)
        #expect(try receiver.decrypt(ad: ad, ciphertext: ours) == plaintext)
    }

    @Test("spot check: n = 0x0102030405060708 gives nonce 00000000 0807060504030201")
    func nonceBytesLiteral() throws {
        #expect(Support.hex(NoiseCipherState.nonceBytes(0x0102_0304_0506_0708)) == "000000000807060504030201")
    }

    @Test("without a key, the cipher passes data through and keeps n at 0")
    func emptyKeyPassThrough() throws {
        var cipher = NoiseCipherState()
        #expect(!cipher.hasKey)
        #expect(try cipher.encrypt(ad: Data([1]), plaintext: Data([9, 9])) == Data([9, 9]))
        #expect(try cipher.decrypt(ad: Data([1]), ciphertext: Data([7])) == Data([7]))
        #expect(cipher.nonce == 0)
    }

    @Test("a failed decrypt does not advance n")
    func failedDecryptKeepsNonce() throws {
        var sender = NoiseCipherState(key: Self.key), receiver = NoiseCipherState(key: Self.key)
        var message = try sender.encrypt(ad: Data(), plaintext: Data("a".utf8))
        message[0] ^= 1
        #expect(throws: NoiseError.decryptionFailed) { try receiver.decrypt(ad: Data(), ciphertext: message) }
        #expect(receiver.nonce == 0)
        message[0] ^= 1
        #expect(try receiver.decrypt(ad: Data(), ciphertext: message) == Data("a".utf8))
        #expect(receiver.nonce == 1)
    }

    // MARK: Counter overflow

    @Test("n = 2^64-2 is the last usable value; n = 2^64-1 throws for encrypt and decrypt")
    func cipherNonceExhaustion() throws {
        var sender = NoiseCipherState(key: Self.key), receiver = NoiseCipherState(key: Self.key)
        sender.setNonce(UInt64.max - 1)
        receiver.setNonce(UInt64.max - 1)
        let last = try sender.encrypt(ad: Data(), plaintext: Data("last".utf8))
        #expect(sender.nonce == UInt64.max)
        #expect(throws: NoiseError.nonceExhausted) { try sender.encrypt(ad: Data(), plaintext: Data("x".utf8)) }
        #expect(sender.nonce == UInt64.max)  // never wraps to 0
        #expect(try receiver.decrypt(ad: Data(), ciphertext: last) == Data("last".utf8))
        #expect(throws: NoiseError.nonceExhausted) { try receiver.decrypt(ad: Data(), ciphertext: last) }
    }

    @Test("transport: counter overflow throws on seal and open, then the transport is dead")
    func transportNonceExhaustion() throws {
        var send = NoiseCipherState(key: Self.key), receive = NoiseCipherState(key: Self.key)
        send.setNonce(UInt64.max - 1)
        receive.setNonce(UInt64.max - 1)
        let a = NoiseTransport(send: send, receive: receive, handshakeHash: Data(count: 32), remoteStaticKey: nil)
        let b = NoiseTransport(send: receive, receive: send, handshakeHash: Data(count: 32), remoteStaticKey: nil)

        let last = try a.seal(Data("last".utf8))
        #expect(try b.open(last) == Data("last".utf8))
        #expect(throws: NoiseError.nonceExhausted) { try a.seal(Data("one more".utf8)) }
        #expect(throws: NoiseError.transportFailed) { try a.seal(Data()) }
        #expect(throws: NoiseError.nonceExhausted) { try b.open(last) }
        #expect(throws: NoiseError.transportFailed) { try b.open(last) }
    }

    // MARK: HKDF and protocol name

    @Test("Noise HKDF equals CryptoKit HKDF with salt = ck and empty info", arguments: [0, 32])
    func hkdfMatchesCryptoKit(ikmLength: Int) throws {
        var rng = NoiseTestRNG(seed: UInt64(ikmLength) + 7)
        for _ in 0..<50 {
            let ck = Data((0..<32).map { _ in UInt8.random(in: 0...255, using: &rng) })
            let ikm = Data((0..<ikmLength).map { _ in UInt8.random(in: 0...255, using: &rng) })
            let (out1, out2) = NoiseHKDF.derive2(chainingKey: SymmetricKey(data: ck), inputKeyMaterial: ikm)
            let reference = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: ikm), salt: ck, info: Data(),
                                                   outputByteCount: 64)
            let ours = out1.withUnsafeBytes { Data($0) } + out2.withUnsafeBytes { Data($0) }
            #expect(ours == reference.withUnsafeBytes { Data($0) })
        }
    }

    @Test("protocol names: all three are exactly 32 bytes, so h starts as the raw name")
    func protocolNames() throws {
        #expect(NoisePattern.NN.protocolName == "Noise_NN_25519_ChaChaPoly_SHA256")
        #expect(NoisePattern.XX.protocolName == "Noise_XX_25519_ChaChaPoly_SHA256")
        #expect(NoisePattern.IK.protocolName == "Noise_IK_25519_ChaChaPoly_SHA256")
        for pattern in [NoisePattern.NN, .XX, .IK] {
            let name = Data(pattern.protocolName.utf8)
            #expect(name.count == 32)
            #expect(NoiseSymmetricState(protocolName: pattern.protocolName).handshakeHash == name)
        }
    }

    @Test("a shorter name is zero-padded to 32 bytes; a longer one is hashed")
    func protocolNamePaddingAndHashing() throws {
        let short = "Noise_N_25519_ChaChaPoly_SHA256"
        #expect(NoiseSymmetricState(protocolName: short).handshakeHash == Data(short.utf8) + Data([0]))
        let long = "Noise_XXfallback_25519_ChaChaPoly_SHA256"
        #expect(NoiseSymmetricState(protocolName: long).handshakeHash == Data(SHA256.hash(data: Data(long.utf8))))
    }

    // MARK: 5. Maximum message size

    @Test("a 65519-byte plaintext seals to exactly 65535 bytes; 65520 throws and the transport stays usable")
    func transportMaxSize() throws {
        let (iT, rT) = try NoiseSecurityTests.transports("NN")
        var rng = NoiseTestRNG(seed: 65_519)
        let biggest = Data((0..<NoiseTransport.maxPlaintextLength).map { _ in UInt8.random(in: 0...255, using: &rng) })
        #expect(NoiseTransport.maxPlaintextLength == 65_519 && NoiseTransport.maxMessageLength == 65_535)

        let sealed = try iT.seal(biggest)
        #expect(sealed.count == 65_535)
        #expect(throws: NoiseError.messageTooLarge) { try iT.seal(Data(count: 65_520)) }
        #expect(try rT.open(sealed) == biggest)
        // The refused seal used no nonce, so the next message still opens.
        #expect(try rT.open(iT.seal(Data("after".utf8))) == Data("after".utf8))
        #expect(try iT.open(rT.seal(Data())) == Data())
    }

    @Test("an incoming transport message over 65535 bytes is refused and fails the transport")
    func transportOversizedIncoming() throws {
        let (iT, rT) = try NoiseSecurityTests.transports("NN")
        #expect(throws: NoiseError.messageTooLarge) { try rT.open(Data(count: 65_536)) }
        NoiseSecurityTests.expectFailed(rT, valid: try iT.seal(Data("x".utf8)))
    }
}
