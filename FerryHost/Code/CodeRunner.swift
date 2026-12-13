import Foundation
import Darwin
import FerryKit

/// `claude attach <id>` in a pseudo-terminal Ferry Host owns (CODE-SAY-1, spike S3). A thread drains its output from
/// the first byte until Ferry lets go, whatever it is: a reader that stalls makes attach stop reading keys (S3).
/// Letting go hangs up the terminal; the session keeps running (S3: attaching posts no turn).
///
/// Spawned like the phone's terminal (`PhoneTerminal.spawn`), so attach sees SIGHUP and a detach is a clean hang-up,
/// not a SIGKILL after 2.5 s (C3 finding). The descriptor closes once, after the reader has stopped and under the
/// write lock, so a key can never reach a descriptor number the system has handed to something else (review rest R3).
final class AttachTerminal: @unchecked Sendable {
    let pid: pid_t
    private let fd: Int32
    private let lock = NSLock()
    /// Held while writing and while closing the descriptor.
    private let writeLock = NSLock()
    private var fdOpen = true
    private var total = 0
    private var firstOutput: Date?
    private var lastOutput = Date.distantPast
    private var ended = false
    private var stopping = false
    private let started = Date()

    /// Every read, in order, on the reader's thread (the quick controls read the screen through it).
    private let onOutput: (@Sendable (Data) -> Void)?

    init?(claude: String, id: String, env: [String: String], size: CodeTermSize = CodeTermSize(cols: 120, rows: 40),
          onOutput: (@Sendable (Data) -> Void)? = nil) {
        guard let (child, master) = PhoneTerminal.spawn([claude, "attach", id], env: env, size: size) else {
            return nil
        }
        pid = child
        fd = master
        self.onOutput = onOutput
        let t = Thread { [self] in drain() }
        t.name = "ferry.host.code.attach"
        t.start()
    }

    private func drain() {
        var buf = [UInt8](repeating: 0, count: 65536)
        var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        while true {
            lock.lock()
            let stop = stopping
            lock.unlock()
            if stop { break }
            p.revents = 0
            let r = poll(&p, 1, 200)
            if r < 0 { if errno == EINTR { continue }; break }
            if r == 0 { continue }
            let n = read(fd, &buf, buf.count)
            if n > 0 {
                lock.lock()
                total += n
                let now = Date()
                if firstOutput == nil { firstOutput = now }
                lastOutput = now
                lock.unlock()
                onOutput?(Data(buf[0..<n]))
            } else if n < 0, errno == EINTR || errno == EAGAIN {
                continue
            } else {
                break   // the child closed its side
            }
        }
        lock.lock()
        ended = true
        let stop = stopping
        lock.unlock()
        // Attach gone by itself: the descriptor stays open (writes fail on it) until `detach`, which closes it.
        if stop { closeFD() }
    }

    private func closeFD() {
        writeLock.lock()
        defer { writeLock.unlock() }
        if fdOpen {
            fdOpen = false
            Darwin.close(fd)
        }
    }

    var bytesRead: Int { lock.lock(); defer { lock.unlock() }; return total }
    var isEnded: Bool { lock.lock(); defer { lock.unlock() }; return ended }

    /// Attach has drawn the session: some output, then a short quiet (or 3 s of steady drawing while Claude works).
    func waitReady(timeout: TimeInterval = 10) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            lock.lock()
            let first = firstOutput, last = lastOutput, done = ended
            lock.unlock()
            if done { return false }
            let now = Date()
            if let first, now.timeIntervalSince(started) > 1.5,
               now.timeIntervalSince(last) > 0.4 || now.timeIntervalSince(first) > 3 {
                return true
            }
            usleep(50_000)
        }
        return false
    }

    /// Writes all of `data`, in small pieces so a long paste never overfills the terminal's input queue at once.
    @discardableResult
    func write(_ data: Data) -> Bool {
        writeLock.lock()
        defer { writeLock.unlock() }
        guard fdOpen, !isEnded else { return false }
        var ok = true
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var off = 0
            var spins = 0
            while off < raw.count {
                let n = Darwin.write(fd, base + off, min(1024, raw.count - off))
                if n < 0 {
                    if errno == EINTR || errno == EAGAIN, spins < 400 { spins += 1; usleep(5_000); continue }
                    ok = false
                    return
                }
                off += n
            }
        }
        return ok
    }

    func write(_ s: String) -> Bool { write(Data(s.utf8)) }

    /// Hangs up the terminal, as closing a terminal window would, and reaps attach.
    func detach() {
        kill(pid, SIGHUP)
        var status: Int32 = 0
        for i in 0..<60 {
            if waitpid(pid, &status, WNOHANG) == pid { break }
            if i == 20 { kill(pid, SIGTERM) }
            if i == 50 { kill(pid, SIGKILL) }
            usleep(50_000)
            if i == 59 { _ = waitpid(pid, &status, 0) }
        }
        lock.lock()
        stopping = true
        let done = ended
        lock.unlock()
        // The reader closes it on its way out; if it already left, close it here.
        if done { closeFD() }
    }
}

/// Runs a tool with an argument array and no terminal: stdin and stdout are pipes, stderr is kept (CODE-NEW-2).
enum CodeLaunch {
    static func run(_ path: String, _ args: [String], env: [String: String], cwd: String?, timeout: TimeInterval) -> (Int32, String, String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.environment = env
        if let cwd { p.currentDirectoryURL = URL(fileURLWithPath: cwd) }
        let out = Pipe(), err = Pipe(), inp = Pipe()
        p.standardOutput = out
        p.standardError = err
        p.standardInput = inp
        let box = Box()
        out.fileHandleForReading.readabilityHandler = { h in let d = h.availableData; box.add(d, err: false) }
        err.fileHandleForReading.readabilityHandler = { h in let d = h.availableData; box.add(d, err: true) }
        do { try p.run() } catch { return (-1, "", "\(error.localizedDescription)") }
        try? inp.fileHandleForWriting.close()
        let done = DispatchSemaphore(value: 0)
        p.terminationHandler = { _ in done.signal() }
        if done.wait(timeout: .now() + timeout) == .timedOut {
            p.terminate()
            _ = done.wait(timeout: .now() + 2)
            out.fileHandleForReading.readabilityHandler = nil
            err.fileHandleForReading.readabilityHandler = nil
            return (-2, box.out, box.err)
        }
        // A background service the command started must not keep Ferry reading: take what arrived, then stop.
        usleep(150_000)
        out.fileHandleForReading.readabilityHandler = nil
        err.fileHandleForReading.readabilityHandler = nil
        return (p.terminationStatus, box.out, box.err)
    }

    private final class Box: @unchecked Sendable {
        private let lock = NSLock()
        private var o = Data(), e = Data()
        func add(_ d: Data, err: Bool) { lock.lock(); if err { e.append(d) } else { o.append(d) }; lock.unlock() }
        var out: String { lock.lock(); defer { lock.unlock() }; return String(decoding: o, as: UTF8.self) }
        var err: String { lock.lock(); defer { lock.unlock() }; return String(decoding: e, as: UTF8.self) }
    }
}

/// Replies, interrupts, stops, starts and resumes (PRD-code 6.5, 6.6), and the folder and history lists. Each blocks
/// a worker thread, never the service's queue; replies to one session run one at a time.
final class CodeRunner: @unchecked Sendable {
    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void

