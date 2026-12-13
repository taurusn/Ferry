import Foundation
import Darwin
import FerryKit

/// One phone's terminal on a background session (CODE-TERM-1 to 3): `claude attach <id>` in a pseudo-terminal Ferry
/// Host owns, sized by the phone (TIOCSWINSZ when it opens and on every resize). A thread drains its output from the
/// first byte to the last, whatever it is, and hands each read to the phone without waiting for it: a reader that
/// stalls makes attach stop reading keys (spike S3). Keys are written by a queue of their own, so a terminal that
/// stops reading never blocks the phone's session. Closing hangs up attach; the session keeps running (S3).
final class PhoneTerminal: @unchecked Sendable {
    let id: UInt32
    /// The session it attaches to; nil for a start running in it (lane new-session, CODE-ASK-7).
    let ref: CodeSessionRef?
    let backgroundID: String
    let pid: pid_t
    private(set) var size: CodeTermSize
    private let fd: Int32
    private let writer = DispatchQueue(label: "ferry.host.code.term.write", qos: .userInitiated)
    private let lock = NSLock()
    private var closing = false
    private var finished = false
    private let output: @Sendable (Data) -> Void
    private let exited: @Sendable (Int32) -> Void
    private let what: String
    private(set) var bytesOut = 0

    /// `ended` runs once if attach exits by itself (never after `close()`).
    convenience init?(id: UInt32, ref: CodeSessionRef, backgroundID: String, claude: String, env: [String: String], size: CodeTermSize,
                      output: @escaping @Sendable (Data) -> Void, ended: @escaping @Sendable (String) -> Void) {
        self.init(id: id, command: [claude, "attach", backgroundID], cwd: nil, ref: ref, backgroundID: backgroundID, env: env, size: size,
                  what: "attach", output: output,
                  exited: { _ in ended("The terminal closed on the Mac. The session keeps running unless it was stopped.") })
    }

    /// Any `claude` command in a pseudo-terminal, in `cwd` (the home folder when nil). `exited` runs once, with the
    /// wait status, if the command ends by itself (never after `close()`).
    init?(id: UInt32, command: [String], cwd: String?, ref: CodeSessionRef?, backgroundID: String, env: [String: String], size: CodeTermSize,
          what: String, output: @escaping @Sendable (Data) -> Void, exited: @escaping @Sendable (Int32) -> Void) {
        self.id = id
        self.ref = ref
        self.backgroundID = backgroundID
        self.size = size.clamped
        self.output = output
        self.exited = exited
        self.what = what
        guard let (pid, fd) = Self.spawn(command, env: Self.terminalEnvironment(env), size: self.size, cwd: cwd) else { return nil }
        self.pid = pid
        self.fd = fd
        let t = Thread { [self] in drain() }
        t.name = "ferry.host.code.term.read"
        t.qualityOfService = .userInitiated
        t.start()
    }

    /// The account's environment as a plain xterm with true colour: never the variables of the terminal Ferry Host
    /// itself was started from (iTerm's would make Claude Code draw for iTerm).
    static func terminalEnvironment(_ base: [String: String]) -> [String: String] {
        var env = base
        for k in env.keys where k.hasPrefix("ITERM_") || k.hasPrefix("LC_TERMINAL") || k.hasPrefix("TERM_PROGRAM")
            || ["TERM_SESSION_ID", "COLUMNS", "LINES", "KITTY_WINDOW_ID", "WEZTERM_PANE", "GHOSTTY_RESOURCES_DIR", "TMUX"].contains(k) {
            env[k] = nil
        }
        env["TERM"] = "xterm-256color"
        env["COLORTERM"] = "truecolor"
        return env
    }

