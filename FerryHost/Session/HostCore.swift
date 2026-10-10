import AppKit
import Synchronization
import FerryKit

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
    let injector = Injector()
    let commands: CommandRouter
    private(set) var server: HostServer!
    private(set) var localInput: LocalInputMonitor!
    private(set) var sessionState: SessionStateMonitor!
    let paused = Mutex<Bool>(false)
    /// The focused Mac text field and front app right now, for new sessions.
    let lastFocus = Mutex<FocusedField?>(nil)
    let lastFrontApp = Mutex<(String, String)?>(nil)
    let hostName = Host.current().localizedName ?? "Mac"

    let queue = DispatchQueue(label: "ferry.host.core")
    private var controls: [ObjectIdentifier: ControlSession] = [:]
    private var activeID: ObjectIdentifier?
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
        self.ui = ui
        self.commands = CommandRouter()
        if let d = UserDefaults.standard.data(forKey: "pairingBackoff"), let b = try? JSONDecoder().decode(PairingBackoff.self, from: d) {
            backoff = b
        } else {
            backoff = PairingBackoff()
        }
        commands.core = self
        localInput = LocalInputMonitor(injector: injector) { [weak self] in self?.localInputStarted() }
        sessionState = SessionStateMonitor(
            onLockChange: { [weak self] locked in self?.lockChanged(locked) },
            onSleep: { [weak self] in self?.goingToSleep() }
        )
        server = HostServer(identity: identity, onConnection: { [weak self] link in self?.accept(link) },
                            onAdvertising: { [weak self] a in self?.ui(.advertising(a)) })
    }

    func start() {
        server.start()
        localInput.start()
        sessionState.start()
        ui(.locked(isLocked))
    }

    var isLocked: Bool { sessionState.locked.withLock { $0 } }
    var isPaused: Bool { paused.withLock { $0 } }

    // MARK: Connections

    private func accept(_ link: TCPLink) {
        let channel: SecureChannel
        do {
            channel = try SecureChannel(link: link, side: .responder(allowed: [.pair, .control, .video, .bulk]),
                                        localStatic: identity.keyPair, label: "ferry.host.channel")
        } catch {
            link.close()
            return
        }
        let address = link.remoteDescription
        channel.start(.init(
            authorize: { [weak self] role, key in self?.authorize(role: role, key: key) ?? false },
            ready: { [weak self] info in
                guard let self else { return }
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

    /// Decides inside the handshake whether a proven key may continue; it changes nothing.
    private func authorize(role: ChannelRole, key: Data) -> Bool {
        if trust.isBlocked(key) { return false }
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
    /// replayed first handshake message cannot pile up sessions (Codex M1 review).
    func admitPreHello(_ channel: SecureChannel, until hello: @escaping @Sendable () -> Bool) -> Bool {
        guard preHello < HostCore.maxPreHello else { channel.close(); return false }
        preHello += 1
        queue.asyncAfter(deadline: .now() + 3) { [weak self, weak channel] in
            guard let self else { return }
            self.preHello -= 1
            if !hello() { channel?.close() }
        }
        return true
    }

    private func startControlSession(channel: SecureChannel, info: ChannelInfo, address: String) {
        guard let phone = trust.phone(forKey: info.remoteStaticKey) else { channel.close(); return }
        let session = ControlSession(core: self, channel: channel, phone: phone, address: address)
        guard admitPreHello(channel, until: { [weak session] in session?.hasHello ?? true }) else { return }
        controls[ObjectIdentifier(session)] = session
        session.start()
    }

    /// Called on `queue` once the session's hello has arrived.
    func register(_ session: ControlSession, oneShot: Bool = false) -> (active: Bool, controlledBy: String?) {
        if oneShot {
            // Siri or the Action button: in control only if nobody else is (PRD INT-1).
            let free = activeID == nil || controls[activeID!] == nil || controls[activeID!]?.phone.id == session.phone.id
            publishSessions()
            return (free, free ? nil : controls[activeID!]?.phone.name)
        }
        // The same phone reconnecting replaces its old session.
        for (id, other) in controls where other !== session && other.phone.id == session.phone.id && !other.oneShot {
            other.end(.goodbye(Goodbye(.takenOver, "Replaced by a new connection from the same phone.")))
            controls[id] = nil
            if activeID == id { activeID = nil }
        }
        if activeID == nil || controls[activeID!] == nil {
            activeID = ObjectIdentifier(session)
        }
        trust.update(id: session.phone.id) { $0.lastSeen = Date() }
        publishSessions()
        let active = activeID == ObjectIdentifier(session)
        return (active, active ? nil : controls[activeID!]?.phone.name)
    }

    func takeOver(_ session: ControlSession) {
        queue.async { [self] in
            guard controls[ObjectIdentifier(session)] != nil else { return }
            if let id = activeID, id != ObjectIdentifier(session), let old = controls[id] {
                old.end(.goodbye(Goodbye(.takenOver, "\(session.phone.name) took over.")))
                controls[id] = nil
            }
            activeID = ObjectIdentifier(session)
            publishSessions()
            // The old session's release goes through its queue, then the injector's; activate after both.
            let injector = injector
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) {
                injector.queue.async { session.setActive(true, controlledBy: nil) }
            }
        }
    }

    func isActive(_ session: ControlSession) -> Bool {
        queue.sync { activeID == ObjectIdentifier(session) }
    }

    func unregister(_ session: ControlSession) {
        queue.async { [self] in
            let id = ObjectIdentifier(session)
            controls[id] = nil
            if activeID == id {
                activeID = nil
                // Hand control to another connected phone, if any, as standby promoted.
                if let (nextID, next) = controls.first {
                    activeID = nextID
                    next.setActive(true, controlledBy: nil)
                }
            }
            publishSessions()
        }
    }

    /// INT-5: an owner setting keeps the Mac from idling to sleep while a phone is connected and it is on power.
    private func updateStayAwake() {
        let want = UserDefaults.standard.bool(forKey: "stayAwakeWhileConnected") && !controls.isEmpty && SystemInfo.onPower
        commands.keepAwake.set(want, reason: "connected")
    }

    private func publishSessions() {
        updateStayAwake()
        let list = controls.map { id, s in
            SessionSummary(id: s.phone.id, phoneName: s.phone.name, model: s.phone.model, active: id == activeID, address: s.address)
        }
        ui(.sessions(list.sorted { $0.active && !$1.active }))
    }

    func reportActivity(_ session: ControlSession, screen: Bool) {
        ui(.activity(phoneName: session.phone.name, screen: screen))
    }

    /// Sends an event to every connected phone.
    func broadcast(_ e: HostEvent) {
        queue.async { [self] in controls.values.forEach { $0.send(event: e) } }
    }

    func frontAppChanged(bundleID: String, name: String) {
        lastFrontApp.withLock { $0 = (bundleID, name) }
        broadcast(.frontApp(bundleID: bundleID, name: name))
        bumpEpoch()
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
        guard admitPreHello(channel, until: { got.withLock { $0 } }) else { return }
        channel.attach(frames: { [weak self] frame in
            guard let self else { return }
            self.queue.async {
                // Nothing happens until the first transport message proves the token (PRD section 9).
                let first = got.withLock { done in defer { done = true }; return !done }
                guard first else { return }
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
        }, closed: { _ in })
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
                controls.values.forEach { $0.end(.goodbye(Goodbye(.locked, "The Mac was unlocked. Reconnecting."))) }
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
            for (id, s) in controls where s.phone.id == phoneID {
                s.end(.goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
                controls[id] = nil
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
                s.end(.goodbye(Goodbye(.userStopped, "Stopped at the Mac.")))
                controls[id] = nil
                if activeID == id { activeID = nil }
            }
            publishSessions()
        }
    }

    func permissionsChanged(phoneID: String) {
        guard let phone = trust.all.first(where: { $0.id == phoneID }) else { return }
        queue.async { [self] in
            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
        }
    }

    // MARK: Pairing (PRD PAIR-2, PAIR-3)

    func openPairing() {
        queue.async { [self] in
            let window: PairingWindow
            if pairing?.isOpen == true, let p = pairing, !p.isExpired(at: now) { window = p } else { window = PairingWindow(now: now) }
            pairing = window
            let invite = PairingInvite(hostPublicKey: identity.keyPair.publicKey, token: window.token,
                                       port: server.port == 0 ? HostServer.defaultPort : server.port,
                                       addresses: HostServer.localAddresses(), hostName: hostName)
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
        guard admitPreHello(channel, until: { [weak s] in s?.hasHello ?? true }) else { return }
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
        if let d = try? JSONEncoder().encode(backoff) { UserDefaults.standard.set(d, forKey: "pairingBackoff") }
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
