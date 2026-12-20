import Foundation
import Network
import UIKit
import FerryKit

/// One control session with a paired Mac (PRD 6.2), with automatic reconnect.
@MainActor @Observable
final class MacConnection {
    enum State: Equatable {
        /// Not trying: the app left the foreground, or the person switched Macs (PRD CONN-26).
        case idle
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
    /// The Mac's displays now: from the welcome, then from every change the Mac reports (PRD SCR-5).
    private(set) var displays: [DisplayInfo] = []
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
    /// The relay's DIAL line while the session runs through the relay (CONN-28); Screen and files send it too.
    private(set) var relayPreamble: Data?
    var onRelay: Bool { relayPreamble != nil }
    /// A race toward a local route while the session runs through the relay (CONN-32).
    private var localRace: RouteRace?
    /// Mac clock minus phone clock, in nanoseconds.
    var clockOffset: Int64? { clock.offset }
    private(set) var screenError: String?
    private var seq: UInt32 = 0
    private var commandID: UInt32 = 0
    /// Commands waiting for their reply, and whether each changes something on the Mac (for the wording if the
    /// session ends first, PRD CONN-27).
    private var pending: [UInt32: (cont: CheckedContinuation<ReplyValue, Error>, changesState: Bool)] = [:]
    private var clock = ClockSync()
    private var timers: [Timer] = []
    private var latencySamples: [Double] = []
    private var wantConnected = false
    private var generation = 0
    /// When the current attempt started (system uptime), for connection logs.
    private var openedAt: TimeInterval = 0
    /// The one race running for this Mac, if any; events join it instead of starting another (PRD CONN-15, CONN-16).
    private var race: RouteRace?
    /// The route the current session won with, saved as the last good route once the welcome arrives.
    private var wonRoute: NWEndpoint?
    /// When the phone lost the Mac, for the retry cadence: every 1 s for a minute, then every 3 s.
    private var lostSince: TimeInterval?
    /// When the Mac said it is going to sleep: automatic retries stop 10 s later.
    private var asleepSince: TimeInterval?
    private var retryWork: DispatchWorkItem?
    private var lastKick: TimeInterval = 0
    /// Silence on the current link, from its liveness checker (PRD CONN-14).
    private var liveStage: LinkLiveness.Stage = .alive
    private var liveness: LinkLiveness?
    /// A replacement that finished its handshake while the old link was quiet; it takes over at 1.5 s of silence,
    /// when the old link fails, or at once if a better path was reported.
    private var standby: RouteRace.Win?
    /// The label says Reconnecting because the link went quiet, while the old link is still kept (CONN-14).
    private var silenceLost = false
    /// Network.framework reports a better path for the current link (CONN-16).
    private var betterPath = false
    /// Input held back while the link is quiet, sent when it speaks again or on the next session (CONN-21).
    private var heldBack: [InputHold.Held] = []
    /// Bumped on every welcome: Screen and file sending start again on a new session, with no tap (CONN-27).
    private(set) var sessionEpoch = 0
    /// Bumped whenever a session's link is let go, before any new welcome: work started on it can tell it is gone.
    private(set) var teardowns = 0
    /// A swap sent hello on the new link and waits for its welcome; input is held back meanwhile, because the Mac
    /// makes the new session active only after the old one's release (CONN-23).
    private var awaitingWelcome = false
    /// The Mac ended the session for an unlock: reconnect at once.
    private var quickReconnect = false
    /// The person turned keep-awake on from this phone; a new session after a drop asks for it again (CONN-27).
    private var keepAwakeWanted = false
    /// The current link, for its received-bytes stamp.
    private var link: TCPLink?
    /// Network.framework's latest word on whether the current link can move data (CONN-16).
    private var pathViableNow = true
    private var uptime: TimeInterval { ProcessInfo.processInfo.systemUptime }
    #if DEBUG
    private var isTestRoute: Bool { TestOverrides.endpoint != nil }
    #else
    private let isTestRoute = false
    #endif
    /// The saved Mac as it is now, with the routes learned since this connection was made.
    private var currentMac: PairedMac { AppModel.shared.mac(mac.hostID) ?? mac }

    /// Keys and buttons this phone holds right now; the heartbeat carries them (PRD CONN-4).
    private(set) var heldKeys: Set<UInt16> = []
    private(set) var heldButtons: Set<MouseButton> = []

    init(mac: PairedMac) {
        self.mac = mac
        self.permissions = mac.permissions
    }

    // MARK: Lifecycle

