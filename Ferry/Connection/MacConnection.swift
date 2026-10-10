import Foundation
import Network
import UIKit
import FerryKit

/// One control session with a paired Mac (PRD 6.2), with automatic reconnect.
@MainActor @Observable
final class MacConnection {
    enum State: Equatable {
        case connecting
        case connected
        case locked
        case asleep
        case lost(String)
        /// Ended on purpose: by Stop at the Mac, revocation, or a version mismatch. No automatic reconnect.
        case stopped(String)
    }

    let mac: PairedMac
    private(set) var state: State = .connecting
    private(set) var welcome: Welcome?
    private(set) var quality: LinkQuality = .good
    private(set) var rttMs: Double?
    private(set) var inputLatencyMs: (p50: Double, p95: Double)?
    private(set) var permissions: Permissions
    private(set) var paused = false
    private(set) var controlledBy: String?
    private(set) var frontApp: (bundleID: String, name: String)?
    private(set) var focus: FocusedField?
    private(set) var volume: VolumeState?
    private(set) var nowPlaying: NowPlaying?
    private(set) var typingEpoch: UInt32 = 0
    /// Bumped whenever the Mac ends a typing epoch or local input happens, for the keyboard to reset.
    private(set) var epochResets = 0
    /// When the person at the Mac last used its own keyboard or mouse.
    private(set) var lastLocalInput = Date.distantPast

    private var channel: SecureChannel?
    /// Where the control channel reached the Mac; the video channel goes to the same place.
    private(set) var endpoint: NWEndpoint?
    /// Mac clock minus phone clock, in nanoseconds.
    var clockOffset: Int64? { clock.offset }
    private(set) var screenError: String?
    private var seq: UInt32 = 0
    private var commandID: UInt32 = 0
    private var pending: [UInt32: CheckedContinuation<ReplyValue, Error>] = [:]
    private var clock = ClockSync()
    private var pingID: UInt32 = 0
    private var timers: [Timer] = []
    private var attempt = 0
    private var latencySamples: [Double] = []
    private var wantConnected = false
    private var generation = 0

    /// Keys and buttons this phone holds right now; the heartbeat carries them (PRD CONN-4).
    private(set) var heldKeys: Set<UInt16> = []
    private(set) var heldButtons: Set<MouseButton> = []

    init(mac: PairedMac) {
        self.mac = mac
        self.permissions = mac.permissions
    }

    // MARK: Lifecycle

    func connect() {
        wantConnected = true
        if case .stopped = state { return }
        guard channel == nil else { return }
        open()
    }

    /// Connect again after Stop at the Mac; only on the person's request.
    func reconnectNow() {
        state = .connecting
        attempt = 0
        wantConnected = true
        open()
    }

    func disconnect(reason: String = "") {
        wantConnected = false
        teardown(sendGoodbye: true)
    }

