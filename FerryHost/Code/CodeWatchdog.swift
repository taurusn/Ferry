import Foundation
import IOKit.ps
import IOKit.pwr_mgt
import FerryKit

/// Where the work is and the watchdog for long work (PRD-code 6.12, 6.13; lane rest). Lives on the service's queue.
/// Claude's own reports arrive through Ferry's `report_progress` MCP tool (CODE-PROG-6, spike S12); task counts through
/// the TaskCreated and TaskCompleted hooks; the rest is read from the transcript and `claude agents`. The watchdog's
/// state is on disk in Ferry Host's folder, so it survives a restart and needs no phone (CODE-WATCH-2). Delivery is the
/// Noise link; pushes through Apple wait on the owner's key (CODE-WATCH-4, CODE-PROG-12).
final class CodeWatchdog {
    struct Watch: Codable {
        var reason: String
        var since: Date
        /// When the session last stopped working; the watch ends 10 minutes later (CODE-WATCH-8).
        var idleSince: Date?
        var notice: String?
        var alarm: Bool = false
        /// Notices already said once (CODE-WATCH-5: "says it once").
        var said: Set<String> = []
        /// Good reads of its account's list in a row without the session (or with its process gone); nil before the
        /// first read since Ferry Host started (FerryKit `CodeWatchRules`; lane new-session).
        var missed: Int?
    }

    /// Claude's count and the task tools, per account/session.
    private var reports: [String: CodeProgress] = [:]
    private var watches: [String: Watch] = [:]
    /// When each session's current working stretch began.
    private var workingSince: [String: Date] = [:]
    private let file: URL
    private var assertion: IOPMAssertionID = 0
    private(set) var keepingAwake = false
    /// Writes one line to History when a watch ends (CODE-WATCH-8).
    var ended: ((_ key: String, _ line: String) -> Void)?

    static let longTurn: TimeInterval = 180
    static let quiet: TimeInterval = 600
    static let endAfter: TimeInterval = 600