    /// What the runner needs from the service, read fresh for each action.
    struct Context: Sendable {
        var env: ClaudeEnvironment
        var holds: @Sendable (CodeSessionRef) -> Bool
        var place: @Sendable (CodeSessionRef, Int32) -> String
        var changed: @Sendable (String) -> Void
        var note: @Sendable (CodeSessionRef, CodeEntry) -> Void
        /// The session's working folder as the list knows it.
        var folder: @Sendable (CodeSessionRef) -> String? = { _ in nil }
        /// A start Claude Code would not make without the owner's answer: offered as Answer at the Mac (lane new-session).
        var atMac: @Sendable (CodeRunner.Launch) -> Void = { _ in }
    }

    private let context: @Sendable () -> Context
    private let work = DispatchQueue(label: "ferry.host.code.run", qos: .userInitiated, attributes: .concurrent)
    private let lock = NSLock()
    private var lanes: [String: DispatchQueue] = [:]
    private var pending: [String: Int] = [:]
    let replies = CodeReplyQueue()
    /// What the phone was last told about a reply waiting in each lane, so a reply queued behind it hears the same reason.
    private var told: [String: CodeSayOutcome] = [:]

    /// A queued reply gives up after this long (CODE-SAY-1).
    static let queueLimit: TimeInterval = 600
    /// A reply counts as delivered only once the transcript shows it, within this long.
    static let confirmLimit: TimeInterval = 15

    init(context: @escaping @Sendable () -> Context) { self.context = context }

    // MARK: The live list

    static func agents(_ account: ClaudeAccount, env: ClaudeEnvironment, all: Bool) -> [[String: Any]]? {
        guard let claude = env.claudePath else { return nil }
        let (code, out) = CodeProcess.run(claude, ["agents", "--json"] + (all ? ["--all"] : []), env: env.environment(for: account), timeout: 10)
        guard code == 0 else { return nil }
        return (try? JSONSerialization.jsonObject(with: Data(out.utf8))) as? [[String: Any]]
    }

    /// The session's row in a fresh `claude agents --json --all`, or nil when the list could not be read.
    private func live(_ ref: CodeSessionRef, _ account: ClaudeAccount, _ env: ClaudeEnvironment) -> (found: Bool, entry: [String: Any]?) {
        guard let list = Self.agents(account, env: env, all: true) else { return (false, nil) }
        let e = list.first { $0["sessionId"] as? String == ref.sessionID }
        return (true, e)
    }

    /// Where a session is, read fresh (lane busy-fix, spike S16): asking (a dialog), in a turn, or at rest. Claude Code's
    /// list says `busy` while background shells or a background subagent run between turns; its own session file
    /// (`shell`) and the transcript's newest turn mark (FerryKit `CodeTurn`) tell a turn from background work, which
    /// never holds a reply. The file is read after the list, so a turn that began meanwhile still counts.
    static func live(_ e: [String: Any], _ ref: CodeSessionRef, _ account: ClaudeAccount) -> CodeTurn.Live {
        let status = e["status"] as? String, state = e["state"] as? String
        let file = Transcript.liveFile(pid: Int32(e["pid"] as? Int ?? 0), sessionID: ref.sessionID, in: account)
        var stamp: CodeTurn.Stamped?
        let word = file?.status ?? status ?? (state == "working" ? "busy" : nil)
        if let word, word != "waiting", let url = Transcripts.find(sessionID: ref.sessionID, in: account) {
            if !["idle", "shell"].contains(word) {
                stamp = Transcript.turnStamp(url)
            } else if let m = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
                      Date().timeIntervalSince(m) < CodeTurn.fileLag {
                // The file says rest, but the transcript just changed: a turn may have begun before the file turned
                // busy (S16: 30 to 40 ms; busy-fix review finding 1). Read the mark and its time.
                stamp = Transcript.turnStamp(url)
            }
        }
        return CodeTurn.live(status: status, state: state, file: file?.status, transcript: stamp?.mark,
                             fileUpdatedAt: file?.updatedAt, markAt: stamp?.at, now: Date())
    }

    /// The list row alone, as Ferry read it before lane busy-fix: `busy` for a turn and for background work alike.
    static func listSaysBusy(_ e: [String: Any]) -> Bool {
        CodeTurn.live(status: e["status"] as? String, state: e["state"] as? String, file: nil, transcript: nil) == .turn
    }

    private func account(_ id: String, _ env: ClaudeEnvironment) -> ClaudeAccount? { env.accounts.first { $0.id == id } }

    private func livesElsewhere(_ ref: CodeSessionRef, _ e: [String: Any], _ ctx: Context) -> CommandFailure {
        let place = ctx.place(ref, Int32(e["pid"] as? Int ?? 0))
        let where_ = place == "A terminal" || place == "Background" ? "a terminal" : place
        return CommandFailure(.unsupported, "This session lives in \(where_). Type at the Mac, or bring it here.")
    }

    // MARK: Reply (CODE-SAY-1)

    /// Whether the phone may still put its words into a session right now: nil when it may, else why not. A reply
    /// can wait up to 10 minutes behind Claude's question; a grant turned off or a Mac locked meanwhile must stop it
    /// (CODE-SET-5: revoking stops anything using it; CODE-SET-6: Steer needs the Mac unlocked; review rest R2).
    typealias Allowed = @Sendable () -> String?

    func say(_ s: CodeSay, owner: String, changed: @escaping @Sendable () -> Void,
             allowed: @escaping Allowed = { nil }, done: @escaping Done) {
        let key = "\(s.session.account)/\(s.session.sessionID)"
        lock.lock()
        let ahead = pending[key, default: 0]
        let ticket: CodeReplyTicket
        switch replies.reserve(s, owner: owner, behind: ahead > 0, changed: changed) {
        case .duplicate:
            lock.unlock()
            done(.success(.done))
            changed()
            return
        case .full:
            lock.unlock()
            return done(.failure(CommandFailure(.busy, "Too many pending replies. Wait for one to finish.")))
        case .accepted(let reserved): ticket = reserved
        }
        let lane = lanes[key] ?? DispatchQueue(label: "ferry.host.code.say", qos: .userInitiated, target: work)
        lanes[key] = lane
        pending[key] = ahead + 1
        let generation = ITermWriter.shared.generation(s.session)
        let legacy = CodeSayOutcome.behind(told: told[key], turnWords: s.turnWait == true)
        // Dispatch in registration order, even with two phones writing to the same session.
        lane.async { [self] in
            ticket.report(.checking)
            runSay(s, ticket: ticket, generation: generation, replied: ticket.tracked || ahead > 0,
                   allowed: allowed, done: done) { [self] outcome in
                lock.withLock { told[key] = outcome }
            }
            lock.withLock {
                pending[key, default: 1] -= 1
                told[key] = nil
                if pending[key] == 0 { lanes[key] = nil; pending[key] = nil }
            }
        }
        lock.unlock()
        if ticket.tracked {
            done(.success(.done))
            changed()
        } else if ahead > 0 { done(.success(.codeSaid(legacy))) }
    }

