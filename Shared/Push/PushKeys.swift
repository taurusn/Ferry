import Foundation
import Security
import FerryKit

/// Lane push (PRD-code CODE-NOTE-2): the phone's push key for each paired Mac, in a keychain group the app shares with
/// its notification service extension. Readable after first unlock, this device only, so an alert that arrives while
/// the phone is locked still opens. The Mac holds only the public half.
enum PushKeys {
    /// `$(AppIdentifierPrefix)com.hatim.ferry.shared`; the paid team's prefix is its team ID.
    static let group = "2U8YZJV343.com.hatim.ferry.shared"
    private static let service = "com.hatim.ferry.push"

    struct Entry {
        /// This phone's X25519 push key for the Mac.
        let phone: NoiseKeyPair
        /// The Mac's static public key: only the Mac holding its private half can seal a box this phone opens.
        let macKey: Data
    }

    private static func query(_ hostID: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: hostID,
            kSecAttrAccessGroup as String: group,
            kSecUseDataProtectionKeychain as String: true,
        ]
    }

    static func load(hostID: String) -> Entry? {
        var q = query(hostID)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let raw = out as? Data, raw.count == 64,
              let pair = try? NoiseKeyPair(privateKeyRaw: raw.prefix(32)) else { return nil }
        return Entry(phone: pair, macKey: Data(raw.suffix(32)))
    }

    /// The app's side: this Mac's push key, made once (and again if the Mac's key changed, a new pairing).
    static func loadOrCreate(hostID: String, macKey: Data) -> Entry? {
        if let e = load(hostID: hostID), e.macKey == macKey { return e }
        SecItemDelete(query(hostID) as CFDictionary)
        let pair = NoiseKeyPair.generate()
        var q = query(hostID)
        q[kSecValueData as String] = pair.privateKeyRaw + macKey
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        q[kSecAttrSynchronizable as String] = false
        guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { return nil }
        return Entry(phone: pair, macKey: macKey)
    }

    static func remove(hostID: String) { SecItemDelete(query(hostID) as CFDictionary) }
}

/// Names shared by the app (which handles the actions) and the extension (which picks the category).
enum PushNames {
    /// Deny, Allow once, Open in Ferry: the whole command is on the alert.
    static let approvalAllow = "code.approval.allow"
    /// Deny, Open in Ferry: the command does not fit whole, so no Allow from the lock screen (review r1 F8).
    static let approval = "code.approval"
    /// Open in Ferry only: questions and plans.
    static let open = "code.open"
    static let deny = "code.deny"
    static let allow = "code.allow"
    static let openAction = "code.open"
    /// The key under `userInfo` for what an action needs: host, ask, digest.
    static let info = "ferry"
}
