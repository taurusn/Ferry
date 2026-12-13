import AppKit
import CoreGraphics
import Darwin
import Foundation
import FerryKit

/// Every write into a Claude Code session that lives in iTerm (PRD-code CODE-TTY-1 to 7, 11 to 14,
/// `docs/design/terminal-typing.md` v2.1): replies, photos, slash commands, Interrupt, the mode, Bring here. One writer,
/// through `ITermChannel` (in process, by unique id, one global queue for every iTerm Apple event).
///
/// Before every write: Claude at rest (gate 0), the process (1), the screen (2), the box empty or probed (3), the owner
/// not typing in that window (4), nothing waiting on the owner (5), the phone still allowed and the Mac unlocked (6).
/// Every key, paste and Enter goes with gates 1, 4, 5 and 6 checked in the same slot of the iTerm queue. Before Enter the
/// box must hold exactly Ferry's text. Drafts are never cut: the reply waits. A reply waits **outside** the session's
/// write lock, which is held only while a write sequence runs (review F1), so Interrupt never queues behind a waiting
/// reply: it cancels it. Nothing read from iTerm and no reply text is logged.
///
/// Broadcast Input (review F7, lead decision 06:23): iTerm's `write text` broadcasts, and its scripting cannot say
/// whether broadcast is on. In a window holding more than one session, the other sessions' text is read right before
/// the probe key and the first paste and again after each; Ferry's text showing up in one of them means no Enter, its
/// text taken back with as many Backspaces as it pasted, each session verified, and the window refused for 10 minutes.
/// Esc and Shift+Tab go unwatched unless broadcast was seen in that window in the last 10 minutes.
final class ITermWriter: @unchecked Sendable {
    static let shared = ITermWriter()
    let channel = ITermChannel()
    private let lock = NSLock()
    /// One write lock per session.
    private var lanes: [String: NSLock] = [:]
    /// Cancel and Interrupt bump the session's generation; a reply begun before stops at its next look.
    private var generations: [String: Int] = [:]
    private var cancelWhy: [String: String] = [:]
    /// Ferry's last reply per session, so an Interrupt that puts it back in the box can take it out (CODE-TTY-11).
    private var lastReply: [String: String] = [:]
    /// iTerm windows where Ferry's text showed up in another session in the last 10 minutes (Broadcast Input, review F7).
    private var broadcast = TerminalTyping.BroadcastMemory()

    /// S15-full's S3 race through iTerm passed on 2026-11-15 04:36 to 04:41 (lead's rule, 03:31): 0 of 24 guarded
    /// trials reached a dialog (12 with gate 0, 12 without it), while the unguarded control's Enter landed on the open
    /// dialog in 7 of 8 and ran its command each time. Numbers in `docs/lanes/tty/LOG.md`.
    static let raceProven = true

    /// Ferry types into iTerm sessions. A Debug host started with FERRY_TTY_ON=1 turns it on for the checks before
    /// the race has passed; FERRY_TTY_OFF=1 turns it off, for checks of the older path.
    static var enabled: Bool {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if env["FERRY_TTY_OFF"] == "1" { return false }
        if env["FERRY_TTY_ON"] == "1" { return true }
        #endif
        return raceProven
    }

    /// One iTerm session to write into.
    struct Target: Sendable {
        var ref: CodeSessionRef
        var account: ClaudeAccount
        var pid: Int32
        /// "/dev/ttys004"
        var tty: String
    }

    typealias Fail = CommandFailure

    private func key(_ r: CodeSessionRef) -> String { "\(r.account)/\(r.sessionID)" }

    private func lane(_ r: CodeSessionRef) -> NSLock {
        lock.lock(); defer { lock.unlock() }
        if let l = lanes[key(r)] { return l }
        let l = NSLock()
        lanes[key(r)] = l
        return l
    }

    /// Runs `body` holding the session's write lock: it waits for a write sequence in progress (seconds), never for a
    /// waiting reply, which holds no lock.
    func onLane<T>(_ ref: CodeSessionRef, _ body: () -> T) -> T {
        let l = lane(ref)
        l.lock(); defer { l.unlock() }
        return body()
    }

    /// The phone's Cancel on a waiting reply, or an Interrupt: every reply of the session begun before stops at its
    /// next look, with `why` as its sentence.
    func cancel(_ ref: CodeSessionRef, why: String = Say.cancelled) {
        lock.lock(); generations[key(ref), default: 0] += 1; cancelWhy[key(ref)] = why; lock.unlock()
    }

    func generation(_ ref: CodeSessionRef) -> Int { lock.lock(); defer { lock.unlock() }; return generations[key(ref)] ?? 0 }

    private func cancelled(_ ref: CodeSessionRef, since g: Int) -> String? {
        lock.lock(); defer { lock.unlock() }
        return (generations[key(ref)] ?? 0) != g ? (cancelWhy[key(ref)] ?? Say.cancelled) : nil
    }

    // MARK: Sentences (CODE-TTY-10; the phone translates each one, CodeMacWords)

