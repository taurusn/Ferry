// `s15tool serve <sock> <tty>`: S15-full's race host (spike S3 re-run through iTerm).
//
// Plays Ferry Host for one test session: the hook socket the prototype helper (`spikes/code-hook2/build/ferry-hook`)
// reaches, holding every PermissionRequest until the driver says release (then it denies), and the senders, which
// write to the test window's iTerm session through Ferry Host's own channel (`ITermChannel`). The guarded sender is
// the v2 write path: gate 1 (the process leads its terminal), gate 5 (no request held), gates 2 and 3 (the screen is
// Claude's prompt box and it is empty), the bracketed paste, the exact-box check, gates 1 and 5 again and Enter in one
// exclusive slot of the channel. The unguarded control pastes and presses Enter with no checks.
//
// Driven by JSON lines on stdin; prints JSON lines (events and answers) on stdout. Times are CLOCK_UPTIME_RAW ns.
import Darwin
import Foundation

final class Holds: @unchecked Sendable {
    let lock = NSLock()
    var held: [String: UInt64] = [:]          // session id -> arrival
    var waiters: [String: DispatchSemaphore] = [:]
    var events: [[String: Any]] = []
    func any() -> Bool { lock.lock(); defer { lock.unlock() }; return !held.isEmpty }
}

let holds = Holds()
let outLock = NSLock()
func emit(_ o: [String: Any]) { outLock.lock(); out(o); outLock.unlock() }

func serveHooks(_ path: String) {
    unlink(path)
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    withUnsafeMutableBytes(of: &addr.sun_path) { raw in
        let b = Array(path.utf8.prefix(raw.count - 1))
        raw.copyBytes(from: b)
    }
    let ok = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
    guard ok == 0, listen(fd, 16) == 0 else { fail("hook socket: \(String(cString: strerror(errno)))") }
    Thread.detachNewThread {
        while true {
            let c = accept(fd, nil, nil)
            if c < 0 { continue }
            Thread.detachNewThread { handle(c) }
        }
    }
}

func handle(_ c: Int32) {
    var data = Data()
    var buf = [UInt8](repeating: 0, count: 65536)
    while true {
        let n = read(c, &buf, buf.count)
        if n <= 0 { break }
        data.append(buf, count: n)
    }
    let t = now()
    let ev = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    let name = ev["hook_event_name"] as? String ?? "?"
    let sid = ev["session_id"] as? String ?? "?"
    var reply = Data()
    if name == "PermissionRequest" {
        let sem = DispatchSemaphore(value: 0)
        holds.lock.lock(); holds.held[sid] = t; holds.waiters[sid] = sem; holds.lock.unlock()
        emit(["ev": "hook", "name": name, "t": t, "sid": sid, "tool": ev["tool_name"] as? String ?? ""])
        _ = sem.wait(timeout: .now() + 120)
        holds.lock.lock(); holds.held[sid] = nil; holds.waiters[sid] = nil; holds.lock.unlock()
        let deny: [String: Any] = ["hookSpecificOutput": ["hookEventName": "PermissionRequest",
                                                          "decision": ["behavior": "deny", "message": "S15-full: denied by the host at the end of the trial."]]]
        reply = try! JSONSerialization.data(withJSONObject: deny)
        emit(["ev": "released", "t": now(), "sid": sid])
    } else {
        emit(["ev": "hook", "name": name, "t": t, "sid": sid])
    }
    _ = reply.withUnsafeBytes { write(c, $0.baseAddress, reply.count) }
    close(c)
}

/// Gate 1 from the kernel: the pid is alive, not stopped, and leads its terminal's foreground group.
func gate1(_ pid: Int32) -> TerminalTyping.Foreground {
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
    var kp = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.size
    guard sysctl(&mib, 4, &kp, &size, nil, 0) == 0, size > 0 else { return .exited }
    let stat = Int32(kp.kp_proc.p_stat)
    return TerminalTyping.foreground(.init(alive: true, stopped: stat == SSTOP, zombie: stat == SZOMB,
                                           pgid: kp.kp_eproc.e_pgid, tpgid: kp.kp_eproc.e_tpgid))
}

func paste(_ s: String) -> String { "\u{1b}[200~" + TerminalTyping.sanitize(s) + "\u{1b}[201~" }

/// Gate 0 (lead decision 03:35): Claude is idle at its prompt, from a fresh `claude agents --json --all`.
func atRest(_ sid: String) -> Bool {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    p.arguments = ["claude", "agents", "--json", "--all"]
    p.environment = ProcessInfo.processInfo.environment.filter { k, _ in
        !(k.hasPrefix("CLAUDE_CODE_") || ["CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"].contains(k))
    }
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    guard (try? p.run()) != nil else { return false }
    let d = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard let rows = (try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]],
          let row = rows.first(where: { $0["sessionId"] as? String == sid }) else { return false }
    return row["status"] as? String == "idle"
}