    private func open() {
        generation += 1
        let gen = generation
        state = .connecting
        let endpoint: NWEndpoint
        if let e = AppModel.shared.discovery.endpoint(for: mac) {
            endpoint = e
        } else if let addr = mac.addresses.isEmpty ? nil : mac.addresses[attempt % mac.addresses.count],
                  let port = NWEndpoint.Port(rawValue: mac.port) {
            endpoint = .hostPort(host: NWEndpoint.Host(addr), port: port)
        } else {
            state = .lost(String(localized: "No address for this Mac."))
            scheduleReconnect()
            return
        }
        self.endpoint = endpoint
        let link = TCPLink(endpoint: endpoint)
        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
                                          localStatic: AppModel.shared.identity, label: "ferry.phone.control") else { return }
        channel = ch
        ch.start(.init(ready: { [weak self] _ in
            Self.onMain(self) { conn in
                guard conn.generation == gen, conn.channel === ch else { return }
                conn.sendHello()
            }
        }))
        // attach() owns the close handler, so it is the one that reports drops.
        ch.attach(
            frames: { [weak self] frame in Self.onMain(self) { conn in if conn.generation == gen, conn.channel === ch { conn.handle(frame) } } },
            closed: { [weak self] error in
                Self.onMain(self) { conn in
                    guard conn.generation == gen, conn.channel === ch else { return }
                    conn.closed(error)
                }
            }
        )
    }

    /// Runs on the main thread in order, on the connection the callback came from (never a newer one).
    private nonisolated static func onMain(_ conn: MacConnection?, _ body: @escaping @MainActor (MacConnection) -> Void) {
        nonisolated(unsafe) let c = conn
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let c { body(c) }
            }
        }
    }

    private func sendHello() {
        let hello = Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name, deviceModel: DeviceInfo.model)
        channel?.send(.hello, json: hello)
    }

    private func teardown(sendGoodbye: Bool) {
        timers.forEach { $0.invalidate() }
        timers = []
        if sendGoodbye, let ch = channel {
            ch.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: monotonicNanos(), event: .heartbeat(heldKeys: [], heldButtons: [])).encoded()))
            ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
        } else {
            channel?.close()
        }
        channel = nil
        heldKeys = []
        heldButtons = []
        for (_, c) in pending { c.resume(throwing: CommandFailure(.failed, "The connection closed.")) }
        pending = [:]
    }

    private func closed(_ error: Error?) {
        let wasConnected = state == .connected
        teardown(sendGoodbye: false)
        if case .stopped = state { return }
        if state != .asleep, state != .locked {
            state = .lost(wasConnected ? "Lost the Mac. Trying again." : "Cannot reach the Mac. Trying again.")
        }
        scheduleReconnect()
    }

    private func scheduleReconnect() {
        guard wantConnected, UIApplication.shared.applicationState != .background else { return }
        let delays: [Double] = [0.2, 0.5, 1, 2, 3]
        let d = delays[min(attempt, delays.count - 1)]
        attempt += 1
        let gen = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + d) { [weak self] in
            MainActor.assumeIsolated {
                guard let c = self, AppModel.shared.connection === c, c.generation == gen, c.channel == nil, c.wantConnected else { return }
                if case .stopped = c.state { return }
                c.open()
            }
        }
    }

    // MARK: Frames

    private func handle(_ frame: Frame) {
        switch frame.type {
        case .welcome:
            guard let w = try? WireJSON.decode(Welcome.self, from: frame.payload) else { return }
            welcome = w
            permissions = w.permissions
            paused = w.paused
            state = w.locked ? .locked : .connected
            attempt = 0
            startTimers()
            AppModel.shared.macConnected(self, welcome: w)
        case .event:
            guard let e = try? WireJSON.decode(HostEvent.self, from: frame.payload) else { return }
            apply(e)
        case .reply:
            guard let r = try? WireJSON.decode(Reply.self, from: frame.payload), let c = pending.removeValue(forKey: r.id) else { return }
            switch r.result {
            case .success(let v): c.resume(returning: v)
            case .failure(let f): c.resume(throwing: f)
            }
        case .pong:
            guard let pong = try? Pong(decoding: frame.payload) else { return }
            clock.add(pong, phoneReceived: monotonicNanos())
            rttMs = clock.latestRTT.map { Double($0) / 1e6 }
            quality = LinkQuality.from(rttP95: clock.rtt(percentile: 0.95))
        case .goodbye:
            let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
            switch g?.reason {
            case .userStopped?: state = .stopped(String(localized: "Stopped at the Mac."))
            case .revoked?: state = .stopped(String(localized: "This phone was removed on the Mac. Pair again to use it."))
            case .blocked?, .notPaired?: state = .stopped(String(localized: "The Mac does not accept this phone. Pair again at the Mac."))
            case .versionMismatch?: state = .stopped(g?.message ?? "Update Ferry or Ferry Host.")
            case .takenOver?: state = .stopped(g?.message ?? "Another phone took over.")
            case .locked?: state = .connecting
            default: break
            }
        default:
            break
        }
    }

    private func apply(_ e: HostEvent) {
        switch e {
        case let .frontApp(id, name): frontApp = (id, name)
        case .focus(let f): focus = f
        case .typingEpoch(let n):
            typingEpoch = n
            epochResets += 1
        case .volume(let v): volume = v
        case .nowPlaying(let n): nowPlaying = n
        case .locked(let l): state = l ? .locked : .connected
        case .paused(let p): paused = p
        case .goingToSleep: state = .asleep
        case .permissions(let p): permissions = p
        case .displays, .capabilities, .pairing: break
        case .localInput:
            lastLocalInput = Date()
            epochResets += 1
            heldKeys = []
            heldButtons = []
        case .controlledBy(let name): controlledBy = name
        case .screenError(let message):
            screenError = message
            AppModel.shared.notice = message
        case .inputTimings(let list):
            guard let offset = clock.offset else { return }
            for t in list {
                let ms = Double(Int64(bitPattern: t.injected) - offset - Int64(bitPattern: t.touchTime)) / 1e6
                if ms > -50, ms < 2000 { latencySamples.append(ms) }
            }
            if latencySamples.count > 600 { latencySamples.removeFirst(latencySamples.count - 600) }
            let s = latencySamples.sorted()
            if !s.isEmpty { inputLatencyMs = (s[s.count / 2], s[min(s.count - 1, Int(Double(s.count) * 0.95))]) }
        }
    }

    private func startTimers() {
        timers.forEach { $0.invalidate() }
        let hb = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.heartbeat() }
        }
        let pinger = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.ping() }
        }
        RunLoop.main.add(hb, forMode: .common)
        RunLoop.main.add(pinger, forMode: .common)
        timers = [hb, pinger]
        ping()
    }

    private func heartbeat() {
        guard state == .connected else { return }
        send(.heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons)))
    }

    private func ping() {
        pingID &+= 1
        channel?.send(Frame(.ping, Ping(id: pingID, phoneSent: monotonicNanos()).encoded()))
    }

    // MARK: Input (hot path)

    private func nextSeq() -> UInt32 {
        seq &+= 1
        return seq
    }

    /// Sends one input event; `touchTime` is the phone monotonic time of the touch that caused it.
    func send(_ event: InputEvent, touchTime: UInt64 = monotonicNanos()) {
        switch event {
        case let .key(code, down, _):
            if down { heldKeys.insert(code) } else { heldKeys.remove(code) }
        case let .button(b, down, _):
            if down { heldButtons.insert(b) } else { heldButtons.remove(b) }
        default: break
        }
        guard state == .connected, let channel else { return }
        channel.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: touchTime, event: event).encoded()))
    }

    /// Presses and releases a key with modifiers.
    func tap(_ code: UInt16, modifiers: ModifierKeys = []) {
        send(.key(code: code, down: true, modifiers: modifiers))
        send(.key(code: code, down: false, modifiers: modifiers))
    }

    /// Lets go of everything at once: the app is leaving the foreground (PRD CONN-4).
    func releaseAll() {
        for k in heldKeys { send(.key(code: k, down: false, modifiers: [])) }
        for b in heldButtons { send(.button(b, down: false, modifiers: [])) }
        heldKeys = []
        heldButtons = []
        send(.heartbeat(heldKeys: [], heldButtons: []))
    }

    // MARK: Commands

    func run(_ command: Command, timeout: TimeInterval = 15) async throws -> ReplyValue {
        guard state == .connected || (state == .locked && command.allowedWhileLocked), let channel else {
            throw CommandFailure(.failed, state == .locked ? "The Mac is locked." : "Not connected to the Mac.")
        }
        commandID &+= 1
        let id = commandID
        let gen = generation
        channel.send(.command, json: CommandEnvelope(id: id, command: command))
        return try await withCheckedThrowingContinuation { cont in
            pending[id] = cont
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
                MainActor.assumeIsolated {
                    guard let c = self, c.generation == gen, let p = c.pending.removeValue(forKey: id) else { return }
                    p.resume(throwing: CommandFailure(.timedOut, "The Mac did not answer."))
                }
            }
        }
    }

    /// Fire and forget, for buttons; failures surface as a notice.
    func perform(_ command: Command) {
        Task {
            do { _ = try await run(command) } catch let f as CommandFailure {
                AppModel.shared.notice = f.message
            } catch {
                AppModel.shared.notice = error.localizedDescription
            }
        }
    }

    // MARK: Derived

    var dotState: StatusDot.State {
        switch state {
        case .connected: quality == .good ? .good : quality == .fair ? .fair : .fair
        case .connecting: .fair
        case .locked, .asleep, .stopped: .idle
        case .lost: .lost
        }
    }

    var statusWord: String? {
        switch state {
        case .connected:
            if paused { return "Paused" }
            if controlledBy != nil { return "Other phone" }
            return quality == .good ? nil : quality == .fair ? "Fair link" : "Poor link"
        case .connecting: return "Connecting"
        case .locked: return "Locked"
        case .asleep: return "Asleep"
        case .lost: return "Reconnecting"
        case .stopped: return "Stopped"
        }
    }

    var canSendInput: Bool { state == .connected && !paused && controlledBy == nil && permissions.contains(.input) }
}