    enum Say {
        static let typingWait = "Waiting: someone is typing in that window at the Mac."
        static let typingFail = "Someone kept typing in that window at the Mac, so the reply was not sent."
        static let draftWait = "You left words in Claude's prompt at the Mac."
        static let unclear = "Ferry could not verify the Mac prompt. Switch away from iTerm and try again."
        static let draftFail = "Your words stayed in Claude's prompt at the Mac, so the reply was not sent."
        static let askingFail = "Claude was still asking something after 2 minutes, so the reply was not sent."
        static let busyFail = "Claude was still working after 10 minutes, so the reply was not sent."
        static let busyMode = "Claude is working. Change the mode when the turn ends."
        static let bringBusy = "Claude is working. Bring here when it finishes, or Interrupt first."
        static let bringAsking = "Claude is asking something in that window. Answer it first, then bring the session here."
        /// Lane busy-fix: the turn is over but background shells or a subagent still run in the session.
        static let bringBackground = "Background work is still running in that session. Bring it here once that ends."
        static let cantSee = "Ferry can't see Claude's prompt in that iTerm window. Bring here or Type at the Mac."
        static let editor = "An editor is open in that window. Close it at the Mac, then try again."
        static let menu = "A menu is open in that window. Close it at the Mac, then try again."
        static let history = "A history search is open in that window. Close it at the Mac, then try again."
        static let transcript = "The transcript view is open in that window. Close it at the Mac, then try again."
        static let exited = "Claude has exited in that window."
        static let suspended = "Claude is suspended in that window (Ctrl+Z)."
        static let notInFront = "Something else is running in front of Claude in that window."
        static let twoWindows = "This conversation is open in two windows."
        static let notRunningHere = "This session is not running on the Mac."
        static let noAnswer = "iTerm did not answer."
        static let notRunning = "iTerm isn't running."
        static let notAllowed = "Let Ferry Host control iTerm at the Mac (System Settings, Privacy & Security, Automation), then try again."
        static let notAsked = "Allow Ferry Host to control iTerm at the Mac."
        static let gone = "That iTerm window is gone."
        static let vim = "Typing is off for this account: Claude Code uses vim keys in it. Type at the Mac."
        static let menuCommand = "Opens a menu in iTerm. Type at the Mac to use it."
        static let modelCommand = "A session in iTerm keeps its model and effort. Bring it here to change them."
        static let endsSession = "Ferry does not end a session in an iTerm window. Type at the Mac to do it there."
        static let useBring = "Use Bring here in the session's menu to move it to the background."
        static let nothing = "There is nothing to send."
        static let changed = "Claude's prompt changed while Ferry typed, so nothing was sent."
        static let probeChanged = "Claude's prompt changed while Ferry checked it, so nothing was sent. Ferry typed one x there, which may still be in the prompt. Check it at the Mac."
        static let leftAlone = "Something else is in Claude's prompt at the Mac, so Ferry did not press Enter. Check it there."
        static let notTakenBack = "Ferry could not take its words back out of Claude's prompt at the Mac. Check it there."
        static let photo = "The photo did not attach in the session, so nothing was sent."
        static let cancelled = "Cancelled. Nothing was typed at the Mac."
        static let interruptedReply = "Interrupted, so this reply was not sent."
        static let notStopped = "Claude did not stop. Try again."
        static let promptBack = "Your prompt is back in Claude's box at the Mac."
        /// Broadcast Input (review F7, lead decision 06:23): Ferry's text showed up in another session of the window
        /// and was taken back everywhere, or the window is remembered from the last 10 minutes.
        static let broadcast = "Broadcast Input is on in that iTerm window, so Ferry didn't type."
        /// The same, when Ferry could not confirm its text left every session it reached.
        static let broadcastLeft = "Broadcast Input is on in that iTerm window, so Ferry didn't press Enter, and its words may still be in the window's other panes."
    }

    static func failure(_ f: ITermChannel.Failure) -> Fail {
        switch f {
        case .notRunning: Fail(.unsupported, Say.notRunning)
        case .notFound, .moved: Fail(.notFound, Say.gone)
        case .notAllowed: Fail(.permissionMissing, Say.notAllowed)
        case .notAsked: Fail(.permissionMissing, Say.notAsked)
        case .timedOut: Fail(.timedOut, Say.noAnswer)
        case .failed(let n, _): Fail(.failed, "iTerm did not take the text (error \(n)).")
        }
    }

    // MARK: Permission (CODE-TTY-15)

    /// macOS Automation for iTerm, read without asking (or with `ask`, letting macOS show its prompt; never on the
    /// main thread).
    static func automation(ask: Bool) -> AutomationState {
        var target = AEAddressDesc()
        let id = Data(ITermChannel.bundleID.utf8)
        let made = id.withUnsafeBytes { AECreateDesc(DescType(typeApplicationBundleID), $0.baseAddress, id.count, &target) }
        guard made == noErr else { return .unknown }
        defer { AEDisposeDesc(&target) }
        switch AEDeterminePermissionToAutomateTarget(&target, AEEventClass(typeWildCard), AEEventID(typeWildCard), ask) {
        case noErr: return .allowed
        case -1744: return .notAsked
        case -1743: return .denied
        default: return .unknown
        }
    }

    // MARK: Gates

    /// Gate 1, from the kernel.
    static func process(_ pid: Int32) -> TerminalTyping.Foreground {
        guard pid > 0, let kp = ProcessTree.info(pid) else { return .exited }
        let stat = Int32(kp.kp_proc.p_stat)
        return TerminalTyping.foreground(.init(alive: true, stopped: stat == SSTOP, zombie: stat == SZOMB,
                                               pgid: kp.kp_eproc.e_pgid, tpgid: kp.kp_eproc.e_tpgid))
    }

    static func processFailure(_ f: TerminalTyping.Foreground) -> Fail? {
        switch f {
        case .foreground: nil
        case .exited: Fail(.notFound, Say.exited)
        case .suspended: Fail(.busy, Say.suspended)
        case .notInFront: Fail(.busy, Say.notInFront)
        }
    }

    static func obstacleFailure(_ o: TerminalTyping.Obstacle) -> Fail {
        switch o {
        case .editor: Fail(.busy, Say.editor)
        case .menu: Fail(.busy, Say.menu)
        case .history: Fail(.busy, Say.history)
        case .transcript: Fail(.busy, Say.transcript)
        case .dialog, .unknown: Fail(.unsupported, Say.cantSee)
        }
    }