    func connect() {
        #if DEBUG
        if TestOverrides.oneShotOnly { return }
        #endif
        wantConnected = true
        if case .stopped = state { return }
        guard channel == nil else { return }
        if state == .idle { state = .connecting }
        startRace(reason: "connect")
    }

    /// Connect again after Stop at the Mac; only on the person's request.
    func reconnectNow() {
        state = .connecting
        lostSince = nil
        wantConnected = true
        startRace(reason: "reconnect-now")
    }

    func disconnect(reason: String = "") {
        ConnectionLog.write("disconnect gen=\(generation) reason=\(reason.isEmpty ? "-" : reason)")
        wantConnected = false
        retryWork?.cancel()
        race?.cancel()
        race = nil
        standby?.channel.close()
        standby = nil
        teardown(sendGoodbye: true)
        heldKeys = []
        heldButtons = []
        heldBack = []
        if case .stopped = state { return }
        state = .idle
    }

    /// Something suggests the Mac may be reachable now (Bonjour, the network, a touch, the app coming back): try at
    /// once. A race already running takes the news as new candidates (PRD CONN-16).
    func kick(reason: String) {
        // On the relay, the Mac seen nearby or a new network may mean a local route is back (CONN-32).
        if channel != nil, onRelay, reason == "bonjour" || reason == "network" { tryLocal(reason: reason); return }
        guard wantConnected, channel == nil, UIApplication.shared.applicationState != .background else { return }
        if case .stopped = state { return }
        if race == nil, uptime - lastKick < 0.3 { return }
        lastKick = uptime
        startRace(reason: reason)
    }

    /// A new link to where the control channel reached the Mac, through the relay when the session runs there (CONN-28).
    func openLink(serviceClass: NWParameters.ServiceClass) -> TCPLink? {
        guard let endpoint else { return nil }
        return TCPLink(endpoint: endpoint, serviceClass: serviceClass, preamble: relayPreamble)
    }

    /// Every route worth trying now: the saved ones in plan order, and the Bonjour service if the browser sees it.
    private func candidates() -> [RouteRace.Candidate] {
        RouteRace.candidates(for: currentMac, bonjour: AppModel.shared.discovery.endpoint(for: mac))
    }

    /// Connected and heard from within the suspect threshold: safe to use for a one-shot command (PRD CONN-19).
    var isLive: Bool {
        guard state == .connected, channel != nil, !awaitingWelcome, let link else { return false }
        return uptime - link.lastReceived < (liveness?.suspectAfter ?? LinkLiveness.minimumSuspect)
    }

    private func startRace(reason: String) {
        guard wantConnected, channel == nil else { return }
        if case .stopped = state { return }
        retryWork?.cancel()
        if let race {
            let added = race.add(candidates())
            if added > 0 { ConnectionLog.write("join gen=\(generation) reason=\(reason) added=\(added)") }
            return
        }
        generation += 1
        let gen = generation
        openedAt = uptime
        let list = candidates()
        guard !list.isEmpty else {
            ConnectionLog.write("open gen=\(gen) reason=\(reason) no-address")
            if state != .asleep, state != .locked { state = .lost(String(localized: "No address for this Mac.")) }
            scheduleRetry()
            return
        }
        ConnectionLog.write("open gen=\(gen) reason=\(reason) candidates=\(list.count)")
        let r = RouteRace(remoteKey: mac.publicKey, identity: AppModel.shared.identity, label: "ferry.phone.control", tag: "gen=\(gen)",
                          onWin: { [weak self] win in self?.won(win, gen: gen) },
                          onExhausted: { [weak self] in self?.raceFailed(gen: gen) },
                          onCandidateFailed: { [weak self] in
                              // A quick route failed while a slow one is still out: try it again on the next tick.
                              guard let self, self.generation == gen, self.retryWork == nil || self.retryWork!.isCancelled else { return }
                              self.scheduleRetry()
                          })
        race = r
        r.add(list)
    }

    private func won(_ win: RouteRace.Win, gen: Int) {
        guard gen == generation, wantConnected else { win.channel.close(); return }
        if case .stopped = state { win.channel.close(); return }
        // A sleeping Mac's link is quiet on purpose: no warm replacement while it sleeps (Codex verification).
        if channel != nil, state == .asleep { race = nil; win.channel.close(); return }
        race = nil
        if channel != nil {
            // A warm replacement (PRD CONN-14): keep it ready; it takes over once the old link is declared dead or can
            // no longer move data, or for a better path once nothing is held.
            standby?.channel.close()
            standby = win
            let ch = win.channel
            // Watch it while it waits: the Mac drops a channel that sends nothing for 3 s (Codex C3/C4 5).
            ch.attach(frames: { _ in }, closed: { [weak self] _ in Self.onMain(self) { conn in conn.standbyGone(ch, reason: "closed") } })
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                MainActor.assumeIsolated { self?.standbyGone(ch, reason: "expired") }
            }
            ConnectionLog.write(String(format: "standby gen=%d via=%@ after=%.0fms path=%@", gen, win.candidate.via, win.elapsed * 1000, win.path))
            if liveStage >= .dead || !pathViableNow || (betterPath && heldKeys.isEmpty && heldButtons.isEmpty) { promote() }
            return
        }
        adopt(win)
    }

