import Foundation
import Darwin
import FerryKit

/// Bring here, the slash command list and the quick controls (PRD-code CODE-SAY-3, 4, CODE-CMD-1 to 6; lane rest).
/// Like `CodeRunner`, every action blocks a worker thread, never the service's queue.
final class CodeControls: @unchecked Sendable {
    typealias Done = CodeRunner.Done

    private let context: @Sendable () -> CodeRunner.Context
    private let work = DispatchQueue(label: "ferry.host.code.controls", qos: .userInitiated, attributes: .concurrent)
    private let lock = NSLock()
    /// The command list per account and folder (CODE-CMD-1), kept 10 minutes.
    private var cache: [String: CodeCommandList] = [:]
    static let cacheLife: TimeInterval = 600

    init(context: @escaping @Sendable () -> CodeRunner.Context) { self.context = context }

    private func account(_ id: String, _ env: ClaudeEnvironment) -> ClaudeAccount? { env.accounts.first { $0.id == id } }

    /// The session's row in a fresh `claude agents --json --all`: (read, row).
    private func live(_ ref: CodeSessionRef, _ account: ClaudeAccount, _ env: ClaudeEnvironment) -> (Bool, [String: Any]?) {
        guard let list = CodeRunner.agents(account, env: env, all: true) else { return (false, nil) }
        return (true, list.first { $0["sessionId"] as? String == ref.sessionID })
    }

    // MARK: The command list (CODE-CMD-1)

    func commands(_ ref: CodeSessionRef) -> Result<ReplyValue, CommandFailure> {
        let ctx = context()
        guard let account = account(ref.account, ctx.env) else { return .failure(CommandFailure(.notFound, "That account is not on this Mac.")) }
        let folder = ctx.folder(ref) ?? Transcripts.find(sessionID: ref.sessionID, in: account).flatMap { CodeRunner.history($0, head: true).cwd }
        guard let folder, !folder.isEmpty else { return .failure(CommandFailure(.notFound, "That session's folder is no longer on the Mac.")) }
        let key = "\(account.id)|\(folder)"
        lock.lock()
        let cached = cache[key]
        lock.unlock()
        if let cached, Date().timeIntervalSince(cached.at) < Self.cacheLife { return .success(.codeCommands(cached)) }
        // Starting Claude Code in a folder runs its project hooks and MCP servers: only where the account already
        // trusts it (review r1 F6). Elsewhere the reference list stands alone.
        let trusted = CodeRunner.trustRecords(account).map { CodeRunner.trusted(folder, records: $0) } ?? false
        var list = CodeCommandList(commands: CodeCommandReference.all, models: [], fromSession: false, at: Date())
        if trusted, let claude = ctx.env.claudePath, let probe = Self.initialize(claude: claude, env: ctx.env.environment(for: account), folder: folder) {
            list = Self.merge(probe.commands, models: probe.models)
        }
        HostLog.write("code commands \(account.name) \(list.commands.count) commands, \(list.models.count) models, fromSession=\(list.fromSession)")
        lock.lock()
        cache[key] = list
        lock.unlock()
        return .success(.codeCommands(list))
    }

    /// The session's own list first; the reference's built-ins it lacks join as terminal commands (spike S6).
    static func merge(_ session: [CodeSlashCommand], models: [CodeModelOption]) -> CodeCommandList {
        var names = Set(session.map(\.name))
        for c in session { names.formUnion(c.aliases) }
        let extra = CodeCommandReference.all.filter { !names.contains($0.name) }
        return CodeCommandList(commands: session + extra, models: models, fromSession: true, at: Date())
    }

