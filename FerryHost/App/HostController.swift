import AppKit
import CoreServices
import SwiftUI
import ServiceManagement
import FerryKit

/// What the Mac's own screens show. Lives on the main thread; `HostCore` does the work.
@MainActor @Observable
final class HostController {
    static let shared = HostController()

    var advertising: HostServer.Advertising = .starting
    var sessions: [SessionSummary] = []
    var phones: [PairedPhone] = []
    var pairingURL: URL?
    var pairingExpires: Date?
    var allow: AllowRequest?
    var notice: String?
    var paused = false
    var locked = false
    var activity: (name: String, screen: Bool, at: Date)?
    var startupError: String?
    var permissions = PermissionStatus.read()
    /// Whether Ferry Host may send Apple Events to System Events (restart, shut down). Read off the main thread.
    var automation: AutomationState = .unknown
    private let automationQueue = DispatchQueue(label: "ferry.host.automation")
    /// One read at a time, so polling does not pile up behind an open prompt.
    private var automationBusy = false

    private(set) var core: HostCore?
    let windows = WindowManager()
    private var hotkey: Hotkey?
    private let focus = FocusWatcher()
    private var permissionTimer: Timer?

    private init() {
        do {
            let identity = try HostIdentity.loadOrCreate()
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("Ferry Host", isDirectory: true)
            let core = HostCore(identity: identity, supportDirectory: support) { event in
                DispatchQueue.main.async { MainActor.assumeIsolated { HostController.shared.apply(event) } }
            }
            self.core = core
            phones = core.trust.all
            core.start()
            HostLog.write("start host=\(identity.hostID.prefix(8)) keychain=\(identity.keychain) service=\(core.server.serviceName)")
        } catch {
            startupError = error.localizedDescription
        }
        hotkey = Hotkey { [weak self] in self?.togglePause() }
        if let core {
            focus.onFrontApp = { id, name in core.frontAppChanged(bundleID: id, name: name) }
            focus.onFocus = { field in
                core.focusChanged(field)
                HostLog.write("focus \(field.map { "\($0.appName) \($0.label)" } ?? "none")")
            }
            focus.onSelectionMoved = { core.bumpEpoch() }
            focus.lastTyping = { core.injector.lastText.withLock { $0 } }
            focus.start()
        }
        TestHooks.install()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            MainActor.assumeIsolated {
                HostController.shared.permissions = PermissionStatus.read()
                HostController.shared.refreshAutomation()
            }
        }
        if !permissions.allRequired { DispatchQueue.main.async { self.windows.showFirstRun() } }
    }

    // MARK: Events from the core

    func apply(_ e: HostUIEvent) {
        switch e {
        case .advertising(let a):
            advertising = a
            HostLog.write("advertising \(a)")
        case .sessions(let s):
            sessions = s
            if s.isEmpty { windows.hidePill() } else { windows.showPill(for: s.first(where: \.active)?.id) }
        case .pairingOpened(let url, let expires):
            pairingURL = url
            pairingExpires = expires
            windows.showPair()
            HostLog.write("pairing opened")
            TestHooks.logInvite(url)
        case .pairingClosed:
            pairingURL = nil
            pairingExpires = nil
            if allow == nil { windows.closePair() }
        case .allowRequest(let r):
            allow = r
            windows.showAllow()
            HostLog.write("allow requested by \(r.phoneName) code \(r.matchCode)")
        case .allowCancelled(let why):
            allow = nil
            notice = why
            windows.closeAllow()
        case .paired(let p):
            phones = core?.trust.all ?? []
            notice = "\(p.name) is paired."
            allow = nil
            windows.closeAllow()
            windows.closePair()
            HostLog.write("paired \(p.name)")
        case .paused(let p):
            paused = p
        case .locked(let l):
            locked = l
        case .activity(let name, let screen):
            activity = (name, screen, Date())
            windows.pillActivity()
        case .phonesChanged:
            phones = core?.trust.all ?? []
        }
    }

    // MARK: Actions

    func openPairing() { core?.openPairing() }
    func cancelPairing() { core?.closePairing(); windows.closePair() }

    func decide(allow ok: Bool, permissions: Permissions) {
        guard let r = allow else { return }
        core?.decide(r.id, allow: ok, permissions: permissions)
        if !ok { allow = nil; windows.closeAllow() }
    }

    func togglePause() {
        paused.toggle()
        core?.setPaused(paused)
    }

    func stopSessions() {
        guard let core else { return }
        for s in sessions { core.revokeSession(phoneID: s.id) }
    }

    func forget(_ phone: PairedPhone) {
        core?.trust.forget(id: phone.id)
        core?.revoke(phoneID: phone.id)
        phones = core?.trust.all ?? []
    }

    func setBlocked(_ phone: PairedPhone, _ blocked: Bool) {
        core?.trust.update(id: phone.id) { $0.blocked = blocked }
        if blocked { core?.revoke(phoneID: phone.id) }
        phones = core?.trust.all ?? []
    }

    func setPermission(_ phone: PairedPhone, _ p: Permissions, on: Bool) {
        core?.trust.update(id: phone.id) { if on { $0.permissions.insert(p) } else { $0.permissions.remove(p) } }
        core?.permissionsChanged(phoneID: phone.id)
        phones = core?.trust.all ?? []
    }

    var startsAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
            catch { notice = "Could not change Start at login: \(error.localizedDescription)" }
        }
    }

    var activeSession: SessionSummary? { sessions.first(where: \.active) }

    var statusLine: String {
        if startupError != nil { return "Ferry Host could not start" }
        if paused { return "Paused" }
        if locked { return "Mac is locked" }
        if let a = activeSession { return "\(a.phoneName) is in control" }
        switch advertising {
        case .advertising: return "Waiting for a phone"
        case .starting: return "Starting"
        case .refused: return "Not visible on this network"
        case .failed: return "Not listening"
        }
    }
}