    private func runSay(_ s: CodeSay, ticket: CodeReplyTicket, generation: Int, replied alreadyReplied: Bool,
                        allowed: @escaping Allowed, done: @escaping Done, waits: @escaping (CodeSayOutcome?) -> Void) {
        let ctx = context()
        let ref = s.session
        var replied = alreadyReplied
        let tag = "code say \(ref.sessionID.prefix(8))"
        // The phone hears exactly once; a failure after `.queued` becomes Ferry's own line in the conversation.
        func finish(_ r: Result<ReplyValue, CommandFailure>) {
            switch r {
            case .success: ticket.finish()
            case .failure(let f): ticket.finish(f)
            }
            if ticket.tracked { return }
            if !replied { replied = true; done(r); return }
            if case .failure(let f) = r {
                ctx.note(ref, CodeEntry(id: "ferry-\(UUID().uuidString)", kind: .note, text: "Not sent: \(f.message)", isError: true, time: Date()))
            }
        }
        let text = s.text.trimmingCharacters(in: .whitespacesAndNewlines)
        CodePhotos.sweep()
        // Photos sent before this reply (spike S14): each one is pasted as its own path, which Claude Code attaches.
        let photoIDs = s.photos ?? []
        var pastedAny = false
        // A reply that fails before anything reached the session takes its photos with it.
        defer { if !pastedAny, !photoIDs.isEmpty { CodePhotos.discard(photoIDs) } }
        guard photoIDs.count <= CodePhoto.maxPerReply else {
            return finish(.failure(CommandFailure(.failed, "Send at most \(CodePhoto.maxPerReply) photos with one reply.")))
        }
        let pics = photoIDs.compactMap(CodePhotos.url)
        guard pics.count == photoIDs.count else {
            return finish(.failure(CommandFailure(.notFound, "A photo did not reach the Mac. Send it again.")))
        }
        guard !text.isEmpty || !pics.isEmpty else { return finish(.failure(CommandFailure(.failed, "There is nothing to send."))) }
        guard let account = account(ref.account, ctx.env), let claude = ctx.env.claudePath else {
            return finish(.failure(CommandFailure(.notFound, "That account is not on this Mac.")))
        }
        func refusal() -> CommandFailure? {
            if ticket.stopped { return CommandFailure(.cancelled, ITermWriter.Say.cancelled) }
            if let why = allowed() { return CommandFailure(.notPermitted, why) }
            return nil
        }
        if let f = refusal() { return finish(.failure(f)) }
        let unavailable = CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac.")
        var lookup = CodeReplyLookup()
        var first = live(ref, account, ctx.env)
        while !first.found {
            guard lookup.check(listRead: false, sameSession: false, asking: false, pasted: false) == .retry else {
                return finish(.failure(unavailable))
            }
            ticket.report(.reconnecting)
            Thread.sleep(forTimeInterval: 0.5)
            if let f = refusal() { return finish(.failure(f)) }
            first = live(ref, account, ctx.env)
        }
        ticket.report(.checking)
        guard let entry = first.entry else { return finish(.failure(CommandFailure(.notFound, "This session is not running on the Mac."))) }
        // A session living in iTerm: typed into its own iTerm session (lane tty, CODE-TTY-1 to 7).
        if let target = Self.iTermTarget(ref, entry, account, ctx) {
            switch TerminalTyping.commandKind(text) {
            case .menu: return finish(.failure(CommandFailure(.unsupported, ITermWriter.Say.menuCommand)))
            case .modelOrEffort: return finish(.failure(CommandFailure(.unsupported, ITermWriter.Say.modelCommand)))
            case .endsSession: return finish(.failure(CommandFailure(.unsupported, ITermWriter.Say.endsSession)))
            case .background: return finish(.failure(CommandFailure(.unsupported, ITermWriter.Say.useBring)))
            case .plain: break
            }
            let turl = Transcripts.find(sessionID: ref.sessionID, in: account)
            var tmark: UInt64 = 0
            HostLog.write("\(tag) start iTerm chars=\(text.count)" + (pics.isEmpty ? "" : " photos=\(pics.count)"))
            var checks = Self.checks(ref, account, ctx, allowed: allowed)
            // A matching prompt typed by the owner during a long wait must not confirm this send.
            checks.willEnter = { tmark = turl.map(Self.size) ?? 0 }
            checks.ticket = ticket
            checks.generation = generation
            let typed = ITermWriter.shared.type(target, text: text, photos: pics, checks: checks) { w in
                // A question is a question and a turn is a turn (lane busy-fix); a phone that cannot read
                // `.waitingTurn` hears `.queued`.
                switch w {
                case .asking: ticket.report(.question)
                case .busy: ticket.report(.turn)
                case .draft: ticket.report(.draft)
                case .unclear: ticket.report(.unclear)
                case .typing: ticket.report(.typing)
                }
                let outcome = CodeSayOutcome.waiting(w, turnWords: s.turnWait == true)
                HostLog.write("\(tag) waits: \(w)")
                waits(outcome)
                if !replied { replied = true; done(.success(.codeSaid(outcome))) }
            }
            waits(nil)
            if case .failure(let f) = typed { return finish(.failure(f)) }
            pastedAny = true
            CodePhotos.markPasted(photoIDs)
            return confirm(ref, account: account, url: turl, mark: tmark, text: TerminalTyping.sanitize(text), pics: pics, tag: tag, ctx: ctx, finish: finish)
        }
        guard entry["kind"] as? String == "background", let bgID = entry["id"] as? String else {
            return finish(.failure(livesElsewhere(ref, entry, ctx)))
        }
        let env = ctx.env.environment(for: account)
        let deadline = Date().addingTimeInterval(Self.queueLimit)
        let screen = AttachScreen()
        var feed: (@Sendable (Data) -> Void)?
        if !pics.isEmpty { feed = { @Sendable d in screen.feed(d) } }
        let uncertain = CommandFailure(.failed, "The session changed during the paste. Check the Mac before trying again.")
        let ended = CommandFailure(.notFound, "This session is not running on the Mac.")
        var checks = CodeReplyLookup()
        HostLog.write("\(tag) start bg=\(bgID) chars=\(text.count)" + (pics.isEmpty ? "" : " photos=\(pics.count)"))

        // A running background turn accepts input. Only a real question gets the question wait.
        // Once a paste has started, an ambiguous read must never cause another paste.
        func checkSession() -> CommandFailure? {
            while Date() < deadline {
                if let f = refusal() { return pastedAny ? uncertain : f }
                let l = live(ref, account, ctx.env)
                let same = l.entry?["kind"] as? String == "background" && l.entry?["id"] as? String == bgID
                let asking = l.entry.map { Self.live($0, ref, account) == .asking } == true || ctx.holds(ref)
                if let f = refusal() { return pastedAny ? uncertain : f }
                switch checks.check(listRead: l.found, sameSession: same, asking: asking, pasted: pastedAny) {
                case .ready:
                    if !pastedAny { ticket.report(.checking) }
                    return nil
                case .question:
                    if ticket.value.state != .question {
                        HostLog.write("\(tag) queued: Claude is asking something")
                        ticket.report(.question)
                        waits(.queued)
                        if !replied { replied = true; done(.success(.codeSaid(.queued))) }
                    }
                case .retry: ticket.report(.reconnecting)
                case .ended: return ended
                case .unavailable: return unavailable
                case .uncertain: return uncertain
                }
                Thread.sleep(forTimeInterval: 1)
            }
            return pastedAny ? uncertain : CommandFailure(.timedOut, "Claude was still asking something after 10 minutes, so the reply was not sent.")
        }

        if let f = checkSession() { return finish(.failure(f)) }
        let attachFailed = CommandFailure(.failed, "Could not open the session on the Mac.")
        guard let term = AttachTerminal(claude: claude, id: bgID, env: env, onOutput: feed) else { return finish(.failure(attachFailed)) }
        defer { term.detach() }
        guard term.waitReady() else { return finish(.failure(attachFailed)) }

        var mark: UInt64 = 0
        var url: URL?
        func write(_ bytes: String, _ step: CodeReplyTicket.Write) -> CommandFailure? {
            if let f = checkSession() { return f }
            if step == .enter {
                url = Transcripts.find(sessionID: ref.sessionID, in: account)
                mark = url.map(Self.size) ?? 0
            }
            guard !term.isEnded, !ctx.holds(ref), refusal() == nil, ticket.begin(step) else {
                return pastedAny ? uncertain : (refusal() ?? ended)
            }
            pastedAny = true
            return term.write(bytes) ? nil : uncertain
        }

        for u in pics {
            let before = Self.imageNumbers(screen.text())
            if let f = write("\u{1b}[200~" + u.path + "\u{1b}[201~", .paste) { return finish(.failure(f)) }
            guard screen.waitFor({ !Self.imageNumbers($0).subtracting(before).isEmpty }, timeout: 5) else {
                return finish(.failure(CommandFailure(.failed, "The photo did not attach. Check the Mac prompt before trying again.")))
            }
        }
        if !text.isEmpty {
            let safe = TerminalTyping.sanitize(text)
            guard !safe.isEmpty else { return finish(.failure(CommandFailure(.failed, ITermWriter.Say.nothing))) }
            if let f = write("\u{1b}[200~" + (pics.isEmpty ? "" : " ") + safe + "\u{1b}[201~", .paste) { return finish(.failure(f)) }
        }
        Thread.sleep(forTimeInterval: 0.15)
        if let f = write("\r", .enter) { return finish(.failure(f)) }
        CodePhotos.markPasted(photoIDs)
        waits(nil)
        HostLog.write("\(tag) sent")
        confirm(ref, account: account, url: url, mark: mark, text: TerminalTyping.sanitize(text), pics: pics, tag: tag, ctx: ctx, finish: finish)
    }