    /// forkpty with everything prepared before the fork; the child only closes files and execs.
    static func spawn(_ args: [String], env: [String: String], size: CodeTermSize, cwd: String? = nil) -> (pid_t, Int32)? {
        let argv = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: args.count + 1)
        for (i, a) in args.enumerated() { argv[i] = strdup(a) }
        argv[args.count] = nil
        let pairs = env.map { "\($0.key)=\($0.value)" }
        let envp = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: pairs.count + 1)
        for (i, p) in pairs.enumerated() { envp[i] = strdup(p) }
        envp[pairs.count] = nil
        let home = strdup(cwd ?? ClaudeEnvironment.home.path)
        defer {
            for i in 0..<args.count { free(argv[i]) }
            argv.deallocate()
            for i in 0..<pairs.count { free(envp[i]) }
            envp.deallocate()
            free(home)
        }
        let maxFD = min(getdtablesize(), 4096)
        var ws = winsize(ws_row: UInt16(size.rows), ws_col: UInt16(size.cols), ws_xpixel: 0, ws_ypixel: 0)
        var master: Int32 = -1
        let child = forkpty(&master, nil, nil, &ws)
        if child == 0 {
            // The fork ran on a dispatch worker, whose thread blocks signals; exec keeps that mask, so attach would
            // never see SIGWINCH (no redraw on resize) or SIGHUP (no clean hang-up), as seen 15:22. Unblock all and
            // put the usual ones back to their defaults. No allocation here: only async-signal-safe calls.
            var none = sigset_t()
            sigprocmask(SIG_SETMASK, &none, nil)
            signal(SIGHUP, SIG_DFL); signal(SIGINT, SIG_DFL); signal(SIGQUIT, SIG_DFL); signal(SIGTERM, SIG_DFL)
            signal(SIGWINCH, SIG_DFL); signal(SIGPIPE, SIG_DFL); signal(SIGCHLD, SIG_DFL); signal(SIGTSTP, SIG_DFL)
            signal(SIGTTIN, SIG_DFL); signal(SIGTTOU, SIG_DFL); signal(SIGALRM, SIG_DFL)
            // Ferry Host's own files (sockets, the hook listener, the phones' links) never reach attach.
            var f: Int32 = 3
            while f < maxFD { Darwin.close(f); f += 1 }
            _ = chdir(home)
            execve(argv[0], argv, envp)
            _exit(127)
        }
        guard child > 0, master >= 0 else { return nil }
        return (child, master)
    }

    /// Reads until attach is gone, also after `close()`: a child exiting with output still queued on its terminal waits
    /// for it to drain (seen 15:20: attach stuck exiting once the reader stopped first). After `close()` the output is
    /// dropped instead of sent. The descriptor closes and attach is reaped here, once.
    private func drain() {
        var buf = [UInt8](repeating: 0, count: TerminalMessage.maxData)
        var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        while true {
            p.revents = 0
            let r = poll(&p, 1, 200)
            if r < 0 { if errno == EINTR { continue }; break }
            if r == 0 { continue }
            let n = read(fd, &buf, buf.count)
            if n > 0 {
                lock.lock()
                let send = !closing
                lock.unlock()
                if send {
                    bytesOut += n
                    output(Data(buf[0..<n]))
                }
            } else if n < 0, errno == EINTR || errno == EAGAIN {
                continue
            } else {
                break // attach closed its side (EOF or EIO)
            }
        }
        lock.lock()
        let byUs = closing
        finished = true
        lock.unlock()
        // Closed on the writer's queue, after any write in progress, so no key can reach a reused descriptor.
        writer.sync { _ = Darwin.close(fd) }
        var status: Int32 = 0
        var reaped = false
        for _ in 0..<100 {
            if waitpid(pid, &status, WNOHANG) == pid { reaped = true; break }
            usleep(50_000)
        }
        if byUs {
            HostLog.write("code term \(id) detached (\(what) pid \(pid) \(reaped ? "reaped" : "not reaped after 5 s"))")
        } else {
            HostLog.write("code term \(id) \(what) exited by itself (status \(status)) after \(bytesOut) bytes")
            exited(status)
        }
    }

    /// TIOCSWINSZ on the master: the kernel sends attach SIGWINCH and it redraws at the phone's size.
    func resize(_ s: CodeTermSize) {
        let c = s.clamped
        lock.lock()
        let gone = closing || finished
        if !gone { size = c }
        lock.unlock()
        guard !gone else { return }
        writer.async { [self] in setSize(c) }
    }

    private func setSize(_ c: CodeTermSize) {
        guard !isFinished else { return }
        var ws = winsize(ws_row: UInt16(c.rows), ws_col: UInt16(c.cols), ws_xpixel: 0, ws_ypixel: 0)
        // TIOCSWINSZ is _IOW('t', 103, struct winsize), which Swift cannot import as a macro.
        let tiocswinsz: UInt = 0x8008_7467
        let r = ioctl(fd, tiocswinsz, &ws)
        HostLog.write("code term \(id) resize \(c.cols)x\(c.rows)\(r == 0 ? "" : " failed errno=\(errno)")")
    }

    /// Writes keys in order, off the caller's queue, in small pieces so a long paste never overfills attach's input.
    func write(_ data: Data) {
        writer.async { [self] in
            lock.lock()
            let gone = closing || finished
            lock.unlock()
            guard !gone else { return }
            data.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                var off = 0
                var spins = 0
                while off < raw.count {
                    let n = Darwin.write(fd, base + off, min(1024, raw.count - off))
                    if n < 0 {
                        if (errno == EINTR || errno == EAGAIN), spins < 400 { spins += 1; usleep(5_000); continue }
                        return
                    }
                    off += n
                }
            }
        }
    }

    /// Hangs up the terminal, as closing a terminal window would; the reader drains until attach has gone and reaps
    /// it. A firmer signal follows only if attach is still there after 1.5 s and 3 s. The session keeps running (S3).
    func close() {
        lock.lock()
        let already = closing || finished
        closing = true
        lock.unlock()
        guard !already else { return }
        let pid = pid
        kill(pid, SIGHUP)
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1.5) { [self] in
            if !isFinished { kill(pid, SIGTERM) }
        }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 3) { [self] in
            if !isFinished { kill(pid, SIGKILL) }
        }
    }

    private var isFinished: Bool { lock.lock(); defer { lock.unlock() }; return finished }
}

