import Foundation
import CryptoKit
import FerryKit

/// Reads Claude Code transcripts (`<account>/projects/<folder>/<session>.jsonl`), read-only (principle 2).
enum Transcript {
    /// Finds a session's transcript under an account. Folder names are the working folder with `/` and `.` turned
    /// into `-`; a search by file name is used so a naming change in Claude Code cannot hide a session.
    static func find(sessionID: String, in account: ClaudeAccount) -> URL? {
        let fm = FileManager.default
        let name = "\(sessionID).jsonl"
        guard let dirs = try? fm.contentsOfDirectory(at: account.projects, includingPropertiesForKeys: nil) else { return nil }
        for d in dirs {
            let f = d.appendingPathComponent(name)
            if fm.fileExists(atPath: f.path) { return f }
        }
        return nil
    }

    /// What the list row needs, from the end of the transcript.
    struct Summary: Sendable, Equatable {
        var title: String?
        var lastPrompt: String?
        var branch: String?
        var permissionMode: String?
        /// The last mode that was not plan, for "Then continue in" (CODE-ASK-5).
        var modeBeforePlan: String?
        var model: String?
        /// The tool call Claude is on, in words; nil once a new turn starts, or once that call was refused or the turn
        /// interrupted (lane busy-fix: the refused step kept spinning under "Interrupted").
        var latestStep: String?
        /// The newest turn has ended (FerryKit `CodeTurn`: its last answer, the Stop hooks' summary, an interrupt).
        var turnEnded: Bool
        /// The transcript's newest turn mark (lane busy-fix, spike S16), nil when the tail says nothing about turns.
        var turn: CodeTurn.Mark?
        var modified: Date?
        var size: UInt64
        /// The context the last request used: input plus cache reads and writes (CODE-PROG-5).
        var contextTokens: Int?
    }

