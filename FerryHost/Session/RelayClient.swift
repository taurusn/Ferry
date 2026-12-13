import Foundation
import Network
import Synchronization
import FerryKit

/// Ferry Host's link to the Ferry relay (CONN-29, docs/design/away-relay.md). While "Reach this Mac from away" is on,
/// it keeps one outgoing connection registered with the Mac's secret; each `OPEN` the relay sends becomes a fresh
/// connection that Ferry Host treats as an incoming one, marked away, so Noise IK and the per-phone permissions decide
/// everything as for a phone on the local network. The secret never leaves this Mac; phones get only the dial ID.
final class RelayClient: @unchecked Sendable {
    enum Status: Equatable, Sendable {
        case off
        case connecting
        case registered
        /// The relay answered `NO`, with its words (an unknown Mac carries its dial ID for the allowlist).
        case refused(String)
        /// The relay could not be reached; retrying.
        case failed(String)
    }

    struct Config: Equatable, Sendable {
        var host: String
        var port: UInt16

        /// "host:port", a hostname or IPv4 address.
        init?(_ text: String) {
            let t = text.trimmingCharacters(in: .whitespaces)
            guard let colon = t.lastIndex(of: ":"), let port = UInt16(t[t.index(after: colon)...]), port > 0 else { return nil }
            let host = String(t[..<colon])
            guard !host.isEmpty, host.count <= 253, !host.contains(" ") else { return nil }
            self.host = host
            self.port = port
        }

        var text: String { "\(host):\(port)" }
    }

    /// Hatim's relay on SEET (Frankfurt), docs/design/away-relay.md.
    static let defaultAddress = "57.129.119.244:47900"
    static let enabledKey = "relayEnabled"
    static let addressKey = "relayAddress"
    /// The relay pings every 20 s; nothing for this long means the connection is gone.
    static let silence: TimeInterval = 50
    /// An `OK` must come this soon after connecting.
    static let registerTimeout: TimeInterval = 10
    /// Opens a second, and dial-backs in flight (each is given the 5 s handshake time plus a second).
    static let opensPerSecond = 6
    static let maxDialing = 16

    static var enabled: Bool { HostLane.defaults.bool(forKey: enabledKey) }
    static var address: String { HostLane.defaults.string(forKey: addressKey) ?? defaultAddress }
    static var config: Config? { enabled ? Config(address) : nil }

    let dial: String
    private let secret: Data
    private let queue = DispatchQueue(label: "ferry.host.relay")
    private let onLink: @Sendable (TCPLink) -> Void
    private let onStatus: @Sendable (Status) -> Void
    private let state = Mutex<Status>(.off)
    private var control: NWConnection?
    private var current: Config?
    private var generation = 0
    private var buffer = Data()
    private var failures = 0
    private var lastHeard: TimeInterval = 0
    private var connectedAt: TimeInterval = 0
    private var retry: DispatchWorkItem?
    private var watchdog: DispatchSourceTimer?
    private let pathMonitor = NWPathMonitor()
    private var pathDebounce: DispatchWorkItem?
    /// The monitor reports the current path once at start; only later changes matter.
    private var sawFirstPath = false
    private var openSecond = -1
    private var opensInSecond = 0
    private var dialing = 0

    var status: Status { state.withLock { $0 } }

    /// The route phones get while the relay is on: known from the settings and the secret, before any registration.
    var route: RelayRoute? {
        guard let c = RelayClient.config else { return nil }
        return RelayRoute(host: c.host, port: c.port, dial: dial)
    }

    init(supportDirectory: URL, onLink: @escaping @Sendable (TCPLink) -> Void, onStatus: @escaping @Sendable (Status) -> Void) {
        secret = RelayClient.loadOrCreateSecret(in: supportDirectory)
        dial = RelayWire.dialID(secret: secret)
        self.onLink = onLink
        self.onStatus = onStatus
    }

