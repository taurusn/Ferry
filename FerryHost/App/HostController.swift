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
    /// Hides the pill 2 s after the last session ends, so a reconnect does not make it flicker (CONN-23).
    private var pillHide: DispatchWorkItem?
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
    /// Ferry Code (PRD-code): asks waiting, live sessions, the last answer from a phone, and Settings' view.
    var codeWaiting = 0
    var codeSessions = 0
    var codeNote: (text: String, at: Date)?
    var codeMac: CodeService.MacView?
    /// The relay link (CONN-29), for Settings.
    var relay: RelayClient.Status = .off
    /// Whether Ferry Host may send Apple Events to System Events (restart, shut down). Read off the main thread.
    var automation: AutomationState = .unknown
    /// macOS Automation for iTerm, so Ferry can type into Claude Code sessions that live there (lane tty, CODE-TTY-15).
    var itermAutomation: AutomationState = .unknown
    private let automationQueue = DispatchQueue(label: "ferry.host.automation")
    /// One read at a time, so polling does not pile up behind an open prompt.
    private var automationBusy = false

    private(set) var core: HostCore?
    let windows = WindowManager()
    private var hotkey: Hotkey?
    private let focus = FocusWatcher()
    private var permissionTimer: Timer?

    private init() {
        let support = HostLane.support
        let claim = SingleInstance.claim(in: support)
        if claim == .elsewhere {
            // Another copy (a second build, or one started from the shell) is already running. Before this, the second
            // copy could only fail to listen on the port and retried every 2 s for as long as it ran.
            HostLog.write("another Ferry Host is running, so this one quits (pid \(getpid()), \(Bundle.main.bundlePath))")
            HostLog.flush()
            exit(0)
        }
        do {
            // Without the lock a second copy could share the stores unseen, so Ferry Host does not start; the menu says why.
            if case .failed(let why) = claim { throw SingleInstance.LockFailed(why: why) }
            let identity = try HostIdentity.loadOrCreate()
            let core = HostCore(identity: identity, supportDirectory: support) { event in
                DispatchQueue.main.async { MainActor.assumeIsolated { HostController.shared.apply(event) } }
            }
            self.core = core
            phones = core.trust.all
            core.displaysChanged(SystemInfo.displays())
            core.start()
            HostLog.write("start host=\(identity.hostID.prefix(8)) keychain=\(identity.keychain) service=\(core.server.serviceName)")
            HostLog.write("displays \(HostController.describe(core.displays.withLock { $0 }))")
        } catch {
            startupError = error.localizedDescription
            HostLog.write("start failed: \(error.localizedDescription)")
        }
        // A lane's Debug host leaves the owner's ⌃⌥⌘P to his own Ferry Host (HostLane).
        if !HostLane.on { hotkey = Hotkey { [weak self] in self?.togglePause() } }
        if let core {
            focus.onFrontApp = { id, name in core.frontAppChanged(bundleID: id, name: name) }
            focus.onFocus = { field in
                core.focusChanged(field)
                HostLog.write("focus \(field.map { "\($0.appName) \($0.label)" } ?? "none")")
            }
            focus.onSelectionMoved = { core.bumpEpoch() }
            focus.lastTyping = { core.injector.lastText.withLock { $0 } }
            focus.start()
            // Posted on the main thread when a display is added, removed, rearranged or changes resolution.
            NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    let list = SystemInfo.displays()
                    if list != core.displays.withLock({ $0 }) { HostLog.write("displays \(HostController.describe(list))") }
                    core.displaysChanged(list)
                }
            }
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

    static func describe(_ displays: [DisplayInfo]) -> String {
        displays.map { "\($0.id) \($0.name) \(Int($0.width))x\(Int($0.height))\($0.isMain ? " main" : "")" }.joined(separator: ", ")
    }

    // MARK: Events from the core

    func apply(_ e: HostUIEvent) {
        switch e {
        case .advertising(let a):
            advertising = a
            HostLog.write("advertising \(a)")
        case .sessions(let s):
            sessions = s
            pillHide?.cancel()
            pillHide = nil
            if s.isEmpty {
                let work = DispatchWorkItem { [weak self] in
                    MainActor.assumeIsolated { if self?.sessions.isEmpty == true { self?.windows.hidePill() } }
                }
                pillHide = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
            } else {
                windows.showPill(for: s.first(where: \.active)?.id)
            }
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
        case .code(let waiting, let sessions):
            codeWaiting = waiting
            codeSessions = sessions
        case .codeAnswered(let name, let text):
            codeNote = ("\(name) \(text)", Date())
            windows.pillActivity()
        case .relay(let s):
            relay = s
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
        core?.trust.update(id: phone.id) { phone in
            if on { phone.permissions.insert(p) } else { phone.permissions.remove(p) }
            // Terminal needs Steer and Steer needs Answer (CODE-SET-5); turning one on turns on what it needs.
            if on, p == .codeSteer || p == .codeTerminal || p == .codeWhileLocked { phone.permissions.insert(.codeAnswer) }
            if on, p == .codeTerminal { phone.permissions.insert(.codeSteer) }
            if on, p == .codexReply { phone.permissions.insert(.codexRead) }
            phone.permissions = phone.permissions.normalizedForCode
        }
        core?.permissionsChanged(phoneID: phone.id)
        phones = core?.trust.all ?? []
    }

    /// "Reach this Mac from away" (CONN-29): the relay link on or off.
    var relayEnabled: Bool {
        get { _ = relay; return RelayClient.enabled }
        set {
            HostLane.defaults.set(newValue, forKey: RelayClient.enabledKey)
            core?.relaySettingsChanged()
            HostLog.write("relay \(newValue ? "on" : "off") in Settings")
        }
    }

    /// The relay's "host:port"; an address that does not read as one is not saved.
    func setRelayAddress(_ text: String) -> Bool {
        guard let c = RelayClient.Config(text) else { return false }
        HostLane.defaults.set(c.text, forKey: RelayClient.addressKey)
        core?.relaySettingsChanged()
        return true
    }

    var startsAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
            catch { notice = "Could not change Start at login: \(error.localizedDescription)" }
        }
    }

    var activeSession: SessionSummary? { sessions.first(where: \.active) }

    // MARK: Claude Code (PRD-code CODE-HOST-1, 2)

    func refreshCode() {
        guard let core else { return }
        codeMac = core.code.macView()
        core.code.refreshEnvironment {
            DispatchQueue.main.async { MainActor.assumeIsolated { HostController.shared.codeMac = core.code.macView() } }
        }
    }

    func connectCode(_ file: URL) {
        do {
            try core?.code.connect(file: file) {
                DispatchQueue.main.async { MainActor.assumeIsolated { HostController.shared.refreshCode() } }
            }
            notice = "Claude Code is connected. Sessions already running pick it up when they next act."
        } catch {
            notice = error.localizedDescription
        }
    }

    /// Ferry's progress tool and the CLAUDE.md line, with the owner's click (CODE-PROG-6).
    func addProgressTool() {
        do {
            try core?.code.addProgressTool()
            notice = "Ferry's progress tool is added. New sessions report where the work is; running ones pick it up when restarted."
        } catch {
            notice = error.localizedDescription
        }
        refreshCode()
    }

    func removeCode(_ file: URL) {
        do {
            try core?.code.remove(file: file) {
                DispatchQueue.main.async { MainActor.assumeIsolated { HostController.shared.refreshCode() } }
            }
            notice = "Ferry's hooks were removed. Everything else in the file is as it was."
        } catch {
            notice = error.localizedDescription
        }
    }

    /// Answer at the Mac (lane new-session): the start runs in his own terminal, where Claude Code asks him.
    func answerAtMac(_ a: CodeService.MacAnswer) {
        guard let core else { return }
        core.code.answerAtMac(a.id) { problem in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    HostController.shared.notice = problem ?? "Claude Code asks in the new terminal window. Your answer there starts the session."
                    HostController.shared.codeMac = core.code.macView()
                }
            }
        }
    }

    var codeLine: String {
        guard let m = codeMac else { return codeWaiting > 0 ? "\(codeWaiting) need you" : "Claude Code" }
        if m.claudePath == nil { return "Claude Code not found" }
        if !m.files.allSatisfy(\.connected) { return "Not connected" }
        if codeWaiting > 0 { return codeWaiting == 1 ? "1 needs you" : "\(codeWaiting) need you" }
        return codeSessions == 1 ? "1 session" : "\(codeSessions) sessions"
    }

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

    /// Reads iTerm's Automation answer without asking; with `ask` (only from a button the owner pressed at the Mac),
    /// lets macOS show its prompt (CODE-TTY-15). Off the main thread: the prompt blocks while it is up.
    func refreshITermAutomation(ask: Bool = false) {
        automationQueue.async {
            let s = ITermWriter.automation(ask: ask && ITermChannel.isRunning)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let host = HostController.shared
                    if host.itermAutomation != s { host.itermAutomation = s }
                }
            }
        }
    }
}

