import Foundation
import FerryKit

/// Ferry Host's Claude Code service (PRD-code section 9): hook calls in, held asks, the session list, withdrawals,
/// and answers from phones. Everything lives on `queue`.
final class CodeService: @unchecked Sendable {
    let queue = DispatchQueue(label: "ferry.host.code")
    private let runner = DispatchQueue(label: "ferry.host.code.agents", qos: .utility)
    weak var core: HostCore?

    private var env = ClaudeEnvironment(claudePath: nil, version: nil, environment: [:], accounts: [])
    private var fileStates: [HookInstaller.FileState] = []
    private var server: HookServer?
    private var timer: DispatchSourceTimer?

    /// A prompt Ferry holds while a phone decides (CODE-ASK-3).
    private struct Hold {
        var ask: CodeAsk
        let call: HookCall
        let hook: [String: Any]
        let watch: TranscriptWatch?
        let started: Date
    }
    private var holds: [String: Hold] = [:]
    private var order: [String] = []

    /// A phone's answer written to the hook, waiting for the transcript to say whether it won (CODE-ASK-2).
    private struct Confirm {
        let watch: TranscriptWatch
        let phone: String
        let until: Date
    }
    private var confirms: [String: Confirm] = [:]
    private var withdrawn: [CodeWithdrawal] = []

    /// One session seen in `claude agents --json` (CODE-LIST-1).
    private struct Track {
        var info: CodeSessionInfo
        var transcript: URL?
        var summary: Transcript.Summary?
        var pid: Int32?
        /// The short background id (`claude attach <id>`), for background sessions.
        var bgID: String?
    }
    private var tracks: [String: Track] = [:]
    /// When each account's list was last read, and accounts a hook just touched.
    private var lastRead: [String: Date] = [:]
    private var dirty: Set<String> = []
    private var reading: Set<String> = []
    private var lastEvent: [String: Date] = [:]
    /// Phones (by control session) that show Code now: the list is read every 4 s for them.
    private var watchers: Set<ObjectIdentifier> = []
    private var publishQueued = false

    // C2 (PRD-code 6.4 to 6.6): conversations, follows, replies and starts.
    let codex = CodexSessions()
    private let conversations = ConversationCache()
    private var follows: CodeFollows!
    private var actions: CodeRunner!
    private var controls: CodeControls!
    /// Where the work is and the watchdog (lane rest, PRD-code 6.12, 6.13).
    private let watchdog = CodeWatchdog(directory: HookInstaller.support)
    private var lastReview = Date.distantPast
    /// Starts waiting on the owner's answer at the Mac, newest first (on `queue`).
    private var macAnswers: [MacAnswer] = []

    init() {
        follows = CodeFollows(backgroundID: { [unowned self] ref in
            self.queue.sync { self.tracks["\(ref.account)/\(ref.sessionID)"]?.bgID }
        }, running: { [unowned self] ref, step in self.followedStep(ref, step) })
        actions = CodeRunner(context: { [unowned self] in self.runnerContext() })
        controls = CodeControls(context: { [unowned self] in self.runnerContext() })
    }

    // MARK: Start