    /// 32 random bytes in `relay-secret` (mode 600) beside the trust store; made once.
    private static func loadOrCreateSecret(in dir: URL) -> Data {
        let url = dir.appendingPathComponent("relay-secret")
        if let d = try? Data(contentsOf: url), d.count == RelayWire.secretBytes { return d }
        var bytes = [UInt8](repeating: 0, count: RelayWire.secretBytes)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let d = Data(bytes)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: url.path, contents: d, attributes: [.posixPermissions: 0o600])
        return d
    }

    func start() {
        queue.async { [self] in
            pathMonitor.pathUpdateHandler = { [weak self] path in self?.pathChanged(path) }
            pathMonitor.start(queue: queue)
            let t = DispatchSource.makeTimerSource(queue: queue)
            t.schedule(deadline: .now() + 5, repeating: 5, leeway: .seconds(1))
            t.setEventHandler { [weak self] in self?.check() }
            watchdog = t
            t.resume()
            apply()
        }
    }

    /// Settings changed: connect, reconnect to a new address, or stop.
    func reload() {
        queue.async { [self] in
            failures = 0
            apply()
        }
    }

    // MARK: Control connection (call on `queue`)

    private func apply() {
        let config = RelayClient.config
        guard let config else {
            stop()
            set(.off)
            return
        }
        if config != current || control == nil { connect(config) }
    }

    private func stop() {
        retry?.cancel()
        retry = nil
        generation += 1
        control?.cancel()
        control = nil
        current = nil
        buffer = Data()
    }

    private func connect(_ config: Config) {
        stop()
        current = config
        let gen = generation
        let params = TCPLink.parameters(serviceClass: .responsiveData)
        params.includePeerToPeer = false
        guard let port = NWEndpoint.Port(rawValue: config.port) else { return }
        let conn = NWConnection(host: NWEndpoint.Host(config.host), port: port, using: params)
        control = conn
        connectedAt = now
        lastHeard = now
        set(.connecting)
        conn.stateUpdateHandler = { [weak self] st in
            guard let self else { return }
            switch st {
            case .ready:
                HostLog.write("relay connected to \(config.text)")
                conn.send(content: RelayWire.hostLine(secret: self.secret), completion: .contentProcessed { [weak self] e in
                    if let e { self?.fail(gen, "\(e)") }
                })
            case .waiting(let e), .failed(let e):
                self.fail(gen, "\(e)")
            default:
                break
            }
        }
        receive(conn, gen)
        conn.start(queue: queue)
    }

    private func receive(_ conn: NWConnection, _ gen: Int) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, done, error in
            guard let self, gen == self.generation else { return }
            if let data, !data.isEmpty {
                self.lastHeard = self.now
                self.buffer.append(data)
                while let nl = self.buffer.firstIndex(of: 0x0A) {
                    let line = String(decoding: self.buffer[self.buffer.startIndex..<nl], as: UTF8.self)
                    self.buffer.removeSubrange(self.buffer.startIndex...nl)
                    self.handle(RelayWire.parse(Substring(line)), gen)
                    if gen != self.generation { return }
                }
                if self.buffer.count > 1024 { self.fail(gen, "the relay sent a line that is too long"); return }
            }
            if let error { self.fail(gen, "\(error)"); return }
            if done { self.fail(gen, "the relay closed the connection"); return }
            self.receive(conn, gen)
        }
    }

    private func handle(_ line: RelayWire.Line, _ gen: Int) {
        switch line {
        case .ok(let dial):
            failures = 0
            HostLog.write("relay registered dial=\(dial.prefix(6)) after=\(Int((now - connectedAt) * 1000))ms")
            set(.registered)
        case .no(let reason):
            HostLog.write("relay refused: \(reason)")
            // An allowlist can change on the relay: ask again in a minute.
            generation += 1
            control?.cancel()
            control = nil
            set(.refused(reason))
            schedule(after: 60)
        case .open(let cid):
            dialBack(cid)
        case .ping:
            control?.send(content: Data("PONG\n".utf8), completion: .contentProcessed { _ in })
        case .pong, .unknown:
            break
        }
    }

    /// One `OPEN`: a new connection to the relay that carries the phone's channel (CONN-29).
    private func dialBack(_ cid: String) {
        guard let config = current, let port = NWEndpoint.Port(rawValue: config.port) else { return }
        let second = Int(now)
        if second != openSecond { openSecond = second; opensInSecond = 0 }
        guard opensInSecond < RelayClient.opensPerSecond, dialing < RelayClient.maxDialing else {
            HostLog.write("relay open dropped: too many at once")
            return
        }
        opensInSecond += 1
        dialing += 1
        queue.asyncAfter(deadline: .now() + 6) { [weak self] in self?.dialing -= 1 }
        let link = TCPLink(endpoint: .hostPort(host: NWEndpoint.Host(config.host), port: port), serviceClass: .interactiveVoice,
                           preamble: RelayWire.acceptLine(cid: cid), label: "ferry.host.relay.link")
        onLink(link)
    }

    private func fail(_ gen: Int, _ why: String) {
        guard gen == generation else { return }
        generation += 1
        control?.cancel()
        control = nil
        failures += 1
        let delay = min(30, pow(2, Double(min(failures, 6) - 1)))
        HostLog.write("relay lost: \(why); again in \(Int(delay))s")
        set(.failed(why))
        schedule(after: delay)
    }

    private func schedule(after seconds: TimeInterval) {
        retry?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.retry = nil
            if let c = RelayClient.config { self.connect(c) }
        }
        retry = work
        queue.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// Silence or a registration that never came: start over.
    private func check() {
        guard control != nil else { return }
        switch status {
        case .connecting where now - connectedAt > RelayClient.registerTimeout:
            fail(generation, "no answer from the relay")
        case .registered where now - lastHeard > RelayClient.silence:
            fail(generation, "the relay went quiet")
        default:
            break
        }
    }

    /// A new network (Wi-Fi joined, cable in, Zscaler up): the old connection may be dead without knowing it.
    private func pathChanged(_ path: NWPath) {
        guard sawFirstPath else { sawFirstPath = true; return }
        pathDebounce?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, path.status == .satisfied, RelayClient.config != nil else { return }
            HostLog.write("relay network changed: reconnecting")
            self.failures = 0
            if let c = RelayClient.config { self.connect(c) }
        }
        pathDebounce = work
        queue.asyncAfter(deadline: .now() + 1, execute: work)
    }

    private func set(_ s: Status) {
        let changed = state.withLock { old in
            defer { old = s }
            return old != s
        }
        if changed { onStatus(s) }
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
}
