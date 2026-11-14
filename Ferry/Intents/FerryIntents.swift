import AppIntents
import Network
import FerryKit

/// Siri, Shortcuts and the Action button (PRD INT-1). Each intent uses the app's live connection when there is
/// one; otherwise it opens a one-shot control channel to the Mac's saved addresses within 4 s, sends one command,
/// and closes. A one-shot never replaces this phone's session, never takes over and never holds input.
enum OneShot {
    /// `hostID` picks the Mac (a notification's action answers the Mac that sent it, lane push); `limit` overrides the
    /// 4 s budget.
    @MainActor
    static func run(_ command: Command, hostID: String? = nil, limit: TimeInterval? = nil) async throws -> ReplyValue {
        let model = AppModel.shared
        // The app's own session only if it is really alive: a backgrounded app's connection is idle (PRD CONN-19).
        if let c = model.connection, c.isLive, hostID == nil || c.mac.hostID == hostID {
            return try await c.run(command, timeout: command.isLongRunning ? 70 : 8)
        }
        let chosen: PairedMac? = hostID.map { model.mac($0) }
            ?? (model.connection?.mac).flatMap({ model.mac($0.hostID) }) ?? model.connection?.mac ?? model.macs.first
        guard let mac = chosen else {
            throw CommandFailure(.failed, "Pair Ferry with a Mac first.")
        }
        let client = OneShotClient(mac: mac, identity: model.identity)
        defer { client.cancel() }
        let budget = limit ?? (command.isLongRunning ? 70 : 4)
        return try await withThrowingTaskGroup(of: ReplyValue.self) { group in
            group.addTask { try await client.send(command) }
            group.addTask {
                try await Task.sleep(for: .seconds(budget))
                throw CommandFailure(.timedOut, "The Mac did not answer. Is it awake and on this network?")
            }
            let first = try await group.next()!
            group.cancelAll()
            return first
        }
    }

    static func say(_ value: ReplyValue) -> String {
        switch value {
        case .volume(let v): v.level.map { "Volume \(Int(($0 * 100).rounded()))." } ?? "This output has no volume control."
        case .shortcutOutput(let s): s.isEmpty ? "Done." : String(s.prefix(300))
        default: "Done."
        }
    }
}

extension Command {
    var isLongRunning: Bool { if case .runShortcut = self { return true } else { return false } }

    /// Sets up the session's own channels; if the session ends first nothing happened on the Mac worth warning about.
    var isChannelSetup: Bool {
        switch self {
        case .openBulk, .startScreen, .updateScreen, .stopScreen, .requestKeyframe, .setPasteApps: true
        default: false
        }
    }
}

/// A single-command control connection (PRD CONN-19). It races the same routes as the app's own connection: the saved
/// routes in plan order, and the Mac's Bonjour service from a short-lived browser of its own, since an intent can run
/// with no app on screen. Routes that fail are tried again every 0.5 s within the caller's time limit. Cancelling
/// closes every candidate.
@MainActor
final class OneShotClient {
    private let mac: PairedMac
    private let identity: NoiseKeyPair
    private var race: RouteRace?
    private var browser: NWBrowser?
    private var channel: SecureChannel?
    private var done = false
    private var bonjour: NWEndpoint?
    /// The one command and its answer, set when `send` starts.
    private var job: (command: Command, state: OneShotState)?

    init(mac: PairedMac, identity: NoiseKeyPair) {
        self.mac = mac
        self.identity = identity
    }

