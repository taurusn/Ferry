import AppKit
import Foundation

/// Ferry Host's in-process line to iTerm (PRD-code CODE-TTY-1, `docs/design/terminal-typing.md` v2).
///
/// One `NSAppleScript`, compiled once, whose handlers take every value as a parameter: the session's window id, tab
/// index, unique id and tty, and the text. Nothing from a reply or from the session is ever put into script source.
/// Every handler that touches a session first fetches that session by its unique id and confirms its tty, then acts,
/// in the same call, so a session found once cannot be confused with another one later: a session that moved or
/// closed makes the call fail, it never lands elsewhere.
///
/// iTerm is checked to be running first (`NSRunningApplication`), so scripting never launches it, and every Apple
/// event inside the handlers times out after 5 s. All calls run one at a time on one queue: `NSAppleScript` is not
/// used from two threads at once.
///
/// This file stands alone (Foundation and AppKit only) so the spike tools in `spikes/code-term/` compile the very
/// same channel (`swiftc FerryHost/Code/ITermChannel.swift …`).
final class ITermChannel: @unchecked Sendable {
    static let bundleID = "com.googlecode.iterm2"
    static let timeout: TimeInterval = 5

    /// Where one iTerm session sits right now. The unique id names the session; the window id and tab index only
    /// make the reference short, and a stale pair fails instead of reaching another session.
    struct Place: Equatable, Sendable {
        var window: Int
        var tab: Int
        var uid: String
        /// "/dev/ttys004"
        var tty: String
    }

    enum Failure: Error, Equatable, Sendable {
        /// iTerm is not running (nothing was launched).
        case notRunning
        /// No session with that tty (closed, or never iTerm's).
        case notFound
        /// The session moved or closed between two calls: locate it again.
        case moved
        /// macOS said no (errAEEventNotPermitted, -1743).
        case notAllowed
        /// macOS would have to ask the owner first (errAEEventWouldRequireUserConsent, -1744).
        case notAsked
        /// iTerm did not answer within the timeout (-1712), or the queue was held longer.
        case timedOut
        case failed(Int, String)
    }

    /// Every iTerm Apple event of the process, one at a time (lead decision 03:31), whichever channel sends it.
    private static let sharedQueue = DispatchQueue(label: "ferry.host.iterm", qos: .userInitiated)
    private var queue: DispatchQueue { Self.sharedQueue }
    private var script: NSAppleScript?
    private var compileError: String?

    static let source = """
    on locate(ttyPath)
      with timeout of 5 seconds
        tell application id "com.googlecode.iterm2"
          set wids to id of every window
          repeat with i from 1 to count of wids
            -- (not `repeat with wid in wids`: inside this tell, `contents` is iTerm's session text property)
            set wid to item i of wids
            set w to window id wid
            set tabTTYs to tty of every session of every tab of w
            set tabIDs to id of every session of every tab of w
            repeat with k from 1 to count of tabTTYs
              set ttys to item k of tabTTYs
              repeat with j from 1 to count of ttys
                if item j of ttys is ttyPath then return {wid, k, item j of item k of tabIDs}
              end repeat
            end repeat
          end repeat
        end tell
      end timeout
      return {}
    end locate

    on sessionAt(wid, k, uid, ttyPath)
      tell application id "com.googlecode.iterm2"
        set s to session id uid of tab k of window id wid
        if tty of s is not ttyPath then error "moved" number 7001
      end tell
      return s
    end sessionAt

    on screenTail(wid, k, uid, ttyPath)
      with timeout of 5 seconds
        set s to sessionAt(wid, k, uid, ttyPath)
        tell application id "com.googlecode.iterm2" to return contents of s
      end timeout
    end screenTail

    on writeTo(wid, k, uid, ttyPath, txt, nl)
      with timeout of 5 seconds
        set s to sessionAt(wid, k, uid, ttyPath)
        tell application id "com.googlecode.iterm2" to tell s to write text txt newline nl
      end timeout
      return "ok"
    end writeTo

    on pressEnter(wid, k, uid)
      -- One Apple event: Return written to the session named by its unique id (lead decision 03:31). Its tty was
      -- confirmed by the screen read and the paste just before; a session's unique id is never reused.
      with timeout of 5 seconds
        tell application id "com.googlecode.iterm2" to tell session id uid of tab k of window id wid to write text "" newline true
      end timeout
      return "ok"
    end pressEnter

    on isCurrent(wid, k, uid, ttyPath)
      with timeout of 5 seconds
        set s to sessionAt(wid, k, uid, ttyPath)
        tell application id "com.googlecode.iterm2"
          if not frontmost then return false
          return (id of current session of current window) is uid
        end tell
      end timeout
    end isCurrent

    on openTyped(txt)
      -- Answer at the Mac (lane new-session): on the owner's click only, a new window of his default profile with his
      -- launch written into its shell, so Claude Code asks him there. The text is a parameter, never script source.
      with timeout of 5 seconds
        tell application id "com.googlecode.iterm2"
          set w to (create window with default profile)
          tell current session of w to write text txt
        end tell
      end timeout
      return "ok"
    end openTyped

    on sessionsIn(wid)
      -- How many sessions the window holds, every tab counted (Broadcast Input, review F7).
      with timeout of 5 seconds
        tell application id "com.googlecode.iterm2" to set ids to id of every session of every tab of window id wid
      end timeout
      set n to 0
      repeat with i from 1 to count of ids
        set n to n + (count of (item i of ids))
      end repeat
      return n
    end sessionsIn

    on othersIn(wid, uid)
      -- Every other session's text in the window, as {unique id, text} pairs: two Apple events, ids then text, their
      -- shapes compared so a session opened or closed in between fails the call instead of pairing wrongly.
      with timeout of 5 seconds
        tell application id "com.googlecode.iterm2"
          set ids to id of every session of every tab of window id wid
          set texts to contents of every session of every tab of window id wid
        end tell
      end timeout
      if (count of ids) is not (count of texts) then error "moved" number 7001
      set out to {}
      repeat with k from 1 to count of ids
        set a to item k of ids
        set b to item k of texts
        if (count of a) is not (count of b) then error "moved" number 7001
        repeat with j from 1 to count of a
          if item j of a is not uid then set end of out to {item j of a, item j of b}
        end repeat
      end repeat
      return out
    end othersIn

    on selectSession(wid, k, uid, ttyPath)
      with timeout of 5 seconds
        set s to sessionAt(wid, k, uid, ttyPath)
        tell application id "com.googlecode.iterm2"
          select window id wid
          select tab k of window id wid
          tell s to select
          activate
        end tell
      end timeout
      return "ok"
    end selectSession
    """

