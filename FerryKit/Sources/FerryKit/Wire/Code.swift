import Foundation

// Ferry Code (docs/PRD-code.md): the Claude Code sessions on the Mac, seen and answered from the phone.
// The Mac sends a whole snapshot whenever something changes (small: a few sessions and asks), so the phone
// never has to merge deltas, and a phone that reconnects is current after one event.

/// The feature name a Mac lists in `Welcome.features` when it serves Ferry Code. A phone sends no `code` command
/// to a Mac that does not list it, because an older Mac would close the channel on a command it cannot decode.
public let codeFeature = "code"
/// The Mac can take a background session off Claude Code's list (`codeRemove`, 2026-11-11).
public let codeRemoveFeature = "codeRemove"

/// One Claude Code account on the Mac: a config folder and the launch the owner uses (CODE-SET-1).
public struct CodeAccount: Codable, Sendable, Equatable, Identifiable, Hashable {
    /// The config folder with `~` for the home folder, such as `~/.claude-humain`. Stable; sessions are keyed by it.
    public var id: String
    /// What the owner calls it: Personal, HUMAIN, Default.
    public var name: String
    /// The plan as Claude Code records it, in words: "Claude Max", "Claude Team".
    public var plan: String?
    /// Starting and resuming are offered only for accounts the owner added (the plain `~/.claude` is read and answer only).
    public var canStart: Bool
    /// The owner lets session titles show on this phone's Lock Screen for this account (Ferry Host, Settings, Claude
    /// Code, Lock screen: Titles). Nil from a Mac before 2026-11-11: counts only.
    public var lockTitles: Bool?

    public init(id: String, name: String, plan: String? = nil, canStart: Bool, lockTitles: Bool? = nil) {
        self.id = id; self.name = name; self.plan = plan; self.canStart = canStart; self.lockTitles = lockTitles
    }
}

/// Where Ferry's hooks stand on this Mac (CODE-HOST-2).
public enum CodeHookState: String, Codable, Sendable {
    /// Ferry's entries are in the settings file and the helper is in place.
    case connected
    case notConnected
    /// A policy lets only managed hooks run (`allowManagedHooksOnly`).
    case blockedByPolicy
    /// The installed Claude Code is older than Ferry supports.
    case tooOld
    /// No `claude` found in the owner's login shell.
    case noClaude
    /// The entries are there but the helper at the stable path is missing or does not run.
    case helperMissing
}

public struct CodeStatus: Codable, Sendable, Equatable {
    public var hooks: CodeHookState
    public var claudeVersion: String?
    public var accounts: [CodeAccount]
    /// One sentence for the phone when something needs the owner at the Mac, else nil.
    public var message: String?

    public init(hooks: CodeHookState, claudeVersion: String? = nil, accounts: [CodeAccount] = [], message: String? = nil) {
        self.hooks = hooks; self.claudeVersion = claudeVersion; self.accounts = accounts; self.message = message
    }
}

/// A session's state, by shape on the phone (CODE-LIST-3).
public enum CodeSessionState: String, Codable, Sendable, CaseIterable {
    case needsYou, working, done, idle, failed, stopped
}

/// One live or recently ended Claude Code session (CODE-LIST-2).
public struct CodeSessionInfo: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: String, Codable, Sendable { case interactive, background }

    /// The account folder and the session ID: `~/.claude-humain/6cb90cb2-...`.
    public var id: String { "\(account)/\(sessionID)" }
    public var account: String
    public var sessionID: String
    /// The transcript's `ai-title`, else the session name, else its first prompt.
    public var title: String
    /// The working folder, full path.
    public var folder: String
    public var branch: String?
    public var kind: Kind
    /// "iTerm", "Terminal", "Background": where it runs, for the row.
    public var place: String
    public var state: CodeSessionState
    /// What a waiting session waits for, in Claude Code's words ("permission prompt", "input needed").
    public var waitingFor: String?
    /// The latest step or outcome in plain words: "Editing PRD.md", "Turn finished · at its prompt".
    public var latest: String?
    /// When the session entered its current state, for "waiting 2 m".
    public var since: Date
    /// The permission mode the transcript last recorded: default, auto, acceptEdits, plan, bypassPermissions.
    public var permissionMode: String?
    public var model: String?
    /// Where the work is (CODE-PROG-1 to 6) and the watchdog's word on it (CODE-WATCH-1 to 9); nil from older Macs.
    public var progress: CodeProgress?
    /// True only for a loaded, addressable Codex thread. Missing or false is read-only.
    public var codexCanReply: Bool?

    public init(account: String, sessionID: String, title: String, folder: String, branch: String?, kind: Kind, place: String,
                state: CodeSessionState, waitingFor: String? = nil, latest: String? = nil, since: Date,
                permissionMode: String? = nil, model: String? = nil, progress: CodeProgress? = nil) {
        self.account = account; self.sessionID = sessionID; self.title = title; self.folder = folder; self.branch = branch
        self.kind = kind; self.place = place; self.state = state; self.waitingFor = waitingFor; self.latest = latest
        self.since = since; self.permissionMode = permissionMode; self.model = model; self.progress = progress
    }
}

