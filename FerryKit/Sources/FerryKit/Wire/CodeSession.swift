import Foundation

// Ferry Code milestone C2 (PRD-code 6.4 to 6.6): following a session, replying, interrupting, stopping, starting
// and resuming. Sessions are named by account and session ID, as in `CodeSessionInfo`.

/// A session, by the account folder (`CodeAccount.id`) and its full session ID.
public struct CodeSessionRef: Codable, Sendable, Equatable, Hashable {
    public var account: String
    public var sessionID: String
    public init(account: String, sessionID: String) { self.account = account; self.sessionID = sessionID }
}

/// One line of a conversation as the phone shows it (CODE-READ-1). Thinking is never sent.
public struct CodeEntry: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable {
        /// The owner's prompt (typed, sent from Ferry, or queued).
        case prompt
        /// Claude's words, Markdown.
        case reply
        /// One tool call with its result: "Edited docs/PRD.md +12 −3", "Ran make test".
        case tool
        /// A quiet line from Claude Code or Ferry: interrupted, compacted, a blocked call, a countdown that ran out.
        case note
    }
    /// The transcript entry's own id (the tool call's id for tools), stable across reads.
    public var id: String
    public var kind: Kind
    /// Prompt or reply text, or the tool's one line.
    public var text: String
    public var tool: String?
    /// For a tool: its input in full where short (the command, the path), else cut with `truncated`.
    public var detail: String?
    /// For a tool: the start of its result.
    public var result: String?
    public var isError: Bool
    /// Inside a subagent's run: the subagent's task line it folds under.
    public var parent: String?
    public var truncated: Bool
    public var time: Date
    /// For a prompt: how many pictures came with it (pasted at the Mac, or photos from the phone, spike S14).
    public var images: Int?

    public init(id: String, kind: Kind, text: String, tool: String? = nil, detail: String? = nil, result: String? = nil,
                isError: Bool = false, parent: String? = nil, truncated: Bool = false, time: Date, images: Int? = nil) {
        self.id = id; self.kind = kind; self.text = text; self.tool = tool; self.detail = detail; self.result = result
        self.isError = isError; self.parent = parent; self.truncated = truncated; self.time = time
        self.images = images == 0 ? nil : images
    }
}

/// The facts behind a session's title (CODE-READ-4).
public struct CodeSessionFacts: Codable, Sendable, Equatable {
    public var model: String?
    public var effort: String?
    public var permissionMode: String?
    public var folder: String
    public var branch: String?
    public var started: Date?
    /// The short background id (`claude attach <id>`), when the session runs in the background.
    public var backgroundID: String?
    public init(model: String? = nil, effort: String? = nil, permissionMode: String? = nil, folder: String, branch: String? = nil,
                started: Date? = nil, backgroundID: String? = nil) {
        self.model = model; self.effort = effort; self.permissionMode = permissionMode; self.folder = folder; self.branch = branch
        self.started = started; self.backgroundID = backgroundID
    }
}

/// A page of a conversation: the newest entries first time, older ones on scroll (CODE-READ-3).
public struct CodeConversation: Codable, Sendable, Equatable {
    public var session: CodeSessionRef
    /// Oldest first.
    public var entries: [CodeEntry]
    /// Older entries exist before the first one here.
    public var hasMore: Bool
    public var facts: CodeSessionFacts
    /// When the session continued under a new id (`continued-in`, spike S4): the phone switches to it.
    public var continuedIn: String?
    public init(session: CodeSessionRef, entries: [CodeEntry], hasMore: Bool, facts: CodeSessionFacts, continuedIn: String? = nil) {
        self.session = session; self.entries = entries; self.hasMore = hasMore; self.facts = facts; self.continuedIn = continuedIn
    }
}

/// New entries for a followed session (CODE-READ-2), sent as `HostEvent.codeEntries`.
public struct CodeEntriesDelta: Codable, Sendable, Equatable {
    public var session: CodeSessionRef
    /// Appended or replaced (same id: a tool line whose result arrived).
    public var entries: [CodeEntry]
    public var facts: CodeSessionFacts?
    public var continuedIn: String?
    public init(session: CodeSessionRef, entries: [CodeEntry], facts: CodeSessionFacts? = nil, continuedIn: String? = nil) {
        self.session = session; self.entries = entries; self.facts = facts; self.continuedIn = continuedIn
    }
}