    static func summary(_ url: URL, tail: Int = 512 * 1024) -> Summary {
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attrs?[.size] as? UInt64) ?? 0
        var s = Summary(turnEnded: false, modified: attrs?[.modificationDate] as? Date, size: size)
        guard let h = try? FileHandle(forReadingFrom: url) else { return s }
        defer { try? h.close() }
        let start = size > UInt64(tail) ? size - UInt64(tail) : 0
        try? h.seek(toOffset: start)
        guard let data = try? h.readToEnd() else { return s }
        var lines = data.split(separator: 0x0A)
        if start > 0, !lines.isEmpty { lines.removeFirst() }
        var scan = CodeTurn.Scan()
        var steps: [String: String] = [:]
        for line in lines {
            guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            scan.feed(obj)
            switch obj["type"] as? String {
            case "ai-title": s.title = obj["aiTitle"] as? String ?? s.title
            case "custom-title": s.title = obj["customTitle"] as? String ?? s.title
            case "last-prompt": s.lastPrompt = obj["lastPrompt"] as? String ?? s.lastPrompt
            case "permission-mode":
                if let m = obj["permissionMode"] as? String {
                    s.permissionMode = m
                    if m != "plan" { s.modeBeforePlan = m }
                }
            case "user":
                // "HEAD" is a detached checkout or no repository at all: no branch to show.
                if let b = obj["gitBranch"] as? String, !b.isEmpty { s.branch = b == "HEAD" ? nil : b }
                if let m = obj["permissionMode"] as? String {
                    s.permissionMode = m
                    if m != "plan" { s.modeBeforePlan = m }
                }
            case "assistant":
                guard let msg = obj["message"] as? [String: Any] else { continue }
                if let m = msg["model"] as? String, !m.hasPrefix("<") { s.model = m }
                if let u = msg["usage"] as? [String: Any] {
                    let n = (u["input_tokens"] as? Int ?? 0) + (u["cache_read_input_tokens"] as? Int ?? 0) + (u["cache_creation_input_tokens"] as? Int ?? 0)
                    if n > 0 { s.contextTokens = n }
                }
                if let content = msg["content"] as? [[String: Any]] {
                    for block in content where block["type"] as? String == "tool_use" {
                        if let id = block["id"] as? String {
                            steps[id] = step(tool: block["name"] as? String ?? "", input: block["input"] as? [String: Any] ?? [:])
                        }
                    }
                }
            default: break
            }
        }
        s.turn = scan.mark
        s.turnEnded = scan.mark == .ended
        s.latestStep = scan.stepID.flatMap { steps[$0] }
        return s
    }

    /// The newest turn mark, read fresh from the end of the transcript for a writer's gate (lane busy-fix): the last
    /// 128 KB, or the last 2 MB when those say nothing about turns (a long tool result).
    static func turnMark(_ url: URL) -> CodeTurn.Mark? { turnStamp(url)?.mark }

    /// The newest turn mark and its line's time: the last 128 KB, then the last 2 MB, newest line first (FerryKit
    /// `CodeTurn.newestMark`, tested there; busy-fix review finding 2).
    static func turnStamp(_ url: URL) -> CodeTurn.Stamped? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        let size = (try? h.seekToEnd()) ?? 0
        return CodeTurn.newestMark(size: size) { from in
            try? h.seek(toOffset: from)
            return try? h.readToEnd()
        }
    }

    /// Claude Code's own status for a running session (`<config>/sessions/<pid>.json`, the file `claude agents` is built
    /// from): `idle`, `busy`, `shell` (the turn ended, background shells still run) or `waiting` (spike S16). Nil when
    /// there is no such file or it belongs to another session (a pid used again, or `/clear` gave a new id).
    static func liveStatus(pid: Int32, sessionID: String, in account: ClaudeAccount) -> String? {
        liveFile(pid: pid, sessionID: sessionID, in: account)?.status
    }

    /// The same, with when the status last changed (`statusUpdatedAt`; FerryKit `CodeTurn.sessionFile`, tested there).
    static func liveFile(pid: Int32, sessionID: String, in account: ClaudeAccount) -> (status: String, updatedAt: Date?)? {
        guard pid > 0 else { return nil }
        let f = account.folder.appendingPathComponent("sessions/\(pid).json")
        guard let d = try? Data(contentsOf: f) else { return nil }
        return CodeTurn.sessionFile(d, sessionID: sessionID)
    }

    /// A tool call in plain words: "Editing PRD.md", "Running make test".
    static func step(tool: String, input: [String: Any]) -> String {
        let file = (input["file_path"] as? String).map { ($0 as NSString).lastPathComponent }
        switch tool {
        case "Bash":
            let d = (input["description"] as? String) ?? ""
            let c = (input["command"] as? String) ?? ""
            return d.isEmpty ? "Running \(c.prefix(60))" : d
        case "Edit", "MultiEdit": return "Editing \(file ?? "a file")"
        case "Write": return "Writing \(file ?? "a file")"
        case "Read": return "Reading \(file ?? "a file")"
        case "Grep", "Glob": return "Searching"
        case "WebFetch": return "Reading a web page"
        case "WebSearch": return "Searching the web"
        case "Agent", "Task": return "Running a subagent"
        case "AskUserQuestion": return "Asking you a question"
        case "ExitPlanMode": return "Presenting a plan"
        default:
            if tool.hasPrefix("mcp__") {
                let parts = tool.split(separator: "_", omittingEmptySubsequences: true)
                return "Using \(parts.dropFirst().first ?? "a tool")"
            }
            return "Using \(tool)"
        }
    }

    /// SHA-256 of a tool input in a canonical form (sorted keys), hex, so the hook's copy and the transcript's copy
    /// of the same call give the same digest (section 9).
    static func digest(_ input: Any) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: input, options: [.sortedKeys, .withoutEscapingSlashes, .fragmentsAllowed])) ?? Data()
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Follows one transcript from an offset, for a held ask: finds the held call's `tool_use` (by tool name and input
/// digest) and then its `tool_result`, which says who answered and how (CODE-ASK-2, review r1 F7).
///
/// The watch starts 256 KB back, so the same command asked and answered earlier in the session can sit in that
/// window too (asked, denied, asked again). A matching call whose result is already written when the watch starts
/// was answered before this hold: it and any later copy of its result are ignored, and only a call still without a
/// result counts (review rest R1, 2026-11-10: before this, the old denial withdrew the new ask at once).
final class TranscriptWatch: @unchecked Sendable {
    enum Result: Sendable, Equatable {
        /// `decision` is accept or reject; `source` is hook, user_temporary, user, config...
        case answered(accepted: Bool, source: String, countdown: Bool, interrupted: Bool)
    }

