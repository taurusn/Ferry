import AppKit
import CoreGraphics
import Synchronization

/// "Local input wins" (PRD HOST-5): when the Mac's own keyboard, mouse or trackpad is used, phone input pauses
/// for a moment. Ferry posts at the session tap; the per-type hardware idle counters then move only for real
/// hardware, and for Ferry's own media keys (HID tap), which are ignored here.
final class LocalInputMonitor: @unchecked Sendable {
    static let holdOff: TimeInterval = 2

    private let queue = DispatchQueue(label: "ferry.host.localinput")
    private var timer: DispatchSourceTimer?
    private let injector: Injector
    private let onLocalInput: @Sendable () -> Void
    let pausedUntil = Mutex<TimeInterval>(0)

    init(injector: Injector, onLocalInput: @escaping @Sendable () -> Void) {
        self.injector = injector
        self.onLocalInput = onLocalInput
    }

    func start() {
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(20))
        t.setEventHandler { [weak self] in self?.tick() }
        timer = t
        t.resume()
    }

    /// Per-type counters only: injected events reset the "any event" counter when they move the pointer, but
    /// leave these alone (measured on this Mac, 2026-10-10).
    static let hardwareTypes: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseDragged, .rightMouseDown,
                                               .rightMouseDragged, .otherMouseDown, .scrollWheel, .keyDown, .flagsChanged]

    private func tick() {
        let idle = LocalInputMonitor.hardwareTypes
            .map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }
            .min() ?? .infinity
        guard idle < 0.12 else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let wasPaused = isPaused(at: now)
        pausedUntil.withLock { $0 = now + LocalInputMonitor.holdOff }
        if !wasPaused { onLocalInput() }
    }

    func isPaused(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
        pausedUntil.withLock { now < $0 }
    }
}

/// Screen lock and sleep (PRD CONN-7, CONN-8).
final class SessionStateMonitor: @unchecked Sendable {
    let locked = Mutex<Bool>(SessionStateMonitor.readLocked())
    private let onLockChange: @Sendable (Bool) -> Void
    private let onSleep: @Sendable () -> Void
    private var tokens: [NSObjectProtocol] = []

    init(onLockChange: @escaping @Sendable (Bool) -> Void, onSleep: @escaping @Sendable () -> Void) {
        self.onLockChange = onLockChange
        self.onSleep = onSleep
    }

    func start() {
        let dnc = DistributedNotificationCenter.default()
        tokens.append(dnc.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: nil) { [weak self] _ in
            self?.set(true)
        })
        tokens.append(dnc.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: nil) { [weak self] _ in
            self?.set(false)
        })
        let wc = NSWorkspace.shared.notificationCenter
        tokens.append(wc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: nil) { [weak self] _ in
            self?.onSleep()
        })
        tokens.append(wc.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: nil) { [weak self] _ in
            self?.set(true)
        })
        tokens.append(wc.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: nil) { [weak self] _ in
            self?.set(SessionStateMonitor.readLocked())
        })
    }

    private func set(_ value: Bool) {
        let changed = locked.withLock { old -> Bool in
            defer { old = value }
            return old != value
        }
        if changed { onLockChange(value) }
    }

    /// Undocumented: the session dictionary carries this key only while the screen is locked (PRD HOST-10).
    static func readLocked() -> Bool {
        guard let d = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
        if let v = d["CGSSessionScreenIsLocked"] as? Bool { return v }
        if let v = d["CGSSessionScreenIsLocked"] as? Int { return v != 0 }
        return false
    }
}
