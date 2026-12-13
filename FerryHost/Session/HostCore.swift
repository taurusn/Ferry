import AppKit
import Network
import Synchronization
import FerryKit

/// One place among the few channels allowed to wait for their first message; given back exactly once (CONN-22).
final class PreHelloSlot: Sendable {
    private let taken = Mutex(false)
    /// True the first time only.
    func take() -> Bool { taken.withLock { t in defer { t = true }; return !t } }
}

/// What the menu, pill and windows need to know, sent to the main thread in order.
enum HostUIEvent: Sendable {
    case advertising(HostServer.Advertising)
    case sessions([SessionSummary])
    case pairingOpened(invite: URL, expiresAt: Date)
    case pairingClosed
    case allowRequest(AllowRequest)
    case allowCancelled(String)
    case paired(PairedPhone)
    case paused(Bool)
    case locked(Bool)
    case activity(phoneName: String, screen: Bool)
    case phonesChanged
    /// Ferry Code: how many asks wait and how many sessions are live, for the menu (CODE-HOST-1).
    case code(waiting: Int, sessions: Int)
    /// A phone answered a Claude Code prompt: the pill says so for 3 s (CODE-HOST-3).
    case codeAnswered(phoneName: String, text: String)
    /// The relay link's state, for Settings (CONN-29).
    case relay(RelayClient.Status)
}

struct SessionSummary: Sendable, Equatable, Identifiable {
    var id: String
    var phoneName: String
    var model: String
    var active: Bool
    var address: String
}

struct AllowRequest: Sendable, Equatable, Identifiable {
    var id: UUID
    var phoneName: String
    var model: String
    var matchCode: String
    var publicKey: Data
}

/// Everything Ferry Host does for phones. Sessions, pairing and policy live on `queue`; input runs on the
/// injector's queue in arrival order.
final class HostCore: @unchecked Sendable {
    let identity: HostIdentity
    let trust: TrustStore
    let history: History
    /// Every Claude Code action a phone takes (PRD-code CODE-HOST-4).
    let codeHistory: CodeHistory
    let injector = Injector()
    let commands: CommandRouter
    /// Claude Code sessions, held prompts and answers (PRD-code).
    let code = CodeService()
    /// Alerts through Apple with the owner's push key, sealed to each phone (PRD-code CODE-NOTE-2).
    let push: CodePushCenter
    /// Connected phones with the Claude Code grant, read by the code service without touching this queue.
    let codePhones = Mutex<Int>(0)
    private(set) var server: HostServer!
    /// The way phones with Allow from away reach this Mac from another network (CONN-29).
    private(set) var relay: RelayClient!
    /// The route last sent to phones, so a settings change reaches them once.
    private var sentRelay: RelayRoute?
    private(set) var localInput: LocalInputMonitor!
    private(set) var sessionState: SessionStateMonitor!
    let paused = Mutex<Bool>(false)
    /// The focused Mac text field and front app right now, for new sessions.
    let lastFocus = Mutex<FocusedField?>(nil)
    let lastFrontApp = Mutex<(String, String)?>(nil)
    /// The Mac's displays, read on the main thread whenever they change; welcomes and updates both use it.
    let displays = Mutex<[DisplayInfo]>([])
    let hostName = Host.current().localizedName ?? "Mac"

    let queue = DispatchQueue(label: "ferry.host.core")
    /// Control sessions that sent hello. Only these count for the pill, history, keep-awake and who is in control.
    private var controls: [ObjectIdentifier: ControlSession] = [:]
    /// Control channels that finished the handshake but have not sent hello yet: route-race candidates among them.
    /// Nothing about them is visible, and closing one has no side effects (CONN-22).
    private var pending: [ObjectIdentifier: ControlSession] = [:]
    private var activeID: ObjectIdentifier?
    /// Releases of ended sessions still on their way to the injector; no session becomes active before they land.
    private let releases = DispatchGroup()
    /// Each full session's history row, owned here so a replacement can carry the row on (CONN-23).
    private var historyRows: [ObjectIdentifier: UUID] = [:]
    /// Keeps App Nap off while a phone controls the Mac, without holding off idle sleep (CONN-20).
    private var napActivity: NSObjectProtocol?
    /// The Mac's addresses now, for welcomes, and a monitor that sends changes to the phones (CONN-17).
    let addresses = Mutex<[HostAddress]>(HostServer.localAddresses())
    private let addressMonitor = NWPathMonitor()
    private var pairing: PairingWindow?
    private var pairSessions: [UUID: PairSession] = [:]
    private var backoff: PairingBackoff
    private var typingEpoch: UInt32 = 1
    /// Single-use secondary-channel tokens (PRD section 9, channel binding).
    private struct ChannelToken {
        weak var session: ControlSession?
        var role: ChannelRole
        var phoneKey: Data
        var controlHash: Data
        var expires: TimeInterval
    }
    private var channelTokens: [Data: ChannelToken] = [:]
    private let ui: @Sendable (HostUIEvent) -> Void

