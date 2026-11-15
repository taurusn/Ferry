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
    }

    private let context: @Sendable () -> Context
    private let work = DispatchQueue(label: "ferry.host.code.run", qos: .userInitiated, attributes: .concurrent)
    private let lock = NSLock()
    private var lanes: [String: DispatchQueue] = [:]
    private var pending: [String: Int] = [:]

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

    /// Claude Code shows a dialog: its own `waiting`, or a background session blocked while it works.
    static func waiting(_ e: [String: Any]) -> Bool {
        let status = e["status"] as? String
        return status == "waiting" || (status == nil && e["state"] as? String == "blocked")
    }

    static func working(_ e: [String: Any]) -> Bool {
        let status = e["status"] as? String
        return status == "busy" || (status == nil && e["state"] as? String == "working") || waiting(e)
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

    func say(_ s: CodeSay, allowed: @escaping Allowed = { nil }, done: @escaping Done) {
        let key = "\(s.session.account)/\(s.session.sessionID)"
        lock.lock()
        let lane = lanes[key] ?? DispatchQueue(label: "ferry.host.code.say", qos: .userInitiated, target: work)
        lanes[key] = lane
        let ahead = pending[key, default: 0]
        pending[key] = ahead + 1
        lock.unlock()
        // An earlier reply to this session still waits: this one waits behind it, and the phone hears so at once.
        if ahead > 0 { done(.success(.codeSaid(.queued))) }
        lane.async { [self] in
            runSay(s, replied: ahead > 0, allowed: allowed, done: done)
            lock.lock()
            pending[key, default: 1] -= 1
            lock.unlock()
        }
    }

    private func runSay(_ s: CodeSay, replied alreadyReplied: Bool, allowed: @escaping Allowed, done: @escaping Done) {
        let ctx = context()
        let ref = s.session
        var replied = alreadyReplied
        var queuedAt: Date?
        let tag = "code say \(ref.sessionID.prefix(8))"
        // The phone hears exactly once; a failure after `.queued` becomes Ferry's own line in the conversation.
        func finish(_ r: Result<ReplyValue, CommandFailure>) {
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
        let first = live(ref, account, ctx.env)
        guard first.found else { return finish(.failure(CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac."))) }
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
            let tmark = turl.map(Self.size) ?? 0
            HostLog.write("\(tag) start iTerm chars=\(text.count)" + (pics.isEmpty ? "" : " photos=\(pics.count)"))
            let checks = ITermWriter.Checks(holds: { ctx.holds(ref) }, rows: { Self.agents(account, env: ctx.env, all: true) }, allowed: allowed)
            let typed = ITermWriter.shared.type(target, text: text, photos: pics, checks: checks) { w in
                let outcome: CodeSayOutcome = w == .draft ? .waitingDraft : w == .typing ? .waitingTyping : .queued   // asking, busy
                HostLog.write("\(tag) waits: \(w)")
                if !replied { replied = true; done(.success(.codeSaid(outcome))) }
            }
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
        var term: AttachTerminal?
        defer { term?.detach() }
        var mark: UInt64?
        var url = Transcripts.find(sessionID: ref.sessionID, in: account)
        HostLog.write("\(tag) start bg=\(bgID) chars=\(text.count)" + (pics.isEmpty ? "" : " photos=\(pics.count)"))
        // What attach draws (Ferry's own emulator), so a pasted photo's `[Image #n]` can be seen before the next paste.
        let screen = AttachScreen()
        var feed: (@Sendable (Data) -> Void)?
        if !pics.isEmpty { feed = { @Sendable d in screen.feed(d) } }

        /// The guard (S3): no ask held for this session, and a fresh list does not say it waits.
        func clear() -> Bool {
            if ctx.holds(ref) { return false }
            let l = live(ref, account, ctx.env)
            guard l.found, let e = l.entry else { return false }
            if Self.waiting(e) { return false }
            return !ctx.holds(ref)
        }
        /// Nil to go on; a failure when the phone may no longer steer.
        func stillAllowed() -> CommandFailure? {
            guard let why = allowed() else { return nil }
            HostLog.write("\(tag) not sent: the phone may no longer steer")
            return CommandFailure(.notPermitted, why)
        }
        func waitClear() -> Bool {
            while Date() < deadline {
                if stillAllowed() != nil { return false }
                if clear() { return true }
                if queuedAt == nil {
                    queuedAt = Date()
                    HostLog.write("\(tag) queued: Claude is asking something")
                    if !replied { replied = true; done(.success(.codeSaid(.queued))) }
                }
                Thread.sleep(forTimeInterval: 1)
            }
            return false
        }

        while true {
            guard waitClear() else {
                if let f = stillAllowed() { return finish(.failure(f)) }
                return finish(.failure(CommandFailure(.timedOut, "Claude was still asking something after 10 minutes, so the reply was not sent.")))
            }
            if term == nil {
                guard let t = AttachTerminal(claude: claude, id: bgID, env: env, onOutput: feed),
                      t.waitReady() else {
                    return finish(.failure(CommandFailure(.failed, "Could not open the session on the Mac.")))
                }
                term = t
                HostLog.write("\(tag) attached pid=\(t.pid) bytes=\(t.bytesRead)")
                continue   // attaching takes a moment: check the guard again before any key
            }
            guard let t = term else { break }
            if url == nil { url = Transcripts.find(sessionID: ref.sessionID, in: account) }
            if mark == nil { mark = url.map(Self.size) }
            if ctx.holds(ref) { continue }
            if let f = stillAllowed() { return finish(.failure(f)) }
            // Each photo as its own bracketed paste of its path (a path pasted with words stays text, S14), each
            // seen as `[Image #n]` before the next; then the reply whole, as one bracketed paste; then the guard
            // again; then Enter.
            pastedAny = true
            var attached = true
            var asked = false
            var ended = false
            for (i, u) in pics.enumerated() {
                // The guard before every paste, not only the first (review F9): an ask that arrived while the last
                // photo was drawing sends the whole reply round again once it closes.
                if i > 0, ctx.holds(ref) { asked = true; break }
                if i > 0, let f = stillAllowed() {
                    t.write("\u{15}")
                    pastedAny = false
                    return finish(.failure(f))
                }
                let before = Self.imageNumbers(screen.text())
                guard t.write("\u{1b}[200~" + u.path + "\u{1b}[201~") else { ended = true; break }
                if !screen.waitFor({ !Self.imageNumbers($0).subtracting(before).isEmpty }, timeout: 5) {
                    if t.isEnded { ended = true; break }
                    HostLog.write("\(tag) photo \(i + 1) not drawn as an image within 5 s; nothing sent")
                    attached = false
                    break
                }
            }
            // The session went away under the paste (review F10): say so now, not after the delivery wait.
            if ended {
                HostLog.write("\(tag) the session ended during the paste")
                pastedAny = false
                return finish(.failure(CommandFailure(.failed, "The session ended before the reply was sent.")))
            }
            if asked {
                // As with the held Enter below: once the dialog has closed, take Ferry's line back and paste again.
                HostLog.write("\(tag) ask arrived between photo pastes; the reply goes again once it closes")
                guard waitClear() else {
                    if let f = stillAllowed() { t.write("\u{15}"); pastedAny = false; return finish(.failure(f)) }
                    return finish(.failure(CommandFailure(.timedOut, "Claude was still asking something after 10 minutes, so the reply was not sent.")))
                }
                t.write("\u{15}")
                Thread.sleep(forTimeInterval: 0.2)
                continue
            }
            // Fail closed (review F2): a photo that stayed a path would reach Claude as a file path. Take the line
            // back and press nothing.
            if !attached {
                t.write("\u{15}")
                pastedAny = false
                return finish(.failure(CommandFailure(.failed, "The photo did not attach in the session, so nothing was sent. Claude Code on the Mac may keep files outside the project out of this session.")))
            }
            if !text.isEmpty, !t.write("\u{1b}[200~" + (pics.isEmpty ? "" : " ") + text + "\u{1b}[201~") {
                HostLog.write("\(tag) the session ended during the paste")
                pastedAny = false
                return finish(.failure(CommandFailure(.failed, "The session ended before the reply was sent.")))
            }
            Thread.sleep(forTimeInterval: 0.15)
            if ctx.holds(ref) {
                // An ask arrived between the paste and Enter: no Enter. Once the dialog has closed, clear Ferry's own
                // line and send the reply again whole, photos too (Ctrl+U takes them off with their placeholders, S14).
                HostLog.write("\(tag) ask arrived after the paste; Enter held back")
                guard waitClear() else {
                    if let f = stillAllowed() {
                        // The paste waits on the line unsent: take it back off before letting go.
                        t.write(String(repeating: "\u{15}\u{7f}", count: text.filter { $0 == "\n" }.count) + "\u{15}")
                        return finish(.failure(f))
                    }
                    return finish(.failure(CommandFailure(.timedOut, "Claude was still asking something after 10 minutes, so the reply was not sent.")))
                }
                let lines = text.filter { $0 == "\n" }.count
                t.write(String(repeating: "\u{15}\u{7f}", count: lines) + "\u{15}")
                Thread.sleep(forTimeInterval: 0.2)
                continue
            }
            if let f = stillAllowed() {
                t.write(String(repeating: "\u{15}\u{7f}", count: text.filter { $0 == "\n" }.count) + "\u{15}")
                return finish(.failure(f))
            }
            guard t.write("\r") else {
                HostLog.write("\(tag) the session ended before Enter")
                pastedAny = false
                return finish(.failure(CommandFailure(.failed, "The session ended before the reply was sent.")))
            }
            CodePhotos.markPasted(photoIDs)
            HostLog.write("\(tag) sent\(queuedAt == nil ? "" : String(format: " after %.1fs in the queue", Date().timeIntervalSince(queuedAt!)))")
            break
        }
        confirm(ref, account: account, url: url, mark: mark ?? 0, text: text, pics: pics, tag: tag, ctx: ctx, finish: finish)
    }

    /// The iTerm session a live row runs in, when Ferry may type into it (lane tty, CODE-TTY): nil for a background
    /// session, another terminal (Terminal.app, tmux, VS Code and the rest keep Type at the Mac), or the feature off.
    static func iTermTarget(_ ref: CodeSessionRef, _ e: [String: Any], _ account: ClaudeAccount, _ ctx: Context) -> ITermWriter.Target? {
        guard ITermWriter.enabled, e["kind"] as? String != "background" else { return nil }
        let pid = Int32(e["pid"] as? Int ?? 0)
        guard pid > 0, ctx.place(ref, pid).hasPrefix("iTerm"), let tty = CodeControls.tty(of: pid) else { return nil }
        return ITermWriter.Target(ref: ref, account: account, pid: pid, tty: "/dev/\(tty)")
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
                let checks = ITermWriter.Checks(holds: { ctx.holds(ref) }, rows: { Self.agents(account, env: ctx.env, all: true) }, allowed: allowed)
                let r = ITermWriter.shared.interrupt(target, checks: checks, working: { [self] in
                    let x = live(ref, account, ctx.env)
                    guard x.found else { return nil }
                    return x.entry.map(Self.working) ?? false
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
            guard Self.working(e) else {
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
                    return !Self.working(e)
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

    // MARK: New and resume (CODE-NEW-1, 2, 5, 6)

    /// The flags for how careful a session is; Skip is the account's own launch on this Mac.
    static func careFlags(_ care: CodeCare) -> [String] {
        switch care {
        case .skip: ["--dangerously-skip-permissions"]
        case .auto: ["--permission-mode", "auto"]
        case .askFirst: ["--permission-mode", "default"]
        case .planFirst: ["--permission-mode", "plan"]
        }
    }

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

    func start(_ n: CodeNewSession, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            guard let account = account(n.account, ctx.env) else { return done(.failure(CommandFailure(.notFound, "That account is not on this Mac."))) }
            guard account.canStart else {
                return done(.failure(CommandFailure(.notPermitted, "\(account.name) is for reading and answering only. Start sessions in another account.")))
            }
            guard let claude = ctx.env.claudePath else { return done(.failure(CommandFailure(.unsupported, "Claude Code was not found on this Mac."))) }
            let folder = ClaudeEnvironment.expand(n.folder).standardizedFileURL.path
            var dir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: folder, isDirectory: &dir), dir.boolValue else {
                return done(.failure(CommandFailure(.notFound, "That folder is not on the Mac.")))
            }
            let prompt = n.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !prompt.isEmpty else { return done(.failure(CommandFailure(.failed, "Write a first prompt."))) }
            var args = ["--bg"] + Self.careFlags(n.care) + ["--chrome"]
            if let m = n.model, !m.isEmpty { args += ["--model", m] }
            if let name = n.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { args += ["--name", name] }
            args += Self.testArgs
            // A prompt that starts with "-" would read as a flag.
            args.append(prompt.hasPrefix("-") ? " " + prompt : prompt)
            done(launch(args, account: account, folder: folder, claude: claude, ctx: ctx, resumed: nil))
        }
    }

    func resume(_ ref: CodeSessionRef, done: @escaping Done) {
        work.async { [self] in
            let ctx = context()
            guard let account = account(ref.account, ctx.env) else { return done(.failure(CommandFailure(.notFound, "That account is not on this Mac."))) }
            guard let claude = ctx.env.claudePath else { return done(.failure(CommandFailure(.unsupported, "Claude Code was not found on this Mac."))) }
            // Still running: open it instead of starting a copy.
            if let list = Self.agents(account, env: ctx.env, all: false), let e = list.first(where: { $0["sessionId"] as? String == ref.sessionID }) {
                let url = Transcripts.find(sessionID: ref.sessionID, in: account)
                HostLog.write("code resume \(ref.sessionID.prefix(8)): already running")
                return done(.success(.codeStarted(CodeStarted(session: ref, backgroundID: e["kind"] as? String == "background" ? e["id"] as? String : nil,
                                                               permissionMode: url.map { Transcript.summary($0).permissionMode } ?? nil))))
            }
            guard account.canStart else {
                return done(.failure(CommandFailure(.notPermitted, "\(account.name) is for reading and answering only. Start sessions in another account.")))
            }
            guard let url = Transcripts.find(sessionID: ref.sessionID, in: account) else {
                return done(.failure(CommandFailure(.notFound, "That conversation is no longer on the Mac.")))
            }
            let folder = Self.history(url).cwd ?? ""
            var dir: ObjCBool = false
            guard !folder.isEmpty, FileManager.default.fileExists(atPath: folder, isDirectory: &dir), dir.boolValue else {
                return done(.failure(CommandFailure(.notFound, "That session's folder is no longer on the Mac.")))
            }
            // Hatim's own launch: skip, with Chrome (CODE-NEW-6).
            let args = ["--bg", "--resume", ref.sessionID] + Self.careFlags(.skip) + ["--chrome"] + Self.testArgs
            done(launch(args, account: account, folder: folder, claude: claude, ctx: ctx, resumed: ref.sessionID))
        }
    }

    /// `claude --bg` with no terminal; the background id from its output, the session id from the live list, and
    /// the permission mode once the transcript reports it (CODE-SET-8).
    private func launch(_ args: [String], account: ClaudeAccount, folder: String, claude: String, ctx: Context, resumed: String?)
        -> Result<ReplyValue, CommandFailure> {
        let env = ctx.env.environment(for: account)
        // A resumed transcript already holds the old mode: only a line written after this start counts.
        let modeFrom = resumed.flatMap { Transcripts.find(sessionID: $0, in: account) }.map(Self.size) ?? 0
        let t0 = Date()
        // The phone waits 60 s for codeNew and codeResume: every wait here ends by 50 s.
        let deadline = t0.addingTimeInterval(50)
        let (code, out, err) = CodeLaunch.run(claude, args, env: env, cwd: folder, timeout: 30)
        // Flags only: the prompt and the name are the owner's words and stay out of the log (review rest R4).
        var shownArgs = args
        if resumed == nil, !shownArgs.isEmpty { shownArgs[shownArgs.count - 1] = "<prompt>" }
        if let i = shownArgs.firstIndex(of: "--name"), i + 1 < shownArgs.count { shownArgs[i + 1] = "<name>" }
        let shown = shownArgs.joined(separator: " ")
        HostLog.write(String(format: "code start %@ in %@: exit=%d %.1fs out=%@ err=%@", account.name, ClaudeEnvironment.tilde(URL(fileURLWithPath: folder)),
                             code, Date().timeIntervalSince(t0), Self.oneLine(out), Self.oneLine(err)) + " args=\(shown)")
        if (out + err).contains("Workspace not trusted") {
            // Never answered for him, never written for him (principle 2). Claude Code keeps no trust for the home
            // folder ("trusted one session at a time", seen 15:03), so running claude there once would not help.
            if (out + err).contains("home directory is trusted one session at a time") || folder == ClaudeEnvironment.home.standardizedFileURL.path {
                return .failure(CommandFailure(.permissionMissing,
                                               "\(account.name) has not trusted this folder: Claude Code trusts the home folder one session at a time, so a session started from the phone needs a project folder."))
            }
            return .failure(CommandFailure(.permissionMissing,
                                           "\(account.name) has not trusted this folder yet. Run claude there once at the Mac and accept its trust prompt."))
        }
        guard code == 0, let bgID = Self.backgroundID(out + "\n" + err) else {
            return .failure(CommandFailure(.failed, Self.firstLine(err) ?? Self.firstLine(out) ?? "Claude Code could not start the session."))
        }
        // The full session id from the live list.
        var sessionID = resumed
        var mode: String?
        let end = min(Date().addingTimeInterval(15), deadline)
        while Date() < end {
            if let list = Self.agents(account, env: ctx.env, all: true),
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
        let modeEnd = min(Date().addingTimeInterval(resumed == nil ? 15 : 3), deadline)
        while Date() < modeEnd {
            if let url = Transcripts.find(sessionID: sid, in: account), let m = Self.mode(url, from: modeFrom) { mode = m; break }
            Thread.sleep(forTimeInterval: 0.5)
        }
        ctx.changed(account.id)
        HostLog.write("code started \(account.name) session=\(sid.prefix(8)) bg=\(bgID) mode=\(mode ?? "?")")
        return .success(.codeStarted(CodeStarted(session: CodeSessionRef(account: account.id, sessionID: sid), backgroundID: bgID, permissionMode: mode)))
    }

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

    /// "backgrounded · f7c33593 · name" (spike S8).
    static func backgroundID(_ s: String) -> String? {
        for line in s.split(whereSeparator: \.isNewline) where line.contains("backgrounded") {
            let parts = line.components(separatedBy: CharacterSet(charactersIn: "·•")).map { $0.trimmingCharacters(in: .whitespaces) }
            if let i = parts.firstIndex(where: { $0.hasSuffix("backgrounded") }), i + 1 < parts.count {
                let id = parts[i + 1].split(separator: " ").first.map(String.init) ?? ""
                if !id.isEmpty, id.allSatisfy({ $0.isHexDigit }) { return id }
            }
        }
        return nil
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
        let list = found.sorted { $0.value > $1.value }.prefix(40).map { path, last in
            CodeFolder(path: path, account: account.id, lastUsed: last, trusted: trust.map { Self.trusted(path, records: $0) })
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
