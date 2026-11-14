import Foundation
import CryptoKit
import FerryKit

// Lane push (PRD-code CODE-NOTE-2, CODE-PROG-12, spike S13): Ferry Host sends alerts through Apple's push service
// itself, with the owner's own APNs key, sealed to each phone. No Ferry server.

/// The owner's APNs auth key: an `AuthKey_<KEYID>.p8` the owner put in `Ferry Host/apns/` (folder 700, file 600).
/// Read at run time only; its contents are never printed, logged, copied or sent anywhere (PRD-code risk 11).
struct APNsKey: Sendable {
    let keyID: String
    let teamID: String
    fileprivate let key: P256.Signing.PrivateKey

    static var folder: URL { HookInstaller.support.appendingPathComponent("apns", isDirectory: true) }
    /// The team the key belongs to (Apple shows it beside the key; the paid team since 2026-10-17).
    static let defaultTeam = "2U8YZJV343"

    /// The key file, if the owner added one: Ferry sends nothing through Apple before that (CODE-PROG-12).
    static var file: URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.sorted().first { $0.hasPrefix("AuthKey_") && $0.hasSuffix(".p8") }.map { folder.appendingPathComponent($0) }
    }

    static func load() -> APNsKey? {
        guard let file, let pem = try? String(contentsOf: file, encoding: .utf8),
              let key = try? P256.Signing.PrivateKey(pemRepresentation: pem) else { return nil }
        let id = file.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "AuthKey_", with: "")
        return APNsKey(keyID: id, teamID: defaultTeam, key: key)
    }

    /// The provider token: an ES256 JWT with the key ID and the team (Apple, token-based connection).
    func token(at now: Date = Date()) throws -> String {
        func b64(_ d: Data) -> String {
            d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "=", with: "")
        }
        let header = b64(try JSONSerialization.data(withJSONObject: ["alg": "ES256", "kid": keyID], options: [.sortedKeys]))
        let claims = b64(try JSONSerialization.data(withJSONObject: ["iss": teamID, "iat": Int(now.timeIntervalSince1970)], options: [.sortedKeys]))
        let input = "\(header).\(claims)"
        let sig = try key.signature(for: Data(input.utf8)).rawRepresentation
        return "\(input).\(b64(sig))"
    }
}

/// What may pass through Apple for one account (CODE-PROG-12): Off sends nothing; alerts are sealed either way;
/// the Live Activity shows each session's title, sealed to the phone like alerts, unless Counts only (the raw value
/// `words` stays for files saved before 2026-11-11).
enum PushMode: String, Codable, Sendable, CaseIterable {
    case off, counts, words

    var label: String {
        switch self {
        case .off: "Off"
        case .counts: "Counts only"
        case .words: "Titles"
        }
    }
}

/// The owner's choices, saved as `push.json` beside the other Ferry Host files.
struct PushSettings: Codable, Sendable, Equatable {
    /// Account folder (`~/.claude-humain`) to mode; missing means Titles (sealed), the default since 2026-11-11.
    var accounts: [String: PushMode] = [:]
    func mode(_ account: String) -> PushMode { accounts[account] ?? .words }
}

/// Where a phone wants its pushes, as it registered over the Noise link (saved with the paired phone).
struct PhonePush: Codable, Sendable, Equatable {
    var token: Data
    var publicKey: Data
    var sandbox: Bool
    var topic: String
    var registeredAt: Date
}

/// A Live Activity on a phone, as it registered (CODE-PROG-12).
struct PhoneActivity: Codable, Sendable, Equatable {
    var token: Data
    var activityID: String
    var sandbox: Bool
    var topic: String
    var registeredAt: Date
}

/// Sends alerts and withdrawals through APNs (HTTP/2, token auth). One queue; nothing private reaches the log.
final class CodePushCenter: @unchecked Sendable {
    private let queue = DispatchQueue(label: "ferry.host.push")
    weak var core: HostCore?
    private let settingsURL: URL
    private var settings: PushSettings
    private var key: APNsKey?
    private var token: (value: String, made: Date)?
    private let session: URLSession
    /// The Live Activity (CODE-PROG-12, CODE-WATCH-4): the latest snapshot and account names, and per phone what was
    /// last sent and when, for priority 5 updates on change and a heartbeat inside the 60 s stale date.
    private var lastSnap: CodeSnapshot?
    private var names: [String: String] = [:]
    private var sent: [String: (state: CodeActivityState, at: Date)] = [:]
    /// Activities to end, kept until Apple takes the end: an end lost to a dropped network left an activity on the
    /// Lock Screen that nothing updated any more (2026-11-11 19:55, `error=-1009`). Retried on every tick.
    private var ending: [String: (activity: PhoneActivity, phone: PairedPhone)] = [:]
    private var endsInFlight: Set<String> = []
    private var quietSince: Date?
    private var retryQueued = false
    private var timer: DispatchSourceTimer?