    init(identity: HostIdentity, supportDirectory: URL, ui: @escaping @Sendable (HostUIEvent) -> Void) {
        self.identity = identity
        self.trust = TrustStore(directory: supportDirectory)
        self.history = History(directory: supportDirectory)
        self.codeHistory = CodeHistory(directory: supportDirectory)
        self.push = CodePushCenter(directory: supportDirectory)
        self.ui = ui
        self.commands = CommandRouter()
        if let d = HostLane.defaults.data(forKey: "pairingBackoff"), let b = try? JSONDecoder().decode(PairingBackoff.self, from: d) {
            backoff = b
        } else {
            backoff = PairingBackoff()
        }
        commands.core = self
        code.core = self
        push.core = self
        localInput = LocalInputMonitor(injector: injector) { [weak self] in self?.localInputStarted() }
        sessionState = SessionStateMonitor(
            onLockChange: { [weak self] locked in self?.lockChanged(locked) },
            onSleep: { [weak self] in self?.goingToSleep() }
        )
        server = HostServer(identity: identity, onConnection: { [weak self] link in self?.accept(link) },
                            onAdvertising: { [weak self] a in self?.ui(.advertising(a)) })
        relay = RelayClient(supportDirectory: supportDirectory, onLink: { [weak self] link in self?.accept(link, away: true) },
                            onStatus: { [weak self] s in self?.relayStatusChanged(s) })
        sentRelay = relay.route
    }

    func start() {
        server.start()
        relay.start()
        code.start()
        localInput.start()
        sessionState.start()
        ui(.locked(isLocked))
        addressMonitor.pathUpdateHandler = { [weak self] _ in self?.addressesMayHaveChanged() }
        addressMonitor.start(queue: queue)
    }

    private func addressesMayHaveChanged() {
        let list = HostServer.localAddresses()
        let changed = addresses.withLock { old in
            defer { old = list }
            return old != list
        }
        guard changed else { return }
        HostLog.write("addresses \(list.map { "\($0.address)/\($0.kind)" }.joined(separator: " "))")
        broadcast(.addresses(list))
    }

    var isLocked: Bool { sessionState.locked.withLock { $0 } }
    var isPaused: Bool { paused.withLock { $0 } }

    // MARK: Connections

    /// A phone's channel: from the listener, or `away` from the relay (CONN-29), where pairing is never offered.
    private func accept(_ link: TCPLink, away: Bool = false) {
        let channel: SecureChannel
        do {
            channel = try SecureChannel(link: link, side: .responder(allowed: away ? [.control, .video, .bulk] : [.pair, .control, .video, .bulk]),
                                        localStatic: identity.keyPair, label: "ferry.host.channel")
        } catch {
            link.close()
            return
        }
        let address = link.remoteDescription
        channel.start(.init(
            authorize: { [weak self] role, key in self?.authorize(role: role, key: key, away: away) ?? false },
            ready: { [weak self] info in
                guard let self else { return }
                HostLog.write("channel \(channel.role.map { "\($0)" } ?? "?") ready path=\(link.pathSummary)")
                self.queue.async {
                    switch channel.role {
                    case .pair?: self.startPairSession(channel: channel, info: info)
                    case .control?: self.startControlSession(channel: channel, info: info, address: address)
                    case .video?, .bulk?: self.startSecondary(channel: channel, info: info)
                    default: channel.close()
                    }
                }
            }
        ))
    }