/// One Ferry Host per user account. Two would share the trust store, the history and the keychain identity, and
/// the second could not listen anyway. The lock is an flock on a file in the support directory, so it holds however
/// the copy was started and is released when the process ends, even by a crash.
enum SingleInstance {
    enum Claim: Equatable { case acquired, elsewhere, failed(String) }

    struct LockFailed: LocalizedError {
        let why: String
        var errorDescription: String? { "Ferry Host could not lock its folder in Application Support (\(why))." }
    }

    nonisolated(unsafe) private static var held: Int32 = -1

    /// Whether this process may run. A copy that is still quitting (a relaunch after an update) gets 2 s to let go.
    static func claim(in dir: URL) -> Claim {
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            return .failed(error.localizedDescription)
        }
        // Close-on-exec, so a process Ferry Host starts (a Shortcut, an app) never keeps the lock after it quits.
        let fd = open(dir.appendingPathComponent("host.lock").path, O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        guard fd >= 0 else { return .failed(String(cString: strerror(errno))) }
        var waits = 0
        while true {
            if flock(fd, LOCK_EX | LOCK_NB) == 0 {
                held = fd
                return .acquired
            }
            let e = errno
            if e == EINTR { continue }
            // Only a lock someone else holds means another copy; any other error is a real failure.
            guard e == EWOULDBLOCK else {
                close(fd)
                return .failed(String(cString: strerror(e)))
            }
            waits += 1
            if waits >= 20 { break }
            usleep(100_000)
        }
        close(fd)
        return .elsewhere
    }
}

/// A plain log for test runs: ~/Library/Logs/Ferry Host.log.
enum HostLog {
    private static let queue = DispatchQueue(label: "ferry.host.log")
    nonisolated(unsafe) private static var handle: FileHandle? = {
        // Kept across launches so a drop can be explained after a restart; past 1 MB the old log moves to `.1`.
        let fm = FileManager.default
        let url = HostLane.log
        if let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? UInt64, size > 1_048_576 {
            let old = url.appendingPathExtension("1")
            try? fm.removeItem(at: old)
            try? fm.moveItem(at: url, to: old)
        }
        if !fm.fileExists(atPath: url.path) { fm.createFile(atPath: url.path, contents: nil) }
        return try? FileHandle(forWritingTo: url)
    }()

    static func write(_ line: String) {
        let stamp = ISO8601DateFormatter.string(from: Date(), timeZone: .current, formatOptions: [.withInternetDateTime, .withFractionalSeconds])
        queue.async {
            handle?.seekToEndOfFile()
            handle?.write(Data("\(stamp) \(line)\n".utf8))
        }
    }

    /// Waits for every line written so far, for a process about to exit.
    static func flush() {
        queue.sync { try? handle?.synchronize() }
    }
}
