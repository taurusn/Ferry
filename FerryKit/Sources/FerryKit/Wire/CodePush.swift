import Foundation
import CryptoKit

// Ferry Code, lane push (PRD-code CODE-NOTE-2, CODE-PROG-12, spike S13): alerts the Mac sends through Apple's push
// service itself, sealed to the phone so Apple carries only ciphertext.

/// The feature a Mac lists when it holds a push key and sends alerts through Apple. A phone sends
/// `codePushRegister` only to a Mac that lists it.
public let codePushFeature = "codePush"

/// What the phone gives the Mac so it can push to it (sent over the Noise link only).
public struct CodePushRegistration: Codable, Sendable, Equatable {
    /// The APNs device token.
    public var token: Data
    /// The phone's X25519 push key for this Mac, 32 bytes raw. Kept on the phone in a keychain group its
    /// notification service extension shares; the Mac keeps only this public half.
    public var publicKey: Data
    /// Debug builds of Ferry get sandbox tokens (`aps-environment` development).
    public var sandbox: Bool
    /// The app's bundle ID, the APNs topic.
    public var topic: String

    public init(token: Data, publicKey: Data, sandbox: Bool, topic: String) {
        self.token = token; self.publicKey = publicKey; self.sandbox = sandbox; self.topic = topic
    }
}

/// The sealed part of an alert: everything the lock screen may show, decrypted by the extension.
public struct CodePushAlert: Codable, Sendable, Equatable {
    public var askID: String
    public var digest: String
    public var hostID: String
    public var kind: CodeAskKind
    /// The account's name ("HUMAIN").
    public var account: String
    public var sessionTitle: String
    /// Ferry's eyebrow: "Claude wants to run a command".
    public var what: String
    /// Claude's one-line description, when the tool has one.
    public var summary: String?
    /// The command or URL, whole, when it fits (`whole`); else nil.
    public var command: String?
    /// The whole command is here and short enough to read on a notification: only then is Allow once offered
    /// (review r1 F8).
    public var whole: Bool
    /// Ferry's own reason it still asks ("Removes files").
    public var danger: String?
    /// Asks still open on the Mac, so the extension can clear delivered alerts for ones answered elsewhere.
    public var open: [String]
    public var at: Date

    public init(askID: String, digest: String, hostID: String, kind: CodeAskKind, account: String, sessionTitle: String,
                what: String, summary: String? = nil, command: String? = nil, whole: Bool, danger: String? = nil,
                open: [String] = [], at: Date) {
        self.askID = askID; self.digest = digest; self.hostID = hostID; self.kind = kind; self.account = account
        self.sessionTitle = sessionTitle; self.what = what; self.summary = summary; self.command = command; self.whole = whole
        self.danger = danger; self.open = open; self.at = at
    }

    /// The longest command a notification shows whole: Allow once from the lock screen only below this.
    public static let wholeLimit = 400
    public static let wholeLines = 8

    /// Does this command fit whole on a notification?
    public static func fits(_ command: String) -> Bool {
        command.count <= wholeLimit && command.split(separator: "\n", omittingEmptySubsequences: false).count <= wholeLines
    }
}

/// The seal for push content (CODE-NOTE-2). For each alert the Mac makes a fresh X25519 key; the content key comes
/// from HKDF-SHA256 over two agreements, the fresh key with the phone's push key and the Mac's own static key with the
/// phone's push key, so only this Mac can make a box the phone opens and only this phone can open it. ChaChaPoly.
public enum PushSeal {
    public enum Failure: Error, Equatable { case badKey, badBox }

    private static let salt = Data("ferry-push-v1".utf8)

    /// The Mac's side: returns the fresh public key and the combined box (nonce, ciphertext, tag).
    public static func seal(_ plaintext: Data, to phoneKey: Data, from mac: NoiseKeyPair) throws -> (ephemeral: Data, box: Data) {
        guard let phone = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: phoneKey) else { throw Failure.badKey }
        let eph = Curve25519.KeyAgreement.PrivateKey()
        let key = try derive(eph.sharedSecretFromKeyAgreement(with: phone), mac.privateKey.sharedSecretFromKeyAgreement(with: phone),
                             eph: eph.publicKey.rawRepresentation, phone: phoneKey, mac: mac.publicKey)
        let box = try ChaChaPoly.seal(plaintext, using: key).combined
        return (eph.publicKey.rawRepresentation, box)
    }

    /// The phone's side: `phone` is its push key for this Mac, `macKey` the Mac's static public key.
    public static func open(_ box: Data, ephemeral: Data, phone: NoiseKeyPair, macKey: Data) throws -> Data {
        guard let eph = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: ephemeral),
              let mac = try? Curve25519.KeyAgreement.PublicKey(rawRepresentation: macKey) else { throw Failure.badKey }
        let key = try derive(phone.privateKey.sharedSecretFromKeyAgreement(with: eph), phone.privateKey.sharedSecretFromKeyAgreement(with: mac),
                             eph: ephemeral, phone: phone.publicKey, mac: macKey)
        do {
            return try ChaChaPoly.open(ChaChaPoly.SealedBox(combined: box), using: key)
        } catch {
            throw Failure.badBox
        }
    }

    private static func derive(_ a: SharedSecret, _ b: SharedSecret, eph: Data, phone: Data, mac: Data) throws -> SymmetricKey {
        var ikm = Data()
        a.withUnsafeBytes { ikm.append(contentsOf: $0) }
        b.withUnsafeBytes { ikm.append(contentsOf: $0) }
        return HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: ikm), salt: salt, info: eph + phone + mac, outputByteCount: 32)
    }
}
