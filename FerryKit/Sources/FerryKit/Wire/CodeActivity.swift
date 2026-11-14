import Foundation

// Lane push, step 3 (PRD-code CODE-ISL-1 to 6, CODE-PROG-12, CODE-WATCH-4): the Live Activity and the Dynamic
// Island. Its content passes through Apple readable, so it carries counts unless the owner chose Words for an
// account, and never a command or a diff (CODE-ISL-6).

/// The phone's Live Activity push token, sent to a Mac that lists `codePushFeature`; nil token: the activity ended.
public struct CodeActivityRegistration: Codable, Sendable, Equatable {
    public var token: Data?
    /// The activity's own ID on the phone, so a late token for an ended activity is ignored.
    public var activityID: String
    public var sandbox: Bool
    public var topic: String

    public init(token: Data?, activityID: String, sandbox: Bool, topic: String) {
        self.token = token; self.activityID = activityID; self.sandbox = sandbox; self.topic = topic
    }
}

/// What the Live Activity shows. Encoded with Foundation's default JSON strategies on both sides, because the
/// system decodes ActivityKit pushes that way (Apple: "don't use any custom JSON encoding strategies").
public struct CodeActivityState: Codable, Sendable, Hashable {
    public enum Mark: String, Codable, Sendable, Hashable { case waiting, working, done, failed, quiet }

    public struct Row: Codable, Sendable, Hashable {
        public var mark: Mark
        /// The account's name ("HUMAIN").
        public var account: String
        /// The session's title in the clear: only in the phone's own updates, which never leave the phone. In the
        /// Mac's pushes the title travels in `sealed` instead (2026-11-11, Hatim: rows naming only the account say
        /// nothing). Nil when the account shows counts only (CODE-ISL-6).
        public var title: String?
        /// The title sealed to this phone's push key (`PushSeal`), opened by the widget on the phone: Apple carries
        /// only ciphertext.
        public var sealed: SealedText?
        /// Counts in Ferry's words: "step 4 of 8 · working 41 min", "needs you", "working 12 min".
        public var line: String
        public init(mark: Mark, account: String, title: String?, sealed: SealedText? = nil, line: String) {
            self.mark = mark; self.account = account; self.title = title; self.sealed = sealed; self.line = line
        }
    }

    /// A short text sealed with `PushSeal`: the fresh public key and the combined box.
    public struct SealedText: Codable, Sendable, Hashable {
        public var e: Data
        public var b: Data
        public init(e: Data, b: Data) { self.e = e; self.b = b }
    }

    public var waiting: Int
    public var working: Int
    /// Up to three sessions, the waiting ones first (CODE-ISL-1).
    public var rows: [Row]
    /// The oldest waiting item, in Ferry's words only ("Claude wants to remove files"), never its command.
    public var ask: String?
    /// The account of the oldest waiting item.
    public var askAccount: String?
    /// When the oldest waiting item's countdown blocks it, for the system timer text (CODE-ISL-2).
    public var blocksAt: Date?
    /// When the Mac last spoke: "Last heard 14:20" once stale (CODE-ISL-4).
    public var heard: Date

    public init(waiting: Int, working: Int, rows: [Row], ask: String? = nil, askAccount: String? = nil, blocksAt: Date? = nil, heard: Date) {
        self.waiting = waiting; self.working = working; self.rows = rows; self.ask = ask; self.askAccount = askAccount
        self.blocksAt = blocksAt; self.heard = heard
    }

    /// Something is going on: the activity is worth showing.
    public var busy: Bool { waiting > 0 || working > 0 }

    /// The activity's content from a snapshot. `words(account)` says whether that account chose Words; Off accounts
    /// are left out by the caller.
    public static func from(_ snap: CodeSnapshot, accountName: (String) -> String, words: (String) -> Bool, now: Date = Date()) -> CodeActivityState {
        let live = snap.sessions.filter { $0.state == .needsYou || $0.state == .working }
        let ordered = live.sorted { a, b in
            if (a.state == .needsYou) != (b.state == .needsYou) { return a.state == .needsYou }
            return a.since < b.since
        }
        let rows = ordered.prefix(3).map { s -> Row in
            let mark: Mark = s.state == .needsYou ? .waiting : .working
            var parts: [String] = []
            if s.state == .needsYou { parts.append("needs you") }
            if let c = s.progress?.counted { parts.append("step \(c.done) of \(c.total)") }
            if s.state == .working, let since = s.progress?.workingSince ?? Optional(s.since) {
                let mins = max(0, Int(now.timeIntervalSince(since) / 60))
                parts.append(mins < 1 ? "working" : "working \(mins) min")
            }
            return Row(mark: mark, account: accountName(s.account), title: words(s.account) ? String(s.title.prefix(60)) : nil,
                       line: parts.joined(separator: " · "))
        }
        let oldest = snap.asks.first
        return CodeActivityState(waiting: live.filter { $0.state == .needsYou }.count, working: live.filter { $0.state == .working }.count,
                                 rows: Array(rows), ask: oldest?.what, askAccount: oldest.map { accountName($0.account) },
                                 blocksAt: oldest?.blocksAt, heard: now)
    }
}