    init(directory: URL) {
        settingsURL = directory.appendingPathComponent("push.json")
        settings = (try? JSONDecoder().decode(PushSettings.self, from: Data(contentsOf: settingsURL))) ?? PushSettings()
        key = APNsKey.load()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.httpMaximumConnectionsPerHost = 1
        session = URLSession(configuration: config)
        HostLog.write("push key \(key == nil ? "missing" : "present")")
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 10, repeating: 10)
        t.setEventHandler { [weak self] in self?.activityTick() }
        t.resume()
        timer = t
    }

    /// A key is in place: the Mac lists `codePushFeature` and phones register.
    var keyAvailable: Bool { queue.sync { key != nil } }

    var current: PushSettings { queue.sync { settings } }

    /// The key's ID for Settings (the ID only; never the key).
    var keyID: String? { queue.sync { key?.keyID } }

    func setMode(_ mode: PushMode, account: String) {
        queue.async { [self] in
            settings.accounts[account] = mode
            if let d = try? JSONEncoder().encode(settings) { try? d.write(to: settingsURL, options: .atomic) }
            HostLog.write("push mode \(account) \(mode.rawValue)")
            // Phones follow the choice in their own updates too (`CodeAccount.lockTitles`).
            core?.code.republish()
        }
    }

    /// Whether the Lock Screen may show this account's session titles (sealed through Apple, clear on the phone).
    func titlesShown(_ account: String) -> Bool { queue.sync { settings.mode(account) == .words } }

    /// The key was added or replaced while Ferry Host runs.
    func reloadKey() { queue.async { [self] in key = APNsKey.load(); token = nil } }

    // MARK: Alerts (CODE-NOTE-2)

    /// A new ask: one sealed alert to each phone with the grant and a push registration, unless its account is Off.
    func askArrived(_ ask: CodeAsk, accountName: String, open: [String]) {
        queue.async { [self] in
            guard key != nil, settings.mode(ask.account) != .off, let core else { return }
            let phones = core.trust.all.filter { !$0.blocked && $0.permissions.contains(.codeAnswer) && $0.push != nil }
            for phone in phones {
                guard let push = phone.push, let payload = alertPayload(ask, accountName: accountName, open: open, push: push, mac: core.identity) else {
                    HostLog.write("push alert ask=\(ask.id.prefix(8)) phone=\(phone.name) not sealed")
                    continue
                }
                send(payload, to: push, phone: phone, type: "alert", priority: 10, collapse: ask.id, label: "alert ask=\(ask.id.prefix(8))")
            }
        }
    }

    /// Asks answered or gone: phones remove their delivered alerts (a background push; the app also cleans up when
    /// it opens, and each new alert carries the open list for the extension).
    func asksGone(_ ids: [String]) {
        queue.async { [self] in
            guard key != nil, !ids.isEmpty, let core else { return }
            for phone in core.trust.all where !phone.blocked && phone.permissions.contains(.codeAnswer) {
                guard let push = phone.push else { continue }
                let body: [String: Any] = ["aps": ["content-available": 1], "f": ["v": 1, "h": core.identity.hostID, "gone": ids]]
                guard let data = try? JSONSerialization.data(withJSONObject: body) else { continue }
                send(data, to: push, phone: phone, type: "background", priority: 5, collapse: nil, label: "gone n=\(ids.count)")
            }
        }
    }

    /// The alert's JSON: a fixed plain line for Apple and the sealed content for the extension. A command too long
    /// for the 4 KB limit is left out (the alert then offers no Allow once).
    private func alertPayload(_ ask: CodeAsk, accountName: String, open: [String], push: PhonePush, mac: HostIdentity) -> Data? {
        var command: String?
        var whole = false
        if ask.kind == .permission, let input = ask.input, input.kind == .command || input.kind == .url {
            if !input.truncated, ask.answerAtMac == nil, CodePushAlert.fits(input.text) {
                command = input.text
                whole = true
            }
        }
        var alert = CodePushAlert(askID: ask.id, digest: ask.digest, hostID: mac.hostID, kind: ask.kind, account: accountName,
                                  sessionTitle: String(ask.sessionTitle.prefix(120)), what: ask.what,
                                  summary: ask.summary.map { String($0.prefix(200)) }, command: command, whole: whole,
                                  danger: ask.danger, open: Array(open.suffix(20)), at: ask.arrivedAt)
        for attempt in 0..<2 {
            if attempt == 1 { alert.command = nil; alert.whole = false; alert.summary = nil; alert.open = [ask.id] }
            guard let plain = try? WireJSON.encode(alert),
                  let sealed = try? PushSeal.seal(plain, to: push.publicKey, from: mac.keyPair) else { return nil }
            let body: [String: Any] = [
                "aps": [
                    "alert": ["title": "Claude Code", "body": "A session on your Mac needs you."],
                    "mutable-content": 1,
                    "sound": "default",
                    "interruption-level": "active",
                ],
                "f": ["v": 1, "h": mac.hostID, "e": sealed.ephemeral.base64EncodedString(), "b": sealed.box.base64EncodedString()],
            ]
            if let data = try? JSONSerialization.data(withJSONObject: body), data.count <= 4000 { return data }
        }
        return nil
    }

    // MARK: Live Activity (CODE-ISL-1 to 6, CODE-PROG-12)

    /// Every published snapshot; the activity hears of changes at once (at most one push every 2 s per phone).
    func snapshot(_ snap: CodeSnapshot, accountNames: [String: String]) {
        queue.async { [self] in
            lastSnap = snap
            names = accountNames
            activityTick(changed: true)
        }
    }

    /// What one phone's activity shows: accounts set to Off are left out; titles only for Words (CODE-ISL-6).
    private func activityState(_ snap: CodeSnapshot, now: Date) -> CodeActivityState {
        var s = snap
        s.sessions.removeAll { settings.mode($0.account) == .off }
        s.asks.removeAll { settings.mode($0.account) == .off }
        return CodeActivityState.from(s, accountName: { names[$0] ?? $0 }, words: { settings.mode($0) == .words }, now: now)
    }

    /// Call on `queue`. Sends an update when the content changed or every 45 s (inside the 60 s stale date), and ends
    /// the activity after 10 quiet minutes (CODE-ISL-1).
    private func activityTick(changed: Bool = false) {
        guard key != nil, let core, let snap = lastSnap else { return }
        let now = Date()
        let state = activityState(snap, now: now)
        if state.busy { quietSince = nil } else if quietSince == nil { quietSince = now }
        let ending = quietSince.map { now.timeIntervalSince($0) >= 600 } ?? false
        for phone in core.trust.all where !phone.blocked && phone.permissions.contains(.codeAnswer) {
            guard let a = phone.activity else { continue }
            let last = sent[a.activityID]
            if ending {
                self.ending[a.activityID] = (a, phone)
                core.trust.update(id: phone.id) { p in if p.activity?.activityID == a.activityID { p.activity = nil } }
                sent[a.activityID] = nil
                continue
            }
            var same = last?.state
            same?.heard = state.heard
            let due = last.map { now.timeIntervalSince($0.at) >= 45 } ?? true
            let differs = same != state
            guard due || (changed && differs && (last.map { now.timeIntervalSince($0.at) >= 2 } ?? true)) else {
                if changed && differs && !retryQueued {
                    // Too soon after the last one: try again when the 2 s are up (one retry at a time).
                    retryQueued = true
                    queue.asyncAfter(deadline: .now() + 2) { [weak self] in
                        self?.retryQueued = false
                        self?.activityTick(changed: true)
                    }
                }
                continue
            }
            sent[a.activityID] = (state, now)
            sendActivity(state, to: a, phone: phone, event: "update", now: now)
        }
        for (id, e) in self.ending where !endsInFlight.contains(id) {
            endsInFlight.insert(id)
            sendActivity(state, to: e.activity, phone: e.phone, event: "end", now: now)
        }
    }

    /// A phone registered another activity for this Mac: the one it replaces ends and leaves the Lock Screen now, so
    /// no activity stays there that nothing updates (2026-11-11: the phone had two, the Mac kept the newer, and the
    /// older showed 19:00 data at 19:29).
    func endReplaced(_ old: PhoneActivity, phone: PairedPhone) {
        queue.async { [self] in
            sent[old.activityID] = nil
            ending[old.activityID] = (old, phone)
            activityTick()
        }
    }

    private func sendActivity(_ state: CodeActivityState, to a: PhoneActivity, phone: PairedPhone, event: String, now: Date) {
        // Titles never cross Apple in the clear: each is sealed to this phone's push key, or left out without one.
        var state = state
        for i in state.rows.indices {
            if let t = state.rows[i].title, let key = phone.push?.publicKey, let mac = core?.identity,
               let s = try? PushSeal.seal(Data(t.utf8), to: key, from: mac.keyPair) {
                state.rows[i].sealed = CodeActivityState.SealedText(e: s.ephemeral, b: s.box)
            }
            state.rows[i].title = nil
        }
        guard let stateData = try? WireJSON.encode(state), let content = try? JSONSerialization.jsonObject(with: stateData) else { return }
        var aps: [String: Any] = ["timestamp": Int(now.timeIntervalSince1970), "event": event, "content-state": content,
                                  "stale-date": Int(now.timeIntervalSince1970) + 60]
        if event == "end" { aps["dismissal-date"] = Int(now.timeIntervalSince1970) }
        guard let body = try? JSONSerialization.data(withJSONObject: ["aps": aps]) else { return }
        let target = PhonePush(token: a.token, publicKey: Data(), sandbox: a.sandbox, topic: "\(a.topic).push-type.liveactivity", registeredAt: a.registeredAt)
        send(body, to: target, phone: phone, type: "liveactivity", priority: 5, collapse: nil,
             label: "activity \(event) waiting=\(state.waiting) working=\(state.working)", activity: a.activityID, isEnd: event == "end")
    }

    // MARK: APNs

    private func bearer() -> String? {
        guard let key else { return nil }
        // Apple refuses a token refreshed more than once in 20 minutes and one older than an hour: 40 minutes.
        if let t = token, Date().timeIntervalSince(t.made) < 40 * 60 { return t.value }
        guard let value = try? key.token() else { return nil }
        token = (value, Date())
        return value
    }

    /// Call on `queue`.
    private func send(_ payload: Data, to push: PhonePush, phone: PairedPhone, type: String, priority: Int, collapse: String?,
                      label: String, activity: String? = nil, isEnd: Bool = false, retried: Bool = false) {
        guard let bearer = bearer() else { return }
        let host = push.sandbox ? "api.sandbox.push.apple.com" : "api.push.apple.com"
        let hex = push.token.map { String(format: "%02x", $0) }.joined()
        guard let url = URL(string: "https://\(host)/3/device/\(hex)") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = payload
        req.setValue("bearer \(bearer)", forHTTPHeaderField: "authorization")
        req.setValue(push.topic, forHTTPHeaderField: "apns-topic")
        req.setValue(type, forHTTPHeaderField: "apns-push-type")
        req.setValue("\(priority)", forHTTPHeaderField: "apns-priority")
        // An alert nobody saw within 10 minutes is stale: Ferry lets go of the ask by then (CODE-ASK-3).
        req.setValue("\(Int(Date().timeIntervalSince1970) + 600)", forHTTPHeaderField: "apns-expiration")
        if let collapse { req.setValue(collapse, forHTTPHeaderField: "apns-collapse-id") }
        let started = Date()
        let phoneID = phone.id, phoneName = phone.name
        session.dataTask(with: req) { [weak self] data, response, error in
            guard let self else { return }
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let reason = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }?["reason"] as? String
            let apnsID = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "apns-id").map { String($0.prefix(8)) } ?? "-"
            let ms = Int(Date().timeIntervalSince(started) * 1000)
            let proto = (response as? HTTPURLResponse) != nil ? "" : " error=\(error.map { "\(($0 as NSError).code)" } ?? "?")"
            HostLog.write("push \(label) phone=\(phoneName) \(push.sandbox ? "sandbox" : "production") status=\(status)\(reason.map { " reason=\($0)" } ?? "") apns-id=\(apnsID) bytes=\(payload.count) ms=\(ms)\(proto)")
            self.queue.async {
                switch (status, reason) {
                case (403, "ExpiredProviderToken"?) where !retried:
                    self.token = nil
                    self.send(payload, to: push, phone: phone, type: type, priority: priority, collapse: collapse, label: label,
                              activity: activity, isEnd: isEnd, retried: true)
                    return
                case (410, _), (400, "BadDeviceToken"?), (400, "DeviceTokenNotForTopic"?):
                    if let activity {
                        // That Live Activity ended on the phone: stop updating it.
                        self.core?.trust.update(id: phoneID) { p in if p.activity?.activityID == activity { p.activity = nil } }
                        self.sent[activity] = nil
                        HostLog.write("push activity dropped phone=\(phoneName)")
                    } else {
                        // The phone uninstalled Ferry or the token changed: forget it until the phone registers again.
                        self.core?.trust.update(id: phoneID) { p in if p.push?.token == push.token { p.push = nil } }
                        HostLog.write("push registration dropped phone=\(phoneName)")
                    }
                default: break
                }
                if isEnd, let activity {
                    // Taken by Apple, or refused for good: done. No answer at all (the network): the next tick tries again.
                    self.endsInFlight.remove(activity)
                    if status != 0 { self.ending[activity] = nil }
                }
            }
        }.resume()
    }
}
