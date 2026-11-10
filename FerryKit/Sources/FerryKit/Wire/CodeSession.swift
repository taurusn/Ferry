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

    public init(id: String, kind: Kind, text: String, tool: String? = nil, detail: String? = nil, result: String? = nil,
                isError: Bool = false, parent: String? = nil, truncated: Bool = false, time: Date) {
        self.id = id; self.kind = kind; self.text = text; self.tool = tool; self.detail = detail; self.result = result
        self.isError = isError; self.parent = parent; self.truncated = truncated; self.time = time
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
}

public struct CodeSay: Codable, Sendable, Equatable {
    public var session: CodeSessionRef
    public var text: String
    public init(session: CodeSessionRef, text: String) { self.session = session; self.text = text }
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
    public init(path: String, account: String, lastUsed: Date, trusted: Bool? = nil) {
        self.path = path; self.account = account; self.lastUsed = lastUsed; self.trusted = trusted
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