    func send(_ command: Command) async throws -> ReplyValue {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<ReplyValue, Error>) in
                let state = OneShotState(cont)
                start(command, state)
            }
        } onCancel: {
            Task { @MainActor in self.cancel() }
        }
    }

    /// Ends everything, and the caller's wait with it: a cancelled or timed-out intent never hangs (Codex C3/C4 1).
    func cancel() {
        done = true
        race?.cancel()
        race = nil
        browser?.cancel()
        browser = nil
        channel?.close()
        channel = nil
        job?.state.finish(.failure(CancellationError()))
        job = nil
    }

    private func start(_ command: Command, _ state: OneShotState) {
        guard !done, !Task.isCancelled else { state.finish(.failure(CancellationError())); return }
        job = (command, state)
        ConnectionLog.write("oneshot \(command)")
        if let e = AppModel.shared.discovery.endpoint(for: mac) { bonjour = e }
        let b = NWBrowser(for: .bonjourWithTXTRecord(type: "_ferry._tcp", domain: nil), using: TCPLink.parameters())
        let short = mac.shortID
        b.browseResultsChangedHandler = { [weak self] results, _ in
            let match = results.first { r in
                if case let .bonjour(txt) = r.metadata { return txt["id"] == short }
                return false
            }?.endpoint
            guard let match else { return }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.found(match) } }
        }
        b.start(queue: DispatchQueue(label: "ferry.oneshot.browse"))
        browser = b
        newRace()
    }

    private func candidates() -> [RouteRace.Candidate] {
        RouteRace.candidates(for: mac, bonjour: bonjour)
    }

    private func found(_ e: NWEndpoint) {
        guard !done else { return }
        bonjour = e
        race?.add(candidates())
    }

    /// Failed routes go back into the race after 0.5 s; the caller's time limit ends it.
    private func tick() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.done, self.channel == nil, let race = self.race else { return }
                if race.finished { self.newRace() } else { race.add(self.candidates()) }
            }
        }
    }

    private func newRace() {
        guard !done, channel == nil else { return }
        let r = RouteRace(remoteKey: mac.publicKey, identity: identity, label: "ferry.oneshot", tag: "oneshot",
                          onWin: { [weak self] win in self?.won(win) },
                          onExhausted: { [weak self] in self?.tick() },
                          onCandidateFailed: { [weak self] in self?.tick() })
        race = r
        r.add(candidates())
    }

    private func won(_ win: RouteRace.Win) {
        guard !done, let (command, state) = job else { win.channel.close(); return }
        browser?.cancel()
        browser = nil
        race = nil
        let ch = win.channel
        channel = ch
        ConnectionLog.write(String(format: "oneshot secure via=%@ after=%.0fms", win.candidate.via, win.elapsed * 1000))
        ch.attach(frames: { frame in
            switch frame.type {
            case .welcome:
                ch.send(.command, json: CommandEnvelope(id: 1, command: command))
            case .reply:
                if let r = try? WireJSON.decode(Reply.self, from: frame.payload) {
                    switch r.result {
                    case .success(let v): state.finish(.success(v))
                    case .failure(let f): state.finish(.failure(f))
                    }
                    ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
                }
            case .goodbye:
                let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
                state.finish(.failure(CommandFailure(.failed, g?.message.isEmpty == false ? g!.message : "The Mac closed the connection.")))
            default:
                break
            }
        }, closed: { _ in
            state.finish(.failure(CommandFailure(.failed, "Could not reach the Mac.")))
        })
        ch.send(.hello, json: Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
                                    deviceModel: DeviceInfo.model, oneShot: true))
    }
}

private final class OneShotState: @unchecked Sendable {
    private let lock = NSLock()
    private var cont: CheckedContinuation<ReplyValue, Error>?
    init(_ c: CheckedContinuation<ReplyValue, Error>) { cont = c }
    func finish(_ r: Result<ReplyValue, Error>) {
        lock.lock()
        let c = cont
        cont = nil
        lock.unlock()
        c?.resume(with: r)
    }
}

// MARK: Intents

struct PlayPauseMacIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    static let title: LocalizedStringResource = "Play or pause on the Mac"
    static let description = IntentDescription("Plays or pauses whatever is playing on your Mac.")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        _ = try await OneShot.run(.media(.playPause))
        return .result(dialog: "Done.")
    }
}

struct NextTrackMacIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    static let title: LocalizedStringResource = "Next track on the Mac"
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        _ = try await OneShot.run(.media(.next))
        return .result(dialog: "Done.")
    }
}

struct MacVolumeUpIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    static let title: LocalizedStringResource = "Turn the Mac's volume up"
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let v = try await OneShot.run(.stepVolume(up: true))
        return .result(dialog: "\(OneShot.say(v))")
    }
}