    /// The account turned vim keys on (`editorMode` in its `.claude.json`, read by FerryKit's rule): typing is off.
    static func vimAccount(_ a: ClaudeAccount) -> Bool {
        let file = a.configDir.map { URL(fileURLWithPath: $0).appendingPathComponent(".claude.json") }
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude.json")
        #if DEBUG
        if CodeService.testHooks, ITermWriter.testVimAccount == a.id { return true }
        #endif
        guard let d = try? Data(contentsOf: file), d.count < 64 << 20 else { return false }
        return TerminalTyping.vimEditor(claudeJSON: d)
    }

    /// Seconds since the last key-down on the Mac's own keyboard (per-type counter: Ferry's injected keys and moves
    /// leave it alone, Monitors.swift).
    static func keyboardQuiet() -> TimeInterval {
        #if DEBUG
        if CodeService.testHooks, let v = ITermWriter.testTyping, Date() < v { return 0 }
        #endif
        return CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: .keyDown)
    }

    #if DEBUG
    /// Debug test hook (`code-tty-vim:<account id>`): that account reads as one with vim keys on, so the refusal is
    /// checked without touching any real account's settings (empty clears it).
    nonisolated(unsafe) static var testVimAccount: String?
    /// Debug test hook (`code-tty-typing:<seconds>`): gate 4 reads the owner as typing until then, so the check never
    /// needs his keyboard faked.
    nonisolated(unsafe) static var testTyping: Date?
    #endif

    /// What the writer needs from the runner for one action, read fresh each time.
    struct Checks {
        var ticket: CodeReplyTicket?
        var generation: Int?
        var willEnter: (() -> Void)?
        /// Gate 5: Ferry holds a question for this session (in memory, no I/O).
        var holds: () -> Bool
        /// Gate 5's second half, gate 0 and the two-windows check: a fresh `claude agents` read (nil when it failed).
        var rows: () -> [[String: Any]]?
        /// Gate 6: nil while the phone may steer and the Mac is unlocked.
        var allowed: () -> String?
        /// Gates 0 and 5 from a fresh row (lane busy-fix, spike S16): asking, in a turn, or at rest. Background work
        /// between turns is rest. The runner reads Claude Code's session file and the transcript (`CodeRunner.live`);
        /// without them, the list alone, as careful as before.
        var live: ([String: Any]) -> CodeTurn.Live = {
            CodeTurn.live(status: $0["status"] as? String, state: $0["state"] as? String, file: nil, transcript: nil)
        }
    }

    /// The session's place in iTerm, by the Claude process's tty.
    func place(_ t: Target) -> Result<ITermChannel.Place, Fail> {
        guard ITermChannel.isRunning else { return .failure(Self.failure(.notRunning)) }
        // Never let a write be the thing that makes macOS ask (CODE-TTY-15): the owner allows it at the Mac first.
        switch Self.automation(ask: false) {
        case .notAsked: return .failure(Self.failure(.notAsked))
        case .denied: return .failure(Self.failure(.notAllowed))
        case .allowed, .unknown: break
        }
        return channel.locate(tty: t.tty).mapError(Self.failure)
    }

    /// The session's screen; a session that moved (a tab dragged or reordered) is found again by its tty, the same
    /// unique id required (review F20).
    private func readScreen(_ t: Target, _ p: inout ITermChannel.Place) -> Result<String, Fail> {
        switch channel.screen(p) {
        case .success(let s): return .success(s)
        case .failure(.moved):
            guard case .success(let q) = channel.locate(tty: t.tty), q.uid == p.uid else { return .failure(Self.failure(.moved)) }
            p = q
            return channel.screen(p).mapError(Self.failure)
        case .failure(let f): return .failure(Self.failure(f))
        }
    }

    // MARK: Broadcast Input (review F7, lead decision 06:23)

    private func broadcastSeen(_ window: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return broadcast.recent(window: window, at: Date())
    }

    private func noteBroadcast(_ window: Int) {
        lock.lock(); broadcast.note(window: window, at: Date()); lock.unlock()
    }

    /// What a write into the session's window needs (FerryKit's `broadcastPlan`): `nil`, go unwatched; the other
    /// sessions' text read right now, to compare after the write; or a failure (refused, or iTerm did not answer).
    /// `paste`: a paste or the probe key. Esc and Shift+Tab (`paste: false`) cost no Apple event unless broadcast was
    /// seen in that window in the last 10 minutes.
    private func broadcastWatch(_ p: ITermChannel.Place, paste: Bool) -> Result<[String: String]?, Fail> {
        let seen = broadcastSeen(p.window)
        if !paste, !seen { return .success(nil) }
        let n: Int
        switch channel.sessions(window: p.window) {
        case .success(let x): n = x
        case .failure(let f): return .failure(Self.failure(f))
        }
        switch TerminalTyping.broadcastPlan(paste: paste, sessions: n, seenRecently: seen) {
        case .none: return .success(nil)
        case .refuse: return .failure(Fail(.unsupported, Say.broadcast))
        case .watch: return channel.others(p).map { Optional($0) }.mapError(Self.failure)
        }
    }

    #if DEBUG
    /// Debug test hook (`code-tty-broadcast:<tty>`): the window holding that session reads as one where Ferry's text
    /// showed up in another session just now, so the refusals are checked live without Broadcast Input on (it needs a
    /// real key press). Empty clears every window.
    func testBroadcast(tty: String) -> Bool {
        if tty.isEmpty { lock.lock(); broadcast = .init(); lock.unlock(); return true }
        guard case .success(let p) = channel.locate(tty: tty) else { return false }
        noteBroadcast(p.window)
        return true
    }
    #endif

    typealias Waiting = TerminalTyping.Wait

    /// Bring here fails at once on any reason to wait (lead decision on review F2); replies wait.
    enum Mode { case wait, failAtOnce }

    /// What one write keeps across its looks at the gates.
    struct GateState {
        /// One clock per reason (review F3).
        var clock = TerminalTyping.WaitClock()
        var knownDraft: [String]?
        var knownSuggestion: [String]?
        var probes = 0
        var told: Waiting?
    }

    enum Look { case go(TerminalTyping.PromptBox), probe(TerminalTyping.PromptBox), wait(Waiting), fail(Fail) }

    /// One look at gates 0 to 6, without a key. `allowDraft`: Ferry's own text is in the box (a wait after a paste).
    private func look(_ t: Target, _ p: inout ITermChannel.Place, _ c: Checks, _ s: inout GateState, allowDraft: Bool, mode: Mode) -> Look {
        if let why = c.allowed() { return .fail(Fail(.notPermitted, why)) }
        if let f = Self.processFailure(Self.process(t.pid)) { return .fail(f) }
        guard let rows = c.rows() else { return .fail(Fail(.failed, "Could not read Claude Code's sessions on the Mac.")) }
        let mine = rows.filter { $0["sessionId"] as? String == t.ref.sessionID }
        if mine.count > 1 { return .fail(Fail(.busy, Say.twoWindows)) }
        // A session missing from the list is not "busy" (review F34).
        guard let row = mine.first else { return .fail(Fail(.notFound, Say.notRunningHere)) }
        let live = c.live(row)
        let busy = live == .turn
        let screen: String
        switch readScreen(t, &p) {
        case .success(let x): screen = x
        case .failure(let f): return .fail(f)
        }
        var box: TerminalTyping.PromptBox?
        var obstacle: TerminalTyping.Obstacle?
        switch TerminalTyping.read(screen) {
        case .prompt(let b): box = b
        case .blocked(let o): obstacle = o
        }
        let asking = c.holds() || live == .asking || obstacle == .dialog
        // The screen gate is judged at rest, at the moment of writing; while Claude works or asks, any screen means the
        // reply waits (review F4).
        if let o = obstacle, o != .dialog, !busy, !asking { return .fail(Self.obstacleFailure(o)) }
        if box?.vim == true { return .fail(Fail(.unsupported, Say.vim)) }
        let current = (try? channel.isCurrent(p).get()) ?? true
        if current { s.knownSuggestion = nil }
        var lk = TerminalTyping.BoxLook.empty
        if !allowDraft, let box { lk = TerminalTyping.look(box, knownDraft: s.knownDraft, knownSuggestion: s.knownSuggestion, current: current) }
        if lk == .probe, s.probes >= TerminalTyping.probeLimit { return .fail(Fail(.busy, Say.unclear)) }
        var facts = TerminalTyping.HoldFacts(asking: asking, busy: busy, draft: lk == .draft, current: current, keyboardQuiet: Self.keyboardQuiet())
        facts.unclear = lk == .unclear
        let reason = TerminalTyping.reason(facts)
        let waited = s.clock.tick(reason, at: Date())
        facts.waited = waited
        facts.typingWaited = waited
        if mode == .failAtOnce, let reason {
            switch reason {
            case .busy: return .fail(Fail(.busy, Say.bringBusy))
            case .asking: return .fail(Fail(.busy, Say.bringAsking))
            case .unclear: return .fail(Fail(.busy, Say.unclear))
            case .draft: return .fail(Fail(.busy, Say.draftWait))
            case .typing: return .fail(Fail(.busy, Say.typingFail))
            }
        }
        switch TerminalTyping.hold(facts) {
        case .go:
            guard let box else { return .fail(Fail(.unsupported, Say.cantSee)) }
            return lk == .probe ? .probe(box) : .go(box)
        case .wait(let w): return .wait(w)
        case .fail(let w):
            switch w {
            case .asking: return .fail(Fail(.timedOut, Say.askingFail))
            case .busy: return .fail(Fail(.timedOut, Say.busyFail))
            case .unclear: return .fail(Fail(.timedOut, Say.unclear))
            case .draft: return .fail(Fail(.timedOut, Say.draftFail))
            case .typing: return .fail(Fail(.busy, Say.typingFail))
            case nil: return .fail(Fail(.locked, "The Mac is locked. Unlock it to reply."))
            }
        }
    }

    /// Looks until the gates say go (or probe), reporting every change of reason. Holds no lock.
    private func waitForGates(_ t: Target, _ p: inout ITermChannel.Place, _ c: Checks, _ s: inout GateState, generation g: Int,
                              allowDraft: Bool = false, mode: Mode = .wait,
                              notify: (Waiting) -> Void) -> Result<(box: TerminalTyping.PromptBox, probe: Bool), Fail> {
        while true {
            if c.ticket?.stopped == true { return .failure(Fail(.cancelled, Say.cancelled)) }
            if let why = cancelled(t.ref, since: g) { return .failure(Fail(.failed, why)) }
            switch look(t, &p, c, &s, allowDraft: allowDraft, mode: mode) {
            case .go(let b): s.told = nil; return .success((b, false))
            case .probe(let b): s.told = nil; return .success((b, true))
            case .fail(let f): return .failure(f)
            case .wait(let w):
                if s.told != w { s.told = w; notify(w) }
                Thread.sleep(forTimeInterval: w == .typing ? 0.5 : 1)
            }
        }
    }

    /// One key, paste or Enter with gates 1, 4, 5 and 6 checked in the same slot of the iTerm queue, nothing else in
    /// between (CODE-TTY-3; reviews F2, F6, F10). "ok", or what stopped it: "process", "typing", "asking", "allowed",
    /// "write".
    private func guardedWrite(_ t: Target, _ p: ITermChannel.Place, _ c: Checks, _ text: String?, enter: Bool = false,
                              write: CodeReplyTicket.Write? = nil, requireBackground: Bool = false) -> String {
        return channel.exclusive {
            let current = channel.isCurrentNow(p)
            if current && (write == .probe || requireBackground) { return "typing" }
            if enter { c.willEnter?() }
            if Self.process(t.pid) != .foreground { return "process" }
            if current, Self.keyboardQuiet() < TerminalTyping.quietNeeded { return "typing" }
            if c.holds() { return "asking" }
            if c.allowed() != nil { return "allowed" }
            if let write {
                if let g = c.generation, cancelled(t.ref, since: g) != nil { return "cancelled" }
                if c.ticket?.begin(write) == false { return "cancelled" }
            }
            if enter {
                if case .failure = channel.enterNow(p) { return "write" }
            } else if let text, case .failure = channel.writeNow(p, text, newline: false) {
                return "write"
            }
            return "ok"
        }
    }

    private static func paste(_ s: String) -> String { "\u{1b}[200~" + s + "\u{1b}[201~" }

    /// Reads the box (after letting it draw).
    private func readBox(_ p: ITermChannel.Place, settle: TimeInterval = 0.15) -> Result<TerminalTyping.Screen, Fail> {
        Thread.sleep(forTimeInterval: settle)
        return channel.screen(p).map(TerminalTyping.read).mapError(Self.failure)
    }

    /// Gate 3's probe (lead decision 05:21): one plain `x`, the box read; then one Backspace and the box read again.
    /// Never in a session that is iTerm's current one in front (review F5). `nil`: a gate closed first and nothing was
    /// typed. `.other`: the box was left as it was found after the key, and the phone is told. Nothing read is logged.
    /// `watch`: the window's other sessions read right before the key (Broadcast Input, review F7): an `x` that showed
    /// in one of them and went again with the Backspace refuses the reply and marks the window.
    private func probe(_ t: Target, _ p: ITermChannel.Place, _ c: Checks, before: TerminalTyping.PromptBox,
                       watch: [String: String]?, tag: String) -> Result<TerminalTyping.ProbeReading?, Fail> {
        if (try? channel.isCurrent(p).get()) != false { return .success(nil) }
        let sent = guardedWrite(t, p, c, TerminalTyping.probeKey, write: .probe)
        guard sent == "ok" else {
            HostLog.write("\(tag) probe not typed: \(sent)")
            return sent == "write" ? .failure(Fail(.failed, Say.noAnswer)) : .success(nil)
        }
        func reading(_ s: Result<TerminalTyping.Screen, Fail>) -> TerminalTyping.PromptBox? {
            if case .success(.prompt(let b)) = s { return b }
            return nil
        }
        var verdict = TerminalTyping.ProbeReading.other
        for wait in [0.12, 0.25, 0.5] {
            verdict = TerminalTyping.probe(before: before, after: reading(readBox(p, settle: wait)))
            if verdict != .other { break }
        }
        let afterKey = watch == nil ? nil : try? channel.others(p).get()
        guard verdict != .other else {
            if let w = watch, let a = afterKey, !TerminalTyping.echoes([TerminalTyping.probeKey], before: w, after: a).isEmpty {
                noteBroadcast(p.window)
                HostLog.write("\(tag) probe: the key showed in another session of this window (Broadcast Input); left as it is")
                return .failure(Fail(.unsupported, Say.broadcastLeft))
            }
            HostLog.write("\(tag) probe: the box read neither as a suggestion nor as a draft; left as it is")
            return .success(.other)
        }
        if case .failure(let f) = channel.write(p, "\u{7f}", newline: false) { return .failure(Self.failure(f)) }
        var undone = false
        for wait in [0.12, 0.25, 0.5] {
            if TerminalTyping.probeUndone(verdict, before: before, after: reading(readBox(p, settle: wait))) { undone = true; break }
        }
        if let w = watch, let a = afterKey, case .success(let b) = channel.others(p) {
            let hit = w.keys.filter { id in
                guard let x = w[id], let y = a[id], let z = b[id] else { return false }
                return TerminalTyping.probeBroadcast(before: x, afterKey: y, afterBackspace: z)
            }
            if !hit.isEmpty {
                noteBroadcast(p.window)
                HostLog.write("\(tag) probe: the key showed in \(hit.count) other session(s) of this window and went with the Backspace (Broadcast Input)")
                return .failure(Fail(.unsupported, undone ? Say.broadcast : Say.broadcastLeft))
            }
        }
        if undone {
            HostLog.write("\(tag) probe: \(verdict == .suggestion ? "a suggestion; goes on" : "the owner's draft; waits")")
            return .success(verdict)
        }
        HostLog.write("\(tag) probe: the box did not read as before after the Backspace; left as it is")
        return .success(.other)
    }

    enum TakenBack { case removed, foundEmpty, left }

    /// CODE-TTY-6: counted Backspaces, never Ctrl+U, each batch with gates 1, 4, 5 and 6 checked in the same slot, then
    /// the box must read empty, or as it read before Ferry's first paste (`before`). `foundEmpty`: nothing of Ferry's
    /// was there, so no key was sent (the caller must not type the reply again on that, review F8).
    private func takeBack(_ t: Target, _ p: ITermChannel.Place, _ c: Checks, _ expected: TerminalTyping.Expected, pastedBefore: Set<Int>,
                          before: TerminalTyping.PromptBox?, tag: String) -> TakenBack {
        var sent = false
        for _ in 0..<3 {
            guard case .success(.prompt(let b)) = readBox(p, settle: 0.1) else { return .left }
            guard let n = TerminalTyping.takeBack(b, expected: expected, pastedBefore: pastedBefore, before: before) else {
                HostLog.write("\(tag) the box holds more than Ferry's text; left as it is")
                return .left
            }
            if n == 0 { return sent ? .removed : .foundEmpty }
            guard guardedWrite(t, p, c, String(repeating: "\u{7f}", count: n)) == "ok" else { return .left }
            sent = true
        }
        if case .success(.prompt(let b)) = readBox(p, settle: 0.15), TerminalTyping.takeBack(b, expected: expected, pastedBefore: pastedBefore, before: before) == 0 {
            return .removed
        }
        return .left
    }

    // MARK: Typing a reply (CODE-TTY-4, 5)

    private enum Step { case entered, again, retry, fail(Fail) }

    /// Types `text` (and the photos before it) into the session and presses Enter, or fails with one sentence.
    /// `notify` hears each change of wait (the phone shows it). Ferry's text is sanitised here. Waits hold no lock;
    /// the session's write lock is taken only for a write sequence, and only when free (otherwise it looks again).
    func type(_ t: Target, text raw: String, photos: [URL] = [], checks c: Checks, mode: Mode = .wait,
              notify: @escaping (Waiting) -> Void = { _ in }) -> Result<Void, Fail> {
        var c = c
        let g = c.generation ?? generation(t.ref)
        c.generation = g
        let tag = "code tty \(t.ref.sessionID.prefix(8))"
        let text = TerminalTyping.sanitize(raw.trimmingCharacters(in: .whitespacesAndNewlines)).trimmingCharacters(in: .whitespacesAndNewlines)
        // Only control characters: nothing to type, and Enter must never go on an empty box (review F21).
        if text.isEmpty, photos.isEmpty { return .failure(Fail(.failed, Say.nothing)) }
        if Self.vimAccount(t.account) { return .failure(Fail(.unsupported, Say.vim)) }
        var p: ITermChannel.Place
        switch place(t) {
        case .success(let x): p = x
        case .failure(let f): return .failure(f)
        }
        // A window remembered for Broadcast Input refuses at once, before any wait (review F7); no Apple event unless
        // the window is remembered. Checked again, with the others read, right before the write.
        if case .failure(let f) = broadcastWatch(p, paste: false) {
            HostLog.write("\(tag) not typed: \(f.message)")
            return .failure(f)
        }
        var s = GateState()
        var rounds = 0
        // Retried whole when a question arrives between the first paste and Enter (CODE-SAY-1), at most four times.
        while rounds < 4 {
            let ready: (box: TerminalTyping.PromptBox, probe: Bool)
            switch waitForGates(t, &p, c, &s, generation: g, mode: mode, notify: notify) {
            case .success(let r): ready = r
            case .failure(let f): HostLog.write("\(tag) not typed: \(f.message)"); return .failure(f)
            }
            let l = lane(t.ref)
            guard l.try() else { Thread.sleep(forTimeInterval: 0.2); continue }
            let step = writeStep(t, &p, c, &s, generation: g, mode: mode, ready: ready, text: text, photos: photos, tag: tag, notify: notify)
            l.unlock()
            switch step {
            case .entered: return .success(())
            case .again: continue
            case .retry: rounds += 1
            case .fail(let f): HostLog.write("\(tag) not typed: \(f.message)"); return .failure(f)
            }
        }
        return .failure(Fail(.timedOut, Say.askingFail))
    }

    /// One write sequence, holding the session's write lock: the probe, or the pastes, the exact-box check and Enter.
    private func writeStep(_ t: Target, _ p: inout ITermChannel.Place, _ c: Checks, _ s: inout GateState, generation g: Int, mode: Mode,
                           ready: (box: TerminalTyping.PromptBox, probe: Bool), text: String, photos: [URL], tag: String,
                           notify: @escaping (Waiting) -> Void) -> Step {
        let box0 = ready.box
        if ready.probe {
            s.probes += 1
            let watch: [String: String]?
            switch broadcastWatch(p, paste: true) {
            case .success(let w): watch = w
            case .failure(let f): return .fail(f)
            }
            switch probe(t, p, c, before: box0, watch: watch, tag: tag) {
            case .failure(let f): return .fail(f)
            case .success(nil): return .again
            case .success(.suggestion?):
                // Every gate is read once more before the paste; the same suggestion now reads as empty.
                s.knownSuggestion = box0.lines
                return .again
            case .success(.draft?):
                s.knownDraft = box0.lines
                return mode == .failAtOnce ? .fail(Fail(.busy, Say.draftWait)) : .again
            case .success(.other?): return .fail(Fail(.failed, Say.probeChanged))
            }
        }
        // Broadcast Input (review F7, lead decision 06:23): in a window holding more than one session, the others are
        // read right before the first paste, and again after each paste and before Enter.
        let watch: [String: String]?
        switch broadcastWatch(p, paste: true) {
        case .success(let w): watch = w
        case .failure(let f): return .fail(f)
        }
        let pastedBefore = TerminalTyping.pastedLabels(box0.text)
        var images: [Int] = []
        var seen = TerminalTyping.imageLabels(box0.text)
        var expected = TerminalTyping.Expected(text: "")
        var pasted = false
        /// Everything Ferry pasted in this attempt, without the paste brackets.
        var typed: [String] = []
        let pp = p
        func back() -> TakenBack { pasted ? takeBack(t, pp, c, expected, pastedBefore: pastedBefore, before: box0, tag: tag) : .foundEmpty }
        /// A stop after Ferry's first paste: its text out again (best effort), and say so if it stays (review F9).
        func stop(_ f: Fail) -> Step { back() == .left ? .fail(Fail(.failed, Say.notTakenBack)) : .fail(f) }
        /// Ferry's text showed up in other sessions (`hit`) of the window: no Enter. Exactly as many Backspaces as
        /// characters Ferry pasted, since they reach those sessions too (a shell there needs exactly that many; the
        /// target's box was empty before, where extra ones do nothing); then the box and each of them must read as
        /// before. The window is refused for 10 minutes.
        func broadcastStop(_ hit: [String], _ before: [String: String]) -> Step {
            noteBroadcast(pp.window)
            HostLog.write("\(tag) Broadcast Input: Ferry's text showed in \(hit.count) other session(s) of this window; Enter not pressed")
            let n = typed.reduce(0) { $0 + $1.unicodeScalars.count }
            var clean = false
            if n > 0, guardedWrite(t, pp, c, String(repeating: "\u{7f}", count: n)) == "ok" {
                for wait in [0.15, 0.3, 0.6] {
                    Thread.sleep(forTimeInterval: wait)
                    var boxClean = false
                    if case .success(.prompt(let b)) = channel.screen(pp).map(TerminalTyping.read) {
                        boxClean = TerminalTyping.takeBack(b, expected: expected, pastedBefore: pastedBefore, before: box0) == 0
                    }
                    guard boxClean, case .success(let now) = channel.others(pp) else { continue }
                    if hit.allSatisfy({ id in now[id].map { TerminalTyping.restored(typed, before: before[id] ?? "", now: $0) } ?? true }) {
                        clean = true
                        break
                    }
                }
            }
            HostLog.write("\(tag) Broadcast Input: Ferry's text \(clean ? "taken back from every session" : "may still be in the window")")
            return .fail(Fail(.unsupported, clean ? Say.broadcast : Say.broadcastLeft))
        }
        /// After a paste (at least 0.15 s later, a local echo takes milliseconds): did Ferry's text show up in another
        /// session of the window?
        func echoCheck() -> Step? {
            guard let before = watch else { return nil }
            switch channel.others(pp) {
            case .failure(let f): return stop(Self.failure(f))
            case .success(let now):
                let hit = TerminalTyping.echoes(typed, before: before, after: now)
                return hit.isEmpty ? nil : broadcastStop(hit, before)
            }
        }
        // Each photo's path pasted alone; a new [Image #n] must appear (CODE-TTY-5). A gate that closes before any paste
        // stops the whole attempt, no words pasted, Ferry's pictures out again, and it waits (review F6).
        for (i, u) in photos.enumerated() {
            switch guardedWrite(t, p, c, Self.paste(u.path), write: .paste, requireBackground: !pasted && !box0.isEmpty) {
            case "ok": pasted = true; typed.append(u.path)
            case "write": return stop(Fail(.failed, Say.noAnswer))
            default: return back() == .left ? .fail(Fail(.failed, Say.notTakenBack)) : .retry
            }
            if watch != nil {
                Thread.sleep(forTimeInterval: 0.15)
                if let st = echoCheck() { return st }
            }
            var got: Int?
            let end = Date().addingTimeInterval(5)
            while Date() < end, got == nil {
                if case .success(.prompt(let b)) = readBox(p, settle: 0.2) { got = TerminalTyping.imageLabels(b.text).subtracting(seen).min() }
            }
            guard let n = got else {
                HostLog.write("\(tag) photo \(i + 1) not drawn as an image within 5 s; taken back")
                expected.text = u.path
                _ = back()
                return .fail(Fail(.failed, Say.photo))
            }
            images.append(n)
            seen.insert(n)
            expected.images = images
        }
        if !text.isEmpty {
            let words = (photos.isEmpty ? "" : " ") + text
            switch guardedWrite(t, p, c, Self.paste(words), write: .paste, requireBackground: !pasted && !box0.isEmpty) {
            case "ok": pasted = true; expected.text = text; typed.append(words)
            case "write": return stop(Fail(.failed, Say.noAnswer))
            default: return back() == .left ? .fail(Fail(.failed, Say.notTakenBack)) : .retry
            }
        }
        // The box must hold exactly Ferry's material (CODE-TTY-4); a long paste may take a moment to fold.
        var exact = false
        var screenNow: TerminalTyping.Screen?
        for wait in [0.15, 0.3, 0.6] {
            guard case .success(let sc) = readBox(p, settle: wait) else { break }
            screenNow = sc
            if case .prompt(let b) = sc, TerminalTyping.match(b, expected: expected, pastedBefore: pastedBefore) == .exact { exact = true; break }
        }
        // Ferry's text in another session of the window wins over anything the box says (review F7).
        if let st = echoCheck() { return st }
        /// After a wait with Ferry's text in the box (holding the lock; Cancel and Interrupt end it): take it back and
        /// type again, or stop.
        func waitThenRetry() -> Step {
            var s2 = GateState()
            if case .failure(let f) = waitForGates(t, &p, c, &s2, generation: g, allowDraft: true, notify: notify) { return stop(f) }
            switch back() {
            case .removed: return .retry
            case .foundEmpty: return .fail(Fail(.failed, Say.changed))
            case .left: return .fail(Fail(.failed, Say.notTakenBack))
            }
        }
        if !exact {
            if case .blocked(.dialog) = screenNow {
                HostLog.write("\(tag) a dialog drew after the paste; Enter held back")
                return waitThenRetry()
            }
            if case .prompt = screenNow {
                switch back() {
                case .removed:
                    if c.holds() { return .retry }
                    HostLog.write("\(tag) the box was not exactly Ferry's text; taken back, nothing sent")
                    return .fail(Fail(.failed, Say.changed))
                case .foundEmpty: return .fail(Fail(.failed, Say.changed))
                case .left: return .fail(Fail(.failed, Say.leftAlone))
                }
            }
            HostLog.write("\(tag) the box holds something else; Enter not pressed")
            return .fail(Fail(.failed, Say.leftAlone))
        }
        // Gate 0 from a fresh read and a fresh box read, then gates 1, 4, 5, 6 and Enter as one Apple event in one slot
        // of the iTerm queue (CODE-TTY-3, lead decision 03:31, review F10).
        let rest = c.rows()?.first { $0["sessionId"] as? String == t.ref.sessionID }.map { c.live($0) == .rest } ?? false
        var outcome = "busy"
        if rest {
            outcome = "changed"
            if case .success(.prompt(let b)) = readBox(p, settle: 0), TerminalTyping.match(b, expected: expected, pastedBefore: pastedBefore) == .exact {
                outcome = guardedWrite(t, p, c, nil, enter: true, write: .enter)
            }
        }
        if outcome == "ok" {
            lock.lock(); lastReply[key(t.ref)] = text; lock.unlock()
            HostLog.write("\(tag) entered" + (photos.isEmpty ? "" : " photos=\(photos.count)"))
            return .entered
        }
        HostLog.write("\(tag) Enter held back: \(outcome)")
        switch outcome {
        case "asking", "typing", "busy", "changed": return waitThenRetry()
        case "cancelled": return stop(Fail(.cancelled, Say.cancelled))
        case "allowed": return stop(Fail(.notPermitted, c.allowed() ?? Say.cancelled))
        case "process": return stop(Self.processFailure(Self.process(t.pid)) ?? Fail(.failed, Say.exited))
        default: return stop(Fail(.failed, Say.noAnswer))
        }
    }

    // MARK: Interrupt (CODE-TTY-11)

    enum Interrupted: Equatable { case stopped, putBack(String), promptBack, notWorking }

    /// One Esc, never a second (two open Claude Code's rewind list). A reply still waiting for this session is
    /// cancelled first and goes back to the phone as not sent; Interrupt never queues behind it (lead decision on
    /// review F1). `working` reads the live status.
    func interrupt(_ t: Target, checks c: Checks, working: @escaping () -> Bool?, interruptedInTranscript: @escaping () -> Bool) -> Result<Interrupted, Fail> {
        cancel(t.ref, why: Say.interruptedReply)
        return onLane(t.ref) {
            let tag = "code tty \(t.ref.sessionID.prefix(8))"
            var p: ITermChannel.Place
            switch place(t) {
            case .success(let x): p = x
            case .failure(let f): return .failure(f)
            }
            if let f = Self.processFailure(Self.process(t.pid)) { return .failure(f) }
            // Esc in a window where Ferry's text showed up in another session lately would reach those too (review F7).
            if case .failure(let f) = broadcastWatch(p, paste: false) { return .failure(f) }
            switch readScreen(t, &p).map(TerminalTyping.read) {
            case .failure(let f): return .failure(f)
            case .success(.blocked(let o)) where o != .dialog: return .failure(Self.obstacleFailure(o))
            default: break
            }
            guard working() == true else { return .success(.notWorking) }
            let sent: String = channel.exclusive {
                guard Self.process(t.pid) == .foreground else { return "process" }
                if let why = c.allowed() { return why }
                return (try? channel.writeNow(p, "\u{1b}", newline: false).get()) != nil ? "ok" : "write"
            }
            switch sent {
            case "ok": break
            case "process": return .failure(Self.processFailure(Self.process(t.pid)) ?? Fail(.failed, Say.exited))
            case "write": return .failure(Fail(.failed, Say.noAnswer))
            default: return .failure(Fail(.notPermitted, sent))
            }
            HostLog.write("\(tag) Esc")
            let end = Date().addingTimeInterval(8)
            while Date() < end, working() != false { Thread.sleep(forTimeInterval: 0.4) }
            // Still working after 8 s: say so, and never send a second Esc (review F15).
            if working() == true { return .failure(Fail(.failed, Say.notStopped)) }
            Thread.sleep(forTimeInterval: 0.3)
            guard case .success(.prompt(let b)) = readBox(p, settle: 0) else { return .success(.stopped) }
            if b.isBlank { return .success(.stopped) }
            lock.lock(); let mine = lastReply[key(t.ref)]; lock.unlock()
            if let mine, TerminalTyping.match(b, expected: .init(text: mine)) == .exact, !interruptedInTranscript() {
                if takeBack(t, p, c, .init(text: mine), pastedBefore: [], before: nil, tag: tag) == .removed {
                    HostLog.write("\(tag) Ferry's reply came back to the box; taken out")
                    return .success(.putBack(mine))
                }
            }
            return .success(b.isEmpty ? .stopped : .promptBack)
        }
    }

    // MARK: Mode (CODE-TTY-12)

    /// Shift+Tab, the footer read after every step; stops on the target, at most one full cycle; reports the mode
    /// read from the screen, never the one asked for.
    func cycleMode(_ t: Target, to want: String, checks c: Checks) -> Result<String, Fail> {
        onLane(t.ref) {
            var p: ITermChannel.Place
            switch place(t) {
            case .success(let x): p = x
            case .failure(let f): return .failure(f)
            }
            // Shift+Tab in a window where Ferry's text showed up in another session lately would reach those too (F7).
            if case .failure(let f) = broadcastWatch(p, paste: false) { return .failure(f) }
            var seen: [String?] = []
            for _ in 0..<8 {
                if let why = c.allowed() { return .failure(Fail(.notPermitted, why)) }
                if let f = Self.processFailure(Self.process(t.pid)) { return .failure(f) }
                // Gate 0: Shift+Tab only while Claude is idle at its prompt.
                guard let row = c.rows()?.first(where: { $0["sessionId"] as? String == t.ref.sessionID }), c.live(row) == .rest else {
                    return .failure(Fail(.busy, Say.busyMode))
                }
                if seen.count > 0 { Thread.sleep(forTimeInterval: 0.35) }
                let box: TerminalTyping.PromptBox
                switch readScreen(t, &p).map(TerminalTyping.read) {
                case .failure(let f): return .failure(f)
                case .success(.blocked(let o)): return .failure(Self.obstacleFailure(o))
                case .success(.prompt(let b)): box = b
                }
                seen.append(box.mode)
                switch TerminalTyping.modeStep(target: want, seen: seen) {
                case .done(let m): return .success(m)
                case .stop(let m):
                    return .failure(Fail(.unsupported, "Claude Code does not offer that mode in this session\(m.map { " (it is in \(CodeControls.modeWord($0)))" } ?? "")."))
                case .press:
                    if guardedWrite(t, p, c, "\u{1b}[Z") != "ok" {
                        return .failure(Fail(.busy, "Claude started asking something, so the mode was left as it was."))
                    }
                }
            }
            return .failure(Fail(.unsupported, "Claude Code does not offer that mode in this session."))
        }
    }

    // MARK: Type at the Mac (CODE-TTY-14)

    func select(_ t: Target) -> Result<Void, Fail> {
        place(t).flatMap { p in channel.select(p).mapError(Self.failure) }
    }
}
