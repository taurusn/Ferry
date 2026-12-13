import Foundation

/// When a Claude Code session is in a turn (lane busy-fix, spike S16 `docs/spikes/code-s16-busy.md`, Claude Code
/// 2.1.325). Pure rules over the list's row, the session's own status file and transcript lines, kept here so they
/// have tests; Ferry Host reads the files.
///
/// What S16 measured: `claude agents --json` reports a session `busy` while a turn runs **and** while background shells
/// run between turns (Claude Code's session file says `shell` then), and while a background subagent runs after the
/// turn's Stop (the file stays `busy`). An idle teammate keeps nothing busy. A question or permission dialog reads
/// `waiting` in both, whatever runs in the background. An interrupt fires no Stop hook; the file turns `idle` (or
/// `shell`) at once. Every turn end leaves a mark in the transcript, and every turn start writes a line before the file
/// turns `busy` (30 to 40 ms ahead).
///
/// So Claude is in a turn only when the session file says `busy` (the list, without the file) and the transcript's
/// newest turn mark is not an end; `shell` and `idle` are at rest; `waiting` from either is asking. Background work
/// never holds a reply (Hatim, 2026-11-16: "saying the session is busy while you were not busy why").
public enum CodeTurn {
    /// What the transcript says about the newest turn.
    public enum Mark: String, Equatable, Sendable {
        /// A turn has started or is working: a prompt, a dequeued message, a scheduled task, a tool call or result.
        case running
        /// The newest turn ended: Claude's last answer, the Stop hooks' summary, the turn's duration, an interrupt,
        /// an API failure, or a local command's output.
        case ended
    }

    /// The live state Ferry acts on: the reply gate (gate 0 and 5), the list row, the header, the watchdog.
    public enum Live: String, Equatable, Sendable {
        /// At its prompt, maybe with background work running.
        case rest
        /// In a turn.
        case turn
        /// A dialog: a question, a plan, a permission.
        case asking
    }

    private static let interruptMark = "[Request interrupted by user"

    /// What one transcript line (a decoded JSON object) does to the turn.
    enum Line: Equatable { case start, work, end }

    static func classify(_ obj: [String: Any]) -> Line? {
        // A subagent's own lines (older Claude Code kept them in the main transcript) are not the session's turn.
        if obj["isSidechain"] as? Bool == true { return nil }
        switch obj["type"] as? String {
        case "assistant":
            guard let msg = obj["message"] as? [String: Any] else { return nil }
            // An API failure or "No response requested." is Claude Code's own synthetic answer: the turn is over.
            if obj["isApiErrorMessage"] as? Bool == true || msg["model"] as? String == "<synthetic>" { return .end }
            return msg["stop_reason"] as? String == "end_turn" ? .end : .work
        case "user":
            if obj["isMeta"] as? Bool == true { return nil }
            guard let msg = obj["message"] as? [String: Any] else { return nil }
            if let s = msg["content"] as? String {
                if s.hasPrefix(interruptMark) { return .end }
                // A local command's output: it ran at the prompt, with no turn.
                if s.hasPrefix("<local-command-stdout>") || s.hasPrefix("<local-command-stderr>") { return .end }
                if s.hasPrefix("<local-command-caveat>") { return nil }
                return .start
            }
            guard let blocks = msg["content"] as? [[String: Any]] else { return nil }
            if blocks.contains(where: { $0["type"] as? String == "tool_result" }) { return .work }
            if blocks.contains(where: { ($0["text"] as? String)?.hasPrefix(interruptMark) == true }) { return .end }
            return blocks.isEmpty ? nil : .start
        case "system":
            switch obj["subtype"] as? String {
            case "stop_hook_summary", "turn_duration": return .end
            case "scheduled_task_fire": return .start
            default: return nil
            }
        case "queue-operation":
            // A queued message (a task notice, a teammate's or a subagent's message) taken in starts a turn.
            return obj["operation"] as? String == "dequeue" ? .start : nil
        default:
            return nil
        }
    }