public enum CodeAskKind: String, Codable, Sendable {
    /// A tool wants to run (CODE-ASK-1).
    case permission
    /// AskUserQuestion (CODE-ASK-4).
    case question
    /// ExitPlanMode (CODE-ASK-5).
    case plan
}

/// One line of a diff for Edit and Write cards. No red or green on the phone: a gutter mark and the ground.
public struct CodeDiffLine: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case removed, added, context }
    public var kind: Kind
    public var text: String
    public init(_ kind: Kind, _ text: String) { self.kind = kind; self.text = text }
}

/// What will run, exactly (principle 3).
public struct CodeInput: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable {
        /// A shell command, in full.
        case command
        /// An edit or a new file, as lines.
        case diff
        case url
        /// Anything else: the tool's arguments as indented JSON.
        case text
    }
    public var kind: Kind
    /// The command, the URL, or the arguments; for a diff, a one-line summary ("+12 −3").
    public var text: String
    public var path: String?
    public var lines: [CodeDiffLine]?
    /// True when the Mac cut the input to fit the wire; the card then says so and offers no Allow.
    public var truncated: Bool

    public init(kind: Kind, text: String, path: String? = nil, lines: [CodeDiffLine]? = nil, truncated: Bool = false) {
        self.kind = kind; self.text = text; self.path = path; self.lines = lines; self.truncated = truncated
    }
}

/// One AskUserQuestion question, as Claude asked it.
public struct CodeQuestion: Codable, Sendable, Equatable {
    public struct Option: Codable, Sendable, Equatable {
        public var label: String
        public var description: String?
        public init(label: String, description: String? = nil) { self.label = label; self.description = description }
    }
    public var question: String
    public var header: String?
    public var options: [Option]
    public var multiSelect: Bool

    public init(question: String, header: String?, options: [Option], multiSelect: Bool) {
        self.question = question; self.header = header; self.options = options; self.multiSelect = multiSelect
    }
}

/// Something a session waits on, held by Ferry Host until someone answers (CODE-ASK-1 to 5).
public struct CodeAsk: Codable, Sendable, Equatable, Identifiable {
    /// Made by the Mac for this hold; an answer must name it.
    public var id: String
    /// SHA-256 of the tool input, hex; an answer must name it too, so it can never apply to another call (section 9).
    public var digest: String
    public var account: String
    public var sessionID: String
    public var sessionTitle: String
    public var folder: String
    public var branch: String?
    public var place: String
    public var kind: CodeAskKind
    public var tool: String
    /// The eyebrow in Ferry's words: "Claude wants to run a command", "Claude wants to remove files".
    public var what: String
    /// Claude's own one-line description, when the tool carries one.
    public var summary: String?
    public var input: CodeInput?
    /// Ferry's own reason this still asks, named from the command ("Removes the working folder"); the hook carries
    /// neither Claude Code's reason nor its deadline (spike S7).
    public var danger: String?
    /// When the terminal will block it if nobody answers, counted from the hook's arrival: shown as "about".
    public var blocksAt: Date?
    /// What Allow always would allow, when Claude Code offers a rule for it; nil means no Allow always.
    public var allowAlways: String?
    /// Switch to auto mode is offered only in Manual or Accept edits sessions (review r1 F10).
    public var canSwitchToAuto: Bool
    /// Set when the phone cannot answer this one ("Answer this one at the Mac") and why.
    public var answerAtMac: String?
    public var questions: [CodeQuestion]
    /// The plan's Markdown.
    public var plan: String?
    /// Modes a plan approval may continue in, in Claude Code's names, the session's own first.
    public var planModes: [String]
    public var permissionMode: String?
    /// "Also waiting in iTerm": where else the same prompt is open.
    public var alsoWaitingIn: String?
    public var arrivedAt: Date

    public init(id: String, digest: String, account: String, sessionID: String, sessionTitle: String, folder: String,
                branch: String?, place: String, kind: CodeAskKind, tool: String, what: String, summary: String? = nil,
                input: CodeInput? = nil, danger: String? = nil, blocksAt: Date? = nil, allowAlways: String? = nil,
                canSwitchToAuto: Bool = false, answerAtMac: String? = nil, questions: [CodeQuestion] = [], plan: String? = nil,
                planModes: [String] = [], permissionMode: String? = nil, alsoWaitingIn: String? = nil, arrivedAt: Date) {
        self.id = id; self.digest = digest; self.account = account; self.sessionID = sessionID; self.sessionTitle = sessionTitle
        self.folder = folder; self.branch = branch; self.place = place; self.kind = kind; self.tool = tool; self.what = what
        self.summary = summary; self.input = input; self.danger = danger; self.blocksAt = blocksAt; self.allowAlways = allowAlways
        self.canSwitchToAuto = canSwitchToAuto; self.answerAtMac = answerAtMac; self.questions = questions; self.plan = plan
        self.planModes = planModes; self.permissionMode = permissionMode; self.alsoWaitingIn = alsoWaitingIn; self.arrivedAt = arrivedAt
    }
}

