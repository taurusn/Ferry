import Foundation
import Security
import FerryKit

/// The Mac's long-term identity: its Noise key pair (in the Keychain) and a random host ID.
struct HostIdentity: Sendable {
    let keyPair: NoiseKeyPair
    let hostID: String
    /// Which keychain holds the key: the data-protection keychain when the build is provisioned for it.
    let keychain: String

    private static let service = "com.hatim.ferry.host.identity"
    private static let account = "static-key"

    static func loadOrCreate() throws -> HostIdentity {
        let defaults = UserDefaults.standard
        let hostID: String
        if let id = defaults.string(forKey: "hostID") {
            hostID = id
        } else {
            hostID = UUID().uuidString.lowercased()
            defaults.set(hostID, forKey: "hostID")
        }
        for useDataProtection in [true, false] {
            switch read(dataProtection: useDataProtection) {
            case .found(let raw):
                return HostIdentity(keyPair: try NoiseKeyPair(privateKeyRaw: raw), hostID: hostID,
                                    keychain: useDataProtection ? "data protection" : "login")
            case .missing:
                let pair = NoiseKeyPair.generate()
                if write(pair.privateKeyRaw, dataProtection: useDataProtection) {
                    return HostIdentity(keyPair: pair, hostID: hostID, keychain: useDataProtection ? "data protection" : "login")
                }
            case .unavailable:
                continue
            }
        }
        throw HostError.keychain("Could not store the Mac's key in the Keychain.")
    }

    private enum ReadResult { case found(Data), missing, unavailable }

    private static func baseQuery(dataProtection: Bool) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        if dataProtection { q[kSecUseDataProtectionKeychain as String] = true }
        return q
    }

    private static func read(dataProtection: Bool) -> ReadResult {
        var q = baseQuery(dataProtection: dataProtection)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary, &out)
        switch status {
        case errSecSuccess:
            if let d = out as? Data, d.count == 32 { return .found(d) }
            return .missing
        case errSecItemNotFound:
            return .missing
        default:
            return .unavailable
        }
    }

    private static func write(_ raw: Data, dataProtection: Bool) -> Bool {
        var q = baseQuery(dataProtection: dataProtection)
        q[kSecValueData as String] = raw
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        q[kSecAttrSynchronizable as String] = false
        q[kSecAttrLabel as String] = "Ferry Host identity"
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }
}

enum HostError: Error, LocalizedError {
    case keychain(String)
    case listener(String)

    var errorDescription: String? {
        switch self {
        case .keychain(let s), .listener(let s): s
        }
    }
}