    /// The turn mark one transcript line carries, or nil for a line that says nothing about turns (meta lines,
    /// attachments, titles, an away summary, a message only enqueued).
    public static func mark(_ obj: [String: Any]) -> Mark? {
        classify(obj).map { $0 == .end ? .ended : .running }
    }

    /// Follows a transcript, oldest line first: the newest turn mark, and the tool call Claude is on.
    public struct Scan: Sendable, Equatable {
        public private(set) var mark: Mark?
        /// The newest tool call that is still Claude's step: set by a tool call; cleared when a new turn starts, and
        /// when that call was refused or the turn interrupted (Hatim, 2026-11-16: the refused "List menu bar icons…"
        /// kept spinning under "Interrupted"). A call that finished, or failed on its own, stays the latest step.
        public private(set) var stepID: String?

        public init() {}

        public mutating func feed(_ obj: [String: Any]) {
            guard let line = CodeTurn.classify(obj) else { return }
            mark = line == .end ? .ended : .running
            switch line {
            case .start:
                stepID = nil
            case .end:
                if obj["type"] as? String == "user" { stepID = nil }   // an interrupt (or a local command)
            case .work:
                let msg = obj["message"] as? [String: Any]
                let blocks = msg?["content"] as? [[String: Any]] ?? []
                if obj["type"] as? String == "assistant" {
                    for b in blocks where b["type"] as? String == "tool_use" { stepID = b["id"] as? String ?? stepID }
                } else if let id = stepID,
                          blocks.contains(where: { $0["type"] as? String == "tool_result" && $0["tool_use_id"] as? String == id && CodeTurn.refused($0, obj) }) {
                    stepID = nil
                }
            }
        }
    }

    /// A tool result that says the owner refused the call (Esc on its permission prompt, or No).
    static func refused(_ block: [String: Any], _ obj: [String: Any]) -> Bool {
        guard block["is_error"] as? Bool == true else { return false }
        if (obj["toolUseResult"] as? String)?.hasPrefix("User rejected") == true { return true }
        let text: String
        if let s = block["content"] as? String { text = s }
        else { text = (block["content"] as? [[String: Any]] ?? []).compactMap { $0["text"] as? String }.joined(separator: " ") }
        return text.hasPrefix("The user doesn't want to proceed with this tool use")
    }

    /// The newest turn mark in `lines`, read oldest first; nil when no line says anything about turns.
    public static func newest<S: Sequence>(_ lines: S) -> Mark? where S.Element == [String: Any] {
        var s = Scan()
        for l in lines { s.feed(l) }
        return s.mark
    }

    /// The live state from what Claude Code says.
    /// - status: the list row's `status` (`idle`, `busy`, `waiting`); nil on a background row without one.
    /// - state: a background row's `state` (`working`, `blocked`, `idle`, `done`, `failed`, `stopped`).
    /// - file: the session's own status file (`<config>/sessions/<pid>.json`, same session id), when read: `idle`,
    ///   `busy`, `shell` or `waiting`. Read after the list, so it is the fresher of the two.
    /// - transcript: the newest turn mark.
    public static func live(status: String?, state: String?, file: String?, transcript: Mark?) -> Live {
        if status == "waiting" || file == "waiting" || (status == nil && state == "blocked") { return .asking }
        let word = file ?? status ?? (state == "working" ? "busy" : nil)
        switch word {
        case nil, "idle", "shell": return .rest
        // `busy`, or a word Claude Code may add later: a turn, unless the transcript shows the turn has ended (a
        // background subagent running after the turn's Stop keeps the file at `busy`, S16 phase c2).
        default: return transcript == .ended ? .rest : .turn
        }
    }
}

// MARK: Busy-fix review P1s (lane new-session, `docs/reviews/busy-fix-review.md` findings 1 and 2)