    /// Decides inside the handshake whether a proven key may continue; it changes nothing. A channel through the relay
    /// needs the phone's Allow from away and the relay switched on, and can never pair (CONN-30).
    private func authorize(role: ChannelRole, key: Data, away: Bool = false) -> Bool {
        if trust.isBlocked(key) { return false }
        if away {
            guard role != .pair, RelayClient.enabled, let phone = trust.phone(forKey: key), phone.permissions.contains(.away) else {
                HostLog.write("relay channel \(role) refused: \(trust.phone(forKey: key).map { "\($0.name) has no Allow from away" } ?? "unknown key")")
                return false
            }
        }
        switch role {
        case .pair:
            return queue.sync { pairing?.isOpen == true && !(pairing?.isExpired(at: now) ?? true) && !backoff.isBlocked(at: wallNow) }
        case .control, .video, .bulk:
            return trust.isTrusted(key)
        }
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    /// The pairing backoff is saved across restarts and reboots, so it runs on the wall clock.
    private var wallNow: TimeInterval { Date().timeIntervalSince1970 }
    /// Recently consumed pairing tokens: a match is always reported as reuse, even after the window closed.
    private var consumedTokens: [(token: Data, until: TimeInterval)] = []
    /// Channels that finished the handshake but have not sent their first transport message yet.
    private var preHello = 0
    static let maxPreHello = 8

    // MARK: Control sessions

    /// A channel must send its first transport message within 3 s, and at most a few may wait at once, so a
    /// replayed first handshake message cannot pile up sessions (Codex M1 review). The place is given back on the
    /// first message or on close, not only when the 3 s run out, so route races do not use the places up (CONN-22).
    func admitPreHello(_ channel: SecureChannel, until hello: @escaping @Sendable () -> Bool) -> PreHelloSlot? {
        guard preHello < HostCore.maxPreHello else { channel.close(); return nil }
        preHello += 1
        let slot = PreHelloSlot()
        queue.asyncAfter(deadline: .now() + 3) { [weak self, weak channel] in
            guard let self else { return }
            self.giveBack(slot)
            if !hello() { channel?.close() }
        }
        return slot
    }

    /// Call on `queue`.
    func giveBack(_ slot: PreHelloSlot?) {
        if let slot, slot.take() { preHello -= 1 }
    }

    private func startControlSession(channel: SecureChannel, info: ChannelInfo, address: String) {
        guard let phone = trust.phone(forKey: info.remoteStaticKey) else { channel.close(); return }
        let session = ControlSession(core: self, channel: channel, phone: phone, address: address)
        guard let slot = admitPreHello(channel, until: { [weak session] in session?.hasHello ?? true }) else { return }
        session.preHelloSlot = slot
        pending[ObjectIdentifier(session)] = session
        session.start()
    }

    /// Called on `queue` once the session's hello has arrived: from here on it is a real session. Returns whether it is
    /// in control now, who is if not, whether its activation (and so its welcome) waits for an earlier session's
    /// release, and the history row it writes to (a same-phone replacement keeps its row).
    func register(_ session: ControlSession, oneShot: Bool = false) -> (active: Bool, controlledBy: String?, deferred: Bool, historyID: UUID) {
        let sid = ObjectIdentifier(session)
        pending[sid] = nil
        giveBack(session.preHelloSlot)
        controls[sid] = session
        if oneShot {
            // Siri or the Action button: in control only if nobody else is (PRD INT-1). Its own history row.
            let row = history.begin(phoneID: session.phone.id, phoneName: session.phone.name, oneShot: true)
            historyRows[sid] = row
            let free = activeID == nil || controls[activeID!] == nil || controls[activeID!]?.phone.id == session.phone.id
            publishSessions()
            return (free, free ? nil : controls[activeID!]?.phone.name, false, row)
        }
        // The same phone reconnecting replaces its old session (CONN-23), and its history row carries on.
        var row: UUID?
        for (id, other) in controls where other !== session && other.phone.id == session.phone.id && !other.oneShot {
            controls[id] = nil
            if activeID == id { activeID = nil }
            if let r = historyRows.removeValue(forKey: id) {
                if row == nil { row = r } else { history.end(r) }
            }
            retire(other, .goodbye(Goodbye(.superseded, "Replaced by a newer connection from this phone.")), superseded: true)
        }
        let historyID = row ?? history.begin(phoneID: session.phone.id, phoneName: session.phone.name)
        historyRows[sid] = historyID
        if activeID == nil || controls[activeID!] == nil {
            activeID = sid
        }
        trust.update(id: session.phone.id) { $0.lastSeen = Date() }
        publishSessions()
        guard activeID == sid else { return (false, controls[activeID!]?.phone.name, false, historyID) }
        // In control at once only if no ended session's release is still on its way to the Mac; otherwise when it lands,
        // and the session's welcome waits for that moment, so the phone sends nothing the Mac would drop (Codex C3/C4 4).
        if releases.wait(timeout: .now()) == .success { return (true, nil, false, historyID) }
        activate(session)
        return (false, nil, true, historyID)
    }

    /// Ends a session with its release counted in the fence (CONN-23).
    private func retire(_ s: ControlSession, _ how: ControlSession.Ending, superseded: Bool = false) {
        releases.enter()
        s.end(how, superseded: superseded, afterRelease: { [releases] in releases.leave() })
    }

    /// Hands control to `s` once every release of an ended session has reached the Mac, so a late key-up from a
    /// predecessor can never undo what `s` presses (Codex C1/C2 review 1). Call on `queue`.
    private func activate(_ s: ControlSession) {
        let sid = ObjectIdentifier(s)
        releases.notify(queue: queue) { [weak self, weak s] in
            guard let self, let s, self.activeID == sid, self.controls[sid] != nil else { return }
            HostLog.write("session active phone=\(s.phone.name) after the earlier release")
            s.setActive(true, controlledBy: nil)
        }
    }

    func takeOver(_ session: ControlSession) {
        queue.async { [self] in
            let sid = ObjectIdentifier(session)
            guard controls[sid] != nil else { return }
            if let id = activeID, id != sid, let old = controls[id] {
                controls[id] = nil
                if let r = historyRows.removeValue(forKey: id) { history.end(r) }
                retire(old, .goodbye(Goodbye(.takenOver, "\(session.phone.name) took over.")))
            }
            activeID = sid
            publishSessions()
            activate(session)
        }
    }

    func isActive(_ session: ControlSession) -> Bool {
        queue.sync { activeID == ObjectIdentifier(session) }
    }

    /// A session or a pending candidate closed.
    func unregister(_ session: ControlSession) {
        queue.async { [self] in
            let id = ObjectIdentifier(session)
            giveBack(session.preHelloSlot)
            // A candidate that never sent hello leaves no trace (CONN-22).
            if pending.removeValue(forKey: id) != nil { return }
            // A superseded session's row moved to its successor already.
            if let r = historyRows.removeValue(forKey: id) { history.end(r) }
            guard controls.removeValue(forKey: id) != nil else { return }
            if activeID == id {
                activeID = nil
                // Hand control to another connected phone, if any, as standby promoted; never to a one-shot; and only
                // after every earlier release has landed.
                if let (nextID, next) = controls.first(where: { !$0.value.oneShot }) {
                    activeID = nextID
                    activate(next)
                }
            }
            publishSessions()
        }
    }

    /// INT-5: an owner setting keeps the Mac from idling to sleep while a phone is connected and it is on power.
    private func updateStayAwake() {
        let want = HostLane.defaults.bool(forKey: "stayAwakeWhileConnected") && !controls.isEmpty && SystemInfo.onPower
        commands.keepAwake.set(want, reason: "connected")
    }

    private func publishSessions() {
        updateStayAwake()
        updateAppNap()
        let phones = trust.all
        let granted = controls.values.filter { s in !s.oneShot && (phones.first { $0.id == s.phone.id }?.permissions.contains(.codeAnswer) ?? false) }.count
        codePhones.withLock { $0 = granted }
        let list = controls.map { id, s in
            SessionSummary(id: s.phone.id, phoneName: s.phone.name, model: s.phone.model, active: id == activeID, address: s.address)
        }
        ui(.sessions(list.sorted { $0.active && !$1.active }))
    }

    private func updateAppNap() {
        let want = controls.values.contains { !$0.oneShot }
        if want, napActivity == nil {
            napActivity = ProcessInfo.processInfo.beginActivity(options: [.userInitiatedAllowingIdleSystemSleep, .latencyCritical],
                                                                reason: "A phone is controlling this Mac")
        } else if !want, let a = napActivity {
            ProcessInfo.processInfo.endActivity(a)
            napActivity = nil
        }
    }

    // MARK: Claude Code (PRD-code)

    /// Sends the Claude Code snapshot to every phone allowed to see it; each session applies its own grant.
    func broadcastCode(_ snap: CodeSnapshot) {
        queue.async { [self] in controls.values.forEach { $0.sendCode(snap) } }
    }

    func codeConnectedCount() -> Int { codePhones.withLock { $0 } }

    /// Why this phone may not put its own words into a session right now, or nil when it may (CODE-SET-5, 6). Read
    /// at the moment a queued reply would be typed, which can be minutes after the phone sent it (review rest R2).
    func codeSteerRefusal(phoneID: String, codex: Bool = false) -> String? {
        if codex {
            guard !isLocked, let phone = trust.all.first(where: { $0.id == phoneID }), !phone.blocked,
                  phone.permissions.normalizedForCode.contains(.codexReply) else {
                return "Unlock the Mac and allow Codex replies for this phone."
            }
            return nil
        }
        if isLocked { return "The Mac locked before the reply could go, so it was not sent." }
        guard let p = trust.all.first(where: { $0.id == phoneID }), !p.blocked,
              p.permissions.normalizedForCode.contains(.codeSteer) else {
            return "Steer was turned off for this phone at the Mac, so the reply was not sent."
        }
        return nil
    }

    func codeChanged(waiting: Int, sessions: Int) { ui(.code(waiting: waiting, sessions: sessions)) }

    func codeAnswered(phoneName: String, text: String) {
        // The pill shows the command; the log keeps only the verb (review rest R4: nothing private in logs).
        HostLog.write("code \(phoneName) \(text.prefix { $0 != " " })")
        ui(.codeAnswered(phoneName: phoneName, text: text))
    }

    func reportActivity(_ session: ControlSession, screen: Bool) {
        ui(.activity(phoneName: session.phone.name, screen: screen))
    }

    /// Sends an event to every connected phone.
    func broadcast(_ e: HostEvent) {
        queue.async { [self] in controls.values.forEach { $0.send(event: e) } }
    }

    // MARK: Relay (CONN-28 to CONN-30)

    /// The relay route for a phone with these permissions: only with Allow from away and the relay on.
    func relayRoute(for permissions: Permissions) -> RelayRoute? {
        permissions.contains(.away) ? relay.route : nil
    }

    /// Settings turned the relay on or off or changed its address.
    func relaySettingsChanged() {
        relay.reload()
        queue.async { [self] in
            let route = relay.route
            guard route != sentRelay else { return }
            sentRelay = route
            HostLog.write("relay route \(route.map { "\($0.host):\($0.port)" } ?? "off")")
            for s in controls.values { s.relayChanged() }
        }
    }

    private func relayStatusChanged(_ s: RelayClient.Status) {
        HostLog.write("relay status \(s)")
        ui(.relay(s))
    }

    func frontAppChanged(bundleID: String, name: String) {
        lastFrontApp.withLock { $0 = (bundleID, name) }
        broadcast(.frontApp(bundleID: bundleID, name: name))
        bumpEpoch()
    }

    /// A display was added, removed, rearranged or resized: tell every phone, and let a running capture follow
    /// its display's new size (PRD SCR-5).
    func displaysChanged(_ list: [DisplayInfo]) {
        let changed = displays.withLock { old in
            defer { old = list }
            return old != list
        }
        guard changed else { return }
        broadcast(.displays(list))
        queue.async { [self] in controls.values.forEach { $0.displaysChanged() } }
    }

    func focusChanged(_ field: FocusedField?) {
        lastFocus.withLock { $0 = field }
        broadcast(.focus(field))
        bumpEpoch()
    }

    // MARK: Secondary channels

    /// A 32-byte token for one secondary channel, bound to this phone key, the control handshake and the role,
    /// valid 10 s and consumed on use.
    /// At most one outstanding token per session and role, and at most 64 overall.
    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data? {
        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
        return queue.sync { () -> Data? in
            let t = now
            channelTokens = channelTokens.filter { $0.value.expires > t && $0.value.session != nil
                && !($0.value.session === session && $0.value.role == role) }
            guard channelTokens.count < 64 else { return nil }
            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
                                                controlHash: controlHash, expires: t + 10)
            return token
        }
    }