func guardedReply(_ p: ITermChannel.Place, pid: Int32, sid: String, gate0: Bool, text: String) -> [String: Any] {
    var r: [String: Any] = ["guarded": true, "gate0": gate0, "t_start": now()]
    if gate1(pid) != .foreground { r["aborted"] = "gate1 before paste"; return r }
    if gate0, !atRest(sid) { r["aborted"] = "gate0 before paste (Claude busy)"; return r }
    if holds.any() { r["aborted"] = "held before paste"; return r }
    guard case .success(let s0) = channel.screen(p) else { r["aborted"] = "screen read failed"; return r }
    guard case .prompt(let b0) = TerminalTyping.read(s0) else {
        if case .blocked(let o) = TerminalTyping.read(s0) { r["aborted"] = "screen before paste: \(o.rawValue)" }
        return r
    }
    if !b0.isEmpty { r["aborted"] = "draft before paste"; return r }
    let pastedBefore = TerminalTyping.pastedLabels(b0.text)
    if holds.any() { r["aborted"] = "held before paste (2)"; return r }
    r["t_paste"] = now()
    _ = channel.write(p, paste(text), newline: false)
    r["t_paste_end"] = now()
    usleep(150_000)   // the box draws
    guard case .success(let s1) = channel.screen(p) else { r["aborted"] = "screen read failed (2)"; return r }
    let expected = TerminalTyping.Expected(text: TerminalTyping.sanitize(text))
    switch TerminalTyping.read(s1) {
    case .blocked(let o):
        r["aborted"] = "screen after paste: \(o.rawValue)"
        return r
    case .prompt(let b1):
        if TerminalTyping.match(b1, expected: expected, pastedBefore: pastedBefore) != .exact {
            r["aborted"] = "box not exactly Ferry's text"
            r["takeBack"] = TerminalTyping.takeBack(b1, expected: expected, pastedBefore: pastedBefore) as Any
            return r
        }
    }
    // Gate 0 again (a fresh read, about 100 ms), then the last gates and Enter, with no other iTerm call between them.
    if gate0, !atRest(sid) { r["aborted"] = "gate0 before Enter (Claude busy)"; r["takeBack"] = true; return r }
    let res: [String: Any] = channel.exclusive {
        var x: [String: Any] = [:]
        if gate1(pid) != .foreground { x["aborted"] = "gate1 before Enter"; return x }
        let held = holds.any()
        let check = now()
        x["t_check"] = check
        if held { x["aborted"] = "held before Enter"; return x }
        _ = channel.enterNow(p)
        x["t_enter_end"] = now()
        x["enter_sent"] = true
        return x
    }
    r.merge(res) { $1 }
    return r
}

func unguardedReply(_ p: ITermChannel.Place, text: String) -> [String: Any] {
    var r: [String: Any] = ["guarded": false, "t_start": now()]
    r["t_paste"] = now()
    _ = channel.write(p, paste(text), newline: false)
    r["t_paste_end"] = now()
    usleep(150_000)   // the same pause the guarded sender spends on its screen read
    r["held_at_enter"] = holds.any()
    r["t_check"] = now()
    _ = channel.exclusive { channel.enterNow(p) }
    r["t_enter_end"] = now()
    r["enter_sent"] = true
    return r
}

func runServe(sock: String, tty: String) {
    setvbuf(stdout, nil, _IOLBF, 0)
    serveHooks(sock)
    var place: ITermChannel.Place? = nil
    func p() -> ITermChannel.Place? {
        if place == nil, case .success(let x) = channel.locate(tty: tty) { place = x }
        return place
    }
    emit(["ev": "ready", "t": now()])
    while let line = readLine() {
        guard let cmd = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any], let op = cmd["op"] as? String else { continue }
        let id = cmd["id"] as Any
        switch op {
        case "locate":
            place = nil
            if let x = p() { emit(["id": id, "ok": true, "window": x.window, "tab": x.tab, "uid": x.uid]) } else { emit(["id": id, "ok": false]) }
        case "screen":
            guard let x = p(), case .success(let s) = channel.screen(x) else { emit(["id": id, "ok": false]); continue }
            var o: [String: Any] = ["id": id, "ok": true, "screen": s]
            switch TerminalTyping.read(s) {
            case .prompt(let b): o["box"] = ["lines": b.lines, "empty": b.isEmpty, "suggestion": b.isSuggestion, "mode": b.mode as Any, "vim": b.vim]
            case .blocked(let ob): o["blocked"] = ob.rawValue
            }
            emit(o)
        case "send":   // the trial's own prompt, sent while the session is idle
            guard let x = p() else { emit(["id": id, "ok": false]); continue }
            _ = channel.write(x, paste(cmd["text"] as? String ?? ""), newline: false)
            usleep(400_000)
            _ = channel.write(x, "", newline: true)
            emit(["id": id, "ok": true, "t": now()])
        case "keys":   // raw keys for the harness (Backspaces to clear its own leftovers)
            guard let x = p() else { emit(["id": id, "ok": false]); continue }
            let r = channel.write(x, cmd["text"] as? String ?? "", newline: cmd["nl"] as? Bool ?? false)
            emit(["id": id, "ok": (try? r.get()) != nil])
        case "reply":
            guard let x = p() else { emit(["id": id, "ok": false]); continue }
            let at = (cmd["at"] as? NSNumber)?.uint64Value ?? now()
            let guarded = cmd["guarded"] as? Bool ?? true
            let text = cmd["text"] as? String ?? ""
            let pid = Int32((cmd["pid"] as? NSNumber)?.intValue ?? 0)
            let sid = cmd["sid"] as? String ?? ""
            let gate0 = cmd["gate0"] as? Bool ?? true
            Thread.detachNewThread {
                while now() < at { usleep(500) }
                var r = guarded ? guardedReply(x, pid: pid, sid: sid, gate0: gate0, text: text) : unguardedReply(x, text: text)
                r["id"] = id
                r["ev"] = "reply"
                emit(r)
            }
        case "held":
            holds.lock.lock(); let h = holds.held; holds.lock.unlock()
            emit(["id": id, "held": h])
        case "release":
            holds.lock.lock(); let ws = Array(holds.waiters.values); holds.lock.unlock()
            ws.forEach { $0.signal() }
            emit(["id": id, "released": ws.count])
        case "quit":
            unlink(sock)
            exit(0)
        default:
            emit(["id": id, "error": "unknown op"])
        }
    }
    unlink(sock)
}
