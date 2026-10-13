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
            addresses: core.addresses.withLock { $0 }, port: core.server.advertisedPort)
        channel.send(.welcome, json: welcome)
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
        if isLockedState, !env.command.allowedWhileLocked {
            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
            return
        }
        if case .takeOver = env.command {
            core.takeOver(self)
            reply(env.id, .success(.done))
            return
        }
        let perm = env.command.requiredPermission
        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
            reply(env.id, .failure(CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")))
            return
        }
        if env.command.changesState, !active {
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
            if !p.contains(.input) { releaseAll() }
            if !p.contains(.screen) { stopScreen() }
            if !p.contains(.files) { closeBulk() }
            if !p.contains(.sleep) { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
            if !welcomeDeferred { channel.send(.event, json: HostEvent.permissions(p)) }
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
        // The core ends the history row, unless a successor took it on (CONN-23).
        core.unregister(self)
    }
}