extension CodeTurn {
    /// A turn mark with the time of the line that carried it.
    public struct Stamped: Equatable, Sendable {
        public var mark: Mark
        public var at: Date?
        public init(mark: Mark, at: Date?) { self.mark = mark; self.at = at }
    }

    /// How long the session file may lag a turn's first transcript line (S16 measured 30 to 40 ms).
    public static let fileLag: TimeInterval = 2

    /// `live`, plus the turn-start window (review finding 1): a turn writes its first transcript line before the
    /// session file turns `busy`, so while the file still says `shell` or `idle`, a running mark newer than the file's
    /// last change and under `fileLag` old means a turn has begun. Without both times this is `live` as before.
    public static func live(status: String?, state: String?, file: String?, transcript: Mark?,
                            fileUpdatedAt: Date?, markAt: Date?, now: Date) -> Live {
        let base = live(status: status, state: state, file: file, transcript: transcript)
        guard base == .rest, file == "shell" || file == "idle", transcript == .running,
              let fileUpdatedAt, let markAt, markAt > fileUpdatedAt, now.timeIntervalSince(markAt) < fileLag else { return base }
        return .turn
    }

    /// The newest turn mark in a transcript, read from its end: the last 128 KB first, then the last 2 MB; newest line
    /// first, the first line that says anything decides; a window's cut first line is never read. `read(from)` returns
    /// the file's bytes from that offset to its end.
    public static func newestMark(size: UInt64, read: (UInt64) -> Data?) -> Stamped? {
        for window: UInt64 in [128 * 1024, 2 * 1024 * 1024] {
            let start = size > window ? size - window : 0
            guard let data = read(start) else { return nil }
            var lines = data.split(separator: 0x0A)
            if start > 0, !lines.isEmpty { lines.removeFirst() }
            for line in lines.reversed() {
                guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any], let m = mark(obj) else { continue }
                return Stamped(mark: m, at: (obj["timestamp"] as? String).flatMap(time))
            }
            if start == 0 { return nil }
        }
        return nil
    }

    /// Claude Code's own status file for a running session (`<config>/sessions/<pid>.json`): its status word and when it
    /// last changed (`statusUpdatedAt`, milliseconds). Nil for another session's file (a pid used again, or `/clear`
    /// gave a new id) or anything too large to be one.
    public static func sessionFile(_ data: Data, sessionID: String) -> (status: String, updatedAt: Date?)? {
        guard data.count < 64 * 1024, let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              o["sessionId"] as? String == sessionID, let status = o["status"] as? String else { return nil }
        let ms = (o["statusUpdatedAt"] as? NSNumber)?.doubleValue
        return (status, ms.map { Date(timeIntervalSince1970: $0 / 1000) })
    }

    private static func time(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }
}

extension CodeSayOutcome {
    /// What a reply waiting behind another reply to the same session hears at once (review finding 2): the reason told
    /// for the reply ahead, else a turn (the reply ahead starts one). A phone that cannot read `.waitingTurn`
    /// (`CodeSay.turnWait` unset) hears `.queued`, which every phone decodes.
    public static func behind(told: CodeSayOutcome?, turnWords: Bool) -> CodeSayOutcome {
        let r = told ?? .waitingTurn
        return r == .waitingTurn && !turnWords ? .queued : r
    }
}

extension CodeSayOutcome {
    /// What the phone hears when a reply to an iTerm session waits (CODE-TTY-10, lane busy-fix): a question is a
    /// question, a turn is a turn. `turnWords`: the phone said it reads `.waitingTurn` (`CodeSay.turnWait`).
    public static func waiting(_ w: TerminalTyping.Wait, turnWords: Bool) -> CodeSayOutcome {
        switch w {
        case .asking: .queued
        case .busy: turnWords ? .waitingTurn : .queued
        case .draft, .unclear: .waitingDraft
        case .typing: .waitingTyping
        }
    }
}