/// What happened to a reply (CODE-SAY-1).
public enum CodeSayOutcome: String, Codable, Sendable {
    /// It shows in the transcript.
    case delivered
    /// Claude is asking something; the reply waits in Ferry Host's queue and goes once the dialog has closed.
    case queued
    // Lane tty (CODE-TTY-10), only for a session living in iTerm on a Mac that lists `TerminalTyping.feature`:
    /// The owner left words in Claude's prompt at the Mac; the reply waits for the box to be empty (drafts are never
    /// cut). The phone offers Wait, Cancel (`codeITerm` cancelReply) and Type at the Mac.
    case waitingDraft
    /// Someone is typing in that window at the Mac; the reply waits for 5 quiet seconds, up to 30 s.
    case waitingTyping
    /// Lane busy-fix (spike S16), only to a phone whose `CodeSay.turnWait` is true: Claude is in a turn (not asking);
    /// the reply waits in Ferry Host and goes once the turn ends. Older phones hear `.queued` instead.
    case waitingTurn
    /// The answer to an Interrupt: Claude Code had put Ferry's last reply back in its box (Esc before the answer
    /// began); Ferry took it out again, and the phone puts the words back in its composer.
    case putBack
}

/// What `codeITerm` asks of a session living in iTerm (lane tty).
public struct CodeITermAction: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case select, cancelReply }
    public var session: CodeSessionRef
    public var kind: Kind
    public init(session: CodeSessionRef, kind: Kind) { self.session = session; self.kind = kind }
}

public struct CodeSay: Codable, Sendable, Equatable {
    public var session: CodeSessionRef
    public var text: String
    /// Photos sent before this reply with `codePhoto`, by id, in order; Claude Code attaches each one (spike S14). The
    /// words may be empty when there are photos. Sent only to a Mac whose welcome lists `codePhotosFeature`.
    public var photos: [String]?
    /// The phone shows `CodeSayOutcome.waitingTurn` (lane busy-fix). Absent from older phones, which the Mac answers
    /// with `.queued` for a reply waiting on a turn, so they never meet a value they cannot read.
    public var turnWait: Bool?
    /// Set only after negotiating codeReplyFeature. The command acknowledges receipt.
    public var replyID: UUID?
    public init(session: CodeSessionRef, text: String, photos: [String]? = nil, turnWait: Bool? = nil, replyID: UUID? = nil) {
        self.replyID = replyID
        self.session = session; self.text = text; self.photos = photos?.isEmpty == true ? nil : photos; self.turnWait = turnWait
    }
}

/// The Mac takes photos into a session's reply (`codePhoto`, then `CodeSay.photos`; lane threads 2026-11-14).
public let codePhotosFeature = "codePhotos"

/// One photo for a reply, made on the phone: a JPEG, its long edge at most `maxLongEdge` points, re-encoded so no
/// location or camera metadata goes along, and small enough for one command frame. The Mac keeps it in an owner-only
/// folder outside any project and pastes its path into the session, which attaches it (spike S14).
public struct CodePhoto: Codable, Sendable, Equatable {
    /// Under the 256 KB command frame once base64 and the envelope are added.
    public static let maxBytes = 180 * 1024
    /// Claude reads images up to about 1568 pixels on the long edge without scaling them down first.
    public static let maxLongEdge = 1568
    public static let maxPerReply = 4
    public var session: CodeSessionRef
    /// A UUID the phone makes; the reply names the photo by it.
    public var id: String
    public var jpeg: Data
    public init(session: CodeSessionRef, id: String, jpeg: Data) { self.session = session; self.id = id; self.jpeg = jpeg }

    /// Whether this photo's command fits one frame as the wire writes it. JSON escapes every "/" of the base64, so the
    /// size depends on the bytes; the phone makes a photo smaller until this holds (an oversized frame is a trap).
    public var fitsOneFrame: Bool {
        guard jpeg.count <= Self.maxBytes,
              let d = try? WireJSON.encode(CommandEnvelope(id: UInt32.max, command: .codePhoto(self))) else { return false }
        return d.count <= FrameType.command.maxPayload - 1024
    }