    /// The iTerm session a live row runs in, when Ferry may type into it (lane tty, CODE-TTY): nil for a background
    /// session, another terminal (Terminal.app, tmux, VS Code and the rest keep Type at the Mac), or the feature off.
    static func iTermTarget(_ ref: CodeSessionRef, _ e: [String: Any], _ account: ClaudeAccount, _ ctx: Context) -> ITermWriter.Target? {
        guard ITermWriter.enabled, e["kind"] as? String != "background" else { return nil }
        let pid = Int32(e["pid"] as? Int ?? 0)
        guard pid > 0, ctx.place(ref, pid).hasPrefix("iTerm"), let tty = CodeControls.tty(of: pid) else { return nil }
        return ITermWriter.Target(ref: ref, account: account, pid: pid, tty: "/dev/\(tty)")
    }

    /// The writer's checks for one session: Ferry's held asks, a fresh list, the phone's grant, and the turn as
    /// `live` reads it (lane busy-fix).
    static func checks(_ ref: CodeSessionRef, _ account: ClaudeAccount, _ ctx: Context, allowed: @escaping Allowed) -> ITermWriter.Checks {
        ITermWriter.Checks(holds: { ctx.holds(ref) }, rows: { Self.agents(account, env: ctx.env, all: true) }, allowed: allowed,
                           live: { Self.live($0, ref, account) })
    }

    /// Delivered only when the transcript shows it (CODE-SAY-1, CODE-TTY-7).
    private func confirm(_ ref: CodeSessionRef, account: ClaudeAccount, url start: URL?, mark: UInt64, text: String, pics: [URL], tag: String,
                         ctx: Context, finish: (Result<ReplyValue, CommandFailure>) -> Void) {
        var url = start
        let seen = Self.waitDelivered(url: url ?? Transcripts.find(sessionID: ref.sessionID, in: account), from: mark, text: text,
                                      images: pics.count, paths: pics.map(\.path), timeout: Self.confirmLimit) {
            url = url ?? Transcripts.find(sessionID: ref.sessionID, in: account)
            return url
        }
        ctx.changed(account.id)
        switch seen {
        case .shown:
            HostLog.write("\(tag) delivered")
            finish(.success(.codeSaid(.delivered)))
        case .enqueued:
            // Claude Code wrote it into its own queue (a `queue-operation`); it shows when Claude next pauses.
            HostLog.write("\(tag) delivered (in Claude Code's queue)")
            finish(.success(.codeSaid(.delivered)))
        case .withoutImages:
            // The words are in the session: the phone must not send them again (review F4). It hears "delivered"
            // and the conversation carries Ferry's own line about the photo.
            HostLog.write("\(tag) delivered without its photos")
            // Not a `ferry-` id: the phone reads those as a queued reply given up on.
            ctx.note(ref, CodeEntry(id: "photo-\(UUID().uuidString)", kind: .note,
                                    text: "Your words reached Claude, but the photo did not attach. Claude Code on the Mac may keep files outside the project out of this session.",
                                    isError: true, time: Date()))
            finish(.success(.codeSaid(.delivered)))
        case .none:
            HostLog.write("\(tag) not seen in the transcript")
            finish(.failure(CommandFailure(.timedOut, "The reply did not show in the conversation. Check the session before sending it again.")))
        }
    }

    enum Seen { case shown, enqueued, withoutImages, none }

    /// The `[Image #n]` numbers on a screen (the rules live in FerryKit's `CodeDelivery`, with their tests).
    static func imageNumbers(_ screen: String) -> Set<Int> { CodeDelivery.imageNumbers(screen) }