struct MacVolumeDownIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    static let title: LocalizedStringResource = "Turn the Mac's volume down"
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        let v = try await OneShot.run(.stepVolume(up: false))
        return .result(dialog: "\(OneShot.say(v))")
    }
}

struct MuteMacIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    static let title: LocalizedStringResource = "Mute or unmute the Mac"
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard case .volume(let v) = try await OneShot.run(.getVolume), let muted = v.muted else {
            return .result(dialog: "This output cannot be muted from the Mac.")
        }
        _ = try await OneShot.run(.setMuted(!muted))
        return .result(dialog: muted ? "Unmuted." : "Muted.")
    }
}

struct LockMacIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    static let title: LocalizedStringResource = "Lock the Mac"
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        _ = try await OneShot.run(.power(.lock))
        return .result(dialog: "The Mac is locked.")
    }
}

struct MacDisplayOffIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    static let title: LocalizedStringResource = "Turn the Mac's display off"
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        _ = try await OneShot.run(.power(.displayOff))
        return .result(dialog: "The display is off.")
    }
}

struct RunMacShortcutIntent: AppIntent {
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .background }
    static let title: LocalizedStringResource = "Run a shortcut on the Mac"
    static let description = IntentDescription("Runs one of your Mac's shortcuts by name.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "Shortcut name") var name: String

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        // Only shortcuts pinned in Ferry can run from Siri or the Action button (PRD INT-1).
        let pinned = Set(UserDefaults.standard.stringArray(forKey: "pinnedShortcuts") ?? [])
        guard case .shortcuts(let all) = try await OneShot.run(.listShortcuts) else { return .result(dialog: "The Mac did not answer.") }
        let list = all.filter { pinned.contains($0.id) }
        guard let match = list.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame })
                ?? list.first(where: { $0.name.localizedCaseInsensitiveContains(name) }) else {
            return .result(dialog: "No pinned shortcut called \(name). Pin it in Ferry first.")
        }
        let out = try await OneShot.run(.runShortcut(id: match.id, input: nil))
        return .result(dialog: "\(OneShot.say(out))")
    }
}

enum FerryModeChoice: String, AppEnum {
    case pad, screen, media, apps, layouts
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Ferry mode"
    static let caseDisplayRepresentations: [FerryModeChoice: DisplayRepresentation] = [
        .pad: "Pad", .screen: "Screen", .media: "Media", .apps: "Apps", .layouts: "Layouts",
    ]
}

struct OpenFerryIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Ferry"
    static let openAppWhenRun = true
    @available(iOS 26.0, *)
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Mode", default: .pad) var mode: FerryModeChoice

    @MainActor func perform() async throws -> some IntentResult {
        AppModel.shared.mode = Mode(rawValue: mode.rawValue) ?? .pad
        return .result()
    }
}

struct FerryShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PlayPauseMacIntent(), phrases: ["Play or pause my Mac with \(.applicationName)", "Pause my Mac with \(.applicationName)"],
                    shortTitle: "Play or pause", systemImageName: "playpause")
        AppShortcut(intent: MacVolumeUpIntent(), phrases: ["Turn my Mac up with \(.applicationName)"], shortTitle: "Volume up", systemImageName: "speaker.plus")
        AppShortcut(intent: MacVolumeDownIntent(), phrases: ["Turn my Mac down with \(.applicationName)"], shortTitle: "Volume down", systemImageName: "speaker.minus")
        AppShortcut(intent: LockMacIntent(), phrases: ["Lock my Mac with \(.applicationName)", "Close my Mac with \(.applicationName)"], shortTitle: "Lock the Mac", systemImageName: "lock")
        AppShortcut(intent: MacDisplayOffIntent(), phrases: ["Turn off my Mac's screen with \(.applicationName)"], shortTitle: "Display off", systemImageName: "display")
        AppShortcut(intent: OpenFerryIntent(), phrases: ["Open \(.applicationName)"], shortTitle: "Open Ferry", systemImageName: "rectangle.and.hand.point.up.left")
    }
}
