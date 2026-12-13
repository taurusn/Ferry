import Foundation

// Lane new-session (2026-11-21, spike S17 `docs/spikes/code-s17-new.md`): a start or resume run in a terminal Ferry
// Host owns, so Claude Code can ask its own trust question and the owner answers it on the phone (CODE-ASK-7).
// With no terminal Claude Code refuses an untrusted folder, and the home folder always, since it never keeps trust
// for it ("trusted one session at a time"); with a terminal it asks instead. Ferry recognises the question, shows
// Claude Code's own screen and passes only the owner's keys: it never answers.

/// The feature name a Mac lists in `Welcome.features` when it serves `codeStartIn`. A phone never sends that command
/// to a Mac that does not list it: an older Mac closes the channel on a command it cannot decode.
public let codeStartInFeature = "codeStartIn"

/// A new session or a resume, started in a terminal on the Mac at the phone's terminal size (CODE-NEW-2, CODE-ASK-7).
/// Exactly one of `new` and `resume` is set.
public struct CodeStartIn: Codable, Sendable, Equatable {
    public var new: CodeNewSession?
    public var resume: CodeSessionRef?
    /// The phone's terminal size, used if Claude Code asks something before it starts.
    public var size: CodeTermSize
    public init(new: CodeNewSession, size: CodeTermSize) { self.new = new; self.resume = nil; self.size = size }
    public init(resume: CodeSessionRef, size: CodeTermSize) { self.new = nil; self.resume = resume; self.size = size }
}

/// Claude Code asked before it started: the terminal is this phone's now (frames carry `terminal.id`), showing
/// Claude Code's own question for the owner to answer. How it ends comes as `HostEvent.codeStartDone`.
public struct CodeStartAsks: Codable, Sendable, Equatable {
    public var terminal: CodeTermOpened
    public var question: ClaudeStart.Question
    /// The account id (`~/.claude-personal`).
    public var account: String
    public var folder: String
    public init(terminal: CodeTermOpened, question: ClaudeStart.Question, account: String, folder: String) {
        self.terminal = terminal; self.question = question; self.account = account; self.folder = folder
    }
}

/// How a start that asked ended: the session it started, or the Mac's sentence for why nothing started.
public struct CodeStartDone: Codable, Sendable, Equatable {
    public var terminalID: UInt32
    public var started: CodeStarted?
    public var message: String?
    public init(terminalID: UInt32, started: CodeStarted?, message: String?) {
        self.terminalID = terminalID; self.started = started; self.message = message
    }
}