    /// Invalidates every token a session holds: control closed, locked, revoked or handed over.
    func dropTokens(for session: ControlSession) {
        queue.async { [self] in channelTokens = channelTokens.filter { $0.value.session !== session && $0.value.session != nil } }
    }

    private func startSecondary(channel: SecureChannel, info: ChannelInfo) {
        let role = channel.role
        let got = Mutex(false)
        guard let slot = admitPreHello(channel, until: { got.withLock { $0 } }) else { return }
        channel.attach(frames: { [weak self] frame in
            guard let self else { return }
            self.queue.async {
                // Nothing happens until the first transport message proves the token (PRD section 9).
                let first = got.withLock { done in defer { done = true }; return !done }
                guard first else { return }
                self.giveBack(slot)
                // Every binding is checked before the token is consumed, so a copied token presented by another
                // key cannot use up the real phone's token.
                guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
                      hello.protocolVersion == ferryProtocolVersion, hello.role == role, let token = hello.channelToken,
                      let entry = self.channelTokens[token],
                      entry.role == role, entry.expires > self.now, entry.phoneKey == info.remoteStaticKey,
                      let session = entry.session, hello.sessionID == session.sessionToken else {
                    channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid))) ?? Data()), thenClose: true)
                    return
                }
                self.channelTokens[token] = nil
                if role == .bulk { session.attachBulk(channel) } else { session.attachVideo(channel) }
            }
        }, closed: { [weak self] _ in self?.queue.async { self?.giveBack(slot) } })
    }

    // MARK: Typing epochs (PRD KEY-1)

    var currentEpoch: UInt32 { queue.sync { typingEpoch } }

    /// Ends the typing epoch: the Mac's caret may have moved.
    func bumpEpoch() {
        queue.async { [self] in
            typingEpoch &+= 1
            let e = typingEpoch
            for s in controls.values { s.send(event: .typingEpoch(e)) }
        }
    }

    // MARK: Pause, lock, local input, sleep

    func setPaused(_ value: Bool) {
        paused.withLock { $0 = value }
        if value { injector.queue.async { [injector] in injector.releaseEverything() } }
        queue.async { [self] in controls.values.forEach { $0.send(event: .paused(value)) } }
        ui(.paused(value))
    }

    private func localInputStarted() {
        injector.queue.async { [injector] in injector.releaseEverything() }
        bumpEpoch()
        queue.async { [self] in controls.values.forEach { $0.send(event: .localInput) } }
    }

    private func lockChanged(_ locked: Bool) {
        ui(.locked(locked))
        queue.async { [self] in
            if locked {
                injector.queue.async { [injector] in injector.releaseEverything() }
                controls.values.forEach { $0.locked() }
            } else {
                // A fresh handshake after unlock (PRD CONN-7): the phones reconnect by themselves.
                controls.values.forEach { retire($0, .goodbye(Goodbye(.locked, "The Mac was unlocked. Reconnecting."))) }
                for r in historyRows.values { history.end(r) }
                historyRows.removeAll()
                controls.removeAll()
                activeID = nil
                publishSessions()
            }
        }
    }

    private func goingToSleep() {
        queue.sync { controls.values.forEach { $0.send(event: .goingToSleep) } }
    }

    func revoke(phoneID: String) {
        queue.async { [self] in
            for (id, s) in pending where s.phone.id == phoneID {
                s.end(.silent)
                pending[id] = nil
            }
            for (id, s) in controls where s.phone.id == phoneID {
                retire(s, .goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
                controls[id] = nil
                if let r = historyRows.removeValue(forKey: id) { history.end(r) }
                if activeID == id { activeID = nil }
            }
            publishSessions()
        }
    }

    /// Stop from the pill or menu: ends the session but keeps the phone paired. The phone does not reconnect
    /// by itself after this.
    func revokeSession(phoneID: String) {
        queue.async { [self] in
            for (id, s) in controls where s.phone.id == phoneID {
                retire(s, .goodbye(Goodbye(.userStopped, "Stopped at the Mac.")))
                controls[id] = nil
                if let r = historyRows.removeValue(forKey: id) { history.end(r) }
                if activeID == id { activeID = nil }
            }
            publishSessions()
        }
    }

    func permissionsChanged(phoneID: String) {
        guard let phone = trust.all.first(where: { $0.id == phoneID }) else { return }
        queue.async { [self] in
            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
            publishSessions()
        }
    }

    // MARK: Pairing (PRD PAIR-2, PAIR-3)

    func openPairing() {
        queue.async { [self] in
            let window: PairingWindow
            if pairing?.isOpen == true, let p = pairing, !p.isExpired(at: now) { window = p } else { window = PairingWindow(now: now) }
            pairing = window
            let invite = PairingInvite(hostPublicKey: identity.keyPair.publicKey, token: window.token,
                                       port: server.advertisedPort ?? HostServer.defaultPort,
                                       addresses: HostServer.localAddresses().map(\.address), hostName: hostName)
            guard let url = try? invite.url() else { return }
            ui(.pairingOpened(invite: url, expiresAt: Date().addingTimeInterval(window.lifetime - (now - window.openedAt))))
            queue.asyncAfter(deadline: .now() + window.lifetime + 0.5) { [weak self] in
                guard let self, let p = self.pairing, p.token == window.token else { return }
                self.closePairing()
            }
        }
    }

    func closePairing() {
        queue.async { [self] in
            pairing?.close()
            pairing = nil
            ui(.pairingClosed)
        }
    }

    private func startPairSession(channel: SecureChannel, info: ChannelInfo) {
        let s = PairSession(core: self, channel: channel, info: info)
        guard let slot = admitPreHello(channel, until: { [weak s] in s?.hasHello ?? true }) else { return }
        s.preHelloSlot = slot
        pairSessions[s.id] = s
        s.start()
    }

    /// The token from a pair session's first transport message.
    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
        consumedTokens.removeAll { $0.until < now }
        let tombstoned = consumedTokens.contains { PairingWindow.constantTimeEqual($0.token, token) }
        var result: PairingWindow.Check
        if tombstoned {
            result = .reused
        } else if var window = pairing {
            result = window.check(token, at: now)
            pairing = window
            if result == .accepted { consumedTokens.append((token, now + 600)) }
        } else {
            result = .closed
        }
        switch result {
        case .accepted:
            backoff.succeeded()
            _ = pairing
        case .reused:
            // Someone else holds this QR: cancel whatever is waiting for Allow.
            for (id, other) in pairSessions where other !== session && other.awaitingAllow {
                other.finish(.tokenReused)
                pairSessions[id] = nil
            }
            ui(.allowCancelled("Someone else used this pairing code. Start pairing again."))
            pairing?.close()
            pairing = nil
            ui(.pairingClosed)
        case .wrong, .expired, .closed:
            backoff.failed(at: wallNow)
        }
        if let d = try? JSONEncoder().encode(backoff) { HostLane.defaults.set(d, forKey: "pairingBackoff") }
        return result
    }

    func requestAllow(_ session: PairSession) {
        ui(.allowRequest(AllowRequest(id: session.id, phoneName: session.phoneName, model: session.phoneModel,
                                      matchCode: session.matchCode, publicKey: session.info.remoteStaticKey)))
    }

    /// The owner's decision on the Allow sheet.
    func decide(_ id: UUID, allow: Bool, permissions: Permissions) {
        queue.async { [self] in
            guard let s = pairSessions.removeValue(forKey: id) else { return }
            if allow {
                let phone = PairedPhone(publicKey: s.info.remoteStaticKey, name: s.phoneName, model: s.phoneModel,
                                        permissions: permissions.union(permissions.contains(.input) ? [] : []),
                                        pairedAt: Date(), lastSeen: nil, blocked: false)
                trust.add(phone)
                s.finish(.allowed(hostID: identity.hostID, hostName: hostName, permissions: permissions))
                pairing?.close()
                pairing = nil
                ui(.pairingClosed)
                ui(.paired(phone))
            } else {
                s.finish(.declined)
            }
        }
    }

    func pairSessionEnded(_ s: PairSession) {
        queue.async { [self] in
            if pairSessions.removeValue(forKey: s.id) != nil, s.awaitingAllow {
                ui(.allowCancelled("\(s.phoneName) stopped pairing."))
            }
        }
    }
}
