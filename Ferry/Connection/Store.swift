import Foundation
import Security
import UIKit
import FerryKit

/// The phone's long-term key, in the Keychain, readable after first unlock so Siri and the Action button
/// work while the phone is locked (PRD PAIR-4).
enum PhoneIdentity {
    private static let service = "com.hatim.ferry.identity"
    private static let account = "static-key"

    static func loadOrCreate() -> NoiseKeyPair {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: CFTypeRef?
        if SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let raw = out as? Data,
           let pair = try? NoiseKeyPair(privateKeyRaw: raw) {
            return pair
        }
        let pair = NoiseKeyPair.generate()
        q[kSecReturnData as String] = nil
        q[kSecMatchLimit as String] = nil
        q[kSecValueData as String] = pair.privateKeyRaw
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        q[kSecAttrSynchronizable as String] = false
        SecItemAdd(q as CFDictionary, nil)
        return pair
    }
}

/// A Mac this phone paired with.
struct PairedMac: Codable, Identifiable, Equatable, Sendable {
    var hostID: String
    var name: String
    var publicKey: Data
    /// Plain addresses, as pairing and older builds saved them; kept in step with `routes` so a downgrade still works.
    var addresses: [String]
    var port: UInt16
    var permissions: Permissions
    var pairedAt: Date
    /// Saved routes with their kind and history (PRD CONN-17). Nil in files from older builds.
    var routes: [SavedRoute]? = nil
    /// The way to this Mac through the Ferry relay, while the Mac allows this phone from away (CONN-28).
    var relay: RelayRoute? = nil
    var id: String { hostID }

    /// The saved routes, built from the plain addresses when an older build saved this Mac.
    var routeBook: [SavedRoute] { routes ?? RouteBook.migrate(addresses: addresses, pairedAt: pairedAt) }

    mutating func setRoutes(_ list: [SavedRoute]) {
        routes = list
        addresses = list.map(\.address)
    }

    /// The first eight characters of the host ID, as the Bonjour TXT record carries it.
    var shortID: String { String(hostID.prefix(8)) }
}

/// Paired Macs as JSON in Application Support. Public keys and names only; nothing secret.
@MainActor
final class MacStore {
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("macs.json")
    }

    func load() -> [PairedMac] {
        (try? JSONDecoder().decode([PairedMac].self, from: Data(contentsOf: url))) ?? []
    }

    func save(_ macs: [PairedMac]) {
        if let d = try? JSONEncoder().encode(macs) { try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    }
}

/// What this phone calls itself to the Mac.
enum DeviceInfo {
    static var name: String {
        if let custom = UserDefaults.standard.string(forKey: "deviceName"), !custom.isEmpty { return custom }
        return UIDevice.current.name
    }

    static var model: String {
        var u = utsname()
        uname(&u)
        let id = withUnsafeBytes(of: &u.machine) { raw in
            String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
        return models[id] ?? (UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone")
    }

    private static let models: [String: String] = [
        "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max", "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus",
        "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max", "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max",
        "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus", "iPhone17,5": "iPhone 16e",
        "iPhone18,1": "iPhone 17 Pro", "iPhone18,2": "iPhone 17 Pro Max", "iPhone18,3": "iPhone 17", "iPhone18,4": "iPhone Air",
    ]

    static let appVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0"
}
