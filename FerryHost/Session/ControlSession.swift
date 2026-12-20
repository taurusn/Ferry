import AppKit
import Synchronization
import FerryKit

/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
final class ControlSession: @unchecked Sendable {
    enum Ending: Sendable { case goodbye(Goodbye), silent }

    let phone: PairedPhone
    let address: String
    private unowned let core: HostCore
    private let channel: SecureChannel
    private let queue = DispatchQueue(label: "ferry.host.session")
    private var helloReceived = false
    private(set) var oneShot = false
    /// A one-shot gets exactly one command; set before that command is routed, so pipelined ones never run.
    private var oneShotUsed = false
    /// Read by the core's deadline timer: a mutex, never a sync onto this session's queue (that could deadlock).
    private let helloFlag = Mutex(false)
    var hasHello: Bool { helloFlag.withLock { $0 } }
    /// The highest state-changing request ID run so far; the phone's IDs only grow, so anything at or below it
    /// is a duplicate however long ago it ran (PRD CONN-9).
    private var lastStateID: UInt32 = 0
    private var pasteApps: Set<String> = []
    /// Request IDs this session already ran, with their replies (PRD CONN-9).
    private var completed: [UInt32: Result<ReplyValue, CommandFailure>] = [:]
    private var inFlightIDs: Set<UInt32> = []
    /// Modifiers held with each pressed key and button, so a re-press after a stall keeps them.
    private var heldMods: [String: ModifierKeys] = [:]
    private var permissions: Permissions
    private var active = false
    private var isLockedState = false
    private var supportsCodex = false
    private var watchingCode = false
    private var held = HeldInput()
    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    private var timer: DispatchSourceTimer?
    /// The history row, from the core at hello (a replacement keeps its predecessor's row).
    private var historyID: UUID?
    private var ended = false
    /// Why the session ended, for the host log; the first reason wins.
    private var endReason: String?
    private let startedAt = ProcessInfo.processInfo.systemUptime
    /// The core's pre-hello place for this channel, given back on hello or close (CONN-22). Set once, on the core's queue.
    var preHelloSlot: PreHelloSlot?
    /// Ended because a newer session from the same phone took over: the phone's keep-awake and history row carry on.
    private var superseded = false
    /// Runs on the injector's queue after this session's release, so a successor can take control safely (CONN-23).
    private var afterRelease: (@Sendable () -> Void)?
    /// The welcome waits for activation behind an earlier session's release (CONN-23).
    private var welcomeDeferred = false
    private var deferredAt: TimeInterval = 0
    /// When any valid frame last arrived; a full session silent for 5 s ends (CONN-24).
    private var lastFrame = ProcessInfo.processInfo.systemUptime
    static let silenceLimit: TimeInterval = 5
    private var timings: [InputTiming] = []
    private var lastActivityReport: TimeInterval = 0
    private let sessionID = PairingWindow.randomToken()
    var sessionToken: Data { sessionID }
    private var screen: ScreenStreamer?
    private var video: SecureChannel?
    private var pendingScreen: ScreenRequest?
    private var bulk: SecureChannel?
    /// Behind a mutex so lock and revoke stop file saving the moment they are called, not when the queue
    /// gets to them.
    private let receiver = Mutex<FileReceiver?>(nil)
    /// This phone's one terminal on a Claude Code session (PRD-code CODE-TERM-1), and the id of the latest open.
    private var terminal: PhoneTerminal?
    private var terminalSerial: UInt32 = 0
    /// Starts in a terminal whose question the phone was told about, and an end that came before that reply went
    /// (lane new-session, CODE-ASK-7). On `queue`.
    private var startsAsked: Set<UInt32> = []
    private var earlyStartDone: [UInt32: CodeStartDone] = [:]

    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
        self.core = core
        self.channel = channel
        self.phone = phone
        self.address = address
        self.permissions = phone.permissions
    }

    func start() {
        channel.attach(
            frames: { [weak self] frame in
                guard let self else { return }
                self.queue.async { self.handle(frame) }
            },
            closed: { [weak self] _ in
                guard let self else { return }
                self.queue.async { self.closed() }
            }
        )
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
        t.setEventHandler { [weak self] in self?.tick() }
        timer = t
        t.resume()
    }

    // MARK: Frames

    private func handle(_ frame: Frame) {
        guard !ended else { return }
        if !helloReceived {
            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
                end(.goodbye(Goodbye(.protocolError, "Expected hello.")))
                return
            }
            guard hello.protocolVersion == ferryProtocolVersion else {
                end(.goodbye(Goodbye(.versionMismatch, "This Mac runs Ferry protocol \(ferryProtocolVersion). Update the app.")))
                return
            }
            helloReceived = true
            helloFlag.withLock { $0 = true }
            watch.heard(at: now)
            lastFrame = now
            oneShot = hello.oneShot == true
            supportsCodex = hello.supportsCodex == true && !oneShot
            // Whatever happens to its one command, a one-shot ends within 75 s of its hello; a Shortcut gets its 70 s.
            if oneShot { queue.asyncAfter(deadline: .now() + 75) { [weak self] in self?.end(.silent) } }
            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
            historyID = result.historyID
            if result.deferred {
                // The welcome goes out when the core activates this session, after the old one's release.
                active = false
                isLockedState = core.isLocked
                welcomeDeferred = true
                deferredAt = now
                HostLog.write("session hello phone=\(phone.name) from=\(address) waiting for the earlier release")
                return
            }
            HostLog.write("session hello phone=\(phone.name) from=\(address) oneShot=\(oneShot) active=\(result.active)")
            active = result.active
            isLockedState = core.isLocked
            sendWelcome(controlledBy: result.controlledBy)
            return
        }
        switch frame.type {
        case .input:
            guard let msg = try? InputMessage(decoding: frame.payload) else {
                end(.goodbye(Goodbye(.protocolError, "Bad input frame.")))
                return
            }
            lastFrame = now
            input(msg)
        case .ping:
            // Only a valid ping is a sign of life (Codex C1/C2 review 7).
            guard let ping = try? Ping(decoding: frame.payload) else {
                end(.goodbye(Goodbye(.protocolError, "Bad ping.")))
                return
            }
            lastFrame = now
            let received = monotonicNanos()
            let pong = Pong(id: ping.id, phoneSent: ping.phoneSent, hostReceived: received, hostSent: monotonicNanos())
            channel.send(Frame(.pong, pong.encoded()))
            watch.heard(at: now)
        case .command:
            guard let env = try? WireJSON.decode(CommandEnvelope.self, from: frame.payload) else {
                end(.goodbye(Goodbye(.protocolError, "Bad command.")))
                return
            }
            lastFrame = now
            command(env)
        case .goodbye:
            endReason = "phone-goodbye"
            end(.silent)
        case .terminal:
            // Keys for this phone's terminal; anything else (a closed terminal's late keys) is dropped quietly.
            guard let msg = try? TerminalMessage(decoding: frame.payload) else { return }
            lastFrame = now
            if case let .input(id, data) = msg, let t = terminal, t.id == id, mayUseTerminal { t.write(data) }
        default:
            end(.goodbye(Goodbye(.protocolError, "Unexpected frame.")))
        }
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private func sendWelcome(controlledBy: String?) {
        let welcome = Welcome(
            hostID: core.identity.hostID, hostName: core.hostName, hostModel: SystemInfo.model,
            osVersion: SystemInfo.osVersion, sessionID: sessionID, permissions: permissions,
            capabilities: SystemInfo.capabilities(), locked: isLockedState, paused: core.isPaused,
            displays: core.displays.withLock { $0 }, channelTokens: [:], hostTime: monotonicNanos(),
            addresses: core.addresses.withLock { $0 }, port: core.server.advertisedPort,
            features: oneShot ? nil : [codeFeature, codexFeature, codexPhotosFeature, codeTerminalFeature, codeControlsFeature, codeProgressFeature, codeRemoveFeature, codePhotosFeature, codeReplyFeature,
                                       codeStartInFeature, relayFeature]
                + (ITermWriter.enabled ? [TerminalTyping.feature] : [])
                + (core.push.keyAvailable ? [codePushFeature] : []),
            relay: oneShot ? nil : core.relayRoute(for: permissions))
        channel.send(.welcome, json: welcome)
        if mayReceiveCode { sendCodeNow(core.code.snapshot()) }
        send(event: .typingEpoch(core.currentEpoch))
        send(event: .controlledBy(controlledBy))
        if let (id, name) = core.lastFrontApp.withLock({ $0 }) {
            send(event: .frontApp(bundleID: id, name: name))
        } else if let front = NSWorkspace.shared.frontmostApplication {
            send(event: .frontApp(bundleID: front.bundleIdentifier ?? "", name: front.localizedName ?? ""))
        }
        send(event: .focus(core.lastFocus.withLock { $0 }))
    }

    // MARK: Input (PRD 6.3, 6.4)

    /// May this session's input reach the Mac right now?
    private var inputAllowed: Bool {
        !oneShot && active && permissions.contains(.input) && !isLockedState && !core.isPaused && !core.localInput.isPaused()
    }

    private func input(_ msg: InputMessage) {
        watch.heard(at: now)
        let injector = core.injector
        if case let .heartbeat(keys, buttons) = msg.event {
            guard inputAllowed else { releaseAll(); return }
            let changes = held.reconcile(heldKeys: keys, heldButtons: buttons)
            let mods = heldMods
            if !changes.isEmpty { injector.queue.async { ControlSession.apply(changes, injector, mods: mods) } }
            return
        }
        guard inputAllowed else {
            releaseAll()
            return
        }
        held.note(msg.event)
        switch msg.event {
        case let .key(code, down, mods): heldMods["k\(code)"] = down ? mods : nil
        case let .button(b, down, mods): heldMods["b\(b.rawValue)"] = down ? mods : nil
        default: break
        }
        let epochEnds: Bool
        switch msg.event {
        case .button(_, true, _), .scroll(_, _, .began, _): epochEnds = true
        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
        default: epochEnds = false
        }
        let epoch = core.currentEpoch
        let seq = msg.seq, touch = msg.touchTime
        let pasteApp = core.lastFrontApp.withLock { $0.map { pasteApps.contains($0.0) } } ?? false
        injector.queue.async { [weak self] in
            switch msg.event {
            case let .move(dx, dy, raw):
                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
            case let .moveTo(display, x, y):
                injector.move(toDisplay: display, x: Double(x), y: Double(y))
            case let .button(b, down, mods):
                injector.button(b, down: down, modifiers: Injector.flags(for: mods))
            case let .scroll(dx, dy, phase, momentum):
                injector.scroll(fingerDX: Double(dx), fingerDY: Double(dy), phase: phase, momentum: momentum)
            case let .key(code, down, mods):
                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
            case let .text(e, delete, insert):
                // Deletes only count inside the current epoch (PRD KEY-1).
                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
            case let .gesture(g):
                injector.gesture(g)
            case .heartbeat:
                break
            }
            let injected = monotonicNanos()
            guard let self else { return }
            self.queue.async { self.recordTiming(seq: seq, touch: touch, injected: injected) }
        }
        if epochEnds { core.bumpEpoch() }
        if now - lastActivityReport > 0.5 {
            lastActivityReport = now
            core.reportActivity(self, screen: screen != nil)
        }
    }

    static func apply(_ changes: [HeldInput.Change], _ injector: Injector, mods: [String: ModifierKeys] = [:]) {
        for c in changes {
            switch c {
            case .pressKey(let k): injector.key(k, down: true, modifiers: Injector.flags(for: mods["k\(k)"] ?? []))
            case .releaseKey(let k): injector.key(k, down: false, modifiers: [])
            case .pressButton(let b): injector.button(b, down: true, modifiers: Injector.flags(for: mods["b\(b.rawValue)"] ?? []))
            case .releaseButton(let b): injector.button(b, down: false, modifiers: [])
            }
        }
    }

    private func releaseAll() {
        let changes = held.releaseAll()
        guard !changes.isEmpty else { return }
        let injector = core.injector
        injector.queue.async { ControlSession.apply(changes, injector) }
    }

    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
        timings.append(InputTiming(seq: seq, touchTime: touch, injected: injected))
        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
    }

    // MARK: Commands

    private func command(_ env: CommandEnvelope) {
        if oneShot {
            guard !oneShotUsed else { return }
            oneShotUsed = true
        }
        // Duplicates of a state-changing request never run twice.
        if env.command.changesState {
            if let done = completed[env.id] { channel.send(.reply, json: Reply(id: env.id, result: done)); return }
            if inFlightIDs.contains(env.id) { return }
            if env.id <= lastStateID {
                channel.send(.reply, json: Reply(id: env.id, result: .failure(CommandFailure(.failed, "Already handled."))))
                return
            }
            lastStateID = env.id
        }
        if oneShot, !env.command.allowedForOneShot {
            reply(env.id, .failure(CommandFailure(.notPermitted, "Siri and the Action button cannot do that. Open Ferry.")))
            queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.end(.silent) }
            return
        }
        if case .setPasteApps(let ids) = env.command {
            pasteApps = Set(ids.prefix(200))
            reply(env.id, .success(.done))
            return
        }
        if isLockedState, !env.command.allowedWhileLocked, !codePassesLock(env.command) {
            let f = CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")
            reply(env.id, .failure(f))
            logRefusedCode(env.command, f)
            return
        }
        if case .takeOver = env.command {
            core.takeOver(self)
            reply(env.id, .success(.done))
            return
        }
        var perm = env.command.requiredPermission
        switch env.command {
        case .codeWatch, .codeFollow(nil):
            if !mayReceiveClaude, mayReceiveCodex { perm = .codexRead }
        default: break
        }
        if perm.contains(.codexRead), !mayReceiveCodex {
            reply(env.id, .failure(CommandFailure(.notPermitted, "Unlock the Mac and allow Codex for this phone.")))
            return
        }
        // Steer needs Answer too (PRD-code CODE-SET-5): a reply, interrupt, stop, start or resume needs both.
        if perm.contains(.codeSteer) { perm.insert(.codeAnswer) }
        // Terminal needs Steer, which needs Answer (CODE-SET-5).
        if perm.contains(.codeTerminal) { perm.formUnion([.codeSteer, .codeAnswer]) }
        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
            let f = CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")
            reply(env.id, .failure(f))
            logRefusedCode(env.command, f)
            return
        }
        // Answering Claude Code is not input: a phone that is not in control may still answer (PRD-code).
        if env.command.changesState, !active, !env.command.isCode {
            reply(env.id, .failure(CommandFailure(.busy, "Another phone is in control.")))
            return
        }
        if let id = historyID, !perm.isEmpty { core.history.used(perm, in: id) }
        if env.command.changesState { inFlightIDs.insert(env.id) }
        switch env.command {
        case .startScreen(let r):
            guard SystemInfo.capabilities().canCaptureScreen else {
                reply(env.id, .failure(CommandFailure(.permissionMissing, "Turn on Screen Recording for Ferry Host in System Settings, then try again.")))
                return
            }
            stopScreen()
            pendingScreen = r
            guard let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data()) else {
                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
                return
            }
            reply(env.id, .success(.screenStarted(channelToken: token)))
        case .updateScreen(let r):
            pendingScreen = r
            screen?.update(r)
            reply(env.id, .success(.done))
        case .stopScreen:
            stopScreen()
            reply(env.id, .success(.done))
        case .requestKeyframe:
            screen?.requestKeyframe()
            reply(env.id, .success(.done))
        case .openBulk:
            guard let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data()) else {
                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
                return
            }
            reply(env.id, .success(.channelToken(token)))
        case .codeWatch(let on):
            watchingCode = on
            updateCodeWatches()
            reply(env.id, .success(.code(core.code.snapshot())))
        case .codeAnswer(let answer):
            let asker = CodeService.Asker(phoneName: phone.name, permissions: permissions, macLocked: isLockedState)
            let service = core.code
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let ask = service.heldAsk(answer.askID)
                let result = service.answer(answer, from: asker)
                self?.reply(env.id, result)
                self?.logCode(.answer, account: ask?.account ?? "", session: ask?.sessionID, tool: ask?.tool,
                              digest: String((ask?.digest ?? answer.digest).prefix(12)),
                              what: ask.map { CodeAsks.phrase(answer.decision, ask: $0, target: false) } ?? "answered", result)
            }
        // C2 (PRD-code 6.4 to 6.6). Each runs off this queue; a reply waits for the transcript (up to about 30 s).
        case .codeRead(let ref, let before, let limit):
            let service = core.code
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in self?.reply(env.id, service.read(ref, before: before, limit: limit)) }
        case .codeFollow(let ref):
            let ok = core.code.follow(ref, for: ObjectIdentifier(self)) { [weak self] delta in self?.sendCodeEntries(delta) }
            reply(env.id, ok ? .success(.done) : .failure(CommandFailure(.notFound, "That account is not on this Mac.")))
        case .codeSay(let say):
            let core = core, phoneID = phone.id
            core.code.say(say, owner: phoneID, allowed: { core.codeSteerRefusal(phoneID: phoneID, codex: say.session.isCodex) }) { [weak self] r in
                self?.reply(env.id, r)
                let n = say.photos?.count ?? 0
                let with = n == 0 ? "" : n == 1 ? " with a photo" : " with \(n) photos"
                let what: String
                switch r {
                case .success(.done) where say.replyID != nil: what = "submitted a reply\(with) for delivery"
                case .success(.codeSaid(.queued)): what = "sent a reply\(with), held until Claude's question is answered"
                case .success(.codeSaid(.waitingTurn)): what = "sent a reply\(with), held until Claude finishes this turn"
                case .success(.codeSaid(.waitingDraft)): what = "sent a reply\(with), held while words wait in Claude's prompt at the Mac"
                case .success(.codeSaid(.waitingTyping)): what = "sent a reply\(with), held while someone types at the Mac"
                default: what = "sent a reply\(with)"
                }
                self?.logCode(.reply, account: say.session.account, session: say.session.sessionID,
                              digest: CodeHistory.digest(say.text), what: what, r)
            }
        case .codeCancelReply(let ref, let id):
            let cancelled = core.code.cancelReply(ref, owner: phone.id, id: id)
            reply(env.id, cancelled ? .success(.done) : .failure(CommandFailure(.busy, "Could not cancel. Check the session before sending again.")))
        case .codePhoto(let photo):
            if photo.session.isCodex {
                let core = core, owner = phone.id
                core.code.codex.save(photo, owner: owner, allowed: { core.codeSteerRefusal(phoneID: owner, codex: true) }) { [weak self] in
                    self?.reply(env.id, $0)
                }
                return
            }
            // Kept on the Mac for the reply that names it (spike S14); Steer and the lock were checked above.
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let r: Result<ReplyValue, CommandFailure> = CodePhotos.save(photo).map { .failure($0) } ?? .success(.done)
                self?.reply(env.id, r)
                if case .failure = r {
                    self?.logCode(.reply, account: photo.session.account, session: photo.session.sessionID, what: "sent a photo", r)
                }
            }
        case .codeInterrupt(let ref):
            let core = core, phoneID = phone.id
            core.code.interrupt(ref, allowed: { core.codeSteerRefusal(phoneID: phoneID) }) { [weak self] r in
                self?.reply(env.id, r)
                self?.logCode(.interrupt, account: ref.account, session: ref.sessionID, what: "interrupted the turn", r)
            }
        case .codeStop(let ref):
            core.code.stop(ref) { [weak self] r in
                self?.reply(env.id, r)
                self?.logCode(.stop, account: ref.account, session: ref.sessionID, what: "stopped the session", r)
            }
        case .codeRemove(let ref):
            core.code.removeSession(ref) { [weak self] r in
                self?.reply(env.id, r)
                self?.logCode(.stop, account: ref.account, session: ref.sessionID, what: "removed the session from the list", r)
            }
        case .codeNew(let n):
            core.code.start(n) { [weak self] r in
                self?.reply(env.id, r)
                var session: String?
                var mode = ""
                if case .success(.codeStarted(let st)) = r {
                    session = st.session.sessionID
                    mode = st.permissionMode.map { " (\($0))" } ?? ""
                }
                self?.logCode(.start, account: n.account, session: session, digest: CodeHistory.digest(n.prompt),
                              what: "started a session in \((n.folder as NSString).lastPathComponent)\(mode)", r)
            }
        case .codeResume(let ref):
            core.code.resume(ref) { [weak self] r in
                self?.reply(env.id, r)
                self?.logCode(.resume, account: ref.account, session: ref.sessionID, what: "resumed the session", r)
            }
        case .codeFolders(let account):
            let service = core.code
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in self?.reply(env.id, service.folders(account)) }
        case .codeHistory(let account, let query):
            let service = core.code
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in self?.reply(env.id, service.history(account, query: query)) }
        // Lane rest: Bring here, the command list, the quick controls (CODE-SAY-3, 4, CODE-CMD-1 to 6).
        case .codeBringHere(let ref):
            let core = core, phoneID = phone.id
            core.code.bringHere(ref, allowed: { core.codeSteerRefusal(phoneID: phoneID) }) { [weak self] r in
                self?.reply(env.id, r)
                self?.logCode(.bring, account: ref.account, session: ref.sessionID, what: "brought the session here", r)
            }
        case .codeCommands(let ref):
            let service = core.code
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in self?.reply(env.id, service.commands(ref)) }
        case .codeControl(let c):
            let core = core, phoneID = phone.id
            core.code.control(c, allowed: { core.codeSteerRefusal(phoneID: phoneID) }) { [weak self] r in
                self?.reply(env.id, r)
                var what: [String] = []
                if let m = c.model { what.append("model \(m)") }
                if let e = c.effort { what.append("effort \(e)") }
                if let m = c.mode { what.append("mode \(m)") }
                self?.logCode(.control, account: c.session.account, session: c.session.sessionID,
                              what: "switched \(what.joined(separator: ", ")) for the session", r)
            }
        case .codeWatchSession(let ref, let on):
            core.code.watchSession(ref, on)
            reply(env.id, .success(.done))
        // Lane tty (CODE-TTY-9, 14): Type at the Mac selects that session's window, tab and pane; Cancel ends a
        // reply that waits for the owner's draft or typing.
        case .codeITerm(let a):
            if a.kind == .cancelReply {
                let cancelled = core.code.cancelReply(a.session, owner: phone.id, id: nil)
                reply(env.id, cancelled ? .success(.done) : .failure(CommandFailure(.busy, "Could not cancel. Check the session before sending again.")))
                return
            }
            core.code.iTerm(a) { [weak self] r in
                self?.reply(env.id, r)
                if a.kind == .select {
                    self?.logCode(.bring, account: a.session.account, session: a.session.sessionID, what: "brought the iTerm window forward", r)
                }
            }
        // Lane push: where this phone wants alerts through Apple (CODE-NOTE-2). The token and key are not secret;
        // the key only lets this Mac seal to the phone.
        case .codePushRegister(let r):
            guard (8...200).contains(r.token.count), r.publicKey.count == 32, r.topic == "com.hatim.ferry" else {
                reply(env.id, .failure(CommandFailure(.failed, "That push registration is not valid.")))
                return
            }
            let entry = PhonePush(token: r.token, publicKey: r.publicKey, sandbox: r.sandbox, topic: r.topic, registeredAt: Date())
            let before = core.trust.all.first { $0.id == phone.id }?.push
            core.trust.update(id: phone.id) { $0.push = entry }
            if before?.token != entry.token || before?.publicKey != entry.publicKey {
                HostLog.write("push registered phone=\(phone.name) \(r.sandbox ? "sandbox" : "production")")
            }
            reply(env.id, .success(.done))
        // Lane push, step 3: the phone's Live Activity token, or its end (CODE-PROG-12).
        case .codeActivityRegister(let r):
            guard r.token.map({ (8...200).contains($0.count) }) ?? true, r.topic == "com.hatim.ferry", r.activityID.count <= 100 else {
                reply(env.id, .failure(CommandFailure(.failed, "That activity registration is not valid.")))
                return
            }
            if let token = r.token {
                let before = core.trust.all.first { $0.id == phone.id }?.activity
                let entry = PhoneActivity(token: token, activityID: r.activityID, sandbox: r.sandbox, topic: r.topic, registeredAt: Date())
                core.trust.update(id: phone.id) { $0.activity = entry }
                HostLog.write("push activity registered phone=\(phone.name) \(r.sandbox ? "sandbox" : "production")")
                // One activity per phone: the one this replaces is ended, never left showing old counts.
                if let before, before.activityID != r.activityID {
                    core.push.endReplaced(before, phone: phone)
                    HostLog.write("push activity replaced phone=\(phone.name)")
                }
            } else {
                core.trust.update(id: phone.id) { p in if p.activity?.activityID == r.activityID { p.activity = nil } }
                HostLog.write("push activity ended phone=\(phone.name)")
            }
            core.code.republish()
            reply(env.id, .success(.done))
        // C3: the terminal (PRD-code 6.7). One per phone; a new open ends the old one.
        case .codeTermOpen(let o):
            openTerminal(o, requestID: env.id)
        case .codeTermResize(let id, let size):
            guard let t = terminal, t.id == id else {
                reply(env.id, .failure(CommandFailure(.notFound, "That terminal is closed.")))
                return
            }
            t.resize(size)
            reply(env.id, .success(.done))
        case .codeTermClose(let id):
            if let t = terminal, t.id == id { closeTerminal(nil) }
            reply(env.id, .success(.done))
        // Lane new-session (CODE-ASK-7): a start or resume in a terminal, so Claude Code can ask and he answers here.
        case .codeStartIn(let s):
            startIn(s, requestID: env.id)
        default:
            let closeAfter = oneShot
            core.commands.run(env, for: self) { [weak self] result in
                guard let self else { return }
                self.reply(env.id, result)
                // A one-shot gets one command, then the connection ends (PRD INT-1).
                if closeAfter { self.queue.asyncAfter(deadline: .now() + 0.5) { self.end(.silent) } }
            }
        }
    }

    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
        queue.async { [self] in
            // Reads may finish after the Mac locked or the grant changed.
            var result = result
            switch result {
            case .success(.code(let base)):
                result = .success(.code(phoneSnapshot(base)))
            case .success(.codeConversation(let page)):
                if !(page.session.isCodex ? mayReceiveCodex : mayReceiveClaude) {
                    result = .failure(CommandFailure(.notPermitted, "Code access changed on the Mac."))
                }
            default: break
            }
            if inFlightIDs.remove(id) != nil {
                completed[id] = result
                if completed.count > 256, let oldest = completed.keys.min() { completed[oldest] = nil }
            }
            // A reply over the frame limit would make the phone drop the channel; say so instead.
            let encoded = (try? WireJSON.encode(Reply(id: id, result: result))) ?? Data()
            if encoded.count > FrameType.reply.maxPayload {
                channel.send(.reply, json: Reply(id: id, result: .failure(CommandFailure(.failed, "That is too large to send to the phone."))))
            } else {
                channel.send(Frame(.reply, encoded))
            }
        }
    }

    // MARK: Events and state

    func send(event: HostEvent) {
        queue.async { [self] in
            // Nothing goes out before the welcome; a deferred one sends the current state itself.
            guard helloReceived, !ended, !welcomeDeferred else { return }
            channel.send(.event, json: event)
        }
    }

    // MARK: Claude Code (PRD-code)

    /// Granted, and the Mac unlocked or the locked-Mac switch on (CODE-SET-5, 6). Call on `queue`.
    private var mayReceiveCode: Bool { mayReceiveClaude || mayReceiveCodex }
    private var mayReceiveCodex: Bool {
        supportsCodex && !isLockedState && !core.isLocked && permissions.contains(.codexRead)
    }

    private func updateCodeWatches() {
        let owner = ObjectIdentifier(self)
        core.code.setWatching(owner, watchingCode && mayReceiveClaude)
        core.code.watchCodex(owner, watchingCode && mayReceiveCodex)
    }

    private func phoneSnapshot(_ base: CodeSnapshot) -> CodeSnapshot {
        var result = base.forPhone(claude: mayReceiveClaude, codex: mayReceiveCodex && watchingCode ? core.code.codex.rows : nil)
        if mayReceiveClaude, !isLockedState, !core.isLocked, permissions.contains(.codeSteer) {
            result.replies = core.code.replies(for: phone.id)
        }
        return result
    }

    private var mayReceiveClaude: Bool {
        !oneShot && permissions.contains(.codeAnswer) && (!isLockedState || permissions.contains(.codeWhileLocked))
    }

    /// While the Mac is locked only reading and answering pass, and only with "Also while the Mac is locked"
    /// (CODE-SET-6). An answer goes on to the service, which checks Steer against the ask itself (C1).
    private func codePassesLock(_ c: Command) -> Bool {
        guard c.isCode, permissions.contains(.codeWhileLocked) else { return false }
        if case .codeAnswer = c { return true }
        return c.codeLockable
    }

    /// Every Claude Code action this phone takes lands in the Mac's history, refused ones too (CODE-HOST-4).
    private func logCode(_ kind: CodeHistory.Kind, account: String, session: String?, tool: String? = nil, digest: String? = nil,
                         what: String, _ result: Result<ReplyValue, CommandFailure>) {
        let d = core.code.describe(account: account, session: session)
        var note: String?
        if case .failure(let f) = result { note = f.message }
        core.codeHistory.add(CodeHistory.Entry(id: UUID(), at: Date(), phoneID: phone.id, phoneName: phone.name, kind: kind,
                                               account: d.account, sessionID: session, title: d.title, tool: tool, digest: digest,
                                               decision: what, ok: note == nil, note: note))
    }

    /// A Claude Code action refused before it reached the service (policy or lock) still lands in History.
    private func logRefusedCode(_ c: Command, _ f: CommandFailure) {
        switch c {
        case .codeAnswer(let a):
            let ask = core.code.heldAsk(a.askID)
            logCode(.answer, account: ask?.account ?? "", session: ask?.sessionID, tool: ask?.tool, digest: String(a.digest.prefix(12)),
                    what: ask.map { CodeAsks.phrase(a.decision, ask: $0, target: false) } ?? "answered", .failure(f))
        case .codeSay(let x): logCode(.reply, account: x.session.account, session: x.session.sessionID, digest: CodeHistory.digest(x.text), what: "sent a reply", .failure(f))
        case .codePhoto(let p): logCode(.reply, account: p.session.account, session: p.session.sessionID, what: "sent a photo", .failure(f))
        case .codeInterrupt(let r): logCode(.interrupt, account: r.account, session: r.sessionID, what: "interrupted the turn", .failure(f))
        case .codeStop(let r): logCode(.stop, account: r.account, session: r.sessionID, what: "stopped the session", .failure(f))
        case .codeRemove(let r): logCode(.stop, account: r.account, session: r.sessionID, what: "removed the session from the list", .failure(f))
        case .codeNew(let n): logCode(.start, account: n.account, session: nil, digest: CodeHistory.digest(n.prompt),
                                      what: "started a session in \((n.folder as NSString).lastPathComponent)", .failure(f))
        case .codeResume(let r): logCode(.resume, account: r.account, session: r.sessionID, what: "resumed the session", .failure(f))
        case .codeStartIn(let s):
            if let n = s.new {
                logCode(.start, account: n.account, session: nil, digest: CodeHistory.digest(n.prompt),
                        what: "started a session in \((n.folder as NSString).lastPathComponent)", .failure(f))
            } else if let r = s.resume {
                logCode(.resume, account: r.account, session: r.sessionID, what: "resumed the session", .failure(f))
            }
        case .codeTermOpen(let o): logCode(.terminal, account: o.session.account, session: o.session.sessionID, what: "opened the terminal", .failure(f))
        case .codeBringHere(let r): logCode(.bring, account: r.account, session: r.sessionID, what: "brought the session here", .failure(f))
        case .codeControl(let c): logCode(.control, account: c.session.account, session: c.session.sessionID, what: "switched the session's settings", .failure(f))
        default: break
        }
    }

    // MARK: The terminal (PRD-code CODE-TERM-1 to 3)

    /// Terminal is on for this phone (with Steer and Answer) and the Mac is unlocked. Call on `queue`.
    private var mayUseTerminal: Bool {
        !oneShot && !isLockedState && permissions.normalizedForCode.contains(.codeTerminal)
    }

    /// Call on `queue`.
    private func openTerminal(_ o: CodeTermOpen, requestID: UInt32) {
        closeTerminal(nil)
        terminalSerial &+= 1
        let id = terminalSerial
        HostLog.write("session term open phone=\(phone.name) id=\(id) size=\(o.size.cols)x\(o.size.rows)")
        core.code.openTerminal(o, id: id, output: { [weak self] data in
            self?.sendTerminal(.output(id: id, data: data))
        }, ended: { [weak self] reason in
            guard let self else { return }
            self.queue.async {
                guard self.terminal?.id == id else { return }
                self.terminal = nil
                self.sendTerminalNow(.ended(id: id, reason: reason))
            }
        }, done: { [weak self] result in
            guard let self else {
                if case .success(let t) = result { t.close() }
                return
            }
            self.queue.async {
                switch result {
                case .success(let t):
                    // Superseded by a newer open, ended, locked or revoked while attach started: let it go at once.
                    guard !self.ended, self.terminalSerial == id, self.mayUseTerminal else {
                        t.close()
                        self.reply(requestID, .failure(CommandFailure(.cancelled, "The terminal was closed before it opened.")))
                        return
                    }
                    self.terminal = t
                    // The person at the Mac sees what the phone did (CODE-HOST-3).
                    self.core.codeAnswered(phoneName: self.phone.name, text: "opened a session's terminal")
                    self.logCode(.terminal, account: o.session.account, session: o.session.sessionID, what: "opened the terminal", .success(.done))
                    self.reply(requestID, .success(.codeTermOpened(CodeTermOpened(id: id, backgroundID: t.backgroundID, size: t.size))))
                case .failure(let f):
                    self.reply(requestID, .failure(f))
                    self.logCode(.terminal, account: o.session.account, session: o.session.sessionID, what: "opened the terminal", .failure(f))
                }
            }
        })
    }

    /// Lets go of this phone's terminal: attach hangs up, the session keeps running. With a reason, the phone is told.
    /// A start's terminal (lane new-session) hangs up its `claude --bg`, so nothing starts; the phone hears that instead.
    /// Call on `queue`.
    private func closeTerminal(_ reason: String?) {
        guard let t = terminal else { return }
        terminal = nil
        t.close()
        if t.ref == nil {
            startsAsked.remove(t.id)
            earlyStartDone[t.id] = nil
            HostLog.write("code start-in term \(t.id) closed before an answer: nothing started")
        }
        if let reason, helloReceived, !ended {
            sendTerminalNow(.ended(id: t.id, reason: t.ref == nil ? ClaudeStart.nothingStarted : reason))
        }
    }

    /// A start or resume in a terminal (lane new-session, CODE-ASK-7, spike S17). Trusted: it starts as before and the
    /// reply is `codeStarted`. When Claude Code asks (its trust dialog), the terminal becomes this phone's and the
    /// reply is `codeStartAsks`; his keys answer it, never Ferry's; how it ends follows as `codeStartDone`.
    /// Call on `queue`.
    private func startIn(_ s: CodeStartIn, requestID: UInt32) {
        guard mayUseTerminal else {
            let f = CommandFailure(.notPermitted, "Answering Claude Code on the phone needs Terminal for this phone. Turn it on at the Mac, in Ferry Host's settings under Phones.")
            reply(requestID, .failure(f))
            logRefusedCode(.codeStartIn(s), f)
            return
        }
        closeTerminal(nil)
        terminalSerial &+= 1
        let id = terminalSerial
        HostLog.write("session start-in phone=\(phone.name) id=\(id) size=\(s.size.cols)x\(s.size.rows)")
        core.code.startIn(s, id: id, done: { [weak self] result in
            guard let self else {
                if case .success(.asks(let t, _, _, _)) = result { t.close() }
                return
            }
            self.queue.async {
                switch result {
                case .failure(let f):
                    self.reply(requestID, .failure(f))
                    self.logStartIn(s, .failure(f))
                case .success(.started(let st)):
                    self.reply(requestID, .success(.codeStarted(st)))
                    self.logStartIn(s, .success(.codeStarted(st)))
                case .success(.asks(let t, let q, let watch, let l)):
                    // Superseded by another terminal, ended, locked or revoked while it started: hang it up at once.
                    guard !self.ended, self.terminalSerial == id, self.mayUseTerminal else {
                        t.close()
                        self.reply(requestID, .failure(CommandFailure(.cancelled, "The start was cancelled before Claude Code's question reached the phone. Nothing was started.")))
                        return
                    }
                    self.terminal = t
                    self.startsAsked.insert(id)
                    self.reply(requestID, .success(.codeStartAsks(CodeStartAsks(terminal: CodeTermOpened(id: id, backgroundID: "", size: t.size),
                                                                                question: q, account: l.account.id, folder: l.folder))))
                    // What Claude Code drew so far, then everything after it, in order, after the reply.
                    watch.forward { [weak self] d in self?.sendTerminal(.output(id: id, data: d)) }
                    self.core.codeAnswered(phoneName: self.phone.name, text: "shows Claude Code's question about \((l.folder as NSString).lastPathComponent)")
                    if let early = self.earlyStartDone.removeValue(forKey: id) { self.startDone(early, s) }
                }
            }
        }, finished: { [weak self] d in
            guard let self else { return }
            self.queue.async {
                guard self.startsAsked.contains(id) else {
                    self.earlyStartDone[id] = d
                    return
                }
                self.startDone(d, s)
            }
        })
    }

    /// The Mac's Code history line for a start in a terminal. Call on `queue`.
    private func logStartIn(_ s: CodeStartIn, _ r: Result<ReplyValue, CommandFailure>) {
        if let n = s.new {
            var mode = ""
            var session: String?
            if case .success(.codeStarted(let st)) = r {
                mode = st.permissionMode.map { " (\($0))" } ?? ""
                session = st.session.sessionID
            }
            logCode(.start, account: n.account, session: session, digest: CodeHistory.digest(n.prompt),
                    what: "started a session in \((n.folder as NSString).lastPathComponent)\(mode)", r)
        } else if let ref = s.resume {
            logCode(.resume, account: ref.account, session: ref.sessionID, what: "resumed the session", r)
        }
    }

    /// The start that asked ended by itself: the phone hears how, then its terminal ends. Call on `queue`.
    private func startDone(_ d: CodeStartDone, _ s: CodeStartIn) {
        startsAsked.remove(d.terminalID)
        if let st = d.started {
            logStartIn(s, .success(.codeStarted(st)))
        } else {
            logStartIn(s, .failure(CommandFailure(.cancelled, d.message ?? ClaudeStart.nothingStarted)))
        }
        guard helloReceived, !ended else { return }
        channel.send(.event, json: HostEvent.codeStartDone(d))
        if terminal?.id == d.terminalID {
            terminal = nil
            sendTerminalNow(.ended(id: d.terminalID, reason: d.started == nil ? (d.message ?? ClaudeStart.nothingStarted) : "Claude Code started the session."))
        }
    }

    /// Output goes out in order, only to the terminal that is open or opening (attach can write before the reply that
    /// names its id; the phone holds such output until then); it never waits on the phone.
    private func sendTerminal(_ m: TerminalMessage) {
        queue.async { [self] in
            guard terminal?.id == m.id || (terminal == nil && terminalSerial == m.id) else { return }
            sendTerminalNow(m)
        }
    }

    private func sendTerminalNow(_ m: TerminalMessage) {
        guard helloReceived, !ended, !welcomeDeferred else { return }
        channel.send(Frame(.terminal, m.encoded()))
    }

    /// New entries of the session this phone follows (CODE-READ-2), only while it may see Claude Code.
    func sendCodeEntries(_ delta: CodeEntriesDelta) {
        queue.async { [self] in
            guard helloReceived, !ended, !welcomeDeferred, mayReceiveCode else { return }
            guard delta.session.isCodex ? (mayReceiveCodex && watchingCode) : mayReceiveClaude else { return }
            channel.send(.event, json: HostEvent.codeEntries(delta))
        }
    }

    func sendCode(_ snap: CodeSnapshot) {
        queue.async { [self] in
            guard helloReceived, !ended, !welcomeDeferred, mayReceiveCode else { return }
            sendCodeNow(snap)
        }
    }

    /// Call on `queue`. A snapshot over the frame limit is cut to what fits, and says so.
    private func sendCodeNow(_ base: CodeSnapshot) {
        let snap = phoneSnapshot(base)
        let encoded = (try? WireJSON.encode(HostEvent.code(snap))) ?? Data()
        if encoded.count <= FrameType.event.maxPayload {
            channel.send(Frame(.event, encoded))
            return
        }
        var small = snap
        small.asks = small.asks.map { ask in
            var a = ask
            if var input = a.input {
                input.lines = nil
                input.text = String(input.text.prefix(4000))
                input.truncated = true
                a.input = input
            }
            a.plan = a.plan.map { String($0.prefix(20_000)) }
            return a
        }
        small.sessions = Array(small.sessions.prefix(60))
        channel.send(.event, json: HostEvent.code(small))
    }

    func setActive(_ value: Bool, controlledBy: String?) {
        queue.async { [self] in
            guard !ended else { return }
            // The core may have chosen another session since it queued this; commit only if this one still holds control
            // (Codex verification). Session queues may sync onto the core's queue, never the other way.
            if value, !core.isActive(self) { return }
            active = value
            if !value { releaseAll() }
            if welcomeDeferred {
                welcomeDeferred = false
                sendWelcome(controlledBy: controlledBy)
            } else {
                channel.send(.event, json: HostEvent.controlledBy(controlledBy))
            }
        }
    }

    /// The video channel arrived with a valid token: start capturing (PRD SCR-1).
    func attachVideo(_ ch: SecureChannel) {
        queue.async { [self] in
            guard !ended, !isLockedState, let request = pendingScreen, permissions.contains(.screen) else { ch.close(); return }
            video?.close()
            video = ch
            let streamer = ScreenStreamer(request: request, send: { frame in
                ch.send(Frame(.videoFrame, frame.encoded()))
            }, onError: { [weak self] message in
                self?.send(event: .screenError(message))
            }, onEnded: { [weak self] in
                guard let self else { return }
                // Stops capture and closes the video channel, unless a newer screen already replaced this one.
                self.queue.async { if self.video === ch { self.stopScreen() } }
            })
            screen = streamer
            ch.attach(frames: { [weak streamer] frame in
                if frame.type == .videoAck, let ack = try? VideoAck(decoding: frame.payload) { streamer?.ack(ack.number) }
            }, closed: { [weak self] _ in
                guard let self else { return }
                self.queue.async { if self.video === ch { self.stopScreen() } }
            })
            core.reportActivity(self, screen: true)
            streamer.start()
        }
    }

    /// The bulk channel arrived with a valid token: receive files into Downloads (PRD FILE-1).
    func attachBulk(_ ch: SecureChannel) {
        queue.async { [self] in
            guard !ended, !isLockedState, permissions.contains(.files) else { ch.close(); return }
            closeBulk()
            bulk = ch
            let receiver = FileReceiver(phoneName: phone.name) { [weak ch] message in ch?.send(Frame(.bulk, message.encoded())) }
            self.receiver.withLock { $0 = receiver }
            ch.attach(frames: { [weak ch] frame in
                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
                if !receiver.handle(m) { ch?.close() }
            }, closed: { _ in receiver.abandon() })
            // Offers start only after this, so nothing the phone sends can arrive before the receiver exists.
            ch.send(Frame(.bulk, BulkMessage.ready.encoded()))
        }
    }

    /// Stops file transfer at once: nothing queued is saved after this (lock, revoke, Files turned off).
    private func closeBulk() {
        receiver.withLock { $0?.abandon(); $0 = nil }
        bulk?.close()
        bulk = nil
    }

    private func stopScreen() {
        screen?.stop()
        screen = nil
        video?.close()
        video = nil
        core.dropTokens(for: self)
    }

    func displaysChanged() {
        queue.async { [self] in
            screen?.displaysChanged()
        }
    }

    func locked() {
        receiver.withLock { $0?.abandon() }
        queue.async { [self] in
            isLockedState = true
            updateCodeWatches()
            closeTerminal("The Mac locked, so the terminal closed. The session keeps running.")
            stopScreen()
            closeBulk()
            releaseAll()
            // A deferred welcome reports the lock itself.
            if !welcomeDeferred { channel.send(.event, json: HostEvent.locked(true)) }
        }
    }

    func updatePermissions(_ p: Permissions) {
        queue.async { [self] in
            permissions = p
            updateCodeWatches()
            if !mayReceiveClaude { _ = core.code.follow(nil, for: ObjectIdentifier(self)) { _ in } }
            if !mayUseTerminal { closeTerminal("Terminal was turned off for this phone at the Mac. The session keeps running.") }
            if !p.contains(.input) { releaseAll() }
            if !p.contains(.screen) { stopScreen() }
            if !p.contains(.files) { closeBulk() }
            if !p.contains(.sleep) { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
            if !welcomeDeferred { channel.send(.event, json: HostEvent.permissions(p)) }
            sendRelay()
            // Claude Code turned off: the phone's list and cards go at once (CODE-SET-5); turned on: they arrive.
            if helloReceived, !welcomeDeferred, !oneShot {
                if mayReceiveCode { sendCodeNow(core.code.snapshot()) }
                else {
                    core.code.sessionEnded(ObjectIdentifier(self))
                    channel.send(.event, json: HostEvent.code(CodeSnapshot(
                        status: CodeStatus(hooks: .notConnected, message: "Claude Code is off for this phone. Turn it on in Ferry Host's settings."), at: Date())))
                }
            }
        }
    }

    // MARK: Relay (CONN-28, CONN-30)

    /// This session came through the relay.
    var away: Bool { address == "relay" }

    /// The relay was switched on or off, or moved: tell the phone, and end a session from away that may no longer be.
    func relayChanged() {
        queue.async { [self] in sendRelay() }
    }

    /// Call on `queue`.
    private func sendRelay() {
        guard helloReceived, !ended, !oneShot else { return }
        if !welcomeDeferred { channel.send(.event, json: HostEvent.relay(core.relayRoute(for: permissions))) }
        if away, !permissions.contains(.away) || !RelayClient.enabled {
            HostLog.write("session from=relay phone=\(phone.name) ended: away no longer allowed")
            let why = permissions.contains(.away) ? "Reaching this Mac from away was turned off at the Mac." : "Allow from away was turned off for this phone at the Mac."
            end(.goodbye(Goodbye(.revoked, why)))
        }
    }

    private func tick() {
        guard helloReceived, !ended else { return }
        if watch.isSilent(at: now) { releaseAll() }
        // A session that never got its turn (its activation was overtaken) does not linger.
        if welcomeDeferred, now - deferredAt > 3 {
            endReason = "never-activated"
            end(.silent)
            return
        }
        // One-shots keep their own 75 s limit: a Shortcut may run a long time with nothing on the wire.
        if !oneShot, now - lastFrame > ControlSession.silenceLimit {
            endReason = "silent"
            end(.silent)
            return
        }
        if !timings.isEmpty, Int(now * 10) % 10 == 0 {
            channel.send(.event, json: HostEvent.inputTimings(timings))
            timings = []
        }
    }

    /// Ends the session. `afterRelease` runs on the injector's queue once this session's held input is released,
    /// even if the session had already ended.
    func end(_ how: Ending, superseded: Bool = false, afterRelease: (@Sendable () -> Void)? = nil) {
        receiver.withLock { $0?.abandon() }
        queue.async { [self] in
            guard !ended else {
                if let afterRelease { core.injector.queue.async(execute: afterRelease) }
                return
            }
            if superseded { self.superseded = true }
            self.afterRelease = afterRelease
            if endReason == nil {
                if case .goodbye(let g) = how { endReason = "sent-goodbye-\(g.reason)" } else { endReason = "ended" }
            }
            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
            else { channel.close() }
            closed()
        }
    }

    private func closed() {
        guard !ended else { return }
        ended = true
        let after = ProcessInfo.processInfo.systemUptime - startedAt
        if helloReceived {
            HostLog.write(String(format: "session end phone=%@ reason=%@ after=%.1fs", phone.name, endReason ?? "link-closed", after))
        } else {
            HostLog.write(String(format: "candidate closed phone=%@ after=%.1fs", phone.name, after))
        }
        timer?.cancel()
        closeTerminal(nil)
        stopScreen()
        closeBulk()
        // A candidate that never sent hello changes nothing (CONN-22); a superseded session hands its keep-awake
        // and its history row to the newer one (CONN-23).
        if helloReceived, !oneShot, !superseded { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
        releaseAll()
        if let afterRelease {
            core.injector.queue.async(execute: afterRelease)
            self.afterRelease = nil
        }
        core.code.sessionEnded(ObjectIdentifier(self))
        // The core ends the history row, unless a successor took it on (CONN-23).
        core.unregister(self)
    }
}
