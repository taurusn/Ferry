import Foundation
import CryptoKit
import Synchronization
import FerryKit

/// Every Claude Code action a phone takes (PRD-code CODE-HOST-4, beside the parent PRD's PAIR-7 connection history):
/// answers, replies, starts, resumes, stops, interrupts and terminal opens, refused ones included. Kept on this Mac
/// only, for 30 days, newest 2,000 at most. Inputs are kept as digests, never their text.
final class CodeHistory: Sendable {
    enum Kind: String, Codable, Sendable {
        case answer, reply, start, resume, stop, interrupt, terminal, bring, control, watch
    }

    struct Entry: Codable, Sendable, Identifiable, Equatable {
        var id: UUID
        var at: Date
        var phoneID: String
        var phoneName: String
        var kind: Kind
        /// The account's name ("HUMAIN"), or its folder when the account is unknown.
        var account: String
        var sessionID: String?
        /// The session's title as the list had it, when known.
        var title: String?
        var tool: String?
        /// The first 12 hex characters of SHA-256 of the input: the tool input for answers (the ask's digest), the
        /// text for replies and starts.
        var digest: String?
        /// What happened, in the pill's words: "allowed git push", "reply delivered", "started in Auto".
        var decision: String
        /// False when the Mac refused or the action failed; `note` then says why.
        var ok: Bool
        var note: String?
    }

    private let state: Mutex<[Entry]>
    private let url: URL
    private let writeQueue = DispatchQueue(label: "ferry.host.code-history.write")
    private static let keepDays: Double = 30
    private static let keepCount = 2000

    init(directory: URL) {
        url = directory.appendingPathComponent("code-history.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let loaded = (try? decoder.decode([Entry].self, from: Data(contentsOf: url))) ?? []
        let cutoff = Date().addingTimeInterval(-Self.keepDays * 86_400)
        state = Mutex(Array(loaded.filter { $0.at > cutoff }.suffix(Self.keepCount)))
    }

    /// Newest first.
    var entries: [Entry] { state.withLock { $0 }.reversed() }

    func add(_ e: Entry) {
        let url = url, writeQueue = writeQueue
        state.withLock { list in
            list.append(e)
            let cutoff = Date().addingTimeInterval(-Self.keepDays * 86_400)
            if let first = list.first, first.at <= cutoff { list.removeAll { $0.at <= cutoff } }
            if list.count > Self.keepCount { list.removeFirst(list.count - Self.keepCount) }
            let snapshot = list
            writeQueue.async {
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                guard let data = try? encoder.encode(snapshot) else { return }
                try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? data.write(to: url, options: .atomic)
            }
        }
        HostLog.write("code history \(e.kind.rawValue) \(e.phoneName) \(e.account) \(e.sessionID?.prefix(8) ?? "-") ok=\(e.ok) \(e.decision)")
    }

    static func digest(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined().prefix(12).description
    }
}