    /// A standby closed or waited too long: let it go, and prepare another if it is still needed.
    private func standbyGone(_ ch: SecureChannel, reason: String) {
        guard let s = standby, s.channel === ch else { return }
        standby = nil
        ch.close()
        ConnectionLog.write("standby gen=\(generation) \(reason)")
        if channel != nil, liveStage >= .suspect || !pathViableNow || betterPath { startWarmRace(reason: "standby-\(reason)") }
    }

    /// Makes a won route the session's link: frames, close, hello, then its liveness checker and path signals.
    private func adopt(_ win: RouteRace.Win) {
        let gen = generation
        let ch = win.channel
        channel = ch
        link = win.link
        endpoint = win.route ?? win.candidate.endpoint
        relayPreamble = win.candidate.preamble
        wonRoute = win.route
        liveStage = .alive
        betterPath = false
        pathViableNow = true
        ConnectionLog.write(String(format: "secure gen=%d via=%@ after=%.0fms path=%@", gen, win.candidate.via, win.elapsed * 1000, win.path))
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
        sendHello()
        awaitingWelcome = true
        // Pings start after hello: the Mac expects hello first. They run on the checker's own queue.
        let link = win.link
        let l = LinkLiveness(lastReceived: { link.lastReceived },
                             sendPing: { [weak ch] ping in ch?.send(Frame(.ping, ping.encoded())) },
                             report: { [weak self] stage, silent in Self.onMain(self) { conn in conn.livenessChanged(stage, silent: silent, channel: ch) } })
        liveness = l
        l.start()
        link.watchPath(viable: { [weak self] v in Self.onMain(self) { conn in conn.pathViable(v, channel: ch) } },
                       better: { [weak self] b in Self.onMain(self) { conn in conn.pathBetter(b, channel: ch) } })
    }

    /// Moves the session to the standby link (PRD CONN-14, CONN-27). Held keys and buttons stay as they are; the new
    /// session's first heartbeat presses them again on the Mac.
    private func promote() {
        guard let win = standby else { return }
        standby = nil
        ConnectionLog.write("swap gen=\(generation) to=\(win.route.map { "\($0)" } ?? "\(win.candidate.endpoint)") via=\(win.candidate.via) stage=\(liveStage)")
        teardown(sendGoodbye: false)
        generation += 1
        adopt(win)
    }

    // MARK: Liveness (PRD CONN-14)

    private func livenessChanged(_ stage: LinkLiveness.Stage, silent: TimeInterval, channel ch: SecureChannel) {
        guard channel === ch else { return }
        let before = liveStage
        liveStage = stage
        ConnectionLog.write(String(format: "live gen=%d %@ silent=%.2fs", generation, "\(stage)", silent))
        if state == .asleep {
            // The Mac slept on this very link and is talking again: it woke (Codex C3/C4 3).
            if stage == .alive, before >= .suspect { macWoke(reason: "frames resumed") }
            // Silent for good: give the link up, so a touch or the app coming back can start fresh.
            if stage == .hard { channel?.close() }
            return
        }
        // A locked Mac goes quiet on purpose; there is nothing to repair (fresh review 19).
        guard state == .connected || silenceLost else { return }
        switch stage {
        case .alive:
            if before >= .suspect { recovered() }
        case .suspect:
            startWarmRace(reason: "suspect")
        case .dead:
            if state == .connected {
                state = .lost(String(localized: "Reconnecting."))
                silenceLost = true
            }
            if standby != nil { promote() } else { startWarmRace(reason: "dead") }
        case .hard:
            // Its close comes back through closed(), which still takes a standby that is ready.
            ConnectionLog.write("give-up gen=\(generation)")
            channel?.close()
        }
    }

    private func macWoke(reason: String) {
        ConnectionLog.write("awake gen=\(generation) \(reason)")
        asleepSince = nil
        state = .connected
        flushHeld()
    }