    func start() {
        refreshEnvironment()
        // Photos from earlier replies past their time (lane threads, spike S14).
        CodePhotos.startSweeping()
        queue.async { [self] in
            let s = HookServer(path: HookInstaller.socketPath.path, onCall: { [weak self] call in self?.queue.async { self?.handle(call) } },
                               onMCP: { [weak self] conn in self?.serveMCP(conn) })
            watchdog.ended = { [weak self] key, line in self?.watchEnded(key, line) }
            do { try s.start(); server = s } catch { HostLog.write("code hook socket failed: \(error)") }
            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now() + 0.25, repeating: 0.25, leeway: .milliseconds(50))
            t.setEventHandler { [weak self] in self?.tick() }
            timer = t
            t.resume()
            publish()
        }
    }

    /// Re-reads `claude`, the accounts and the hook state (Settings opened, Connect, Remove).
    /// The login shell takes a second or two, so it runs off the service's queue.
    func refreshEnvironment(done: (@Sendable () -> Void)? = nil) {
        runner.async { [weak self] in
            let e = ClaudeEnvironment.read()
            let files = HookInstaller.states(for: e.accounts)
            HostLog.write("code claude=\(e.claudePath ?? "none") version=\(e.version ?? "?") accounts=\(e.accounts.map { "\($0.name)=\($0.id)" }.joined(separator: ","))")
            self?.queue.async {
                guard let self else { return }
                self.env = e
                self.fileStates = files
                for a in e.accounts { self.dirty.insert(a.id) }
                self.publish()
                done?()
            }
        }
    }

    // MARK: What the Mac's own screens show

    struct MacView: Sendable, Equatable {
        var claudePath: String?
        var version: String?
        var versionSupported: Bool
        var files: [HookInstaller.FileState]
        var accounts: [ClaudeAccount]
        var lastEvent: [String: Date]
        var helperRuns: Bool
        var waiting: Int
        var sessions: Int
        /// Starts that wait on the owner's answer to Claude Code, offered as Answer at the Mac (lane new-session).
        var atMac: [MacAnswer] = []
    }

    /// A start Claude Code would not make without the owner's answer (its trust question, the home folder, its warning
    /// about skipped permissions), refused on a phone that could not show the question. One click in Ferry Host's
    /// menu runs the same launch in his own terminal, where Claude Code asks him; Ferry never answers it.
    struct MacAnswer: Sendable, Equatable, Identifiable {
        let id: UUID
        let account: String
        let folder: String
        /// The launch as one shell line (`ClaudeStart.shellLine`).
        let line: String
        let at: Date
    }

    /// Read on the main thread for the menu and Settings; the service's queue never waits on the main thread.
    func macView() -> MacView {
        queue.sync {
            MacView(claudePath: env.claudePath, version: env.version, versionSupported: env.versionSupported, files: fileStates,
                    accounts: env.accounts, lastEvent: lastEvent, helperRuns: HookInstaller.helperRuns, waiting: order.count,
                    sessions: tracks.values.filter { $0.info.state != .stopped }.count,
                    atMac: macAnswers.filter { Date().timeIntervalSince($0.at) < Self.macAnswerLife })
        }
    }

    /// Ferry's progress tool per account (CODE-PROG-6), for Settings.
    func progressStates() -> [ProgressInstaller.State] { ProgressInstaller.states(queue.sync { env.accounts }) }
    func progressPreview() -> String { ProgressInstaller.preview(queue.sync { env.accounts }) }
    /// The owner's click in Settings: the server and the CLAUDE.md line for every account.
    func addProgressTool() throws {
        let e = queue.sync { env }
        try ProgressInstaller.add(e.accounts, env: e)
    }

    func connect(file: URL, done: (@Sendable () -> Void)? = nil) throws {
        try HookInstaller.connect(file: file)
        refreshEnvironment(done: done)
    }

    func remove(file: URL, done: (@Sendable () -> Void)? = nil) throws {
        try HookInstaller.remove(file: file)
        refreshEnvironment(done: done)
    }

    // MARK: Hook calls

    private func handle(_ call: HookCall) {
        guard let hook = (try? JSONSerialization.jsonObject(with: call.body)) as? [String: Any] else {
            if call.blocking { call.reply(Data()) }
            return
        }
        let event = hook["hook_event_name"] as? String ?? "?"
        guard let account = env.account(forConfig: call.config) ?? accountFromTranscript(hook["transcript_path"] as? String) else {
            HostLog.write("code hook \(event) from an unknown account \(call.config); no decision")
            if call.blocking { call.reply(Data()) }
            return
        }
        lastEvent[account.id] = Date()
        dirty.insert(account.id)
        let session = hook["session_id"] as? String ?? ""
        let tool = hook["tool_name"] as? String ?? ""
        switch event {
        case "PermissionRequest":
            hold(call, hook: hook, account: account)
            return
        case "TaskCreated", "TaskCompleted":
            watchdog.task("\(account.id)/\(session)", created: event == "TaskCreated")
            publish()
        case "StopFailure", "Notification":
            watchdog.event("\(account.id)/\(session)", event, hook)
            publish()
        case "PostToolUse", "PermissionDenied":
            // A held call that ran (or was blocked by auto mode) was answered elsewhere; the transcript names the
            // outcome, so these only make the watch look now.
            let digest = Transcript.digest(hook["tool_input"] ?? [:])
            for (id, h) in holds where h.ask.sessionID == session && h.ask.tool == tool && h.ask.digest == digest {
                resolveHold(id, reason: .answeredOnMac, outcome: event == "PostToolUse" ? .allowed : .denied)
            }
        default:
            break
        }
        if call.blocking { call.reply(Data()) }
    }

    private func accountFromTranscript(_ path: String?) -> ClaudeAccount? {
        guard let path else { return nil }
        return env.accounts.first { path.hasPrefix($0.projects.path + "/") }
    }

    /// Does any paired phone have the Claude Code grant? Without one, Ferry holds nothing: the terminal's prompt
    /// carries on alone, and a background session is no worse off than without Ferry.
    private var anyPhoneGranted: Bool {
        #if DEBUG
        if Self.testHooks { return true }
        #endif
        return core?.trust.all.contains { !$0.blocked && $0.permissions.contains(.codeAnswer) } ?? false
    }

    #if DEBUG
    /// Test runs (FERRY_TEST_HOOKS=1): hold for the test phone, and write each snapshot where the race script reads it.
    static let testHooks = ProcessInfo.processInfo.environment["FERRY_TEST_HOOKS"] == "1"
    static var testSnapshotFile: URL { HookInstaller.support.appendingPathComponent("test-code-snapshot.json") }
    #endif

    private func hold(_ call: HookCall, hook: [String: Any], account: ClaudeAccount) {
        guard anyPhoneGranted, call.blocking else {
            call.reply(Data())
            return
        }
        let sessionID = hook["session_id"] as? String ?? ""
        let key = "\(account.id)/\(sessionID)"
        let transcript = (hook["transcript_path"] as? String).map { URL(fileURLWithPath: $0) }
        var track = tracks[key]
        let summary = track?.summary ?? transcript.map { Transcript.summary($0) }
        let runsIn = track?.info.place ?? place(pid: call.claudePID)
        let kind: CodeSessionInfo.Kind = track?.info.kind ?? (runsIn == "Background" ? .background : .interactive)
        let title = track?.info.title ?? summary?.title ?? summary?.lastPrompt.map { String($0.prefix(80)) } ?? "Claude Code session"
        let id = UUID().uuidString
        let ask = CodeAsks.make(id: id, hook: hook, context: .init(account: account, sessionTitle: title, branch: summary?.branch,
                                                                    place: runsIn, kind: kind, modeBeforePlan: summary?.modeBeforePlan),
                                arrived: call.arrived)
        let watch = transcript.map { TranscriptWatch(url: $0, tool: ask.tool, digest: ask.digest) }
        holds[id] = Hold(ask: ask, call: call, hook: hook, watch: watch, started: Date())
        order.append(id)
        if track == nil {
            track = Track(info: CodeSessionInfo(account: account.id, sessionID: sessionID, title: title, folder: ask.folder,
                                                branch: ask.branch, kind: kind, place: runsIn, state: .needsYou, since: Date()),
                          transcript: transcript, summary: summary, pid: call.claudePID)
        }
        track?.info.state = .needsYou
        tracks[key] = track
        HostLog.write("code ask \(id.prefix(8)) \(ask.kind) \(ask.tool) account=\(account.name) session=\(sessionID.prefix(8))")
        // Lane push: the lock screen hears of it through Apple, sealed to each phone (CODE-NOTE-2).
        core?.push.askArrived(ask, accountName: account.name, open: order)
        // Ferry's own limit, under the hook's 15 minutes (CODE-ASK-3).
        queue.asyncAfter(deadline: .now() + 600) { [weak self] in
            guard let self, self.holds[id] != nil else { return }
            self.resolveHold(id, reason: .heldTooLong, outcome: .unknown)
        }
        publish()
    }

    /// Lets go of a held ask: the hook gets no decision (the terminal carries on as without Ferry) and the phone is told why.
    private func resolveHold(_ id: String, reason: CodeWithdrawal.Reason, outcome: CodeWithdrawal.Outcome, by: String? = nil) {
        guard let h = holds.removeValue(forKey: id) else { return }
        order.removeAll { $0 == id }
        dirty.insert(h.ask.account)
        h.call.reply(Data())
        addWithdrawal(CodeWithdrawal(askID: id, reason: reason, outcome: outcome, by: by, at: Date()))
        HostLog.write("code ask \(id.prefix(8)) withdrawn \(reason) \(outcome)")
        core?.push.asksGone([id])
        publish()
    }

    private func addWithdrawal(_ w: CodeWithdrawal) {
        withdrawn.removeAll { $0.askID == w.askID }
        withdrawn.insert(w, at: 0)
        let cutoff = Date().addingTimeInterval(-60)
        withdrawn.removeAll { $0.at < cutoff }
        if withdrawn.count > 30 { withdrawn.removeLast(withdrawn.count - 30) }
    }

    // MARK: Answers from phones

    struct Asker: Sendable {
        var phoneName: String
        var permissions: Permissions
        var macLocked: Bool
    }

    func answer(_ a: CodeAnswer, from asker: Asker) -> Result<ReplyValue, CommandFailure> {
        queue.sync { () -> Result<ReplyValue, CommandFailure> in
            guard let h = holds[a.askID], h.ask.digest == a.digest else {
                // Too late: the session moved on or someone answered first; never applied late (CODE-ASK-3).
                let w = withdrawn.first { $0.askID == a.askID }
                let why: String
                switch w?.reason {
                case .answeredOnMac?: why = "Answered on the Mac first. Nothing was sent."
                case .answeredByPhone?: why = "Answered on \(w?.by ?? "another phone") first. Nothing was sent."
                case .countdownBlocked?: why = "Claude Code blocked it when the countdown ran out. Nothing was sent."
                case .answeredHere? where w?.by != asker.phoneName: why = "Answered on \(w?.by ?? "another phone") first. Nothing was sent."
                default: why = "This is no longer waiting. Nothing was sent."
                }
                return .failure(CommandFailure(.notFound, why))
            }
            let steer = a.decision.needsSteer(offered: h.ask.questions)
            if steer, !asker.permissions.contains(.codeSteer) {
                return .failure(CommandFailure(.notPermitted, "That answer puts your own words or settings into the session, which needs Steer. Turn on Steer for this phone at the Mac."))
            }
            if asker.macLocked, steer || !asker.permissions.contains(.codeWhileLocked) {
                return .failure(CommandFailure(.locked, steer ? "The Mac is locked. Answers in your own words wait until it is unlocked."
                                                              : "The Mac is locked. Turn on \"Also while the Mac is locked\" for this phone to answer now."))
            }
            if let why = h.ask.answerAtMac { return .failure(CommandFailure(.unsupported, why)) }
            switch a.decision {
            case .allowOnce, .allowAlways, .allowAndAuto:
                if h.ask.input?.truncated == true {
                    return .failure(CommandFailure(.unsupported, "This is too long to show whole on the phone, so it can only be allowed at the Mac."))
                }
            default: break
            }
            let data = CodeAsks.reply(a.decision, hook: h.hook, phoneName: asker.phoneName)
            holds[a.askID] = nil
            order.removeAll { $0 == a.askID }
            dirty.insert(h.ask.account)
            let reached = h.call.reply(data)
            let outcome: CodeWithdrawal.Outcome
            switch a.decision {
            case .deny, .keepPlanning: outcome = .denied
            default: outcome = .allowed
            }
            addWithdrawal(CodeWithdrawal(askID: a.askID, reason: .answeredHere, outcome: outcome, by: asker.phoneName, at: Date()))
            if let w = h.watch { confirms[a.askID] = Confirm(watch: w, phone: asker.phoneName, until: Date().addingTimeInterval(15)) }
            HostLog.write("code ask \(a.askID.prefix(8)) answered by \(asker.phoneName): \(a.decision.logWord) reached=\(reached)")
            core?.push.asksGone([a.askID])
            core?.codeAnswered(phoneName: asker.phoneName, text: CodeAsks.phrase(a.decision, ask: h.ask))
            publish()
            return .success(.done)
        }
    }

    // MARK: Watching

    func setWatching(_ session: ObjectIdentifier, _ on: Bool) {
        queue.async { [self] in
            if on {
                watchers.insert(session)
                for a in env.accounts { dirty.insert(a.id) }
            } else {
                watchers.remove(session)
            }
        }
    }

    func watchCodex(_ session: ObjectIdentifier, _ on: Bool) {
        codex.watch(session, on: on) { [weak self] in self?.republish() }
    }

    func sessionEnded(_ session: ObjectIdentifier) {
        watchCodex(session, false)
        queue.async { [self] in watchers.remove(session) }
        follows.stop(session)
    }

    func snapshot() -> CodeSnapshot { queue.sync { makeSnapshot() } }

    /// For History (CODE-HOST-4): the account's name and the session's title, as the service knows them now.
    func describe(account id: String, session: String?) -> (account: String, title: String?) {
        if id == CodeSessionRef.codexAccount { return ("Codex", nil) }
        return queue.sync {
            let name = env.accounts.first { $0.id == id }?.name ?? id
            let title = session.flatMap { s in tracks["\(id)/\(s)"]?.info.title ?? holds.values.first { $0.ask.account == id && $0.ask.sessionID == s }?.ask.sessionTitle }
            return (name, title)
        }
    }

    /// The ask a phone is answering, read before the answer so History can name its tool and session.
    func heldAsk(_ askID: String) -> CodeAsk? { queue.sync { holds[askID]?.ask } }

    private func tick() {
        let now = Date()
        // Held asks: did the terminal answer, the countdown run out, or the session go away? (CODE-ASK-2, 3)
        for (id, h) in holds {
            if let r = h.watch?.poll(bareCounts: true), case let .answered(accepted, source, countdown, _) = r {
                if countdown { resolveHold(id, reason: .countdownBlocked, outcome: .denied) }
                else { resolveHold(id, reason: .answeredOnMac, outcome: accepted ? .allowed : .denied) }
                _ = source
                continue
            }
            if h.call.claudePID > 0, kill(h.call.claudePID, 0) != 0, errno == ESRCH {
                resolveHold(id, reason: .sessionEnded, outcome: .unknown)
            }
        }
        // Phone answers: which answer won, per the transcript.
        for (id, c) in confirms {
            if let r = c.watch.poll(), case let .answered(accepted, source, countdown, _) = r {
                confirms[id] = nil
                let ours = source == "hook" && !countdown
                addWithdrawal(CodeWithdrawal(askID: id, reason: ours ? .answeredHere : (countdown ? .countdownBlocked : .answeredOnMac),
                                             outcome: accepted ? .allowed : .denied, by: ours ? c.phone : nil, at: Date()))
                HostLog.write("code ask \(id.prefix(8)) confirmed \(ours ? "phone" : "mac") \(accepted ? "allowed" : "denied") source=\(source)")
                publish()
            } else if now > c.until {
                confirms[id] = nil
            }
        }
        readListsIfDue(now)
        // The watchdog looks every 30 s as well as on every list read (CODE-WATCH-3).
        if now.timeIntervalSince(lastReview) > 30 { review(now) }
    }

    private func review(_ now: Date = Date()) {
        lastReview = now
        if watchdog.review(liveForWatchdog(), now: now) { publish() }
    }

    private func liveForWatchdog() -> [CodeWatchdog.Live] {
        tracks.map { CodeWatchdog.Live(key: $0.key, info: $0.value.info, summary: $0.value.summary, pid: $0.value.pid) }
    }

    /// One line in History when a watch ends (CODE-WATCH-8).
    private func watchEnded(_ key: String, _ line: String) {
        guard let core else { return }
        let parts = key.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: false)
        let account = env.accounts.first { $0.id == String(parts.first ?? "") }?.name ?? String(parts.first ?? "")
        core.codeHistory.add(CodeHistory.Entry(id: UUID(), at: Date(), phoneID: "", phoneName: "Ferry Host", kind: .watch, account: account,
                                               sessionID: parts.count > 1 ? String(parts[1]) : nil, title: tracks[key]?.info.title,
                                               tool: nil, digest: nil, decision: "watched: \(line)", ok: true, note: nil))
    }

    /// Watch this session by hand, or stop (CODE-WATCH-1).
    func watchSession(_ ref: CodeSessionRef, _ on: Bool) {
        queue.async { [self] in
            watchdog.setByHand("\(ref.account)/\(ref.sessionID)", on)
            review()
            publish()
        }
    }

    // MARK: Ferry's MCP server: report_progress (CODE-PROG-6, spike S12)

    nonisolated(unsafe) static let progressTool: [String: Any] = [
        "name": "report_progress",
        "description": "Tell Hatim's phone where this work stands, so he does not have to ask. Call it when a step finishes or the plan changes, not more than once a minute. Ferry shows it as your own count, apart from anything it counts itself.",
        "inputSchema": [
            "type": "object",
            "properties": [
                "step": ["type": "string", "description": "The step you are on now, in a few words"],
                "finished": ["type": "string", "description": "The step you just finished, in a few words, if one did"],
                "done": ["type": "integer", "description": "Steps finished so far"],
                "total": ["type": "integer", "description": "Steps planned in all, as you see them now"],
                "next_visible": ["type": "string", "description": "The next thing Hatim will be able to see or try"],
                "estimate": ["type": "string", "description": "Your estimate of the time left, if you have one"],
            ],
            "required": ["step", "done", "total"],
        ] as [String: Any],
    ]

    private func serveMCP(_ conn: MCPConnection) {
        conn.run { [weak self] req in
            guard let self else { return nil }
            let id = req["id"]
            func ok(_ result: [String: Any]) -> [String: Any]? { id.map { ["jsonrpc": "2.0", "id": $0, "result": result] } }
            switch req["method"] as? String {
            case "initialize":
                let version = (req["params"] as? [String: Any])?["protocolVersion"] as? String ?? "2025-06-18"
                return ok(["protocolVersion": version, "capabilities": ["tools": [String: Any]()], "serverInfo": ["name": "ferry", "version": "1.0"]])
            case "tools/list":
                return ok(["tools": [Self.progressTool]])
            case "tools/call":
                let params = req["params"] as? [String: Any] ?? [:]
                guard params["name"] as? String == "report_progress" else {
                    return id.map { ["jsonrpc": "2.0", "id": $0, "error": ["code": -32602, "message": "Unknown tool"]] }
                }
                let text = self.progressCall(conn, params["arguments"] as? [String: Any] ?? [:])
                return ok(["content": [["type": "text", "text": text]]])
            case "ping":
                return ok([:])
            default:
                return id.map { ["jsonrpc": "2.0", "id": $0, "error": ["code": -32601, "message": "No such method"]] }
            }
        }
    }

    /// Finds the session by the Claude Code process that runs the server, then records the report. Off the queue.
    private func progressCall(_ conn: MCPConnection, _ args: [String: Any]) -> String {
        let pid = conn.claudePID
        var key = queue.sync { tracks.first { $0.value.pid == pid }?.key }
        if key == nil {
            let e = queue.sync { env }
            let candidates = e.account(forConfig: conn.config).map { [$0] } ?? e.accounts
            for a in candidates {
                if let row = CodeRunner.agents(a, env: e, all: false)?.first(where: { ($0["pid"] as? Int).map(Int32.init) == pid }),
                   let sid = row["sessionId"] as? String {
                    key = "\(a.id)/\(sid)"
                    queue.async { [self] in dirty.insert(a.id) }
                    break
                }
            }
        }
        guard let key else {
            HostLog.write("code progress from pid \(pid): no session found")
            return "Ferry could not tell which session this is, so nothing was shown."
        }
        let text = queue.sync { () -> String in
            let t = watchdog.report(key, args)
            review()
            publish()
            return t
        }
        HostLog.write("code progress \(key.split(separator: "/").last?.prefix(8) ?? "") \(args["done"] ?? "?")/\(args["total"] ?? "?")")
        return text
    }

    /// CODE-LIST-1's rhythm: at once after a hook event; every 4 s while a phone shows Code (accounts with live
    /// sessions), every 20 s for the rest and while a granted phone is connected; otherwise never. One read costs
    /// about 100 ms of CPU (spike S9).
    private func readListsIfDue(_ now: Date) {
        var connected = core?.codeConnectedCount() ?? 0
        var watching = !watchers.isEmpty
        #if DEBUG
        // Test runs read the list as if a phone showed Code, so the snapshot file carries the rows (C2 checks `latest`).
        if Self.testHooks { connected = max(connected, 1); watching = true }
        #endif
        for a in env.accounts where !reading.contains(a.id) {
            let last = lastRead[a.id] ?? .distantPast
            let live = tracks.values.contains { $0.info.account == a.id && $0.info.state != .stopped }
            var due = dirty.contains(a.id) && now.timeIntervalSince(last) > 0.3
            if watching { due = due || now.timeIntervalSince(last) > (live ? 4 : 20) }
            else if connected > 0 { due = due || now.timeIntervalSince(last) > 20 }
            // A running watchdog reads every 20 s too (CODE-LIST-1); with nobody to show it to and nothing watched,
            // no read at all, however busy the sessions are ("never otherwise").
            if watchdog.anyWatch, connected == 0 { due = due || now.timeIntervalSince(last) > 20 }
            guard due, connected > 0 || watchdog.anyWatch else { continue }
            dirty.remove(a.id)
            reading.insert(a.id)
            lastRead[a.id] = now
            readList(a)
        }
    }

    private func readList(_ account: ClaudeAccount) {
        guard let claude = env.claudePath else { reading.remove(account.id); return }
        let envVars = env.environment(for: account)
        runner.async { [weak self] in
            let (code, out) = CodeProcess.run(claude, ["agents", "--json", "--all"], env: envVars, timeout: 10)
            let list = code == 0 ? (try? JSONSerialization.jsonObject(with: Data(out.utf8))) as? [[String: Any]] : nil
            self?.queue.async { self?.apply(list, account: account) }
        }
    }

    private func apply(_ list: [[String: Any]]?, account: ClaudeAccount) {
        reading.remove(account.id)
        guard let list else { return }
        var seen: Set<String> = []
        for e in list {
            guard let sid = e["sessionId"] as? String else { continue }
            let key = "\(account.id)/\(sid)"
            seen.insert(key)
            var t = tracks[key]
            let kind: CodeSessionInfo.Kind = (e["kind"] as? String) == "background" ? .background : .interactive
            let pid = (e["pid"] as? Int).map(Int32.init)
            if t?.transcript == nil { t?.transcript = Transcripts.find(sessionID: sid, in: account) }
            let url = t?.transcript ?? Transcripts.find(sessionID: sid, in: account)
            var summary = t?.summary
            if let url {
                let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
                let size = (attrs?[.size] as? UInt64) ?? 0
                if summary == nil || summary?.size != size { summary = Transcript.summary(url) }
            }
            let place = kind == .background ? "Background" : (t?.info.place ?? self.place(pid: pid ?? 0))
            let held = holds.values.first { $0.ask.account == account.id && $0.ask.sessionID == sid }
            // Claude Code's own status for the session (`shell` between turns with background shells, spike S16).
            let file = Transcript.liveStatus(pid: pid ?? 0, sessionID: sid, in: account)
            let (state, waiting, latest) = Self.state(entry: e, kind: kind, summary: summary, held: held?.ask, file: file)
            let title = summary?.title ?? (e["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                ?? summary?.lastPrompt.map { String($0.prefix(80)) } ?? "Claude Code session"
            let started = Date(timeIntervalSince1970: (e["startedAt"] as? Double ?? 0) / 1000)
            let since = (t?.info.state == state) ? (t?.info.since ?? started) : (t == nil ? (summary?.modified ?? started) : Date())
            let info = CodeSessionInfo(account: account.id, sessionID: sid, title: title, folder: e["cwd"] as? String ?? "",
                                       branch: summary?.branch, kind: kind, place: place, state: state, waitingFor: waiting,
                                       latest: latest, since: since, permissionMode: summary?.permissionMode, model: summary?.model)
            tracks[key] = Track(info: info, transcript: url, summary: summary, pid: pid,
                                bgID: kind == .background ? e["id"] as? String : nil)
        }
        for key in tracks.keys where key.hasPrefix(account.id + "/") && !seen.contains(key) {
            if !holds.values.contains(where: { "\($0.ask.account)/\($0.ask.sessionID)" == key }) { tracks[key] = nil }
        }
        // The watchdog counts this good read: who is there, with which process (lane new-session, bug 2026-11-21).
        var pids: [String: Int32?] = [:]
        // `updateValue`: a session listed without a pid is still there (a nil assigned by subscript would drop it).
        for key in seen { pids.updateValue(tracks[key]?.pid, forKey: key) }
        watchdog.listRead(account: account.id, seen: pids)
        review()
        publish()
    }

    /// CODE-LIST-3: state by what Claude Code says, with Ferry's own holds first. Working means a turn is running
    /// (FerryKit `CodeTurn`, lane busy-fix): background shells or a subagent running between turns are not work, so the
    /// row, the header's "working" time, the watchdog, the Live Activity and the widgets leave them out (spike S16).
    static func state(entry e: [String: Any], kind: CodeSessionInfo.Kind, summary: Transcript.Summary?, held: CodeAsk?, file: String? = nil)
        -> (CodeSessionState, String?, String?) {
        if let held {
            let what = held.kind == .question ? "question" : held.kind == .plan ? "plan" : "approval"
            return (.needsYou, what, held.input?.text.prefix(80).description ?? held.what)
        }
        let status = e["status"] as? String
        let bg = e["state"] as? String
        // A background session with no process and no status is not running: its service retired it (idle an hour)
        // or exited, and Claude Code still shows the last state it recorded. Nothing waits or works there; a reply
        // starts it again (2026-11-11: 5df1b1ba sat under Needs you with nothing to answer).
        if kind == .background, status == nil, e["pid"] == nil {
            switch bg {
            case "failed": return (.failed, nil, "Stopped with an error")
            case "stopped": return (.stopped, nil, "Stopped")
            default: return (.done, nil, "Not running · a reply starts it again")
            }
        }
        // A background session's `status` wins when present: after an interrupt it reads `state: working,
        // status: idle` (C2, 14:44), and after a refusal `state: blocked, status: idle` (spike S3).
        switch CodeTurn.live(status: status, state: bg, file: file, transcript: summary?.turn) {
        case .asking: return (.needsYou, e["waitingFor"] as? String, summary?.latestStep)
        case .turn: return (.working, nil, summary?.latestStep)
        case .rest: break
        }
        switch bg {
        case "done": return (.done, nil, "Finished")
        case "failed": return (.failed, nil, "Stopped with an error")
        case "stopped": return (.stopped, nil, "Stopped")
        default: break
        }
        if kind == .interactive, summary?.turnEnded == true { return (.done, nil, "Turn finished · at its prompt") }
        return (.idle, nil, summary?.latestStep)
    }

    /// Where an interactive session runs, from its process tree (CODE-LIST-2).
    func place(pid: Int32) -> String {
        var p = pid
        for _ in 0..<12 where p > 1 {
            let name = ProcessTree.name(p)
            switch name {
            case let n where n.hasPrefix("iTerm"): return "iTerm"
            case "Terminal": return "Terminal"
            case "ghostty": return "Ghostty"
            case "Warp", "stable": return "Warp"
            case let n where n.hasPrefix("Code Helper") || n == "Electron": return "VS Code"
            case let n where n.hasPrefix("Cursor"): return "Cursor"
            case "Zed": return "Zed"
            default: break
            }
            p = ProcessTree.parent(p)
        }
        return pid > 0 ? "A terminal" : "Background"
    }

    // MARK: C2: conversations, follows, replies, starts (PRD-code 6.4 to 6.6)

    private func runnerContext() -> CodeRunner.Context {
        let e = queue.sync { env }
        return CodeRunner.Context(
            env: e,
            holds: { [unowned self] ref in self.holdsAsk(ref) },
            place: { [unowned self] ref, pid in
                self.queue.sync { self.tracks["\(ref.account)/\(ref.sessionID)"]?.info.place } ?? self.place(pid: pid)
            },
            changed: { [unowned self] account in
                self.queue.async {
                    self.dirty.insert(account)
                    self.publish()
                }
            },
            note: { [unowned self] ref, entry in self.follows.addNote(ref, entry) },
            folder: { [unowned self] ref in self.queue.sync { self.tracks["\(ref.account)/\(ref.sessionID)"]?.info.folder } },
            atMac: { [unowned self] l in self.offerAtMac(l) })
    }

    // MARK: Answer at the Mac (lane new-session)

    static let macAnswerLife: TimeInterval = 30 * 60

    private func offerAtMac(_ l: CodeRunner.Launch) {
        let line = ClaudeStart.shellLine(claude: l.claude, configDir: l.account.configDir, folder: l.folder, arguments: l.args)
        let a = MacAnswer(id: UUID(), account: l.account.name, folder: l.folder, line: line, at: Date())
        queue.async { [self] in
            // One per folder and account, the newest; at most five.
            macAnswers.removeAll { ($0.account == a.account && $0.folder == a.folder) || Date().timeIntervalSince($0.at) >= Self.macAnswerLife }
            macAnswers.insert(a, at: 0)
            if macAnswers.count > 5 { macAnswers.removeLast(macAnswers.count - 5) }
            HostLog.write("code answer at the Mac offered: \(a.account) in \(ClaudeEnvironment.tilde(URL(fileURLWithPath: a.folder)))")
        }
    }

    /// The owner's click: the launch typed into a new iTerm window (or Terminal when iTerm is not running), where
    /// Claude Code shows its question to him. Removed from the menu once used.
    func answerAtMac(_ id: UUID, done: @escaping @Sendable (String?) -> Void) {
        let a: MacAnswer? = queue.sync {
            guard let i = macAnswers.firstIndex(where: { $0.id == id }) else { return nil }
            return macAnswers.remove(at: i)
        }
        guard let a else { return done("That start is no longer waiting.") }
        HostLog.write("code answer at the Mac: \(a.account) in \(ClaudeEnvironment.tilde(URL(fileURLWithPath: a.folder)))")
        DispatchQueue.global(qos: .userInitiated).async {
            done(MacTerminal.open(typing: a.line))
        }
    }

    /// A followed session started a tool call: a working row names it at once (the list itself is read every 4 s).
    /// Only `latest` of a row already working changes; the state stays the list's and the holds' to say.
    private func followedStep(_ ref: CodeSessionRef, _ step: String) {
        queue.async { [self] in
            let key = "\(ref.account)/\(ref.sessionID)"
            guard var t = tracks[key], t.info.state == .working, t.info.latest != step else { return }
            t.info.latest = step
            tracks[key] = t
            publish()
        }
    }

    /// Does Ferry hold an ask for this session right now? The reply guard's first half (CODE-SAY-1, spike S3).
    func holdsAsk(_ ref: CodeSessionRef) -> Bool {
        queue.sync { holds.values.contains { $0.ask.account == ref.account && $0.ask.sessionID == ref.sessionID } }
    }

    private func account(_ id: String) -> ClaudeAccount? { queue.sync { env.accounts.first { $0.id == id } } }

    /// `claude`, the accounts and the login environment as last read (C3's terminal). Call off the service's queue.
    var claudeEnvironment: ClaudeEnvironment { queue.sync { env } }

    /// A page of the conversation (CODE-READ-1, 3, 4). Call off the service's queue.
    func read(_ ref: CodeSessionRef, before: String?, limit: Int) -> Result<ReplyValue, CommandFailure> {
        if ref.isCodex { return codex.read(ref, before: before, limit: limit) }
        let key = "\(ref.account)/\(ref.sessionID)"
        guard let account = account(ref.account) else { return .failure(CommandFailure(.notFound, "That account is not on this Mac.")) }
        var (url, bg, tracked) = queue.sync { (tracks[key]?.transcript, tracks[key]?.bgID, tracks[key] != nil) }
        if url == nil { url = Transcripts.find(sessionID: ref.sessionID, in: account) }
        guard let url else { return .failure(CommandFailure(.notFound, "That conversation is not on the Mac.")) }
        if !tracked {
            // Not in the list yet (no phone was watching): one read of the live list for the facts.
            let e = queue.sync { env }
            if let list = CodeRunner.agents(account, env: e, all: true) {
                bg = list.first { $0["sessionId"] as? String == ref.sessionID && $0["kind"] as? String == "background" }?["id"] as? String
            }
        }
        let notes = follows.notes(for: ref)
        return conversations.with(url) { r -> Result<ReplyValue, CommandFailure> in
            var all = r.entries
            for n in notes {
                let i = all.lastIndex { $0.time <= n.time }.map { $0 + 1 } ?? 0
                all.insert(n, at: i)
            }
            guard let (page, more) = ConversationReader.page(all, before: before, limit: limit) else {
                return .failure(CommandFailure(.notFound, "That part of the conversation is no longer there."))
            }
            var facts = r.facts
            facts.backgroundID = bg
            if facts.folder.isEmpty { facts.folder = url.deletingLastPathComponent().lastPathComponent }
            var conv = CodeConversation(session: ref, entries: page, hasMore: more, facts: facts, continuedIn: r.continuedIn)
            // The reply frame holds 256 KB: the oldest entries wait for the next page.
            while conv.entries.count > 1, ((try? WireJSON.encode(Reply(id: 0, result: .success(.codeConversation(conv)))))?.count ?? 0) > 240_000 {
                conv.entries.removeFirst(max(1, conv.entries.count / 10))
                conv.hasMore = true
            }
            return .success(.codeConversation(conv))
        }
    }

    /// Follows one session for one phone (CODE-READ-2); nil stops. False when the account is unknown.
    @discardableResult
    func follow(_ ref: CodeSessionRef?, for owner: ObjectIdentifier, send: @escaping @Sendable (CodeEntriesDelta) -> Void) -> Bool {
        codex.follow(ref?.isCodex == true ? ref : nil, owner: owner, send: send)
        guard let ref, !ref.isCodex else { follows.stop(owner); return true }
        guard let account = account(ref.account) else { return false }
        follows.follow(ref, account: account, for: owner, send: send)
        return true
    }

    func replies(for owner: String) -> [CodeReply] { actions.replies.snapshot(for: owner) }

    func cancelReply(_ ref: CodeSessionRef, owner: String, id: UUID?) -> Bool {
        actions.replies.cancel(owner: owner, session: ref, id: id)
    }

    func say(_ s: CodeSay, owner: String = "", allowed: @escaping CodeRunner.Allowed = { nil }, done: @escaping CodeRunner.Done) {
        if s.session.isCodex { codex.say(s, owner: owner, allowed: allowed, done: done); return }
        actions.say(s, owner: owner, changed: { [weak self] in self?.republish() }, allowed: allowed, done: done)
    }
    func interrupt(_ ref: CodeSessionRef, allowed: @escaping CodeRunner.Allowed = { nil }, done: @escaping CodeRunner.Done) { actions.interrupt(ref, allowed: allowed, done: done) }
    func stop(_ ref: CodeSessionRef, done: @escaping CodeRunner.Done) { actions.stop(ref, done: done) }
    func removeSession(_ ref: CodeSessionRef, done: @escaping CodeRunner.Done) { actions.remove(ref, done: done) }
    func start(_ n: CodeNewSession, done: @escaping CodeRunner.Done) { actions.start(n, done: done) }
    func resume(_ ref: CodeSessionRef, done: @escaping CodeRunner.Done) { actions.resume(ref, done: done) }
    /// A start or resume in a terminal the phone can take over if Claude Code asks (lane new-session, CODE-ASK-7).
    func startIn(_ s: CodeStartIn, id: UInt32, done: @escaping @Sendable (Result<CodeRunner.StartIn, CommandFailure>) -> Void,
                 finished: @escaping @Sendable (CodeStartDone) -> Void) {
        actions.startIn(s, id: id, done: done, finished: finished)
    }
    func folders(_ account: String) -> Result<ReplyValue, CommandFailure> { actions.folders(account) }
    // Lane rest: Bring here, the command list, the quick controls (CODE-SAY-3, 4, CODE-CMD-1 to 6).
    func bringHere(_ ref: CodeSessionRef, allowed: @escaping CodeRunner.Allowed = { nil }, done: @escaping CodeRunner.Done) { controls.bringHere(ref, allowed: allowed, done: done) }
    func iTerm(_ a: CodeITermAction, done: @escaping CodeRunner.Done) { controls.iTerm(a, done: done) }
    /// Call off the service's queue.
    func commands(_ ref: CodeSessionRef) -> Result<ReplyValue, CommandFailure> { controls.commands(ref) }
    func control(_ c: CodeControl, allowed: @escaping CodeRunner.Allowed = { nil }, done: @escaping CodeRunner.Done) {
        controls.control(c, allowed: allowed, done: done)
    }
    func history(_ account: String, query: String?) -> Result<ReplyValue, CommandFailure> { actions.history(account, query: query) }

    // MARK: Publishing

    private func makeSnapshot() -> CodeSnapshot {
        let status: CodeStatus = {
            let accounts = env.accounts.map(\.wire)
            if env.claudePath == nil { return CodeStatus(hooks: .noClaude, accounts: accounts, message: "Claude Code was not found on this Mac.") }
            if !env.versionSupported {
                return CodeStatus(hooks: .tooOld, claudeVersion: env.version, accounts: accounts,
                                  message: "Claude Code \(env.version ?? "") is older than Ferry supports. Update it on the Mac.")
            }
            if fileStates.contains(where: \.managedOnly) {
                return CodeStatus(hooks: .blockedByPolicy, claudeVersion: env.version, accounts: accounts,
                                  message: "A policy on this Mac lets only managed hooks run. Sessions can be seen but not answered from the phone.")
            }
            let connected = !fileStates.isEmpty && fileStates.allSatisfy(\.connected)
            if connected, !HookInstaller.helperRuns {
                return CodeStatus(hooks: .helperMissing, claudeVersion: env.version, accounts: accounts,
                                  message: "Ferry's hook helper is missing. Connect again in Ferry Host's settings.")
            }
            if !connected {
                return CodeStatus(hooks: .notConnected, claudeVersion: env.version, accounts: accounts,
                                  message: "Connect Claude Code in Ferry Host's settings on the Mac.")
            }
            return CodeStatus(hooks: .connected, claudeVersion: env.version, accounts: accounts)
        }()
        let asks = order.compactMap { holds[$0]?.ask }
        let sessions = tracks.map { (key, t) -> CodeSessionInfo in
            var info = t.info
            info.progress = watchdog.progress(for: CodeWatchdog.Live(key: key, info: t.info, summary: t.summary, pid: t.pid))
            return info
        }.sorted { $0.since > $1.since }
        let cutoff = Date().addingTimeInterval(-60)
        return CodeSnapshot(status: status, sessions: sessions, asks: asks, withdrawn: withdrawn.filter { $0.at > cutoff }, at: Date())
    }

    /// Coalesces changes into one event every 50 ms.
    private func publish() {
        guard !publishQueued else { return }
        publishQueued = true
        queue.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self else { return }
            self.publishQueued = false
            var snap = self.makeSnapshot()
            if let push = self.core?.push {
                snap.status.accounts = snap.status.accounts.map { a in
                    var a = a
                    a.lockTitles = push.titlesShown(a.id)
                    return a
                }
            }
            #if DEBUG
            if Self.testHooks, let d = try? WireJSON.encode(snap) { try? d.write(to: Self.testSnapshotFile, options: .atomic) }
            #endif
            self.core?.broadcastCode(snap)
            self.core?.push.snapshot(snap, accountNames: Dictionary(self.env.accounts.map { ($0.id, $0.name) }, uniquingKeysWith: { a, _ in a }))
            self.core?.codeChanged(waiting: snap.asks.count, sessions: snap.sessions.filter { $0.state != .stopped }.count)
        }
    }

    /// A grant changed: phones are sent the current state again (or nothing, without the grant).
    func republish() { queue.async { [self] in publish() } }

    #if DEBUG
    /// Test runs: the open asks, for the race script (FERRY_TEST_HOOKS=1 only).
    func testAsks() -> [CodeAsk] { queue.sync { order.compactMap { holds[$0]?.ask } } }
    #endif
}

/// Process names and parents, from the kernel (no `ps`).
enum ProcessTree {
    static func info(_ pid: Int32) -> kinfo_proc? {
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        var kp = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.size
        guard sysctl(&mib, 4, &kp, &size, nil, 0) == 0, size > 0 else { return nil }
        return kp
    }

    static func parent(_ pid: Int32) -> Int32 { info(pid)?.kp_eproc.e_ppid ?? 0 }

    static func name(_ pid: Int32) -> String {
        var buf = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        if proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 {
            let path = String(cString: buf)
            // The app's name from its bundle path, else the executable's.
            if let r = path.range(of: ".app/", options: .backwards) {
                let app = path[..<r.lowerBound]
                return String(app.split(separator: "/").last ?? "")
            }
            return (path as NSString).lastPathComponent
        }
        guard var kp = info(pid) else { return "" }
        return withUnsafeBytes(of: &kp.kp_proc.p_comm) { String(decoding: $0.prefix(while: { $0 != 0 }), as: UTF8.self) }
    }
}
