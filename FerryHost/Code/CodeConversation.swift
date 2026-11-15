import Foundation
import FerryKit

/// A transcript as the phone's conversation view shows it (CODE-READ-1 to 4), read incrementally and read-only.
/// Prompts are `user` lines with string content (and prompts Claude Code took in mid-turn, `queued_command`);
/// replies are assistant text blocks; each tool call is one entry by its `tool_use` id, filled in when its result
/// arrives (Claude Code writes a result twice, bare and then with `permissionDecision`: the same id, replaced).
/// Thinking is never read into an entry.
final class ConversationReader: @unchecked Sendable {
    let url: URL
    private var offset: UInt64 = 0
    private var partial = Data()
    private(set) var entries: [CodeEntry] = []
    private var index: [String: Int] = [:]
    private(set) var facts = CodeSessionFacts(folder: "")
    private(set) var continuedIn: String?
    /// Ids added or replaced since the last `drain()`, and whether the facts moved.
    private var changed: Set<String> = []
    private(set) var factsChanged = false
    /// The working folder, for short file names in tool lines.
    private var cwd = ""
    /// The newest tool call still without its result, in the list's present-tense words ("Running make test").
    private(set) var running: (id: String, step: String)?

    static let resultLimit = 2048
    static let detailLimit = 2048
    static let textLimit = 32 * 1024

    init(url: URL) { self.url = url }