    let url: URL
    let tool: String
    let digest: String
    private var offset: UInt64
    private var partial = Data()
    /// The file offset where `partial` begins, so each line knows where it ends.
    private var base: UInt64
    /// The file's size when the watch started: a result line ending at or before it was written before the hold.
    private let startEnd: UInt64
    /// Matching calls still without a result, oldest first.
    private var candidates: [String] = []
    /// Matching calls answered before the hold.
    private var before: Set<String> = []
    /// The held call, once its result shows.
    private(set) var toolUseID: String?

    /// Starts 256 KB before the end, because the assistant's tool call is written before the permission request.
    init(url: URL, tool: String, digest: String) {
        self.url = url
        self.tool = tool
        self.digest = digest
        let size = ((try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? UInt64) ?? 0
        startEnd = size
        offset = size > 256 * 1024 ? size - 256 * 1024 : 0
        base = offset
        if offset > 0 { partial = Data(); skipFirstLine = true }
    }
    private var skipFirstLine = false
    /// Claude Code writes a tool result twice: first bare, then again with its `permissionDecision` (seen in the
    /// C1 races, 2026-11-10). A bare one counts only if no decided copy follows within 1.5 s.
    private var provisional: (result: Result, at: Date)?

    /// Reads what is new; returns the outcome once the held call's result is written. While Ferry still holds the
    /// ask (`bareCounts`), nobody but the Mac can have answered it, so the first copy counts at once: a No at the
    /// terminal writes only the bare copy, and waiting 1.5 s for a decided one made its withdraw take about 2 s
    /// (review rest R6). After a phone's answer the decided copy is needed to tell whose answer won (C1 races).
    func poll(bareCounts: Bool = false) -> Result? {
        if let h = try? FileHandle(forReadingFrom: url) {
            defer { try? h.close() }
            try? h.seek(toOffset: offset)
            if let data = try? h.readToEnd(), !data.isEmpty {
                offset += UInt64(data.count)
                partial.append(data)
                while let nl = partial.firstIndex(of: 0x0A) {
                    let line = partial[partial.startIndex..<nl]
                    let end = base + UInt64(partial.distance(from: partial.startIndex, to: nl)) + 1
                    partial = Data(partial[partial.index(after: nl)...])
                    base = end
                    if skipFirstLine { skipFirstLine = false; continue }
                    guard let (r, decided) = consider(line, end: end) else { continue }
                    if decided || bareCounts { provisional = nil; return r }
                    if provisional == nil { provisional = (r, Date()) }
                }
            }
        }
        if let p = provisional, Date().timeIntervalSince(p.at) > 1.5 {
            provisional = nil
            return p.result
        }
        return nil
    }

    /// The outcome in this line, and whether it carries Claude Code's own `permissionDecision`.
    private func consider(_ line: Data, end: UInt64) -> (Result, Bool)? {
        guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let msg = obj["message"] as? [String: Any], let content = msg["content"] as? [[String: Any]] else { return nil }
        switch obj["type"] as? String {
        case "assistant":
            for b in content where b["type"] as? String == "tool_use" && b["name"] as? String == tool {
                if Transcript.digest(b["input"] ?? [:]) == digest, let id = b["id"] as? String, !before.contains(id), !candidates.contains(id) {
                    candidates.append(id)
                }
            }
        case "user":
            for b in content where b["type"] as? String == "tool_result" {
                guard let id = b["tool_use_id"] as? String, !before.contains(id), candidates.contains(id) else { continue }
                if end <= startEnd {
                    // Answered before this hold began: an earlier ask of the same call.
                    before.insert(id)
                    candidates.removeAll { $0 == id }
                    continue
                }
                toolUseID = id
                let decision = obj["permissionDecision"] as? [String: Any]
                let accepted = (decision?["decision"] as? String).map { $0 == "accept" } ?? !(b["is_error"] as? Bool ?? false)
                let text = Self.text(b["content"])
                let countdown = text.contains("built-in Claude Code safety check")
                let interrupted = (obj["toolUseResult"] as? [String: Any])?["interrupted"] as? Bool ?? false
                return (.answered(accepted: accepted && !countdown, source: decision?["source"] as? String ?? "unknown",
                                  countdown: countdown, interrupted: interrupted), decision != nil)
            }
        default: break
        }
        return nil
    }

    private static func text(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let a = v as? [[String: Any]] { return a.compactMap { $0["text"] as? String }.joined(separator: " ") }
        return ""
    }
}