    /// The old link spoke again before a replacement was needed: drop the replacement and send what was held back.
    private func recovered() {
        ConnectionLog.write("recovered gen=\(generation)")
        if silenceLost {
            silenceLost = false
            state = .connected
        }
        standby?.channel.close()
        standby = nil
        race?.cancel()
        race = nil
        flushHeld()
    }

    private func startWarmRace(reason: String) {
        guard channel != nil, wantConnected, standby == nil, state != .asleep else { return }
        if let race {
            race.add(candidates())
            return
        }
        let gen = generation
        ConnectionLog.write("warm gen=\(gen) reason=\(reason)")
        let r = RouteRace(remoteKey: mac.publicKey, identity: AppModel.shared.identity, label: "ferry.phone.control", tag: "gen=\(gen) warm",
                          onWin: { [weak self] win in self?.won(win, gen: gen) },
                          onExhausted: { [weak self] in self?.warmExhausted(gen: gen) },
                          onCandidateFailed: { [weak self] in self?.warmTick(gen: gen) })
        race = r
        r.add(candidates())
    }

    private func warmExhausted(gen: Int) {
        guard gen == generation else { return }
        race = nil
        // The old link died meanwhile: this is an ordinary reconnect now.
        if channel == nil { raceFailed(gen: gen); return }
        warmTick(gen: gen)
    }