/// The macOS permissions Ferry Host needs, read live (PRD HOST-2).
struct PermissionStatus: Equatable {
    var accessibility: Bool
    var postEvents: Bool
    var screenRecording: Bool

    static func read() -> PermissionStatus {
        PermissionStatus(accessibility: AXIsProcessTrusted(), postEvents: CGPreflightPostEventAccess(),
                         screenRecording: CGPreflightScreenCaptureAccess())
    }

    var allRequired: Bool { accessibility && postEvents }
}

enum AutomationState: Equatable, Sendable { case allowed, notAsked, denied, unknown }

/// Apple Events permission for System Events (PRD HOST-2). Music and Spotify are asked by macOS the first time
/// the phone reads what they are playing.
enum Automation {
    static let systemEvents = "com.apple.systemevents"

    /// Reads the permission; with `ask`, starts System Events if needed and lets macOS show its prompt.
    /// Blocks while the prompt is up, so never call it on the main thread.
    static func state(ask: Bool) -> AutomationState {
        if ask { launchSystemEvents() }
        var target = AEAddressDesc()
        let id = Data(systemEvents.utf8)
        let made = id.withUnsafeBytes { AECreateDesc(DescType(typeApplicationBundleID), $0.baseAddress, id.count, &target) }
        guard made == noErr else { return .unknown }
        defer { AEDisposeDesc(&target) }
        switch AEDeterminePermissionToAutomateTarget(&target, AEEventClass(typeWildCard), AEEventID(typeWildCard), ask) {
        case noErr: return .allowed
        case -1744: return .notAsked   // errAEEventWouldRequireUserConsent
        case -1743: return .denied     // errAEEventNotPermitted
        default: return .unknown       // -600: System Events is not running, so macOS cannot say yet
        }
    }

    private static func launchSystemEvents() {
        guard NSRunningApplication.runningApplications(withBundleIdentifier: systemEvents).isEmpty else { return }
        let done = DispatchSemaphore(value: 0)
        let c = NSWorkspace.OpenConfiguration()
        c.activates = false
        c.hides = true
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Library/CoreServices/System Events.app"),
                                           configuration: c) { _, _ in done.signal() }
        _ = done.wait(timeout: .now() + 5)
    }
}

extension HostController {
    func refreshAutomation(ask: Bool = false) {
        guard !automationBusy else { return }
        automationBusy = true
        automationQueue.async {
            let s = Automation.state(ask: ask)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let host = HostController.shared
                    host.automationBusy = false
                    if host.automation != s { host.automation = s }
                }
            }
        }
    }
}

/// A plain log for test runs: ~/Library/Logs/Ferry Host.log.
enum HostLog {
    private static let queue = DispatchQueue(label: "ferry.host.log")
    nonisolated(unsafe) private static var handle: FileHandle? = {
        let url = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Logs/Ferry Host.log")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        return try? FileHandle(forWritingTo: url)
    }()

    static func write(_ line: String) {
        let stamp = ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withInternetDateTime, .withFractionalSeconds])
        queue.async {
            handle?.seekToEndOfFile()
            handle?.write(Data("\(stamp) \(line)\n".utf8))
        }
    }
}