    init(directory: URL) {
        file = directory.appendingPathComponent("code-watch.json")
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: file), let w = try? d.decode([String: Watch].self, from: data) { watches = w }
    }

    private func save() {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        guard let data = try? e.encode(watches) else { return }
        try? data.write(to: file, options: .atomic)
    }

    var anyWatch: Bool { !watches.isEmpty }

    // MARK: Inputs

    /// `report_progress` from Claude (CODE-PROG-6). Returns the sentence Claude gets back.
    func report(_ key: String, _ args: [String: Any], now: Date = Date()) -> String {
        var p = reports[key] ?? CodeProgress()
        let total = (args["total"] as? Int) ?? (args["total"] as? Double).map(Int.init)
        let done = (args["done"] as? Int) ?? (args["done"] as? Double).map(Int.init)
        let step = (args["step"] as? String).map { String($0.prefix(200)) }
        // The step that was in progress finished when the count moved on.
        if let d = done, d > (p.done ?? 0) {
            let name = (args["finished"] as? String).map { String($0.prefix(200)) } ?? p.step ?? step ?? "Step \(d)"
            p.steps.append(CodeStep(name: name, at: now))
            if p.steps.count > 30 { p.steps.removeFirst(p.steps.count - 30) }
        }
        // Claude adds steps as it learns: say so once, never shrink silently (review r2 R2-12).
        if let t = total, let old = p.total, t > old { p.added = t - old } else { p.added = nil }
        p.total = total.map { max($0, done ?? 0) } ?? p.total
        p.done = done ?? p.done
        p.step = step ?? p.step
        p.nextVisible = (args["next_visible"] as? String).map { String($0.prefix(200)) } ?? p.nextVisible
        p.estimate = (args["estimate"] as? String).map { String($0.prefix(80)) } ?? p.estimate
        p.reportedAt = now
        reports[key] = p
        start(key, reason: "Claude reported progress", now: now)
        return "Noted. Hatim's phone shows \(p.done ?? 0) of \(p.total ?? 0)."
    }

    /// The task tools' hooks, where a session has them (CODE-PROG-1).
    func task(_ key: String, created: Bool) {
        var p = reports[key] ?? CodeProgress()
        if created { p.tasksTotal = (p.tasksTotal ?? 0) + 1 } else { p.tasksDone = (p.tasksDone ?? 0) + 1 }
        reports[key] = p
        if (p.tasksTotal ?? 0) >= 3 { start(key, reason: "a task list of 3 or more", now: Date()) }
    }

    /// StopFailure (an API error) and Notification (a usage-limit pause), said once each (CODE-WATCH-5).
    func event(_ key: String, _ name: String, _ hook: [String: Any]) {
        guard var w = watches[key] else { return }
        switch name {
        case "StopFailure":
            say(&w, "Claude Code hit an API error", alarm: true)
        case "Notification":
            let m = (hook["message"] as? String ?? "").lowercased()
            if m.contains("limit") { say(&w, "Paused at a usage limit", alarm: false) }
        default: return
        }
        watches[key] = w
        save()
    }

    func setByHand(_ key: String, _ on: Bool) {
        if on { start(key, reason: "by hand", now: Date()) } else if watches.removeValue(forKey: key) != nil { save() }
    }

    private func start(_ key: String, reason: String, now: Date) {
        guard watches[key] == nil else { return }
        watches[key] = Watch(reason: reason, since: now)
        HostLog.write("code watch \(key.split(separator: "/").last?.prefix(8) ?? "") on: \(reason)")
        save()
    }

    private func say(_ w: inout Watch, _ notice: String, alarm: Bool) {
        guard !w.said.contains(notice) else { return }
        w.said.insert(notice)
        w.notice = notice
        w.alarm = alarm
        HostLog.write("code watch notice: \(notice)")
    }

    /// One good read of an account's list (`claude agents --json --all`): each watched session of that account is
    /// counted as seen or missed (its process gone counts as missed). Only reads count, never a review that merely
    /// did not find a session among those Ferry knows (a restart before the first read, bug 2026-11-21).
    func listRead(account: String, seen: [String: Int32?]) {
        var changed = false
        for (key, var w) in watches where key.hasPrefix(account + "/") {
            let pid = seen[key] ?? nil
            let present = seen[key] != nil
            let pidGone = present && pid.map { $0 > 0 && kill($0, 0) != 0 && errno == ESRCH } == true
            let m = CodeWatchRules.missed(after: w.missed, seen: present, pidGone: pidGone)
            if m != w.missed { w.missed = m; changed = true }
            if m == 0, w.notice == CodeWatchRules.stoppedNotice || w.said.contains(CodeWatchRules.stoppedNotice) {
                (w.notice, w.said) = CodeWatchRules.seenAlive(notice: w.notice, said: w.said)
                if w.notice == nil { w.alarm = false }
                HostLog.write("code watch \(key.split(separator: "/").last?.prefix(8) ?? "") seen again: Stopped unexpectedly taken back")
                changed = true
            }
            watches[key] = w
        }
        if changed { save() }
    }

    // MARK: Review (every hook event, every list read, every 30 s: CODE-WATCH-3)

    struct Live {
        var key: String
        var info: CodeSessionInfo
        var summary: Transcript.Summary?
        var pid: Int32?
    }

    /// Starts and ends watches, notices trouble, and keeps the Mac awake while watched work runs on power.
    /// Returns true when something a phone sees changed.
    @discardableResult
    func review(_ live: [Live], now: Date = Date()) -> Bool {
        var changed = false
        let byKey = Dictionary(live.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        for l in live {
            if l.info.state == .working || l.info.state == .needsYou {
                if workingSince[l.key] == nil { workingSince[l.key] = now }
            } else {
                workingSince[l.key] = nil
            }
            if let s = workingSince[l.key], now.timeIntervalSince(s) > Self.longTurn, watches[l.key] == nil {
                start(l.key, reason: "a turn running past 3 minutes", now: now)
                changed = true
            }
        }
        for (key, var w) in watches {
            let before = (w.notice, w.idleSince)
            guard let l = byKey[key] else {
                // Not among the sessions Ferry knows. Said stopped only after two good reads of its account in a row
                // without it (CodeWatchRules): right after a restart Ferry knows no session yet (bug 2026-11-21).
                guard CodeWatchRules.stopped(missed: w.missed) else { continue }
                if w.idleSince == nil {
                    say(&w, "Stopped unexpectedly", alarm: true)
                    w.idleSince = now
                } else if now.timeIntervalSince(w.idleSince!) > Self.endAfter {
                    finish(key, w, live: nil, now: now)
                    changed = true
                    continue
                }
                watches[key] = w
                changed = changed || before.0 != w.notice
                continue
            }
            let working = l.info.state == .working || l.info.state == .needsYou
            if working {
                w.idleSince = nil
                // A process gone is counted by `listRead`; two good reads in a row say it (CodeWatchRules).
                if CodeWatchRules.stopped(missed: w.missed) { say(&w, CodeWatchRules.stoppedNotice, alarm: true) }
                if l.info.state == .working, let last = l.summary?.modified, now.timeIntervalSince(last) > Self.quiet {
                    say(&w, "Quiet for 10 min", alarm: false)
                } else if w.notice == "Quiet for 10 min" {
                    w.notice = nil
                    w.said.remove("Quiet for 10 min")
                }
            } else {
                if l.info.state == .failed { say(&w, "Stopped with an error", alarm: true) }
                if w.idleSince == nil { w.idleSince = now }
                if now.timeIntervalSince(w.idleSince!) > Self.endAfter {
                    finish(key, w, live: l, now: now)
                    changed = true
                    continue
                }
            }
            if let share = progress(for: l, now: now)?.contextShare, share > 0.8 { say(&w, "Working memory past 80%", alarm: false) }
            watches[key] = w
            if before.0 != w.notice || (before.1 == nil) != (w.idleSince == nil) { changed = true }
        }
        changed = holdAwake(live: live) || changed
        if changed { save() }
        return changed
    }

    private func finish(_ key: String, _ w: Watch, live l: Live?, now: Date) {
        watches[key] = nil
        let span = Self.duration(now.timeIntervalSince(w.since))
        var line = "Done in \(span)"
        if let c = reports[key]?.counted { line += " · \(c.done) of \(c.total) steps" }
        if let n = w.notice, w.alarm { line = "\(n) after \(span)" }
        HostLog.write("code watch \(key.split(separator: "/").last?.prefix(8) ?? "") ended: \(line)")
        ended?(key, line)
    }

    static func duration(_ s: TimeInterval) -> String {
        let m = Int(s / 60)
        return m >= 60 ? "\(m / 60) h \(m % 60) min" : "\(max(1, m)) min"
    }

    /// CODE-WATCH-6: a power assertion while a watched session works, on power only; released when the work ends.
    private func holdAwake(live: [Live]) -> Bool {
        let busy = live.contains { l in watches[l.key] != nil && (l.info.state == .working || l.info.state == .needsYou) }
        let want = busy && Self.onPower()
        guard want != keepingAwake else { return false }
        if want {
            let r = IOPMAssertionCreateWithName(kIOPMAssertPreventUserIdleSystemSleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                "Ferry Host: a watched Claude Code session is working" as CFString, &assertion)
            keepingAwake = r == kIOReturnSuccess
        } else {
            IOPMAssertionRelease(assertion)
            keepingAwake = false
        }
        HostLog.write("code watch keep awake \(keepingAwake ? "on" : "off")")
        return true
    }

    static func onPower() -> Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String? else { return true }
        return type == kIOPMACPowerKey
    }

    // MARK: Output

    /// What a phone sees for this session, or nil when there is nothing to say.
    func progress(for l: Live, now: Date = Date()) -> CodeProgress? {
        var p = reports[l.key] ?? CodeProgress()
        let w = watches[l.key]
        p.lastActivity = l.summary?.modified
        p.contextTokens = l.summary?.contextTokens
        p.contextWindow = Self.window(l.summary?.model ?? l.info.model)
        p.workingSince = workingSince[l.key]
        p.watching = w != nil
        p.watchReason = w?.reason
        p.notice = w?.notice
        p.alarm = w?.alarm ?? false
        p.keepingAwake = w != nil && keepingAwake && (l.info.state == .working || l.info.state == .needsYou)
        if reports[l.key] == nil, w == nil, p.contextTokens == nil, p.lastActivity == nil { return nil }
        return p
    }

    /// The context window for a model Ferry knows, else nil (CODE-PROG-5: no percentage for an unknown window).
    static func window(_ model: String?) -> Int? {
        guard let m = model?.lowercased() else { return nil }
        return m.contains("[1m]") ? 1_000_000 : nil
    }

    /// A session ended for good: its reports go with it.
    func forget(_ key: String) {
        reports[key] = nil
        workingSince[key] = nil
    }
}