    /// The checks both sides make: a UUID, JPEG bytes, inside the size cap.
    public static func validID(_ id: String) -> Bool { UUID(uuidString: id) != nil && id.count == 36 }
    public static func looksLikeJPEG(_ d: Data) -> Bool { d.count > 3 && d.prefix(3).elementsEqual([0xFF, 0xD8, 0xFF]) }

    /// How long Ferry Host keeps a photo once a reply pasted it (Claude can still copy it by its path), one no reply
    /// used, and a half-written file (CODE-SAY-6).
    public static let keepPasted: TimeInterval = 7 * 24 * 3600
    public static let keepUnsent: TimeInterval = 3600
    public static let keepPartial: TimeInterval = 600

    /// How long a file named `name` in Ferry Host's photo folder may stay, given the ids replies have pasted (lower
    /// case); the sweep removes it once older (review F5, F24).
    public static func keepLimit(_ name: String, pasted: Set<String>) -> TimeInterval {
        if name.hasSuffix(".partial") { return keepPartial }
        let id = name.hasSuffix(".jpg") ? String(name.dropLast(4)) : ""
        return pasted.contains(id) ? keepPasted : keepUnsent
    }
}

/// How careful a new session is (CODE-NEW-1).
public enum CodeCare: String, Codable, Sendable, CaseIterable {
    /// The account's own launch on this Mac: permissions skipped.
    case skip
    case auto
    /// Manual: asks before tools.
    case askFirst
    case planFirst
}

public struct CodeNewSession: Codable, Sendable, Equatable {
    public var account: String
    public var folder: String
    public var prompt: String
    public var name: String?
    /// A model alias or id from the account's list; nil is the account's default.
    public var model: String?
    public var care: CodeCare
    public init(account: String, folder: String, prompt: String, name: String? = nil, model: String? = nil, care: CodeCare) {
        self.account = account; self.folder = folder; self.prompt = prompt; self.name = name; self.model = model; self.care = care
    }
}

/// A folder an account has worked in, for the folder picker (CODE-NEW-5).
public struct CodeFolder: Codable, Sendable, Equatable, Identifiable {
    public var path: String
    public var id: String { path }
    /// The account that last ran a session here.
    public var account: String
    public var lastUsed: Date
    /// Whether that account trusts it (a `--bg` start in an untrusted folder exits, CODE-ASK-7).
    public var trusted: Bool?
    /// Every account on the Mac that trusts it (ids); nil from a Mac before lane new-session. The home folder is never
    /// in it: Claude Code keeps no trust for it (spike S17).
    public var trustedBy: [String]?
    public init(path: String, account: String, lastUsed: Date, trusted: Bool? = nil, trustedBy: [String]? = nil) {
        self.path = path; self.account = account; self.lastUsed = lastUsed; self.trusted = trusted; self.trustedBy = trustedBy
    }
}

/// A past session of an account, for Resume (CODE-NEW-6).
public struct CodePastSession: Codable, Sendable, Equatable, Identifiable {
    public var session: CodeSessionRef
    public var id: String { "\(session.account)/\(session.sessionID)" }
    public var title: String
    public var folder: String
    public var lastPrompt: String?
    public var lastActive: Date
    /// Still running: Resume opens it instead of starting a copy.
    public var running: Bool
    public init(session: CodeSessionRef, title: String, folder: String, lastPrompt: String?, lastActive: Date, running: Bool) {
        self.session = session; self.title = title; self.folder = folder; self.lastPrompt = lastPrompt
        self.lastActive = lastActive; self.running = running
    }
}

/// A session Ferry started or resumed (CODE-NEW-2, 6).
public struct CodeStarted: Codable, Sendable, Equatable {
    public var session: CodeSessionRef
    /// The short background id.
    public var backgroundID: String?
    /// The permission mode the transcript reports once it starts (CODE-SET-8), when known.
    public var permissionMode: String?
    public init(session: CodeSessionRef, backgroundID: String?, permissionMode: String? = nil) {
        self.session = session; self.backgroundID = backgroundID; self.permissionMode = permissionMode
    }
}
