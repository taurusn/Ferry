import Foundation
import Synchronization

/// Keeps a control channel honest (PRD CONN-14): pings from its own queue every 0.25 s and reports how long the Mac
/// has been silent, judged by bytes received on the link's queue. Neither depends on the app's main thread, so a hang
/// there cannot look like a dead network. A tick that itself runs late (this queue was starved) only re-arms.
public final class LinkLiveness: @unchecked Sendable {
    public enum Stage: Int, Sendable, Comparable, CustomStringConvertible {
        /// Bytes arrived within the suspect threshold.
        case alive
        /// Quiet past the suspect threshold: prepare a replacement, change nothing on screen.
        case suspect
        /// Quiet for 1.5 s: say Reconnecting; a ready replacement takes over.
        case dead
        /// Quiet for 8 s: give the old link up.
        case hard

        public static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
        public var description: String { ["alive", "suspect", "dead", "hard"][rawValue] }
    }

    public static let interval: TimeInterval = 0.25
    public static let minimumSuspect: TimeInterval = 0.75
    public static let deadAfter: TimeInterval = 1.5
    public static let hardAfter: TimeInterval = 8

    private let queue = DispatchQueue(label: "ferry.liveness")
    private let lastReceived: @Sendable () -> TimeInterval
    private let now: @Sendable () -> TimeInterval
    private let sendPing: @Sendable (Ping) -> Void
    private let report: @Sendable (Stage, TimeInterval) -> Void
    private var timer: DispatchSourceTimer?
    private var stage: Stage = .alive
    private var pingID: UInt32 = 0
    private var lastTick: TimeInterval?
    private let suspectBox = Mutex<TimeInterval>(LinkLiveness.minimumSuspect)

    /// - Parameters:
    ///   - lastReceived: when bytes last arrived (`TCPLink.lastReceived`).
    ///   - sendPing: puts a ping on the channel; the Mac answers each with a pong.
    ///   - report: called on this object's queue with each new stage and the silence that caused it.
    public init(lastReceived: @escaping @Sendable () -> TimeInterval,
                now: @escaping @Sendable () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
                sendPing: @escaping @Sendable (Ping) -> Void,
                report: @escaping @Sendable (Stage, TimeInterval) -> Void) {
        self.lastReceived = lastReceived
        self.now = now
        self.sendPing = sendPing
        self.report = report
    }

    /// The suspect threshold: max(0.75 s, four times the recent p95 round trip), so a slow but steady link (peer-to-peer
    /// Wi-Fi) is not suspected for its normal delay.
    public var suspectAfter: TimeInterval {
        get { suspectBox.withLock { $0 } }
        set { suspectBox.withLock { $0 = min(max(LinkLiveness.minimumSuspect, newValue), LinkLiveness.deadAfter - 0.25) } }
    }

    public func start() {
        queue.async { [self] in
            guard timer == nil else { return }
            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now(), repeating: LinkLiveness.interval, leeway: .milliseconds(20))
            t.setEventHandler { [weak self] in self?.tick() }
            timer = t
            t.resume()
        }
    }

    public func stop() {
        queue.async { [self] in
            timer?.cancel()
            timer = nil
        }
    }

    /// One period: ping, then judge the silence. Public for tests, which drive it with their own clock.
    public func tick() {
        let t = now()
        defer { lastTick = t }
        pingID &+= 1
        sendPing(Ping(id: pingID, phoneSent: monotonicNanos()))
        // This queue was starved (the whole app stalled): the silence measured now is ours, not the Mac's.
        if let last = lastTick, t - last > LinkLiveness.interval * 3 { return }
        let silent = t - lastReceived()
        let next: Stage
        if silent >= LinkLiveness.hardAfter { next = .hard }
        else if silent >= LinkLiveness.deadAfter { next = .dead }
        else if silent >= suspectAfter { next = .suspect }
        else { next = .alive }
        guard next != stage else { return }
        stage = next
        report(next, silent)
    }
}