    /// Reads what was appended since the last call. Returns whether anything changed.
    @discardableResult
    func update() -> Bool {
        guard let h = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? h.close() }
        let size = (try? h.seekToEnd()) ?? 0
        // A rewritten (shorter) file starts over.
        if size < offset { reset() }
        guard size > offset else { return !changed.isEmpty || factsChanged }
        try? h.seek(toOffset: offset)
        guard let data = try? h.read(upToCount: Int(size - offset)), !data.isEmpty else { return false }
        offset += UInt64(data.count)
        partial.append(data)
        var start = partial.startIndex
        while let nl = partial[start...].firstIndex(of: 0x0A) {
            consume(partial[start..<nl])
            start = partial.index(after: nl)
        }
        partial = Data(partial[start...])
        return !changed.isEmpty || factsChanged
    }

    private func reset() {
        offset = 0
        partial = Data()
        entries = []
        index = [:]
        facts = CodeSessionFacts(folder: "")
        continuedIn = nil
        changed = []
        factsChanged = true
    }

    /// The entries added or changed since the last drain, oldest first.
    func drain() -> (entries: [CodeEntry], factsChanged: Bool) {
        let list = changed.compactMap { index[$0] }.sorted().map { entries[$0] }
        let f = factsChanged
        changed = []
        factsChanged = false
        return (list, f)
    }

    // MARK: Lines

    /// Only these line types matter; anything else (request blobs, snapshots, cost) is skipped before parsing.
    private static let markers: [Data] = ["\"type\":\"user\"", "\"type\":\"assistant\"", "\"type\":\"attachment\"", "\"type\":\"system\"",
                                          "\"type\":\"permission-mode\"", "\"type\":\"continued-in\""].map { Data($0.utf8) }

    private func consume(_ line: Data) {
        guard !line.isEmpty, Self.markers.contains(where: { line.range(of: $0) != nil }),
              let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { return }
        let type = obj["type"] as? String ?? ""
        let time = (obj["timestamp"] as? String).flatMap(Self.date) ?? Date()
        if let c = obj["cwd"] as? String, !c.isEmpty, c != cwd {
            cwd = c
            setFact { $0.folder = c }
        }
        if let b = obj["gitBranch"] as? String, !b.isEmpty {
            let branch: String? = b == "HEAD" ? nil : b
            if branch != facts.branch { setFact { $0.branch = branch } }
        }
        if facts.started == nil, obj["timestamp"] != nil { setFact { $0.started = time } }
        if let m = obj["permissionMode"] as? String, m != facts.permissionMode, type == "user" || type == "permission-mode" {
            setFact { $0.permissionMode = m }
        }
        // Subagents write their own files today; a sidechain line in the main file is not the conversation.
        if obj["isSidechain"] as? Bool == true { return }
        switch type {
        case "continued-in":
            if let id = obj["continuedInSessionId"] as? String, id != continuedIn { continuedIn = id; factsChanged = true }
        case "user": user(obj, time: time)
        case "assistant": assistant(obj, time: time)
        case "attachment":
            // A prompt Claude Code took in while it worked (typed, or sent through Ferry): it shows only this way.
            if let a = obj["attachment"] as? [String: Any], a["type"] as? String == "queued_command",
               (a["commandMode"] as? String ?? "prompt") == "prompt", let p = a["prompt"] as? String, let id = obj["uuid"] as? String {
                let pics = p.matches(of: /\[Image #\d+\]/).count
                put(CodeEntry(id: id, kind: .prompt, text: Self.cut(Self.trim(CodeDelivery.unwrapPasted(pics == 0 ? p : Self.withoutImageMarks(p))), Self.textLimit).0,
                              time: time, images: pics))
            }
        case "system":
            guard let id = obj["uuid"] as? String else { return }
            switch obj["subtype"] as? String {
            case "compact_boundary": put(CodeEntry(id: id, kind: .note, text: "Conversation compacted", time: time))
            case "api_error":
                put(CodeEntry(id: id, kind: .note, text: "Claude Code could not reach the API and is retrying", isError: true, time: time))
            default: break
            }
        default: break
        }
    }

    private func setFact(_ change: (inout CodeSessionFacts) -> Void) {
        change(&facts)
        factsChanged = true
    }

    /// The words of a prompt with pictures: "[Image #1] [Image #2] look at these" reads "look at these".
    static func withoutImageMarks(_ s: String) -> String {
        s.replacing(/\[Image #\d+\] ?/, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Tags Claude Code wraps its own lines in; such a "user" line is not something the owner typed.
    private static let noise = ["<local-command-caveat>", "<local-command-stdout>", "<local-command-stderr>", "<system-reminder>",
                                "<task-notification>", "<bash-stdout>", "<bash-stderr>", "<command-message>", "<user-prompt-submit-hook>",
                                "<teammate-message", "<cross-session-message", "<channel"]

    private func user(_ obj: [String: Any], time: Date) {
        guard let msg = obj["message"] as? [String: Any], let id = obj["uuid"] as? String else { return }
        if obj["isMeta"] as? Bool == true || obj["isCompactSummary"] as? Bool == true || obj["isVisibleInTranscriptOnly"] as? Bool == true { return }
        if let s = msg["content"] as? String {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if t.hasPrefix("<command-name>") {
                // A slash command run in the session: a quiet line ("/model haiku").
                let name = Self.tag("command-name", in: t) ?? ""
                let args = Self.tag("command-args", in: t) ?? ""
                put(CodeEntry(id: id, kind: .note, text: args.isEmpty ? name : "\(name) \(args)", time: time))
                return
            }
            if t.hasPrefix("<bash-input>") {
                put(CodeEntry(id: id, kind: .note, text: "! " + (Self.tag("bash-input", in: t) ?? ""), time: time))
                return
            }
            if Self.noise.contains(where: { t.hasPrefix($0) }) || t.isEmpty { return }
            // A long paste comes wrapped in `<pasted_content …>` (Claude Code 2.1.325): the words only (lead 05:46).
            put(CodeEntry(id: id, kind: .prompt, text: Self.cut(Self.trim(CodeDelivery.unwrapPasted(t)), Self.textLimit).0, time: time))
            return
        }
        guard let blocks = msg["content"] as? [[String: Any]] else { return }
        var texts: [String] = []
        var images = 0
        for b in blocks {
            switch b["type"] as? String {
            case "tool_result": result(b, line: obj)
            case "text": if let t = b["text"] as? String { texts.append(t) }
            case "image": images += 1
            default: break
            }
        }
        let joined = texts.joined(separator: "\n\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if joined.hasPrefix("[Request interrupted") {
            put(CodeEntry(id: id, kind: .note, text: "Interrupted", time: time))
            return
        }
        if Self.noise.contains(where: { joined.hasPrefix($0) }) { return }
        guard !joined.isEmpty || images > 0, !blocks.contains(where: { $0["type"] as? String == "tool_result" }) else { return }
        // Pictures ride as a count; Claude Code's "[Image #1]" placeholders leave the words (spike S14).
        let text = images == 0 ? joined : Self.withoutImageMarks(joined)
        put(CodeEntry(id: id, kind: .prompt, text: Self.cut(Self.trim(CodeDelivery.unwrapPasted(text)), Self.textLimit).0, time: time, images: images))
    }

    private func result(_ b: [String: Any], line: [String: Any]) {
        guard let toolID = b["tool_use_id"] as? String, let i = index[toolID] else { return }
        if running?.id == toolID { running = nil }
        var e = entries[i]
        let text = Self.text(b["content"])
        let (r, cutR) = Self.cut(text, Self.resultLimit)
        e.result = r
        e.isError = b["is_error"] as? Bool == true
        if cutR { e.truncated = true }
        // "Edited PRD.md +12 −3" once the patch is known.
        if let tur = line["toolUseResult"] as? [String: Any], let tool = e.tool, ["Edit", "MultiEdit", "Write"].contains(tool) {
            var add = 0, del = 0
            for hunk in tur["structuredPatch"] as? [[String: Any]] ?? [] {
                for l in hunk["lines"] as? [String] ?? [] {
                    if l.hasPrefix("+") { add += 1 } else if l.hasPrefix("-") { del += 1 }
                }
            }
            if tool == "Write", tur["type"] as? String == "create", let c = tur["content"] as? String {
                add = c.split(separator: "\n", omittingEmptySubsequences: false).count
                del = 0
            }
            if add + del > 0, !e.text.contains(" +") { e.text += " +\(add) \u{2212}\(del)" }
        }
        if e != entries[i] {
            entries[i] = e
            changed.insert(toolID)
        }
    }

    private func assistant(_ obj: [String: Any], time: Date) {
        guard let msg = obj["message"] as? [String: Any], let id = obj["uuid"] as? String else { return }
        let model = msg["model"] as? String
        let synthetic = model?.hasPrefix("<") ?? false
        if let m = model, !synthetic, m != facts.model { setFact { $0.model = m } }
        if let e = obj["effort"] as? String, e != facts.effort { setFact { $0.effort = e } }
        guard let blocks = msg["content"] as? [[String: Any]] else { return }
        var texts: [String] = []
        for b in blocks {
            switch b["type"] as? String {
            case "text": if let t = b["text"] as? String, !t.isEmpty { texts.append(t) }
            case "tool_use":
                guard let tid = b["id"] as? String else { continue }
                let name = b["name"] as? String ?? ""
                let input = b["input"] as? [String: Any] ?? [:]
                let (detail, cutD) = Self.detail(tool: name, input: input)
                var e = CodeEntry(id: tid, kind: .tool, text: Self.words(tool: name, input: input, cwd: cwd), tool: name, detail: detail,
                                  truncated: cutD, time: time)
                if let old = index[tid].map({ entries[$0] }) { e.result = old.result; e.isError = old.isError }
                if e.result == nil { running = (tid, Transcript.step(tool: name, input: input)) }
                put(e)
            default: break   // thinking and redacted thinking are never sent
            }
        }
        guard !texts.isEmpty else { return }
        let joined = texts.joined(separator: "\n\n")
        let (t, cutT) = Self.cut(joined, Self.textLimit)
        if synthetic || obj["isApiErrorMessage"] as? Bool == true {
            // Claude Code's own words in Claude's place ("API Error: ...", "No response requested.").
            put(CodeEntry(id: id, kind: .note, text: t, isError: obj["isApiErrorMessage"] as? Bool == true, truncated: cutT, time: time))
        } else {
            put(CodeEntry(id: id, kind: .reply, text: t, truncated: cutT, time: time))
        }
    }

    private func put(_ e: CodeEntry) {
        if let i = index[e.id] {
            guard entries[i] != e else { return }
            entries[i] = e
        } else {
            index[e.id] = entries.count
            entries.append(e)
        }
        changed.insert(e.id)
    }

    // MARK: Words

    /// A tool call in plain past-tense words: "Edited PRD.md", "Ran make test", "Read Transcript.swift".
    static func words(tool: String, input: [String: Any], cwd: String) -> String {
        func short(_ p: String?) -> String {
            guard let p, !p.isEmpty else { return "a file" }
            if !cwd.isEmpty, p.hasPrefix(cwd + "/") { return String(p.dropFirst(cwd.count + 1)) }
            return (p as NSString).lastPathComponent
        }
        let file = input["file_path"] as? String ?? input["notebook_path"] as? String ?? input["path"] as? String
        switch tool {
        case "Bash":
            let c = (input["command"] as? String ?? "").split(separator: "\n").first.map(String.init) ?? ""
            let d = (input["description"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            if c.count <= 60, !c.isEmpty { return "Ran \(c)" }
            return d.isEmpty ? "Ran \(c.prefix(60))\u{2026}" : d
        case "Edit", "MultiEdit", "NotebookEdit": return "Edited \(short(file))"
        case "Write": return "Wrote \(short(file))"
        case "Read": return "Read \(short(file))"
        case "Grep": return "Searched for \(String((input["pattern"] as? String ?? "").prefix(60)))"
        case "Glob": return "Found files \(String((input["pattern"] as? String ?? "").prefix(60)))"
        case "WebFetch":
            let host = (input["url"] as? String).flatMap { URL(string: $0)?.host } ?? "a web page"
            return "Read \(host)"
        case "WebSearch": return "Searched the web for \(String((input["query"] as? String ?? "").prefix(60)))"
        case "Agent", "Task":
            let d = input["description"] as? String ?? ""
            return d.isEmpty ? "Ran a subagent" : "Ran a subagent: \(d.prefix(60))"
        case "AskUserQuestion": return "Asked you a question"
        case "ExitPlanMode": return "Presented a plan"
        case "EnterPlanMode": return "Entered plan mode"
        case "TodoWrite", "TaskCreate", "TaskUpdate": return "Updated the task list"
        case "Skill": return "Used the \(input["skill"] as? String ?? input["name"] as? String ?? "") skill"
        default:
            if tool.hasPrefix("mcp__") {
                let parts = tool.dropFirst(5).components(separatedBy: "__")
                return parts.count >= 2 ? "Used \(parts[0]): \(parts[1])" : "Used \(parts.first ?? tool)"
            }
            return "Used \(tool)"
        }
    }

    /// The tool's input as the phone opens it: the command, the path, the pattern; else compact JSON.
    static func detail(tool: String, input: [String: Any]) -> (String?, Bool) {
        let s: String?
        switch tool {
        case "Bash": s = input["command"] as? String
        case "Edit", "MultiEdit", "Write", "Read", "NotebookEdit": s = input["file_path"] as? String ?? input["notebook_path"] as? String
        case "Grep":
            s = [input["pattern"] as? String, input["path"] as? String].compactMap { $0 }.joined(separator: " in ")
        case "Glob": s = input["pattern"] as? String
        case "WebFetch": s = input["url"] as? String
        case "WebSearch": s = input["query"] as? String
        case "Agent", "Task": s = input["prompt"] as? String
        default:
            s = input.isEmpty ? nil : (try? JSONSerialization.data(withJSONObject: input, options: [.sortedKeys, .withoutEscapingSlashes]))
                .map { String(decoding: $0, as: UTF8.self) }
        }
        guard let s else { return (nil, false) }
        return cut(s, detailLimit)
    }

    // MARK: Helpers

    static func trim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

    static func cut(_ s: String, _ limit: Int) -> (String, Bool) {
        s.count <= limit ? (s, false) : (String(s.prefix(limit)), true)
    }

    static func text(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let a = v as? [[String: Any]] {
            return a.compactMap { b -> String? in
                if let t = b["text"] as? String { return t }
                return b["type"] as? String == "image" ? "[Image]" : nil
            }.joined(separator: "\n")
        }
        return ""
    }

    static func tag(_ name: String, in s: String) -> String? {
        guard let a = s.range(of: "<\(name)>"), let b = s.range(of: "</\(name)>", range: a.upperBound..<s.endIndex) else { return nil }
        return String(s[a.upperBound..<b.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private nonisolated(unsafe) static let isoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private nonisolated(unsafe) static let isoPlain = ISO8601DateFormatter()
    private static let dateLock = NSLock()

    static func date(_ s: String) -> Date? {
        dateLock.lock()
        defer { dateLock.unlock() }
        return isoFrac.date(from: s) ?? isoPlain.date(from: s)
    }

    /// One page: the newest `limit` entries (cap 200), or those just before the entry `before` (CODE-READ-3).
    static func page(_ all: [CodeEntry], before: String?, limit: Int) -> (entries: [CodeEntry], hasMore: Bool)? {
        let cap = max(1, min(limit, 200))
        var end = all.count
        if let before {
            guard let i = all.firstIndex(where: { $0.id == before }) else { return nil }
            end = i
        }
        let start = max(0, end - cap)
        return (Array(all[start..<end]), start > 0)
    }
}

/// Reads for `codeRead`, kept for a few sessions so scrolling back and reading again only parse what is new.
final class ConversationCache: @unchecked Sendable {
    private let lock = NSLock()
    private var readers: [(path: String, reader: ConversationReader)] = []

    /// Runs `body` with the session's reader brought up to date, one reader at a time.
    func with<T>(_ url: URL, _ body: (ConversationReader) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        let r: ConversationReader
        if let i = readers.firstIndex(where: { $0.path == url.path }) {
            r = readers.remove(at: i).reader
        } else {
            r = ConversationReader(url: url)
        }
        readers.insert((url.path, r), at: 0)
        if readers.count > 3 { readers.removeLast(readers.count - 3) }
        r.update()
        _ = r.drain()
        return body(r)
    }
}

/// One followed session per phone control session (CODE-READ-2): its transcript is tailed every 250 ms and new or
/// changed entries go to that phone only. Ferry's own lines (a queued reply that could not be sent) join in.
final class CodeFollows: @unchecked Sendable {
    private let queue = DispatchQueue(label: "ferry.host.code.follow", qos: .userInitiated)
    private var timer: DispatchSourceTimer?

    private struct Follow {
        let ref: CodeSessionRef
        let account: ClaudeAccount
        var reader: ConversationReader?
        var lastFind = Date.distantPast
        let send: @Sendable (CodeEntriesDelta) -> Void
        var sentContinued: String?
        var sentNotes: Set<String> = []
        var backgroundID: String?
        var lastRunning: String?
    }
    private var follows: [ObjectIdentifier: Follow] = [:]
    private var notes: [String: [CodeEntry]] = [:]
    /// The short background id the service knows for a session (CODE-READ-4).
    private let backgroundID: @Sendable (CodeSessionRef) -> String?

    /// The first event after a follow starts repeats the newest entries, so nothing written between the phone's read
    /// and its follow is lost (the phone replaces entries by id).
    static let overlap = 20
    /// Events stay well under the 512 KB event frame.
    static let eventBudget = 400 * 1024

    /// A followed session started a tool call: the list row's `latest` names it now, not at the next list read.
    private let running: @Sendable (CodeSessionRef, String) -> Void

    init(backgroundID: @escaping @Sendable (CodeSessionRef) -> String?, running: @escaping @Sendable (CodeSessionRef, String) -> Void) {
        self.backgroundID = backgroundID
        self.running = running
    }

    private func reportRunning(_ f: inout Follow, _ r: ConversationReader) {
        guard let run = r.running, run.id != f.lastRunning else { return }
        f.lastRunning = run.id
        running(f.ref, run.step)
    }

    func follow(_ ref: CodeSessionRef?, account: ClaudeAccount?, for owner: ObjectIdentifier, send: @escaping @Sendable (CodeEntriesDelta) -> Void) {
        queue.async { [self] in
            follows[owner] = nil
            if let ref, let account {
                var f = Follow(ref: ref, account: account, send: send)
                start(&f)
                follows[owner] = f
                HostLog.write("code follow \(ref.sessionID.prefix(8)) on")
            }
            runTimer()
        }
    }

    func stop(_ owner: ObjectIdentifier) {
        queue.async { [self] in
            if let f = follows.removeValue(forKey: owner) { HostLog.write("code follow \(f.ref.sessionID.prefix(8)) off") }
            runTimer()
        }
    }

    func addNote(_ ref: CodeSessionRef, _ e: CodeEntry) {
        queue.async { [self] in
            let key = "\(ref.account)/\(ref.sessionID)"
            notes[key, default: []].append(e)
            if notes[key]!.count > 20 { notes[key]!.removeFirst() }
            HostLog.write("code note \(ref.sessionID.prefix(8)): \(e.text)")
        }
    }

    func notes(for ref: CodeSessionRef) -> [CodeEntry] { queue.sync { notes["\(ref.account)/\(ref.sessionID)"] ?? [] } }

    private func runTimer() {
        if follows.isEmpty {
            timer?.cancel()
            timer = nil
        } else if timer == nil {
            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now() + 0.25, repeating: 0.25, leeway: .milliseconds(30))
            t.setEventHandler { [weak self] in self?.tick() }
            timer = t
            t.resume()
        }
    }

    private func start(_ f: inout Follow) {
        guard let url = Transcripts.find(sessionID: f.ref.sessionID, in: f.account) else { f.lastFind = Date(); return }
        let r = ConversationReader(url: url)
        r.update()
        _ = r.drain()
        f.reader = r
        var facts = r.facts
        facts.backgroundID = backgroundID(f.ref)
        f.backgroundID = facts.backgroundID
        f.sentContinued = r.continuedIn
        reportRunning(&f, r)
        send(f, Array(r.entries.suffix(Self.overlap)) + newNotes(&f), facts: facts, continuedIn: r.continuedIn)
    }

    private func newNotes(_ f: inout Follow) -> [CodeEntry] {
        let list = (notes["\(f.ref.account)/\(f.ref.sessionID)"] ?? []).filter { !f.sentNotes.contains($0.id) }
        for n in list { f.sentNotes.insert(n.id) }
        return list
    }

    private func tick() {
        for (owner, var f) in follows {
            if f.reader == nil {
                // A session just started may not have its transcript yet.
                if Date().timeIntervalSince(f.lastFind) > 1 { start(&f); follows[owner] = f }
                continue
            }
            guard let r = f.reader else { continue }
            r.update()
            reportRunning(&f, r)
            let (changed, factsMoved) = r.drain()
            let bg = backgroundID(f.ref)
            let notes = newNotes(&f)
            let continued = r.continuedIn != f.sentContinued ? r.continuedIn : nil
            if changed.isEmpty, notes.isEmpty, !factsMoved, continued == nil, bg == f.backgroundID { follows[owner] = f; continue }
            var facts: CodeSessionFacts?
            if factsMoved || bg != f.backgroundID {
                var x = r.facts
                x.backgroundID = bg
                facts = x
                f.backgroundID = bg
            }
            if let continued { f.sentContinued = continued }
            send(f, changed + notes, facts: facts, continuedIn: continued)
            follows[owner] = f
        }
    }

    /// Sends one delta, split into several events when its entries would not fit one frame.
    private func send(_ f: Follow, _ entries: [CodeEntry], facts: CodeSessionFacts?, continuedIn: String?) {
        var chunk: [CodeEntry] = []
        var size = 0
        for e in entries {
            let n = (try? WireJSON.encode(e).count) ?? 4096
            if size + n > Self.eventBudget, !chunk.isEmpty {
                f.send(CodeEntriesDelta(session: f.ref, entries: chunk))
                chunk = []
                size = 0
            }
            chunk.append(e)
            size += n
        }
        f.send(CodeEntriesDelta(session: f.ref, entries: chunk, facts: facts, continuedIn: continuedIn))
    }
}

/// Transcript files of an account, with links resolved. On this Mac `~/.claude-humain/projects` is a link to
/// `~/.claude/projects` (HUMAIN and Default are one sign-in sharing one folder), and listing a directory by a URL
/// that is a link returns nothing, so C1's `Transcript.find` missed every HUMAIN transcript (found 2026-11-10, C2).
enum Transcripts {
    static func projects(_ a: ClaudeAccount) -> URL { a.projects.resolvingSymlinksInPath() }

    static func isSessionID(_ s: String) -> Bool {
        guard let first = s.unicodeScalars.first, s.count <= 128, CharacterSet.alphanumerics.contains(first) else { return false }
        return s.unicodeScalars.allSatisfy { ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || $0 == "-" || $0 == "_" }
    }

    static func find(sessionID: String, in a: ClaudeAccount) -> URL? {
        // A session id comes from the phone: letters, digits and dashes only, so it can never name a path outside
        // the account's projects or read as a flag when resumed (review rest R5).
        guard isSessionID(sessionID) else { return nil }
        let fm = FileManager.default
        let name = "\(sessionID).jsonl"
        guard let dirs = try? fm.contentsOfDirectory(at: projects(a), includingPropertiesForKeys: nil) else { return nil }
        for d in dirs {
            let f = d.appendingPathComponent(name)
            if fm.fileExists(atPath: f.path) { return f }
        }
        return nil
    }
}