    /// `initialize` over stream-json with no prompt: 0.2 to 0.3 s, no transcript, no model call (spike S6). Hooks off,
    /// so the probe tells nobody (Ferry included) that a session started.
    static func initialize(claude: String, env: [String: String], folder: String) -> (commands: [CodeSlashCommand], models: [CodeModelOption])? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: claude)
        p.arguments = ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--model", "haiku",
                       "--settings", #"{"disableAllHooks":true}"#]
        p.environment = env
        p.currentDirectoryURL = URL(fileURLWithPath: folder)
        let inp = Pipe(), out = Pipe()
        p.standardInput = inp
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let request = #"{"type":"control_request","request_id":"ferry-commands","request":{"subtype":"initialize"}}"# + "\n"
        try? inp.fileHandleForWriting.write(contentsOf: Data(request.utf8))
        let box = LineBox()
        let got = DispatchSemaphore(value: 0)
        out.fileHandleForReading.readabilityHandler = { h in
            let d = h.availableData
            if d.isEmpty { got.signal(); return }
            if box.add(d) { got.signal() }
        }
        _ = got.wait(timeout: .now() + 10)
        out.fileHandleForReading.readabilityHandler = nil
        try? inp.fileHandleForWriting.close()
        if p.isRunning { p.terminate() }
        guard let line = box.response,
              let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let outer = obj["response"] as? [String: Any] else { return nil }
        let r = (outer["response"] as? [String: Any]) ?? outer
        let commands = (r["commands"] as? [[String: Any]] ?? []).compactMap { c -> CodeSlashCommand? in
            guard let name = c["name"] as? String, !name.isEmpty, !name.hasPrefix("__") else { return nil }
            let desc = (c["description"] as? String ?? "")
            let hint = (c["argumentHint"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            return CodeSlashCommand(name: name, aliases: c["aliases"] as? [String] ?? [], hint: hint,
                                    description: Self.cleanDescription(desc), source: source(name: name, builtin: c["builtin"] as? Bool == true, description: desc))
        }
        let models = (r["models"] as? [[String: Any]] ?? []).compactMap { m -> CodeModelOption? in
            guard let v = m["value"] as? String else { return nil }
            return CodeModelOption(value: v, displayName: m["displayName"] as? String ?? v, description: m["description"] as? String,
                                   efforts: (m["supportsEffort"] as? Bool == true) ? (m["supportedEffortLevels"] as? [String] ?? []) : [])
        }
        return commands.isEmpty ? nil : (commands, models)
    }

    /// "(user)", "(project)" and plugin or MCP names say where a command comes from.
    static func source(name: String, builtin: Bool, description: String) -> CodeCommandSource {
        if builtin { return .builtin }
        if name.contains(":") || name.hasPrefix("mcp__") || description.hasSuffix("(MCP)") { return .plugin }
        if description.hasSuffix("(project)") { return .project }
        return .user
    }

    static func cleanDescription(_ s: String) -> String {
        var d = s.trimmingCharacters(in: .whitespacesAndNewlines)
        for tail in [" (user)", " (project)"] where d.hasSuffix(tail) { d.removeLast(tail.count) }
        return String(d.prefix(400))
    }

    private final class LineBox: @unchecked Sendable {
        private let lock = NSLock()
        private var buf = Data()
        private(set) var response: Data?
        /// True once the control response line is in.
        func add(_ d: Data) -> Bool {
            lock.lock(); defer { lock.unlock() }
            buf.append(d)
            while let nl = buf.firstIndex(of: 0x0A) {
                let line = Data(buf[buf.startIndex..<nl])
                buf = Data(buf[buf.index(after: nl)...])
                if line.range(of: Data(#""control_response""#.utf8)) != nil { response = line; return true }
            }
            return false
        }
    }

    // MARK: Bring here (CODE-SAY-4, spike S4)

    func bringHere(_ ref: CodeSessionRef, allowed: @escaping CodeRunner.Allowed = { nil }, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            let tag = "code bring \(ref.sessionID.prefix(8))"
            guard let account = account(ref.account, ctx.env), ctx.env.claudePath != nil else {
                return done(.failure(CommandFailure(.notFound, "That account is not on this Mac.")))
            }
            let (read, row) = live(ref, account, ctx.env)
            guard read else { return done(.failure(CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac."))) }
            guard let e = row else { return done(.failure(CommandFailure(.notFound, "This session is not running on the Mac."))) }
            if e["kind"] as? String == "background" {
                return done(.success(.codeStarted(CodeStarted(session: ref, backgroundID: e["id"] as? String, permissionMode: nil))))
            }
            let pid = Int32(e["pid"] as? Int ?? 0)
            guard pid > 0, ctx.place(ref, pid).hasPrefix("iTerm") else {
                return done(.failure(CommandFailure(.unsupported, "Bring here works for sessions in iTerm. Use Type at the Mac for this one.")))
            }
            guard let tty = Self.tty(of: pid) else {
                return done(.failure(CommandFailure(.failed, "Could not find this session's terminal on the Mac.")))
            }
            // The reply guard (CODE-SAY-1): nothing is typed while Claude asks something.
            let now = CodeRunner.live(e, ref, account)
            if ctx.holds(ref) || now == .asking {
                return done(.failure(CommandFailure(.busy, "Claude is asking something in that window. Answer it first, then bring the session here.")))
            }
            // Between turns with background shells or a subagent still running (spike S16): what `/bg` does to them was
            // not measured, so Bring here keeps waiting for them, in their own words (lane busy-fix, the careful choice).
            if now == .rest, CodeRunner.listSaysBusy(e) {
                HostLog.write("\(tag) not now: background work still runs in the session")
                return done(.failure(CommandFailure(.busy, ITermWriter.Say.bringBackground)))
            }
            let url = Transcripts.find(sessionID: ref.sessionID, in: account)
            let mark = url.map(CodeRunner.size) ?? 0
            HostLog.write("\(tag) /bg into iTerm session on \(tty)")
            // Through the one writer (lane tty, CODE-TTY-13): the gates, a bracketed paste, the exact-box check and a
            // separate Enter. A draft in the box stops it ("fix the/bg" can no longer happen).
            let target = ITermWriter.Target(ref: ref, account: account, pid: pid, tty: "/dev/\(tty)")
            // Claude at rest, nothing asked, no draft, nobody typing, or it fails at once (lead decision on review F2); Steer
            // and the lock are checked again right before each key.
            let checks = CodeRunner.checks(ref, account, ctx, allowed: allowed)
            if case .failure(let f) = ITermWriter.shared.type(target, text: "/bg", checks: checks, mode: .failAtOnce) {
                HostLog.write("\(tag) failed: \(f.message)")
                return done(.failure(f))
            }
            // The conversation goes on under a new id, named by the old transcript's `continued-in` (spike S4).
            var next: String?
            let end = Date().addingTimeInterval(20)
            while Date() < end, next == nil {
                if let url { next = Self.continuedIn(url, from: mark) }
                if next == nil { Thread.sleep(forTimeInterval: 0.3) }
            }
            guard let sid = next else {
                return done(.failure(CommandFailure(.timedOut, "Sent /bg to the iTerm window, but the session did not move to the background. Check it at the Mac.")))
            }
            var bg: String?
            let end2 = Date().addingTimeInterval(10)
            while Date() < end2, bg == nil {
                bg = CodeRunner.agents(account, env: ctx.env, all: true)?.first { $0["sessionId"] as? String == sid }?["id"] as? String
                if bg == nil { Thread.sleep(forTimeInterval: 0.5) }
            }
            ctx.changed(account.id)
            HostLog.write("\(tag) continues as \(sid.prefix(8)) bg=\(bg ?? "?")")
            done(.success(.codeStarted(CodeStarted(session: CodeSessionRef(account: account.id, sessionID: sid), backgroundID: bg, permissionMode: nil))))
        }
    }

    // MARK: A session living in iTerm (lane tty, CODE-TTY-9, 14)

    /// Type at the Mac selects the session's window, tab and pane; Cancel ends a reply waiting for the owner.
    func iTerm(_ a: CodeITermAction, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            let ref = a.session
            if a.kind == .cancelReply {
                ITermWriter.shared.cancel(ref)
                return done(.success(.done))
            }
            guard let account = account(ref.account, ctx.env) else { return done(.failure(CommandFailure(.notFound, "That account is not on this Mac."))) }
            let (read, row) = live(ref, account, ctx.env)
            guard read else { return done(.failure(CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac."))) }
            guard let e = row else { return done(.failure(CommandFailure(.notFound, "This session is not running on the Mac."))) }
            guard let target = CodeRunner.iTermTarget(ref, e, account, ctx) else {
                return done(.failure(CommandFailure(.unsupported, "This session does not live in iTerm.")))
            }
            switch ITermWriter.shared.select(target) {
            case .success: done(.success(.done))
            case .failure(let f): done(.failure(f))
            }
        }
    }

    /// The controlling terminal's device name ("ttys001"), from the kernel.
    static func tty(of pid: Int32) -> String? {
        guard let kp = ProcessTree.info(pid) else { return nil }
        let dev = kp.kp_eproc.e_tdev
        guard dev != -1, let name = devname(dev, S_IFCHR) else { return nil }
        let s = String(cString: name)
        return s.hasPrefix("tty") ? s : nil
    }

    /// The `continued-in` entry written after `from`, if any.
    static func continuedIn(_ url: URL, from: UInt64) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        try? h.seek(toOffset: from)
        guard let data = try? h.readToEnd() else { return nil }
        for line in data.split(separator: 0x0A) where line.range(of: Data("continued-in".utf8)) != nil {
            if let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any], obj["type"] as? String == "continued-in",
               let id = obj["continuedInSessionId"] as? String, Transcripts.isSessionID(id) { return id }
        }
        return nil
    }

    // MARK: Quick controls (CODE-SAY-3, CODE-CMD-4)

    func control(_ c: CodeControl, allowed: @escaping CodeRunner.Allowed, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            let ref = c.session
            let tag = "code control \(ref.sessionID.prefix(8))"
            guard let account = account(ref.account, ctx.env), let claude = ctx.env.claudePath else {
                return done(.failure(CommandFailure(.notFound, "That account is not on this Mac.")))
            }
            let (read, row) = live(ref, account, ctx.env)
            guard read else { return done(.failure(CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac."))) }
            guard let e = row else { return done(.failure(CommandFailure(.notFound, "This session is not running on the Mac."))) }
            // A session living in iTerm: the mode by Shift+Tab through the writer, the footer read after every step
            // (lane tty, CODE-TTY-12); its model and effort stay as they are.
            if let target = CodeRunner.iTermTarget(ref, e, account, ctx) {
                if c.model != nil || c.effort != nil { return done(.failure(CommandFailure(.unsupported, ITermWriter.Say.modelCommand))) }
                guard let mode = c.mode else { return done(.success(.codeControlled(CodeControlled()))) }
                if let why = allowed() { return done(.failure(CommandFailure(.notPermitted, why))) }
                let checks = CodeRunner.checks(ref, account, ctx, allowed: allowed)
                switch ITermWriter.shared.cycleMode(target, to: mode, checks: checks) {
                case .success(let m):
                    ctx.changed(account.id)
                    HostLog.write("\(tag) iTerm mode=\(m)")
                    return done(.success(.codeControlled(CodeControlled(mode: m))))
                case .failure(let f):
                    HostLog.write("\(tag) iTerm mode: \(f.message)")
                    return done(.failure(f))
                }
            }
            guard e["kind"] as? String == "background", let bgID = e["id"] as? String else {
                return done(.failure(CommandFailure(.unsupported, "This session lives in a terminal app. Type at the Mac, or bring it here.")))
            }
            let now = CodeRunner.live(e, ref, account)
            if ctx.holds(ref) || now == .asking {
                return done(.failure(CommandFailure(.busy, "Claude is asking you something. Answer it first.")))
            }
            if c.model != nil || c.effort != nil, now == .turn {
                return done(.failure(CommandFailure(.busy, "Claude is working. Switch the model when the turn ends, or interrupt it first.")))
            }
            if let why = allowed() { return done(.failure(CommandFailure(.notPermitted, why))) }
            let screen = AttachScreen()
            guard let t = AttachTerminal(claude: claude, id: bgID, env: ctx.env.environment(for: account), size: CodeTermSize(cols: 120, rows: 40),
                                         onOutput: { screen.feed($0) }), t.waitReady() else {
                return done(.failure(CommandFailure(.failed, "Could not open the session on the Mac.")))
            }
            screen.reply = { d in _ = t.write(d) }
            defer { t.detach() }
            var result = CodeControlled()
            if let mode = c.mode {
                switch Self.cycleMode(to: mode, t: t, screen: screen, guardOK: { !ctx.holds(ref) && allowed() == nil }) {
                case .success(let m): result.mode = m
                case .failure(let f): HostLog.write("\(tag) mode: \(f.message)"); return done(.failure(f))
                }
            }
            if c.model != nil || c.effort != nil {
                let models = (try? commands(ref).get()).flatMap { v -> [CodeModelOption]? in
                    if case .codeCommands(let l) = v { return l.models } else { return nil }
                } ?? []
                switch Self.pickModel(c.model, effort: c.effort, models: models, t: t, screen: screen,
                                      guardOK: { !ctx.holds(ref) && allowed() == nil }) {
                case .success(let said): result.said = said
                case .failure(let f): HostLog.write("\(tag) model: \(f.message)"); return done(.failure(f))
                }
            }
            ctx.changed(account.id)
            HostLog.write("\(tag) done mode=\(result.mode ?? "-") model=\(c.model ?? "-") effort=\(c.effort ?? "-")")
            done(.success(.codeControlled(result)))
        }
    }

    /// The footer Claude Code draws under its prompt names the mode ("⏸ manual mode on").
    static func modeOnScreen(_ text: String) -> String? {
        let t = text.lowercased()
        if t.contains("bypass permissions on") { return "bypassPermissions" }
        if t.contains("accept edits on") { return "acceptEdits" }
        if t.contains("plan mode on") { return "plan" }
        if t.contains("auto mode on") { return "auto" }
        if t.contains("manual mode on") { return "default" }
        return nil
    }

    /// Shift+Tab, the terminal's own way, until the footer names the mode; at most one full turn of the cycle.
    static func cycleMode(to want: String, t: AttachTerminal, screen: AttachScreen, guardOK: () -> Bool) -> Result<String, CommandFailure> {
        let target = want == "manual" ? "default" : want
        for _ in 0..<7 {
            let now = modeOnScreen(screen.footer())
            if now == target { return .success(target) }
            guard guardOK() else { return .failure(CommandFailure(.busy, "Claude started asking something, so the mode was left as it was.")) }
            let before = screen.changes
            _ = t.write(screen.kittyFlags > 0 ? "\u{1b}[9;2u" : "\u{1b}[Z")
            _ = screen.waitChange(after: before, timeout: 1.5)
            Thread.sleep(forTimeInterval: 0.25)
        }
        let now = modeOnScreen(screen.footer())
        if now == target { return .success(target) }
        return .failure(CommandFailure(.unsupported, "Claude Code does not offer that mode in this session\(now.map { " (it is in \(CodeControls.modeWord($0)))" } ?? "")."))
    }

    static func modeWord(_ m: String) -> String {
        switch m {
        case "default": "Manual"
        case "acceptEdits": "Accept edits"
        case "plan": "Plan"
        case "auto": "Auto"
        case "bypassPermissions": "Skip permissions"
        default: m
        }
    }

    /// Claude Code's `/model` picker, driven by its own keys: arrows to the row, ←/→ for effort, then `s`, "use this
    /// session only" (Enter would make it the account's default, review r1 F15, so Enter is pressed only on the
    /// "Switch model?" confirmation). Every step is checked on the screen before the next key.
    static func pickModel(_ model: String?, effort: String?, models: [CodeModelOption], t: AttachTerminal, screen: AttachScreen,
                          guardOK: () -> Bool) -> Result<String, CommandFailure> {
        func esc() { _ = t.write("\u{1b}"); Thread.sleep(forTimeInterval: 0.3) }
        guard guardOK() else { return .failure(CommandFailure(.busy, "Claude started asking something, so nothing was changed.")) }
        _ = t.write("\u{1b}[200~/model\u{1b}[201~")
        Thread.sleep(forTimeInterval: 0.5)
        _ = t.write("\r")
        guard screen.waitFor({ $0.contains("Select model") }, timeout: 6) else {
            esc()
            return .failure(CommandFailure(.failed, "Claude Code's model picker did not open."))
        }
        Thread.sleep(forTimeInterval: 0.3)
        // The row to stand on: the asked model, else the one in use (marked ✔).
        let rows = Picker.rows(screen.text())
        guard !rows.isEmpty else { esc(); return .failure(CommandFailure(.failed, "Could not read Claude Code's model picker.")) }
        let targetRow: Int
        if let model {
            let name = models.first { $0.value == model }?.displayName ?? model
            guard let r = rows.first(where: { Picker.same($0.label, name) || Picker.same($0.label, model) }) else {
                esc()
                return .failure(CommandFailure(.unsupported, "\(name) is not in the picker's first page. Pick it in the Terminal tab."))
            }
            targetRow = r.number
        } else {
            guard let r = rows.first(where: \.current) ?? rows.first(where: \.selected) else { esc(); return .failure(CommandFailure(.failed, "Could not read Claude Code's model picker.")) }
            targetRow = r.number
        }
        for _ in 0..<12 {
            guard let at = Picker.rows(screen.text()).first(where: \.selected)?.number else { break }
            if at == targetRow { break }
            let before = screen.changes
            _ = t.write(at < targetRow ? "\u{1b}[B" : "\u{1b}[A")
            _ = screen.waitChange(after: before, timeout: 1)
            Thread.sleep(forTimeInterval: 0.12)
        }
        guard Picker.rows(screen.text()).first(where: \.selected)?.number == targetRow else {
            esc()
            return .failure(CommandFailure(.failed, "Could not reach that model in Claude Code's picker. Nothing was changed."))
        }
        if let effort {
            let want = Picker.effortKey(effort)
            let order = ["low", "medium", "high", "xhigh", "max"]
            for _ in 0..<10 {
                guard let now = Picker.effort(screen.text()) else { break }
                if now == want { break }
                guard let i = order.firstIndex(of: now), let j = order.firstIndex(of: want) else { break }
                let before = screen.changes
                _ = t.write(i < j ? "\u{1b}[C" : "\u{1b}[D")
                _ = screen.waitChange(after: before, timeout: 1)
                Thread.sleep(forTimeInterval: 0.12)
            }
            guard Picker.effort(screen.text()) == want else {
                esc()
                return .failure(CommandFailure(.unsupported, "That model does not offer \(effort) effort. Nothing was changed."))
            }
        }
        guard guardOK() else { esc(); return .failure(CommandFailure(.busy, "Claude started asking something, so nothing was changed.")) }
        let before = screen.changes
        _ = t.write("s")
        _ = screen.waitChange(after: before, timeout: 2)
        Thread.sleep(forTimeInterval: 0.4)
        // Switching models may ask once more (the cached conversation is read again); "Yes" is the first choice.
        if screen.text().contains("Switch model?") {
            guard Picker.rows(screen.text()).first(where: \.selected)?.label.lowercased().hasPrefix("yes") == true else {
                esc(); esc()
                return .failure(CommandFailure(.failed, "Claude Code asked something Ferry did not expect. Nothing was changed."))
            }
            _ = t.write("\r")
        }
        guard screen.waitFor({ $0.contains("for this session only") || $0.contains("Kept model") }, timeout: 6) else {
            esc()
            return .failure(CommandFailure(.failed, "Claude Code did not confirm the switch. Check the session's model in the Terminal tab."))
        }
        let said = screen.text().split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .last { $0.contains("for this session only") || $0.contains("Kept model") }
        return .success((said ?? "").replacingOccurrences(of: "⎿", with: "").trimmingCharacters(in: .whitespaces))
    }

    /// Reading Claude Code's pickers as drawn: "❯ 4.  Sonnet 5.5   Most efficient…", "5.  Haiku 5.5 ✔".
    enum Picker {
        struct Row { var number: Int; var label: String; var selected: Bool; var current: Bool }

        static func rows(_ text: String) -> [Row] {
            var out: [Row] = []
            for raw in text.split(separator: "\n") {
                var l = raw.trimmingCharacters(in: .whitespaces)
                var selected = false
                if l.hasPrefix("❯") { selected = true; l = String(l.dropFirst()).trimmingCharacters(in: .whitespaces) }
                guard let dot = l.firstIndex(of: "."), let n = Int(l[..<dot]), n > 0, n < 20 else { continue }
                let rest = l[l.index(after: dot)...].trimmingCharacters(in: .whitespaces)
                let label = rest.components(separatedBy: "  ").first?.trimmingCharacters(in: .whitespaces) ?? rest
                let current = label.contains("✔")
                out.append(Row(number: n, label: label.replacingOccurrences(of: "✔", with: "").trimmingCharacters(in: .whitespaces),
                               selected: selected, current: current))
            }
            return out
        }

        static func same(_ a: String, _ b: String) -> Bool {
            let f = { (s: String) in s.lowercased().filter { $0.isLetter || $0.isNumber } }
            return !f(a).isEmpty && (f(a) == f(b) || f(a).hasPrefix(f(b)) && f(b).count >= 4)
        }

        /// "◐ Medium effort (default) ←/→ to adjust" → "medium".
        static func effort(_ text: String) -> String? {
            for raw in text.split(separator: "\n") where raw.contains("effort") && raw.contains("←") {
                let words = raw.lowercased().components(separatedBy: " effort").first ?? ""
                let w = words.split(separator: " ").suffix(2).joined(separator: " ")
                return effortKey(w)
            }
            return nil
        }

        static func effortKey(_ s: String) -> String {
            let t = s.lowercased().filter { $0.isLetter }
            if t.hasSuffix("extrahigh") || t.hasSuffix("xhigh") { return "xhigh" }
            for k in ["low", "medium", "high", "max"] where t.hasSuffix(k) { return k }
            return t
        }
    }
}

/// Attach's screen, drawn by Ferry's own emulator (FerryKit `Terminal/`), so a quick control can see what Claude Code
/// shows before pressing the next key. Answers attach's queries as the phone does.
final class AttachScreen: @unchecked Sendable {
    private let lock = NSLock()
    private let emulator = TerminalEmulator(cols: 120, rows: 40)
    var reply: (@Sendable (Data) -> Void)?

    init() {
        emulator.respond = { [weak self] d in self?.reply?(d) }
    }

    func feed(_ d: Data) {
        lock.lock()
        emulator.feed(d)
        lock.unlock()
    }

    var changes: Int { lock.lock(); defer { lock.unlock() }; return emulator.changes }
    var kittyFlags: Int { lock.lock(); defer { lock.unlock() }; return emulator.kittyFlags }
    func text() -> String { lock.lock(); defer { lock.unlock() }; return emulator.text() }

    /// The last lines, where Claude Code draws the mode.
    func footer() -> String {
        let lines = text().split(separator: "\n", omittingEmptySubsequences: false)
        return lines.suffix(6).joined(separator: "\n")
    }

    func waitChange(after: Int, timeout: TimeInterval) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if changes != after { return true }
            usleep(30_000)
        }
        return false
    }

    func waitFor(_ ok: (String) -> Bool, timeout: TimeInterval) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if ok(text()) { return true }
            usleep(60_000)
        }
        return false
    }
}