/// What a start in a terminal drew, held until the phone takes the terminal (lane new-session): before that nothing goes
/// to the phone; after, every byte goes in order, the held ones first. Also keeps everything for reading the end.
final class StartWatch: @unchecked Sendable {
    private let lock = NSLock()
    private var all = Data()
    private var held = Data()
    private var forward: (@Sendable (Data) -> Void)?
    private var exitStatus: Int32?
    private var onExit: (@Sendable (Int32) -> Void)?
    /// What is kept for reading: Claude Code's dialog and its last lines fit many times over.
    private static let keep = 256 * 1024

    func add(_ d: Data) {
        lock.lock(); defer { lock.unlock() }
        all.append(d)
        if all.count > Self.keep { all.removeFirst(all.count - Self.keep) }
        if let forward { forward(d) } else { held.append(d) }
    }

    func exit(_ status: Int32) {
        lock.lock()
        exitStatus = status
        let cb = onExit
        onExit = nil
        lock.unlock()
        cb?(status)
    }

    var status: Int32? { lock.lock(); defer { lock.unlock() }; return exitStatus }
    var text: String { lock.lock(); let d = all; lock.unlock(); return ClaudeStart.plainText(d) }

    /// From now on bytes go to `to`, the held ones first; `to` must not block (it queues the frame).
    func forward(to: @escaping @Sendable (Data) -> Void) {
        lock.lock(); defer { lock.unlock() }
        if !held.isEmpty { to(held); held = Data() }
        forward = to
    }

    /// Runs `cb` once when the start ends by itself, at once if it already has.
    func whenExited(_ cb: @escaping @Sendable (Int32) -> Void) {
        lock.lock()
        if let s = exitStatus { lock.unlock(); cb(s); return }
        onExit = cb
        lock.unlock()
    }
}

extension CodeService {
    /// Opens a phone's terminal on a background session (CODE-TERM-1). Runs off the service's queue; `done` gets the
    /// terminal, or why not. Interactive sessions in a terminal app have no Terminal tab (C2's Type at the Mac stands).
    func openTerminal(_ o: CodeTermOpen, id: UInt32, output: @escaping @Sendable (Data) -> Void, ended: @escaping @Sendable (String) -> Void,
                      done: @escaping @Sendable (Result<PhoneTerminal, CommandFailure>) -> Void) {
        let env = claudeEnvironment
        DispatchQueue.global(qos: .userInitiated).async {
            let ref = o.session
            guard let account = env.accounts.first(where: { $0.id == ref.account }) else {
                return done(.failure(CommandFailure(.notFound, "That account is not on this Mac.")))
            }
            guard let claude = env.claudePath else { return done(.failure(CommandFailure(.unsupported, "Claude Code was not found on this Mac."))) }
            guard let list = CodeRunner.agents(account, env: env, all: true) else {
                return done(.failure(CommandFailure(.failed, "Could not read Claude Code's sessions on the Mac.")))
            }
            guard let e = list.first(where: { $0["sessionId"] as? String == ref.sessionID }) else {
                return done(.failure(CommandFailure(.notFound, "This session is not running on the Mac.")))
            }
            guard e["kind"] as? String == "background", let bgID = e["id"] as? String else {
                return done(.failure(CommandFailure(.unsupported, "This session lives in a terminal app. Type at the Mac, or bring it here.")))
            }
            if let s = e["state"] as? String, s == "stopped" || s == "failed" {
                return done(.failure(CommandFailure(.notFound, "This session has stopped. Resume it to open its terminal.")))
            }
            guard let t = PhoneTerminal(id: id, ref: ref, backgroundID: bgID, claude: claude, env: env.environment(for: account), size: o.size,
                                        output: output, ended: ended) else {
                return done(.failure(CommandFailure(.failed, "Could not open the session's terminal on the Mac.")))
            }
            HostLog.write("code term \(id) open \(account.name) session=\(ref.sessionID.prefix(8)) bg=\(bgID) attach pid=\(t.pid) size=\(t.size.cols)x\(t.size.rows)")
            done(.success(t))
        }
    }
}
