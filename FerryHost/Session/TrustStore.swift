import Foundation
import CryptoKit
import Synchronization
import FerryKit

/// A phone the owner allowed at this Mac.
struct PairedPhone: Codable, Sendable, Equatable, Identifiable {
    var publicKey: Data
    var name: String
    var model: String
    var permissions: Permissions
    var pairedAt: Date
    var lastSeen: Date?
    var blocked: Bool
    /// Where Ferry Host may push to this phone through Apple (PRD-code CODE-NOTE-2); nil until it registers.
    var push: PhonePush? = nil
    /// The phone's Live Activity push token while one runs (PRD-code CODE-PROG-12).
    var activity: PhoneActivity? = nil

    var id: String { PairedPhone.id(for: publicKey) }

    /// A short, stable fingerprint of a phone key.
    static func id(for key: Data) -> String {
        SHA256.hash(data: key).prefix(8).map { String(format: "%02x", $0) }.joined()
    }
}

/// Paired and blocked phones, saved as JSON in Application Support. Public keys are not secret.
final class TrustStore: Sendable {
    private let state: Mutex<[String: PairedPhone]>
    private let url: URL
    private let writeQueue = DispatchQueue(label: "ferry.host.trust.write")

    init(directory: URL) {
        url = directory.appendingPathComponent("phones.json")
        var loaded: [String: PairedPhone] = [:]
        if let data = try? Data(contentsOf: url), let list = try? JSONDecoder().decode([PairedPhone].self, from: data) {
            for p in list { loaded[p.id] = p }
        }
        state = Mutex(loaded)
    }

    var all: [PairedPhone] {
        state.withLock { Array($0.values) }.sorted { $0.pairedAt < $1.pairedAt }
    }

    func phone(forKey key: Data) -> PairedPhone? {
        state.withLock { $0[PairedPhone.id(for: key)] }
    }

    /// May this key open control, video or bulk channels?
    func isTrusted(_ key: Data) -> Bool {
        guard let p = phone(forKey: key) else { return false }
        return !p.blocked
    }

    func isBlocked(_ key: Data) -> Bool { phone(forKey: key)?.blocked ?? false }

    func add(_ phone: PairedPhone) { mutate { $0[phone.id] = phone } }

    func update(id: String, _ change: @Sendable (inout PairedPhone) -> Void) {
        mutate { phones in
            if var p = phones[id] {
                change(&p)
                phones[id] = p
            }
        }
    }

    func forget(id: String) { mutate { $0[id] = nil } }

    /// Mutation, snapshot and the queued write happen under one lock, so writes reach disk in mutation order and an
    /// older snapshot can never overwrite a newer one (a revoked permission stays revoked after a restart).
    private func mutate(_ body: (inout [String: PairedPhone]) -> Void) {
        let url = url, writeQueue = writeQueue
        state.withLock { phones in
            body(&phones)
            let snapshot = Array(phones.values)
            writeQueue.async {
                guard let data = try? JSONEncoder().encode(snapshot) else { return }
                try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}

/// Connection history (PRD PAIR-7), kept for 30 days.
final class History: Sendable {
    struct Entry: Codable, Sendable, Identifiable, Equatable {
        var id: UUID
        var phoneID: String
        var phoneName: String
        var start: Date
        var end: Date?
        var used: Permissions
        /// Siri or the Action button: its own row, never folded with a session's (Codex verification).
        var oneShot: Bool?
    }

    private let state: Mutex<[Entry]>
    private let url: URL
    private let writeQueue = DispatchQueue(label: "ferry.host.history.write")

    init(directory: URL) {
        url = directory.appendingPathComponent("history.json")
        let loaded = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: url))) ?? []
        let cutoff = Date().addingTimeInterval(-30 * 86_400)
        state = Mutex(loaded.filter { $0.start > cutoff })
    }

    var entries: [Entry] { state.withLock { $0 }.sorted { $0.start > $1.start } }

    /// A new row, or the phone's last row again when it ended under a minute ago, so a reconnect is not a new
    /// connection in the history (CONN-23).
    func begin(phoneID: String, phoneName: String, oneShot: Bool = false) -> UUID {
        var id = UUID()
        mutate { list in
            let now = Date()
            if !oneShot, let i = list.lastIndex(where: { $0.phoneID == phoneID && $0.oneShot != true }), let end = list[i].end,
               now.timeIntervalSince(end) < 60 {
                list[i].end = nil
                id = list[i].id
            } else {
                list.append(Entry(id: id, phoneID: phoneID, phoneName: phoneName, start: now, end: nil, used: [], oneShot: oneShot ? true : nil))
            }
        }
        return id
    }

    func used(_ p: Permissions, in id: UUID) {
        let already = state.withLock { list in list.first(where: { $0.id == id })?.used.isSuperset(of: p) ?? true }
        if already { return }
        mutate { list in
            if let i = list.firstIndex(where: { $0.id == id }) { list[i].used.formUnion(p) }
        }
    }

    func end(_ id: UUID) {
        mutate { list in
            if let i = list.firstIndex(where: { $0.id == id }) { list[i].end = Date() }
        }
    }

    private func mutate(_ body: (inout [Entry]) -> Void) {
        let url = url, writeQueue = writeQueue
        state.withLock { list in
            body(&list)
            let snapshot = list
            writeQueue.async {
                guard let data = try? JSONEncoder().encode(snapshot) else { return }
                try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: url, options: .atomic)
            }
        }
    }
}