    /// While the link stays quiet, a fresh attempt every 0.75 s; a new connection avoids the old one's SYN backoff.
    private func warmTick(gen: Int) {
        guard gen == generation else { return }
        if channel == nil {
            if retryWork == nil || retryWork!.isCancelled { scheduleRetry() }
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == gen, self.channel != nil, self.liveStage >= .suspect, self.standby == nil else { return }
                self.startWarmRace(reason: "tick")
            }
        }
    }

    private func pathViable(_ viable: Bool, channel ch: SecureChannel) {
        guard channel === ch else { return }
        ConnectionLog.write("viable gen=\(generation) \(viable)")
        pathViableNow = viable
        guard !viable, state == .connected else { return }
        if standby != nil { promote() } else { startWarmRace(reason: "not-viable") }
    }

    /// A better path (say, Wi-Fi back while the session runs on the peer-to-peer link): move to it once a
    /// replacement is ready and nothing is held down, so a drag is never cut in half.
    private func pathBetter(_ better: Bool, channel ch: SecureChannel) {
        guard channel === ch else { return }
        ConnectionLog.write("better-path gen=\(generation) \(better)")
        betterPath = better
        guard better, state == .connected else { return }
        if standby != nil, heldKeys.isEmpty, heldButtons.isEmpty { promote() } else { startWarmRace(reason: "better-path") }
    }

    /// Sends what was held back during the quiet spell, after a full heartbeat that sets every key and button.
    private func flushHeld() {
        guard let channel, state == .connected else { return }
        let events = InputHold.flush(heldBack, now: uptime)
        heldBack = []
        channel.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: monotonicNanos(),
                                                event: .heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons))).encoded()))
        for e in events {
            channel.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: e.touchTime, event: e.event).encoded()))
        }
        if !events.isEmpty { ConnectionLog.write("flushed gen=\(generation) events=\(events.count)") }
    }

    // MARK: Back to local (CONN-32)

    /// On the relay: race the local routes only, and move the session to one that answers when nothing is held.
    private func tryLocal(reason: String) {
        guard onRelay, channel != nil, state == .connected, standby == nil, race == nil, localRace == nil else { return }
        let bonjour = AppModel.shared.discovery.endpoint(for: mac)
        // Only when the Mac may be near: Bonjour sees it, or a saved route is on this network. On a café's Wi-Fi or on
        // cellular the timer then knocks on nobody's door.
        let subnets = IPv4Subnet.current()
        guard bonjour != nil || currentMac.routeBook.contains(where: { r in subnets.contains { $0.contains(r.address) } }) else { return }
        let list = RouteRace.candidates(for: currentMac, bonjour: bonjour, relay: false)
        guard !list.isEmpty else { return }
        let gen = generation
        ConnectionLog.write("local-try gen=\(gen) reason=\(reason) candidates=\(list.count)")
        let r = RouteRace(remoteKey: mac.publicKey, identity: AppModel.shared.identity, label: "ferry.phone.control", tag: "gen=\(gen) local",
                          onWin: { [weak self] win in self?.localWon(win, gen: gen) },
                          onExhausted: { [weak self] in if self?.generation == gen { self?.localRace = nil } })
        localRace = r
        r.add(list)
    }

    private func localWon(_ win: RouteRace.Win, gen: Int) {
        if generation == gen { localRace = nil }
        guard gen == generation, onRelay, channel != nil, state == .connected, standby == nil, heldKeys.isEmpty, heldButtons.isEmpty else {
            win.channel.close()
            return
        }
        ConnectionLog.write(String(format: "local gen=%d via=%@ after=%.0fms path=%@", gen, win.candidate.via, win.elapsed * 1000, win.path))
        standby = win
        promote()
    }

    private func raceFailed(gen: Int) {
        guard gen == generation else { return }
        race = nil
        ConnectionLog.write("exhausted gen=\(gen) after=\(sinceOpen)")
        if case .stopped = state { return }
        if state != .asleep, state != .locked {
            state = .lost(String(localized: "Cannot reach the Mac. Trying again."))
        }
        scheduleRetry()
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
        var hello = Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name, deviceModel: DeviceInfo.model)
        hello.supportsCodex = true
        channel?.send(.hello, json: hello)
    }

    private func teardown(sendGoodbye: Bool) {
        teardowns += 1
        localRace?.cancel()
        localRace = nil
        liveness?.stop()
        liveness = nil
        link = nil
        liveStage = .alive
        silenceLost = false
        timers.forEach { $0.invalidate() }
        timers = []
        if sendGoodbye, let ch = channel {
            ch.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: monotonicNanos(), event: .heartbeat(heldKeys: [], heldButtons: [])).encoded()))
            ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
        } else {
            channel?.close()
        }
        channel = nil
        // Held keys and buttons follow the person's fingers, not the link: the next session presses them again.
        for (_, p) in pending {
            p.cont.resume(throwing: CommandFailure(.failed, p.changesState ? String(localized: "This may have run on the Mac.") : "The connection closed."))
        }
        pending = [:]
    }

    /// Milliseconds since the current attempt started, for connection logs.
    private var sinceOpen: String { String(format: "%.0fms", (uptime - openedAt) * 1000) }

    private func closed(_ error: Error?) {
        let wasConnected = state == .connected || silenceLost
        ConnectionLog.write("closed gen=\(generation) after=\(sinceOpen) was=\(state) error=\(error.map { "\($0)" } ?? "none")")
        // A replacement is ready: the session moves to it instead of starting over (PRD CONN-14).
        if standby != nil, wantConnected {
            if case .stopped = state {} else { promote(); return }
        }
        teardown(sendGoodbye: false)
        if case .stopped = state { return }
        if state != .asleep, state != .locked {
            state = .lost(wasConnected ? String(localized: "Lost the Mac. Trying again.") : String(localized: "Cannot reach the Mac. Trying again."))
        }
        // A warm race already running carries the reconnect.
        if race != nil { return }
        // A drop of a working session tries again at once; a failed attempt waits its turn (PRD CONN-16).
        scheduleRetry(immediately: wasConnected || quickReconnect)
        quickReconnect = false
    }

    /// The blind retry, for when no event says the Mac is back: every 0.5 s for the first 10 s without the Mac, every
    /// 1 s to the end of the first minute, then every 3 s. A tick while a race runs re-adds the routes that failed. After the Mac said it is going to sleep, automatic retries stop after 10 s and wait for a
    /// touch, Bonjour or the app coming back, so the phone does not keep waking a sleeping Mac (fresh review 11).
    private func scheduleRetry(immediately: Bool = false) {
        guard wantConnected, UIApplication.shared.applicationState != .background else { return }
        if case .stopped = state { return }
        let now = uptime
        if lostSince == nil { lostSince = now }
        let delay: Double
        if immediately {
            delay = 0
        } else if state == .asleep, let since = asleepSince {
            guard now - since < 10 else {
                ConnectionLog.write("retry gen=\(generation) paused: the Mac is asleep")
                return
            }
            delay = 1
        } else {
            let lost = now - (lostSince ?? now)
            delay = lost < 10 ? 0.5 : lost < 60 ? 1 : 3
        }
        ConnectionLog.write("retry gen=\(generation) in=\(delay)s")
        retryWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let c = self, AppModel.shared.connection === c else { return }
                c.retryWork = nil
                guard c.channel == nil, c.wantConnected else { return }
                c.startRace(reason: "retry")
            }
        }
        retryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: Frames

    private func handle(_ frame: Frame) {
        switch frame.type {
        case .welcome:
            guard let w = try? WireJSON.decode(Welcome.self, from: frame.payload) else { return }
            welcome = w
            displays = w.displays
            permissions = w.permissions
            paused = w.paused
            state = w.locked ? .locked : .connected
            ConnectionLog.write("welcome gen=\(generation) after=\(sinceOpen) state=\(state)")
            lostSince = nil
            asleepSince = nil
            sessionEpoch += 1
            awaitingWelcome = false
            startTimers()
            flushHeld()
            if keepAwakeWanted { perform(.keepAwake(true)) }
            if w.addresses != nil || w.port != nil { AppModel.shared.noteHostAddresses(w.addresses ?? [], port: w.port, hostID: mac.hostID) }
            // The relay's own address is never a route to the Mac.
            if case let .hostPort(host, _)? = wonRoute, !isTestRoute, !onRelay { AppModel.shared.noteSuccess(address: "\(host)", hostID: mac.hostID) }
            if w.features?.contains(relayFeature) == true { AppModel.shared.noteRelay(w.relay, hostID: mac.hostID) }
            if onRelay {
                let t = Timer(timeInterval: 15, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tryLocal(reason: "tick") } }
                RunLoop.main.add(t, forMode: .common)
                timers.append(t)
            }
            AppModel.shared.macConnected(self, welcome: w)
            // Lane push: register for alerts through Apple with a Mac that sends them (CODE-NOTE-2).
            PushAgent.shared?.connected(self)
            // Ferry Code: a phone without the grant keeps nothing; one with it asks for the list again (CODE-LIST-1).
            if !w.permissions.seesCode || !supportsCode { AppModel.shared.code.reset() }
            else {
                AppModel.shared.code.restrictDrafts(to: w.permissions)
                if !w.permissions.contains(.codeSteer) { AppModel.shared.code.forgetReplies() }
                AppModel.shared.code.sendWatch(self)
                // The Mac's follow lived on the old session: an open conversation reads again and follows again.
                AppModel.shared.code.reconnected()
            }
        case .event:
            guard let e = try? WireJSON.decode(HostEvent.self, from: frame.payload) else { return }
            apply(e)
        case .reply:
            guard let r = try? WireJSON.decode(Reply.self, from: frame.payload), let c = pending.removeValue(forKey: r.id)?.cont else { return }
            switch r.result {
            case .success(let v): c.resume(returning: v)
            case .failure(let f): c.resume(throwing: f)
            }
        case .pong:
            guard let pong = try? Pong(decoding: frame.payload) else { return }
            clock.add(pong, phoneReceived: monotonicNanos())
            rttMs = clock.latestRTT.map { Double($0) / 1e6 }
            let p95 = clock.rtt(percentile: 0.95)
            quality = LinkQuality.from(rttP95: p95)
            if let p95 { liveness?.suspectAfter = 4 * Double(p95) / 1e9 }
            // The Mac said it would sleep but is still answering 5 s later: it did not sleep.
            if state == .asleep, let since = asleepSince, uptime - since > 5, liveStage == .alive { macWoke(reason: "never slept") }
        case .terminal:
            // A Claude Code session's terminal (PRD-code CODE-TERM-1); only ever sent after this phone opened one.
            guard let m = try? TerminalMessage(decoding: frame.payload) else { return }
            if permissions.contains(.codeTerminal) { AppModel.shared.code.terminal.receive(m) }
        case .goodbye:
            let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
            switch g?.reason {
            case .userStopped?: state = .stopped(String(localized: "Stopped at the Mac."))
            case .revoked?: state = .stopped(String(localized: "This phone was removed on the Mac. Pair again to use it."))
            case .blocked?, .notPaired?: state = .stopped(String(localized: "The Mac does not accept this phone. Pair again at the Mac."))
            case .versionMismatch?: state = .stopped(g?.message ?? "Update Ferry or Ferry Host.")
            case .takenOver?: state = .stopped(g?.message ?? "Another phone took over.")
            case .locked?:
                state = .connecting
                quickReconnect = true
            default: break
            }
            ConnectionLog.write("goodbye gen=\(generation) reason=\(g.map { "\($0.reason)" } ?? "?")")
            // Stopped at the Mac, removed, blocked or taken over: nothing may bring this session back by itself, not
            // even a race already running (Codex C3/C4 2).
            if case .stopped = state {
                wantConnected = false
                retryWork?.cancel()
                race?.cancel()
                race = nil
                standby?.channel.close()
                standby = nil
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
        case .locked(let l):
            state = l ? .locked : .connected
            if l, permissions.contains(.codexRead) {
                AppModel.shared.code.removeCodex()
            } else if !l { AppModel.shared.code.sendWatch(self) }
        case .paused(let p): paused = p
        case .goingToSleep:
            state = .asleep
            asleepSince = uptime
            race?.cancel()
            race = nil
            standby?.channel.close()
            standby = nil
        case .permissions(let p):
            let prior = permissions
            permissions = p
            let code = AppModel.shared.code
            if !p.seesCode || (prior.contains(.codeAnswer) && !p.contains(.codeAnswer)) {
                code.reset()
            } else if !p.contains(.codexRead) { code.removeCodex() }
            code.restrictDrafts(to: p)
            if !p.contains(.codeSteer) { code.forgetReplies() }
            if p.seesCode { code.sendWatch(self) }
        case .displays(let d): displays = d
        case .addresses(let list): AppModel.shared.noteHostAddresses(list, hostID: mac.hostID)
        case .relay(let route): AppModel.shared.noteRelay(route, hostID: mac.hostID)
        case .code(let snap):
            if permissions.seesCode { AppModel.shared.code.apply(snap) }
            if permissions.contains(.codeAnswer) {
                PushAgent.shared?.reconcile(host: mac.hostID, open: snap.asks.map(\.id))
                var claude = snap
                claude.replies = nil
                claude.sessions.removeAll { $0.account == CodeSessionRef.codexAccount }
                claude.status.accounts.removeAll { $0.id == CodeSessionRef.codexAccount }
                ActivityAgent.shared.snapshot(claude, from: self)
            }
        case .codeEntries(let delta):
            if delta.session.isCodex ? (permissions.contains(.codexRead) && state != .locked) : permissions.contains(.codeAnswer) {
                AppModel.shared.code.applyEntries(delta)
            }
        case .codeStartDone(let d): if permissions.contains(.codeTerminal) { AppModel.shared.code.applyStartDone(d) }
        case .capabilities, .pairing: break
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
        RunLoop.main.add(hb, forMode: .common)
        timers = [hb]
    }

    private func heartbeat() {
        guard state == .connected else { return }
        send(.heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons)))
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
        // While the link is quiet, or a swap waits for its welcome, nothing goes into the link (PRD CONN-21).
        if channel != nil, liveStage >= .suspect || awaitingWelcome, state == .connected || silenceLost {
            if case .heartbeat = event { return }
            heldBack.append(InputHold.Held(event, touchTime: touchTime, at: uptime))
            if heldBack.count > InputHold.capacity { heldBack.removeFirst(heldBack.count - InputHold.capacity) }
            return
        }
        if betterPath, standby != nil, heldKeys.isEmpty, heldButtons.isEmpty {
            // Moves to the better path between inputs; this one waits for the new session like the rest.
            promote()
            heldBack.append(InputHold.Held(event, touchTime: touchTime, at: uptime))
            return
        }
        guard state == .connected, let channel else {
            // A touch while the Mac is away is the strongest sign the person wants it now (PRD CONN-16).
            if case .heartbeat = event {} else { kick(reason: "touch") }
            return
        }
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
        // An older Mac closes the channel on a command it cannot decode: never send it one (PRD-code, `codeFeature`).
        if command.isCode, !supportsCode {
            throw CommandFailure(.unsupported, String(localized: "Ferry Host on this Mac is too old for Claude Code. Update it on the Mac."))
        }
        switch command {
        case .codeTermOpen, .codeTermResize, .codeTermClose:
            if !supportsTerminal {
                throw CommandFailure(.unsupported, String(localized: "Ferry Host on this Mac is too old for the terminal. Update it on the Mac."))
            }
        case .codeWatchSession:
            if !(supportsCode && welcome?.features?.contains(codeProgressFeature) == true) {
                throw CommandFailure(.unsupported, String(localized: "Ferry Host on this Mac is too old for this. Update it on the Mac."))
            }
        case .codePhoto:
            if !(supportsCode && welcome?.features?.contains(codePhotosFeature) == true) {
                throw CommandFailure(.unsupported, String(localized: "Ferry Host on this Mac is too old for photos. Update it on the Mac."))
            }
        case .codeSay(let say) where !(say.photos ?? []).isEmpty:
            if !(supportsCode && welcome?.features?.contains(codePhotosFeature) == true) {
                throw CommandFailure(.unsupported, String(localized: "Ferry Host on this Mac is too old for photos. Update it on the Mac."))
            }
        case .codeITerm:
            if !(supportsCode && welcome?.features?.contains(TerminalTyping.feature) == true) {
                throw CommandFailure(.unsupported, String(localized: "Ferry Host on this Mac is too old for this. Update it on the Mac."))
            }
        case .codeStartIn:
            if !supportsStartIn {
                throw CommandFailure(.unsupported, String(localized: "Ferry Host on this Mac is too old for this. Update it on the Mac."))
            }
        case .codeBringHere, .codeCommands, .codeControl:
            if !supportsControls {
                throw CommandFailure(.unsupported, String(localized: "Ferry Host on this Mac is too old for this. Update it on the Mac."))
            }
        default: break
        }
        // A Claude Code send during a reconnect waits up to 5 s for the session to come back before it fails, so a
        // reply typed through a short drop still goes (C2 build log, 14:59).
        if command.isCode, state == .connecting || isLost {
            ConnectionLog.write("code command waits for the link (\(state))")
            let end = uptime + 5
            var nextKick = uptime
            while uptime < end, state == .connecting || isLost {
                // Ask for an attempt now and again: the retry timer may be waiting longer than this send can.
                if uptime >= nextKick { kick(reason: "code-command"); nextKick = uptime + 0.5 }
                try? await Task.sleep(for: .milliseconds(100))
            }
            ConnectionLog.write("code command link wait over (\(state))")
        }
        let needsReplyIDs: Bool
        switch command {
        case .codeCancelReply: needsReplyIDs = true
        case .codeSay(let say): needsReplyIDs = say.replyID != nil
        default: needsReplyIDs = false
        }
        if needsReplyIDs, welcome?.features?.contains(codeReplyFeature) != true {
            throw CommandFailure(.unsupported, "Update Ferry Host to track replies.")
        }
        let lockedOK = command.allowedWhileLocked
            || (command.isCode && command.codeLockable && permissions.contains(.codeWhileLocked))
        guard state == .connected || (state == .locked && lockedOK), let channel else {
            throw CommandFailure(.failed, state == .locked ? "The Mac is locked." : "Not connected to the Mac.")
        }
        commandID &+= 1
        let id = commandID
        let gen = generation
        if case .keepAwake(let on) = command { keepAwakeWanted = on }
        channel.send(.command, json: CommandEnvelope(id: id, command: command))
        return try await withCheckedThrowingContinuation { cont in
            pending[id] = (cont, command.changesState && !command.isChannelSetup)
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
                MainActor.assumeIsolated {
                    guard let c = self, c.generation == gen, let p = c.pending.removeValue(forKey: id)?.cont else { return }
                    p.resume(throwing: CommandFailure(.timedOut, "The Mac did not answer."))
                }
            }
        }
    }

    /// Keys for this phone's terminal (PRD-code CODE-TERM-2). Never sent to a Mac without `codeTerminalFeature`: an
    /// older Mac would close the channel on a frame type it does not know.
    func sendTerminal(_ m: TerminalMessage) {
        guard supportsTerminal, state == .connected, let channel else { return }
        channel.send(Frame(.terminal, m.encoded()))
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
        case .idle, .locked, .asleep, .stopped: .idle
        case .lost: .lost
        }
    }

    var statusWord: String? {
        switch state {
        case .connected:
            if paused { return "Paused" }
            if controlledBy != nil { return "Other phone" }
            return quality == .good ? nil : quality == .fair ? "Fair link" : "Poor link"
        case .connecting, .idle: return "Connecting"
        case .locked: return "Locked"
        case .asleep: return "Asleep"
        case .lost: return "Reconnecting"
        case .stopped: return "Stopped"
        }
    }

    private var isLost: Bool { if case .lost = state { true } else { false } }

    /// The Mac serves Ferry Code (its welcome lists `codeFeature`).
    var supportsCode: Bool { welcome?.features?.contains(codeFeature) == true }

    /// The Mac serves the terminal (its welcome lists `codeTerminalFeature`).
    var supportsTerminal: Bool { supportsCode && welcome?.features?.contains(codeTerminalFeature) == true }
    /// Bring here, the command list and the quick controls (lane rest, `codeControlsFeature`).
    var supportsControls: Bool { supportsCode && welcome?.features?.contains(codeControlsFeature) == true }
    /// Remove from list for background sessions (`codeRemoveFeature`, 2026-11-11).
    var supportsRemove: Bool { supportsCode && welcome?.features?.contains(codeRemoveFeature) == true }
    /// Starts in a terminal, so Claude Code's question can be answered on the phone (lane new-session, `codeStartInFeature`).
    var supportsStartIn: Bool { supportsTerminal && welcome?.features?.contains(codeStartInFeature) == true }

    var canSendInput: Bool { state == .connected && !paused && controlledBy == nil && permissions.contains(.input) }
}