/// Why an ask left the phone without this phone answering it (CODE-ASK-2, 3).
public struct CodeWithdrawal: Codable, Sendable, Equatable {
    public enum Reason: String, Codable, Sendable {
        /// Someone answered in the terminal first.
        case answeredOnMac
        /// Another paired phone answered first.
        case answeredByPhone
        /// This phone's own answer reached Claude Code.
        case answeredHere
        /// The terminal's two-minute countdown ran out and Claude Code blocked it (spike S7).
        case countdownBlocked
        /// The session ended or moved on.
        case sessionEnded
        /// Ferry held it 10 minutes and let go; the terminal still asks ("Still waiting at the Mac").
        case heldTooLong
        /// The grant was turned off at the Mac.
        case revoked
    }
    public enum Outcome: String, Codable, Sendable { case allowed, denied, unknown }

    public var askID: String
    public var reason: Reason
    /// Named only once the transcript shows it (review r1 F7).
    public var outcome: Outcome
    /// The phone that answered, for `answeredByPhone`.
    public var by: String?
    public var at: Date

    public init(askID: String, reason: Reason, outcome: Outcome = .unknown, by: String? = nil, at: Date) {
        self.askID = askID; self.reason = reason; self.outcome = outcome; self.by = by; self.at = at
    }
}

/// Everything the phone shows in Code, in one event (`HostEvent.code`).
public struct CodeSnapshot: Codable, Sendable, Equatable {
    public var status: CodeStatus
    public var sessions: [CodeSessionInfo]
    /// Open asks, oldest first.
    public var asks: [CodeAsk]
    /// Asks that left in the last minute, newest first, so an open card can say what happened to it.
    public var withdrawn: [CodeWithdrawal]
    /// Added per connection only. Never included in push notifications or shared snapshots.
    public var replies: [CodeReply]?
    public var at: Date

    public init(status: CodeStatus, sessions: [CodeSessionInfo] = [], asks: [CodeAsk] = [], withdrawn: [CodeWithdrawal] = [], at: Date) {
        self.status = status; self.sessions = sessions; self.asks = asks; self.withdrawn = withdrawn; self.at = at
    }
}

/// The phone's answer to an ask.
public struct CodeAnswer: Codable, Sendable, Equatable {
    public var askID: String
    public var digest: String
    public var decision: CodeDecision

    public init(askID: String, digest: String, decision: CodeDecision) {
        self.askID = askID; self.digest = digest; self.decision = decision
    }
}

public enum CodeDecision: Codable, Sendable, Equatable {
    case allowOnce
    /// Allow and add the rule Claude Code suggested (Steer).
    case allowAlways
    /// Allow and switch the session to auto mode (Steer).
    case allowAndAuto
    /// Deny, optionally telling Claude why or what to do instead (a note needs Steer).
    case deny(note: String?)
    /// AskUserQuestion: question text to the chosen label, labels joined by ", " for multi-select. A value that
    /// is not one of the offered labels is the phone's own words (Other) and needs Steer.
    case answers([String: String])
    /// ExitPlanMode: approve as is (`mode` nil) or continue in another mode (Steer).
    case approvePlan(mode: String?)
    /// ExitPlanMode: send it back with a note (Steer).
    case keepPlanning(note: String)

    /// The answer's kind for logs, without its words: a note, an Other answer or a plan note never reaches a log
    /// (review rest R4).
    public var logWord: String {
        switch self {
        case .allowOnce: "allowOnce"
        case .allowAlways: "allowAlways"
        case .allowAndAuto: "allowAndAuto"
        case .deny(let note): (note ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "deny" : "denyWithNote"
        case .answers(let map): "answers(\(map.count))"
        case .approvePlan(let mode): "approvePlan(\(mode ?? "as is"))"
        case .keepPlanning: "keepPlanning"
        }
    }

    /// Whether this answer puts the phone's own words or settings into the session (CODE-SET-5).
    public func needsSteer(offered questions: [CodeQuestion] = []) -> Bool {
        switch self {
        case .allowOnce: return false
        case .allowAlways, .allowAndAuto, .keepPlanning: return true
        case .deny(let note): return !(note ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .approvePlan(let mode): return mode != nil
        case .answers(let map):
            for (q, value) in map {
                guard let question = questions.first(where: { $0.question == q }) else { return true }
                let labels = Set(question.options.map(\.label))
                let picked = question.multiSelect ? value.components(separatedBy: ", ") : [value]
                if picked.contains(where: { !labels.contains($0) }) { return true }
            }
            return false
        }
    }
}