    static func size(_ url: URL) -> UInt64 {
        ((try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? UInt64) ?? 0
    }

    /// Watches the transcript from `from` for the reply: a prompt line, a prompt taken in mid-turn, or (for a slash
    /// command) its command line. Claude Code's own queue entry counts only if nothing better shows in time. Each
    /// line is judged by `CodeDelivery.classify`.
    static func waitDelivered(url: URL?, from: UInt64, text: String, images: Int = 0, paths: [String] = [], timeout: TimeInterval,
                              find: () -> URL?) -> Seen {
        let end = Date().addingTimeInterval(timeout)
        var enqueued = false
        var offset = from
        var partial = Data()
        var u = url
        while Date() < end {
            if u == nil { u = find() }
            if let u, let h = try? FileHandle(forReadingFrom: u) {
                try? h.seek(toOffset: offset)
                let data = (try? h.readToEnd()) ?? Data()
                try? h.close()
                offset += UInt64(data.count)
                partial.append(data)
                while let nl = partial.firstIndex(of: 0x0A) {
                    let line = Data(partial[partial.startIndex..<nl])
                    partial = Data(partial[partial.index(after: nl)...])
                    guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
                    switch CodeDelivery.classify(obj, text: text, images: images, paths: paths) {
                    case .shown: return .shown
                    case .withoutImages: return .withoutImages
                    case .enqueued: enqueued = true
                    case nil: break
                    }
                }
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return enqueued ? .enqueued : .none
    }

    // MARK: Interrupt and stop (CODE-SAY-2)

    func interrupt(_ ref: CodeSessionRef, allowed: @escaping Allowed = { nil }, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            let tag = "code interrupt \(ref.sessionID.prefix(8))"
            guard let account = account(ref.account, ctx.env), let claude = ctx.env.claudePath else {
                return done(.failure(CommandFailure(.notFound, "That account is not on this Mac.")))
            }
            let l = live(ref, account, ctx.env)
            guard l.found else { return done(.failure(CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac."))) }
            guard let e = l.entry else { return done(.failure(CommandFailure(.notFound, "This session is not running on the Mac."))) }
            // One Esc into its iTerm session (lane tty, CODE-TTY-11).
            if let target = Self.iTermTarget(ref, e, account, ctx) {
                let url = Transcripts.find(sessionID: ref.sessionID, in: account)
                let mark = url.map(Self.size) ?? 0
                let checks = Self.checks(ref, account, ctx, allowed: allowed)
                let r = ITermWriter.shared.interrupt(target, checks: checks, working: { [self] in
                    let x = live(ref, account, ctx.env)
                    guard x.found else { return nil }
                    // A turn or a dialog: Esc stops it. Background work between turns is not a turn (lane busy-fix).
                    return x.entry.map { Self.live($0, ref, account) != .rest } ?? false
                }, interruptedInTranscript: {
                    guard let url, let h = try? FileHandle(forReadingFrom: url) else { return false }
                    defer { try? h.close() }
                    try? h.seek(toOffset: mark)
                    return ((try? h.readToEnd()) ?? Data()).range(of: Data("[Request interrupted".utf8)) != nil
                })
                ctx.changed(account.id)
                switch r {
                case .failure(let f): return done(.failure(f))
                case .success(.putBack): return done(.success(.codeSaid(.putBack)))
                case .success(.promptBack):
                    ctx.note(ref, CodeEntry(id: "tty-\(UUID().uuidString)", kind: .note, text: ITermWriter.Say.promptBack, time: Date()))
                    return done(.success(.done))
                case .success: return done(.success(.done))
                }
            }
            guard e["kind"] as? String == "background", let bgID = e["id"] as? String else { return done(.failure(livesElsewhere(ref, e, ctx))) }
            guard Self.live(e, ref, account) != .rest else {
                HostLog.write("\(tag) nothing to interrupt (state=\(e["state"] ?? "-") status=\(e["status"] ?? "-"))")
                return done(.success(.done))
            }
            guard let t = AttachTerminal(claude: claude, id: bgID, env: ctx.env.environment(for: account)), t.waitReady() else {
                return done(.failure(CommandFailure(.failed, "Could not open the session on the Mac.")))
            }
            defer { t.detach() }
            let url = Transcripts.find(sessionID: ref.sessionID, in: account)
            let mark = url.map(Self.size) ?? 0
            // Esc stops the turn; with the kitty keyboard protocol on, Esc is CSI 27 u.
            var stopped = false
            for key in ["\u{1b}", "\u{1b}[27u"] where !stopped {
                t.write(key)
                HostLog.write("\(tag) sent \(key == "\u{1b}" ? "Esc" : "CSI 27 u")")
                stopped = Self.waitInterrupted(url: url, from: mark, timeout: 8) {
                    guard let e = self.live(ref, account, ctx.env).entry else { return true }
                    return Self.live(e, ref, account) == .rest
                }
            }
            ctx.changed(account.id)
            HostLog.write("\(tag) \(stopped ? "stopped the turn" : "the turn went on")")
            done(stopped ? .success(.done) : .failure(CommandFailure(.failed, "Claude did not stop. Try again, or stop the session.")))
        }
    }

    /// The transcript says "[Request interrupted…", or the live list says the turn is over.
    static func waitInterrupted(url: URL?, from: UInt64, timeout: TimeInterval, notWorking: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        var lastList = Date()
        while Date() < end {
            if let url, let h = try? FileHandle(forReadingFrom: url) {
                try? h.seek(toOffset: from)
                let data = (try? h.readToEnd()) ?? Data()
                try? h.close()
                if data.range(of: Data("[Request interrupted".utf8)) != nil { return true }
            }
            if Date().timeIntervalSince(lastList) > 1.5 {
                lastList = Date()
                if notWorking() { return true }
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return false
    }

    func stop(_ ref: CodeSessionRef, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            guard let account = account(ref.account, ctx.env), let claude = ctx.env.claudePath else {
                return done(.failure(CommandFailure(.notFound, "That account is not on this Mac.")))
            }
            let l = live(ref, account, ctx.env)
            guard l.found else { return done(.failure(CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac."))) }
            guard let e = l.entry else { return done(.failure(CommandFailure(.notFound, "This session is not running on the Mac."))) }
            guard e["kind"] as? String == "background", let bgID = e["id"] as? String else { return done(.failure(livesElsewhere(ref, e, ctx))) }
            let (code, out, err) = CodeLaunch.run(claude, ["stop", bgID], env: ctx.env.environment(for: account), cwd: nil, timeout: 20)
            HostLog.write("code stop \(ref.sessionID.prefix(8)) bg=\(bgID) exit=\(code) \(Self.oneLine(out + " " + err))")
            ctx.changed(account.id)
            guard code == 0 else {
                return done(.failure(CommandFailure(.failed, Self.firstLine(err) ?? "Claude Code could not stop this session.")))
            }
            done(.success(.done))
        }
    }

    /// Takes a background session off Claude Code's list with `claude rm` (2026-11-11, Hatim: "how can i delete a
    /// session"). Measured first (`spikes/code-remove/`): it ends a busy session's process too, and the transcript
    /// stays, so Resume can open the conversation again. A session already off the list counts as removed; a terminal
    /// session is refused with where it lives (Bring here first, or quit it there).
    func remove(_ ref: CodeSessionRef, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            guard let account = account(ref.account, ctx.env), let claude = ctx.env.claudePath else {
                return done(.failure(CommandFailure(.notFound, "That account is not on this Mac.")))
            }
            let l = live(ref, account, ctx.env)
            guard l.found else { return done(.failure(CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac."))) }
            guard let e = l.entry else {
                ctx.changed(account.id)
                return done(.success(.done))
            }
            guard e["kind"] as? String == "background", let bgID = e["id"] as? String else { return done(.failure(livesElsewhere(ref, e, ctx))) }
            let env = ctx.env.environment(for: account)
            var (code, out, err) = CodeLaunch.run(claude, ["rm", bgID], env: env, cwd: nil, timeout: 20)
            HostLog.write("code remove \(ref.sessionID.prefix(8)) bg=\(bgID) exit=\(code) \(Self.oneLine(out + " " + err))")
            // `claude rm` talks to the account's background service, which exits 5 s after its last session retires
            // (it said "the background service may be restarting", 2026-11-11 20:35). A short attach, Claude Code's
            // own way back into the session, starts the service; nothing is typed; then remove again
            // (`spikes/code-remove/wake-rm.py`).
            if (out + err).contains("background service"), let t = AttachTerminal(claude: claude, id: bgID, env: env) {
                let ready = t.waitReady()
                t.detach()
                (code, out, err) = CodeLaunch.run(claude, ["rm", bgID], env: env, cwd: nil, timeout: 20)
                HostLog.write("code remove \(ref.sessionID.prefix(8)) after waking the service (ready=\(ready)) exit=\(code) \(Self.oneLine(out + " " + err))")
            }
            ctx.changed(account.id)
            guard code == 0, !(out + err).contains("couldn't remove") else {
                return done(.failure(CommandFailure(.failed, Self.firstLine(err) ?? Self.firstLine(out) ?? "Claude Code could not remove this session.")))
            }
            done(.success(.done))
        }
    }

    // MARK: New and resume (CODE-NEW-1, 2, 5, 6; lane new-session, CODE-ASK-7)

    /// The flags for how careful a session is; Skip is the account's own launch on this Mac.
    static func careFlags(_ care: CodeCare) -> [String] { ClaudeStart.careFlags(care) }

    /// Debug test runs only: extra arguments (a JSON array) that keep the owner's own settings and hooks out of test
    /// sessions: the test script's `test-claude-args.json` in the support folder, read at each start, else
    /// `FERRY_TEST_CLAUDE_ARGS`.
    static var testArgs: [String] {
        #if DEBUG
        guard CodeService.testHooks else { return [] }
        let file = HookInstaller.support.appendingPathComponent("test-claude-args.json")
        if let d = try? Data(contentsOf: file), let a = try? JSONSerialization.jsonObject(with: d) as? [String] { return a }
        if let s = ProcessInfo.processInfo.environment["FERRY_TEST_CLAUDE_ARGS"],
           let a = try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String] { return a }
        #endif
        return []
    }

    /// A start, checked and ready to run: the account, `claude`, the folder and the arguments.
    struct Launch: Sendable {
        var account: ClaudeAccount
        var claude: String
        var folder: String
        var args: [String]
        /// The session a resume continues.
        var resumed: String?

        /// Flags only: the prompt and the name are the owner's words and stay out of the log (review rest R4).
        var shown: String {
            var a = args
            if resumed == nil, !a.isEmpty { a[a.count - 1] = "<prompt>" }
            if let i = a.firstIndex(of: "--name"), i + 1 < a.count { a[i + 1] = "<name>" }
            return a.joined(separator: " ")
        }
    }

    enum Prepared: Sendable {
        case launch(Launch)
        /// A resume of a session that still runs: it opens instead of starting a copy.
        case running(CodeStarted)
    }

    private func prepare(_ n: CodeNewSession, _ ctx: Context) -> Result<Prepared, CommandFailure> {
        guard let account = account(n.account, ctx.env) else { return .failure(CommandFailure(.notFound, "That account is not on this Mac.")) }
        guard account.canStart else {
            return .failure(CommandFailure(.notPermitted, "\(account.name) is for reading and answering only. Start sessions in another account."))
        }
        guard let claude = ctx.env.claudePath else { return .failure(CommandFailure(.unsupported, "Claude Code was not found on this Mac.")) }
        let folder = ClaudeEnvironment.expand(n.folder).standardizedFileURL.path
        var dir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder, isDirectory: &dir), dir.boolValue else {
            // Its name, so the phone can say which one (S17: the list offered folders deleted since).
            return .failure(CommandFailure(.notFound, ClaudeStart.goneSentence(folder: folder)))
        }
        guard !n.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .failure(CommandFailure(.failed, "Write a first prompt.")) }
        return .success(.launch(Launch(account: account, claude: claude, folder: folder, args: ClaudeStart.arguments(n, extra: Self.testArgs), resumed: nil)))
    }

    private func prepare(resume ref: CodeSessionRef, _ ctx: Context) -> Result<Prepared, CommandFailure> {
        guard let account = account(ref.account, ctx.env) else { return .failure(CommandFailure(.notFound, "That account is not on this Mac.")) }
        guard let claude = ctx.env.claudePath else { return .failure(CommandFailure(.unsupported, "Claude Code was not found on this Mac.")) }
        // Still running: open it instead of starting a copy.
        if let list = Self.agents(account, env: ctx.env, all: false), let e = list.first(where: { $0["sessionId"] as? String == ref.sessionID }) {
            let url = Transcripts.find(sessionID: ref.sessionID, in: account)
            HostLog.write("code resume \(ref.sessionID.prefix(8)): already running")
            return .success(.running(CodeStarted(session: ref, backgroundID: e["kind"] as? String == "background" ? e["id"] as? String : nil,
                                                 permissionMode: url.map { Transcript.summary($0).permissionMode } ?? nil)))
        }
        // Stopped but still in the background list: woken with its own saved options; flags would start a copy (S17).
        let row = Self.agents(account, env: ctx.env, all: true)?
            .contains { $0["sessionId"] as? String == ref.sessionID && $0["kind"] as? String == "background" } ?? false
        guard account.canStart else {
            return .failure(CommandFailure(.notPermitted, "\(account.name) is for reading and answering only. Start sessions in another account."))
        }
        guard let url = Transcripts.find(sessionID: ref.sessionID, in: account) else {
            return .failure(CommandFailure(.notFound, "That conversation is no longer on the Mac."))
        }
        let folder = Self.history(url).cwd ?? ""
        var dir: ObjCBool = false
        guard !folder.isEmpty, FileManager.default.fileExists(atPath: folder, isDirectory: &dir), dir.boolValue else {
            return .failure(CommandFailure(.notFound, "That session's folder is no longer on the Mac."))
        }
        // Hatim's own launch: skip, with Chrome (CODE-NEW-6), unless Claude Code keeps the session's own options.
        return .success(.launch(Launch(account: account, claude: claude, folder: folder,
                                       args: ClaudeStart.resumeArguments(ref.sessionID, backgroundRow: row, extra: Self.testArgs),
                                       resumed: ref.sessionID)))
    }

    /// With no terminal (a phone that cannot show Claude Code's question): `claude --bg` with pipes (CODE-NEW-2).
    func start(_ n: CodeNewSession, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            switch prepare(n, ctx) {
            case .failure(let f): done(.failure(f))
            case .success(.running(let s)): done(.success(.codeStarted(s)))
            case .success(.launch(let l)): done(launch(l, ctx: ctx))
            }
        }
    }

    func resume(_ ref: CodeSessionRef, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            switch prepare(resume: ref, ctx) {
            case .failure(let f): done(.failure(f))
            case .success(.running(let s)): done(.success(.codeStarted(s)))
            case .success(.launch(let l)): done(launch(l, ctx: ctx))
            }
        }
    }

    /// `claude --bg` with no terminal; the background id from its output, the session id from the live list, and
    /// the permission mode once the transcript reports it (CODE-SET-8). A refusal says Claude Code's reason, and one
    /// that needs the owner's answer is offered as Answer at the Mac in Ferry Host's menu (lane new-session).
    private func launch(_ l: Launch, ctx: Context) -> Result<ReplyValue, CommandFailure> {
        let env = ctx.env.environment(for: l.account)
        // A resumed transcript already holds the old mode: only a line written after this start counts.
        let modeFrom = l.resumed.flatMap { Transcripts.find(sessionID: $0, in: l.account) }.map(Self.size) ?? 0
        let t0 = Date()
        // The phone waits `ClaudeStart.phoneWait` for codeNew and codeResume: every wait here ends by `macWait`.
        let deadline = t0.addingTimeInterval(ClaudeStart.macWait)
        let (code, out, err) = CodeLaunch.run(l.claude, l.args, env: env, cwd: l.folder, timeout: 30)
        HostLog.write(String(format: "code start %@ in %@: exit=%d %.1fs out=%@ err=%@", l.account.name, ClaudeEnvironment.tilde(URL(fileURLWithPath: l.folder)),
                             code, Date().timeIntervalSince(t0), Self.oneLine(out), Self.oneLine(err)) + " args=\(l.shown)")
        guard code == 0, let bgID = ClaudeStart.backgroundID(out + "\n" + err) else {
            let why = ClaudeStart.noSession(exit: code, output: err + "\n" + out, account: l.account.name)
            guard why.needsAnswer else { return .failure(CommandFailure(code == -2 ? .timedOut : .failed, why.sentence)) }
            // Never answered for him, never written for him (principle 2): his own terminal, on his click.
            ctx.atMac(l)
            return .failure(CommandFailure(.permissionMissing, why.sentence))
        }
        return started(l, bgID: bgID, ctx: ctx, modeFrom: modeFrom, deadline: deadline).map { .codeStarted($0) }
    }

    /// After `backgrounded · <id>`: the full session id from the live list, then the permission mode.
    private func started(_ l: Launch, bgID: String, ctx: Context, modeFrom: UInt64, deadline: Date) -> Result<CodeStarted, CommandFailure> {
        var sessionID = l.resumed
        var mode: String?
        let end = min(Date().addingTimeInterval(15), deadline)
        while Date() < end {
            if let list = Self.agents(l.account, env: ctx.env, all: true),
               let e = list.first(where: { $0["id"] as? String == bgID }), let sid = e["sessionId"] as? String {
                sessionID = sid
                break
            }
            Thread.sleep(forTimeInterval: 0.5)
        }
        guard let sid = sessionID else {
            return .failure(CommandFailure(.failed, "The session started (\(bgID)) but did not show in Claude Code's list."))
        }
        // A resumed session with no new prompt writes its mode late ("idle, send a prompt to start"): wait less.
        let modeEnd = min(Date().addingTimeInterval(l.resumed == nil ? 15 : 3), deadline)
        while Date() < modeEnd {
            if let url = Transcripts.find(sessionID: sid, in: l.account), let m = Self.mode(url, from: modeFrom) { mode = m; break }
            Thread.sleep(forTimeInterval: 0.5)
        }
        ctx.changed(l.account.id)
        HostLog.write("code started \(l.account.name) session=\(sid.prefix(8)) bg=\(bgID) mode=\(mode ?? "?")")
        return .success(CodeStarted(session: CodeSessionRef(account: l.account.id, sessionID: sid), backgroundID: bgID, permissionMode: mode))
    }

    /// What a start in a terminal came to before anyone answered anything.
    enum StartIn: @unchecked Sendable {
        case started(CodeStarted)
        /// Claude Code asks: the terminal shows its question; the watch holds what it drew until the phone takes it.
        case asks(PhoneTerminal, ClaudeStart.Question, StartWatch, Launch)
    }

    /// A start or resume in a pseudo-terminal Ferry Host owns (lane new-session, CODE-ASK-7, spike S17). In a folder
    /// the account trusts, `claude --bg` prints its id and exits by itself (S17: 1.01 s), as with pipes. In one it does
    /// not trust, and in the home folder always, Claude Code draws its own trust dialog instead of refusing; Ferry
    /// recognises it and hands the terminal to the phone, where the owner reads it and answers with his own keys.
    /// Ferry never types into it. `finished` runs once if the start ends by itself after asking (his Yes, or his No);
    /// never when the phone closes the terminal, which hangs it up and starts nothing.
    func startIn(_ s: CodeStartIn, id: UInt32, done: @escaping @Sendable (Result<StartIn, CommandFailure>) -> Void,
                 finished: @escaping @Sendable (CodeStartDone) -> Void) {
        work.async { [self] in
            let ctx = context()
            let prepared: Result<Prepared, CommandFailure>
            if let n = s.new { prepared = prepare(n, ctx) } else if let r = s.resume { prepared = prepare(resume: r, ctx) } else {
                prepared = .failure(CommandFailure(.failed, "There is nothing to start."))
            }
            let l: Launch
            switch prepared {
            case .failure(let f): return done(.failure(f))
            case .success(.running(let st)): return done(.success(.started(st)))
            case .success(.launch(let x)): l = x
            }
            let modeFrom = l.resumed.flatMap { Transcripts.find(sessionID: $0, in: l.account) }.map(Self.size) ?? 0
            let watch = StartWatch()
            let t0 = Date()
            guard let term = PhoneTerminal(id: id, command: [l.claude] + l.args, cwd: l.folder, ref: nil, backgroundID: "",
                                           env: ctx.env.environment(for: l.account), size: s.size, what: "start",
                                           output: { d in watch.add(d) }, exited: { st in watch.exit(st) }) else {
                return done(.failure(CommandFailure(.failed, "Could not open a terminal for Claude Code on the Mac.")))
            }
            let place = ClaudeEnvironment.tilde(URL(fileURLWithPath: l.folder))
            HostLog.write("code start-in \(l.account.name) in \(place): term \(id) pid=\(term.pid) args=\(l.shown)")
            // A trusted start ends in about a second; a question stays on screen. Anything else still waiting after
            // 10 s is shown to him as it is.
            var question: ClaudeStart.Question?
            let wait = Date().addingTimeInterval(10)
            while Date() < wait, watch.status == nil {
                if let q = ClaudeStart.question(onScreen: watch.text) { question = q; break }
                Thread.sleep(forTimeInterval: 0.1)
            }
            if let st = watch.status {
                let r = concluded(l, status: st, text: watch.text, asked: false, ctx: ctx, modeFrom: modeFrom, t0: t0)
                HostLog.write(String(format: "code start-in %@ ended by itself: status=%d %.1fs %@", l.account.name, st, Date().timeIntervalSince(t0),
                                     Self.oneLine(watch.text)))
                return done(r.map { .started($0) })
            }
            let q = question ?? .other
            HostLog.write(String(format: "code start-in %@ asks (%@) after %.1fs: the phone shows Claude Code's question", l.account.name, q.rawValue,
                                 Date().timeIntervalSince(t0)))
            watch.whenExited { [self] st in
                work.async { [self] in
                    let r = concluded(l, status: st, text: watch.text, asked: true, ctx: ctx, modeFrom: modeFrom, t0: t0)
                    HostLog.write("code start-in \(l.account.name) answered: status=\(st) " + {
                        switch r {
                        case .success(let s): "started \(s.session.sessionID.prefix(8))"
                        case .failure(let f): f.message
                        }
                    }())
                    switch r {
                    case .success(let started): finished(CodeStartDone(terminalID: id, started: started, message: nil))
                    case .failure(let f): finished(CodeStartDone(terminalID: id, started: nil, message: f.message))
                    }
                }
            }
            done(.success(.asks(term, q, watch, l)))
        }
    }

    /// How a start in a terminal ended: the session it started, or why not. After a question, an end without a session
    /// is his No (or Claude Code stopping); its own words stay on the phone's screen.
    private func concluded(_ l: Launch, status: Int32, text: String, asked: Bool, ctx: Context, modeFrom: UInt64, t0: Date)
        -> Result<CodeStarted, CommandFailure> {
        if let bgID = ClaudeStart.backgroundID(text) {
            return started(l, bgID: bgID, ctx: ctx, modeFrom: modeFrom, deadline: Date().addingTimeInterval(ClaudeStart.macWait - 20))
        }
        if asked { return .failure(CommandFailure(.cancelled, ClaudeStart.nothingStarted)) }
        let code = (status & 0x7F) == 0 ? (status >> 8) & 0xFF : 128 + (status & 0x7F)
        switch ClaudeStart.refusal(text) {
        case .some(let r): return .failure(CommandFailure(.failed, ClaudeStart.sentence(r, account: l.account.name)))
        case nil: return .failure(CommandFailure(.failed, ClaudeStart.silentSentence(exit: code)))
        }
    }

    /// "backgrounded · f7c33593 · name" (spike S8).
    static func backgroundID(_ s: String) -> String? { ClaudeStart.backgroundID(s) }

    /// The newest `permission-mode` line written after `from`.
    static func mode(_ url: URL, from: UInt64) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        try? h.seek(toOffset: from)
        guard let data = try? h.readToEnd() else { return nil }
        var mode: String?
        for line in data.split(separator: 0x0A) where line.range(of: Data("\"permission-mode\"".utf8)) != nil {
            if let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any], obj["type"] as? String == "permission-mode" {
                mode = obj["permissionMode"] as? String ?? mode
            }
        }
        return mode
    }

    static func firstLine(_ s: String) -> String? {
        s.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty }
    }

    static func oneLine(_ s: String) -> String {
        String(s.replacingOccurrences(of: "\n", with: " | ").trimmingCharacters(in: .whitespaces).prefix(240))
    }

    // MARK: Folders (CODE-NEW-5)

    func folders(_ accountID: String) -> Result<ReplyValue, CommandFailure> {
        let ctx = context()
        guard let account = account(accountID, ctx.env) else { return .failure(CommandFailure(.notFound, "That account is not on this Mac.")) }
        let fm = FileManager.default
        var found: [String: Date] = [:]
        let dirs = (try? fm.contentsOfDirectory(at: Transcripts.projects(account), includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        for d in dirs {
            guard let newest = Self.transcripts(in: d).first else { continue }
            guard let cwd = Self.history(newest.url, head: true).cwd else { continue }
            if newest.modified > found[cwd] ?? .distantPast { found[cwd] = newest.modified }
        }
        let trust = Self.trustRecords(account)
        // Every account's trust, so the phone can say for the chosen account whether Claude Code will ask first
        // (lane new-session); a folder that is gone is never offered (S17: 13 of 33 rows were).
        let records = ctx.env.accounts.compactMap { a in Self.trustRecords(a).map { (a.id, $0) } }
        let list = found.sorted { $0.value > $1.value }
            .filter { path, _ in var d: ObjCBool = false; return fm.fileExists(atPath: path, isDirectory: &d) && d.boolValue }
            .prefix(40).map { path, last in
                CodeFolder(path: path, account: account.id, lastUsed: last, trusted: trust.map { Self.trusted(path, records: $0) },
                           trustedBy: records.filter { Self.trusted(path, records: $0.1) }.map(\.0))
            }
        return .success(.codeFolders(Array(list)))
    }

    /// The account's `projects` records from its `.claude.json`, read only; nil when it cannot be read.
    static func trustRecords(_ account: ClaudeAccount) -> [String: Bool]? {
        let file = account.configDir == nil ? ClaudeEnvironment.home.appendingPathComponent(".claude.json")
                                            : account.folder.appendingPathComponent(".claude.json")
        guard let data = try? Data(contentsOf: file), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        var out: [String: Bool] = [:]
        for (path, v) in obj["projects"] as? [String: Any] ?? [:] {
            out[path] = (v as? [String: Any])?["hasTrustDialogAccepted"] as? Bool ?? false
        }
        return out
    }

    /// Trust is keyed on the git root inside a repository, and on the folder or a parent outside one (spike S8).
    static func trusted(_ path: String, records: [String: Bool]) -> Bool {
        let fm = FileManager.default
        // The home folder is trusted one session at a time, never on disk (Claude Code 2.1.322).
        if URL(fileURLWithPath: path).standardizedFileURL.path == ClaudeEnvironment.home.standardizedFileURL.path { return false }
        var p = URL(fileURLWithPath: path).standardizedFileURL
        var gitRoot: String?
        var probe = p
        while probe.path != "/" {
            if fm.fileExists(atPath: probe.appendingPathComponent(".git").path) { gitRoot = probe.path; break }
            probe = probe.deletingLastPathComponent()
        }
        if let gitRoot { return records[gitRoot] == true || records[path] == true }
        while true {
            if records[p.path] == true { return true }
            if p.path == "/" { return false }
            p = p.deletingLastPathComponent()
        }
    }

    // MARK: History (CODE-NEW-6)

    func history(_ accountID: String, query: String?) -> Result<ReplyValue, CommandFailure> {
        let ctx = context()
        guard let account = account(accountID, ctx.env) else { return .failure(CommandFailure(.notFound, "That account is not on this Mac.")) }
        let running = Set((Self.agents(account, env: ctx.env, all: false) ?? []).compactMap { $0["sessionId"] as? String })
        let fm = FileManager.default
        var all: [(url: URL, modified: Date)] = []
        for d in (try? fm.contentsOfDirectory(at: Transcripts.projects(account), includingPropertiesForKeys: nil)) ?? [] {
            all += Self.transcripts(in: d)
        }
        all.sort { $0.modified > $1.modified }
        let q = query?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        var out: [CodePastSession] = []
        for t in all.prefix(q.isEmpty ? 120 : 400) {
            let h = Self.history(t.url)
            guard let title = h.title ?? h.lastPrompt.map({ String($0.prefix(80)) }) else { continue }
            let folder = h.cwd ?? ""
            if !q.isEmpty, ![title, h.lastPrompt ?? "", folder].contains(where: { $0.lowercased().contains(q) }) { continue }
            let sid = t.url.deletingPathExtension().lastPathComponent
            out.append(CodePastSession(session: CodeSessionRef(account: account.id, sessionID: sid), title: title, folder: folder,
                                       lastPrompt: h.lastPrompt.map { String($0.prefix(300)) }, lastActive: t.modified, running: running.contains(sid)))
            if out.count == 60 { break }
        }
        return .success(.codeHistory(out))
    }

    /// The main transcripts in one project folder, newest first (subagent files live in subfolders; old ones are `agent-*`).
    static func transcripts(in dir: URL) -> [(url: URL, modified: Date)] {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey])) ?? []
        return files.compactMap { f -> (URL, Date)? in
            guard f.pathExtension == "jsonl", !f.lastPathComponent.hasPrefix("agent-") else { return nil }
            let v = try? f.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey])
            guard v?.isRegularFile == true else { return nil }
            return (f, v?.contentModificationDate ?? .distantPast)
        }.sorted { $0.1 > $1.1 }
    }

