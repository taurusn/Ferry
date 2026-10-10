import AppIntents
import Network
import FerryKit

/// Siri, Shortcuts and the Action button (PRD INT-1). Each intent uses the app's live connection when there is
/// one; otherwise it opens a one-shot control channel to the Mac's saved addresses within 4 s, sends one command,
/// and closes. A one-shot never replaces this phone's session, never takes over and never holds input.
enum OneShot {
    @MainActor
    static func run(_ command: Command) async throws -> ReplyValue {
        let model = AppModel.shared
        if let c = model.connection, c.state == .connected {
            return try await c.run(command, timeout: command.isLongRunning ? 70 : 8)
        }
        guard let mac = model.connection?.mac ?? model.macs.first else {
            throw CommandFailure(.failed, "Pair Ferry with a Mac first.")
        }
        return try await withThrowingTaskGroup(of: ReplyValue.self) { group in
            group.addTask { try await OneShotClient(mac: mac, identity: model.identity).send(command) }
            group.addTask {
                try await Task.sleep(for: .seconds(command.isLongRunning ? 70 : 4))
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
}

/// A single-command control connection.
final class OneShotClient: @unchecked Sendable {
    private let mac: PairedMac
    private let identity: NoiseKeyPair

    init(mac: PairedMac, identity: NoiseKeyPair) {
        self.mac = mac
        self.identity = identity
    }

    func send(_ command: Command) async throws -> ReplyValue {
        guard let port = NWEndpoint.Port(rawValue: mac.port), let host = mac.addresses.first else {
            throw CommandFailure(.failed, "No address for this Mac.")
        }
        let link = TCPLink(endpoint: .hostPort(host: NWEndpoint.Host(host), port: port))
        let ch = try SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
                                   localStatic: identity, handshakeTimeout: 3, label: "ferry.oneshot")
        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<ReplyValue, Error>) in
            let state = OneShotState(cont)
            ch.start(.init(ready: { _ in
                ch.send(.hello, json: Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
                                            deviceModel: DeviceInfo.model, oneShot: true))
            }))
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
        }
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
        AppShortcut(intent: LockMacIntent(), phrases: ["Lock my Mac with \(.applicationName)"], shortTitle: "Lock the Mac", systemImageName: "lock")
        AppShortcut(intent: MacDisplayOffIntent(), phrases: ["Turn off my Mac's screen with \(.applicationName)"], shortTitle: "Display off", systemImageName: "display")
        AppShortcut(intent: OpenFerryIntent(), phrases: ["Open \(.applicationName)"], shortTitle: "Open Ferry", systemImageName: "rectangle.and.hand.point.up.left")
    }
}