    static var isRunning: Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).contains { !$0.isTerminated }
    }

    // MARK: Calls

    /// The session whose tty is `tty` ("/dev/ttys004").
    func locate(tty: String) -> Result<Place, Failure> {
        call("locate", [.init(string: tty)]).flatMap { d in
            guard d.numberOfItems == 3, let uid = d.atIndex(3)?.stringValue,
                  let w = d.atIndex(1)?.int32Value as Int32?, let k = d.atIndex(2)?.int32Value as Int32? else {
                return .failure(.notFound)
            }
            return .success(Place(window: Int(w), tab: Int(k), uid: uid, tty: tty))
        }
    }

    /// What the session shows, every visible line.
    func screen(_ p: Place) -> Result<String, Failure> {
        call("screenTail", Self.args(p)).map { $0.stringValue ?? "" }
    }

    /// Writes `text` to the session as typed keys; `newline` adds Return after it.
    func write(_ p: Place, _ text: String, newline: Bool) -> Result<Void, Failure> {
        call("writeTo", Self.args(p) + [.init(string: text), .init(boolean: newline)]).map { _ in () }
    }

    /// iTerm is the front app and this session is its current one (gate 4, CODE-TTY-2).
    func isCurrent(_ p: Place) -> Result<Bool, Failure> {
        call("isCurrent", Self.args(p)).map { $0.booleanValue }
    }

    /// Inside exclusive, next to the write. Unknown focus gets the foreground safeguards.
    func isCurrentNow(_ p: Place) -> Bool {
        dispatchPrecondition(condition: .onQueue(queue))
        return (try? run("isCurrent", Self.args(p)).get().booleanValue) ?? true
    }

    /// How many sessions the window holds, every tab counted (Broadcast Input, review F7).
    func sessions(window: Int) -> Result<Int, Failure> {
        call("sessionsIn", [.init(int32: Int32(window))]).map { Int($0.int32Value) }
    }

    /// Every other session's text in the target's window, by unique id, the last 48 lines of each (Broadcast Input,
    /// review F7; FerryKit's rules read the last 40). iTerm hands over each session's whole text, which is cut here at
    /// once; nothing read is logged.
    func others(_ p: Place) -> Result<[String: String], Failure> {
        call("othersIn", [.init(int32: Int32(p.window)), .init(string: p.uid)]).map { d in
            var out: [String: String] = [:]
            guard d.numberOfItems > 0 else { return out }
            for i in 1...d.numberOfItems {
                guard let pair = d.atIndex(i), pair.numberOfItems == 2, let id = pair.atIndex(1)?.stringValue else { continue }
                out[id] = Self.lastLines(pair.atIndex(2)?.stringValue ?? "", 48)
            }
            return out
        }
    }

    /// The last `n` lines of `s`, trailing blank lines and spaces taken off first.
    /// Answer at the Mac (lane new-session): a new iTerm window with `text` written into its shell. Never launches iTerm.
    func openWindow(typing text: String) -> Result<Void, Failure> {
        call("openTyped", [.init(string: text)]).map { _ in () }
    }

    static func lastLines(_ s: String, _ n: Int) -> String {
        var end = s.endIndex
        while end > s.startIndex, s[s.index(before: end)].isWhitespace { end = s.index(before: end) }
        var start = end
        var lines = 0
        while start > s.startIndex {
            let i = s.index(before: start)
            if s[i] == "\n" {
                lines += 1
                if lines == n { break }
            }
            start = i
        }
        return String(s[start..<end])
    }

    /// Brings this session's window, tab and pane forward (Type at the Mac, CODE-TTY-14).
    func select(_ p: Place) -> Result<Void, Failure> {
        call("selectSession", Self.args(p)).map { _ in () }
    }

    /// Runs `body` on the channel's queue, so a check and the writes after it happen with no other iTerm call in
    /// between (the last gate and Enter, CODE-TTY-3). `body` may call the `…Now` variants only.
    func exclusive<T>(_ body: () -> T) -> T { queue.sync(execute: body) }

    /// Inside `exclusive` only.
    func writeNow(_ p: Place, _ text: String, newline: Bool) -> Result<Void, Failure> {
        dispatchPrecondition(condition: .onQueue(queue))
        return run("writeTo", Self.args(p) + [.init(string: text), .init(boolean: newline)]).map { _ in () }
    }

    /// Inside `exclusive` only: Return, as one Apple event to the session by its unique id (CODE-TTY-3).
    func enterNow(_ p: ITermChannel.Place) -> Result<Void, Failure> {
        dispatchPrecondition(condition: .onQueue(queue))
        return run("pressEnter", [.init(int32: Int32(p.window)), .init(int32: Int32(p.tab)), .init(string: p.uid)]).map { _ in () }
    }

    /// Inside `exclusive` only.
    func screenNow(_ p: Place) -> Result<String, Failure> {
        dispatchPrecondition(condition: .onQueue(queue))
        return run("screenTail", Self.args(p)).map { $0.stringValue ?? "" }
    }

    private static func args(_ p: Place) -> [NSAppleEventDescriptor] {
        [.init(int32: Int32(p.window)), .init(int32: Int32(p.tab)), .init(string: p.uid), .init(string: p.tty)]
    }

    private func call(_ handler: String, _ args: [NSAppleEventDescriptor]) -> Result<NSAppleEventDescriptor, Failure> {
        queue.sync { run(handler, args) }
    }

    /// On the queue.
    private func run(_ handler: String, _ args: [NSAppleEventDescriptor]) -> Result<NSAppleEventDescriptor, Failure> {
        guard Self.isRunning else { return .failure(.notRunning) }
        if script == nil {
            let s = NSAppleScript(source: Self.source)
            var err: NSDictionary?
            if s?.compileAndReturnError(&err) == true {
                script = s
            } else {
                compileError = (err?[NSAppleScript.errorMessage] as? String) ?? "the script did not compile"
                return .failure(.failed(-2700, compileError ?? ""))
            }
        }
        guard let script else { return .failure(.failed(-2700, compileError ?? "")) }
        let event = NSAppleEventDescriptor(eventClass: Self.fourCC("ascr"), eventID: Self.fourCC("psbr"),
                                           targetDescriptor: nil, returnID: AEReturnID(kAutoGenerateReturnID),
                                           transactionID: AETransactionID(kAnyTransactionID))
        // AppleScript keeps handler names in lower case.
        event.setParam(NSAppleEventDescriptor(string: handler.lowercased()), forKeyword: Self.fourCC("snam"))
        let list = NSAppleEventDescriptor.list()
        for (i, a) in args.enumerated() { list.insert(a, at: i + 1) }
        event.setParam(list, forKeyword: Self.fourCC("----"))
        var err: NSDictionary?
        let result = script.executeAppleEvent(event, error: &err)
        if let err {
            let n = (err[NSAppleScript.errorNumber] as? Int) ?? 0
            let m = (err[NSAppleScript.errorMessage] as? String) ?? ""
            return .failure(Self.failure(n, m))
        }
        return .success(result)
    }

    static func failure(_ number: Int, _ message: String) -> Failure {
        switch number {
        case -1743: return .notAllowed
        case -1744: return .notAsked
        case -1712: return .timedOut
        case -600, -609, -903: return .notRunning
        // The session is not where it was (closed, its tab moved, or its tty changed).
        case 7001, -1728, -1719, -1700: return .moved
        default: return .failed(number, message)
        }
    }

    static func fourCC(_ s: String) -> UInt32 {
        s.utf8.reduce(0) { ($0 << 8) | UInt32($1) }
    }
}