    struct Past { var title: String?; var lastPrompt: String?; var cwd: String? }

    /// Title, last prompt and folder from the end of a transcript (or its start, for the folder alone).
    static func history(_ url: URL, head: Bool = false) -> Past {
        var p = Past()
        guard let h = try? FileHandle(forReadingFrom: url) else { return p }
        defer { try? h.close() }
        let size = (try? h.seekToEnd()) ?? 0
        let window: UInt64 = head ? 64 * 1024 : 256 * 1024
        let start: UInt64 = head || size <= window ? 0 : size - window
        try? h.seek(toOffset: start)
        guard let data = try? h.read(upToCount: Int(min(window, size))) else { return p }
        var lines = data.split(separator: 0x0A)
        if start > 0, !lines.isEmpty { lines.removeFirst() }
        for line in lines {
            guard let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            if let c = obj["cwd"] as? String, !c.isEmpty {
                p.cwd = c
                if head { return p }
            }
            switch obj["type"] as? String {
            case "ai-title": p.title = obj["aiTitle"] as? String ?? p.title
            case "custom-title": p.title = obj["customTitle"] as? String ?? p.title
            case "last-prompt": p.lastPrompt = obj["lastPrompt"] as? String ?? p.lastPrompt
            case "user":
                if obj["isMeta"] as? Bool != true, let c = (obj["message"] as? [String: Any])?["content"] as? String,
                   !c.hasPrefix("<") { p.lastPrompt = c }
            default: break
            }
        }
        if !head, p.cwd == nil { p.cwd = history(url, head: true).cwd }
        return p
    }
}
