import Foundation
import Network
import Synchronization
import FerryKit

/// Listens for phones: a TCP listener on a fixed port with a neutrally named Bonjour service (PRD PAIR-1).
final class HostServer: @unchecked Sendable {
    static let defaultPort: UInt16 = 47_800
    static let serviceType = "_ferry._tcp"

    enum Advertising: Equatable, Sendable { case starting, advertising, refused(String), failed(String) }

    private let queue = DispatchQueue(label: "ferry.host.server")
    private var listener: NWListener?
    /// Six accepts per source per second leaves room for a route race plus the screen and file channels (CONN-25).
    private var limiter = HandshakeLimiter(overall: 10, perSource: 6)
    private let identity: HostIdentity
    private let onConnection: @Sendable (TCPLink) -> Void
    private let onAdvertising: @Sendable (Advertising) -> Void
    let serviceName: String
    /// The port being listened on, 0 while the listener is not ready. Read from other queues.
    private let current = Mutex<UInt16>(0)
    var port: UInt16 { current.withLock { $0 } }
    /// The port to tell phones, read once, or nil while the listener is not ready.
    var advertisedPort: UInt16? {
        let p = port
        return p == 0 ? nil : p
    }
    /// Which port to ask for. When another app holds the fixed port, the last fallback port is tried before one the
    /// system picks, and a picked one is saved, so the port stays the same across launches for routes a phone
    /// saved away from Bonjour (the welcome tells phones the port).
    private enum Choice { case fixed, saved, any }
    private var choice = Choice.fixed
    private static let savedPortKey = "fallbackPort"
    /// Failures in a row, for the retry delay: 2 s doubling to a minute, back to 2 s once listening.
    private var failures = 0

    init(identity: HostIdentity, onConnection: @escaping @Sendable (TCPLink) -> Void,
         onAdvertising: @escaping @Sendable (Advertising) -> Void) {
        self.identity = identity
        self.onConnection = onConnection
        self.onAdvertising = onAdvertising
        // Neutral name: "Ferry" plus a short ID derived from the host ID, never the computer's name.
        self.serviceName = "Ferry-" + identity.hostID.prefix(4).uppercased()
    }

    func start() {
        queue.async { [self] in
            onAdvertising(.starting)
            do {
                let l: NWListener
                if HostLane.on {
                    // A lane's Debug host: loopback only, its own port, no Bonjour, so no phone but the simulator
                    // pointed at it (`-FerryTestEndpoint`) ever finds it (HostLane).
                    let p = TCPLink.parameters()
                    p.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: HostLane.port) ?? 47_811)
                    p.includePeerToPeer = false
                    l = try NWListener(using: p)
                } else if let p = NWEndpoint.Port(rawValue: wantedPort()), let fixed = try? NWListener(using: TCPLink.parameters(), on: p) {
                    l = fixed
                } else {
                    choice = .any
                    l = try NWListener(using: TCPLink.parameters())
                }
                if !HostLane.on {
                    l.service = NWListener.Service(name: serviceName, type: HostServer.serviceType,
                                                   txtRecord: NWTXTRecord(["v": "\(ferryProtocolVersion)", "id": String(identity.hostID.prefix(8))]))
                }
                l.serviceRegistrationUpdateHandler = { [weak self] change in
                    if case .add = change { self?.onAdvertising(.advertising) }
                }
                l.stateUpdateHandler = { [weak self] state in
                    guard let self else { return }
                    switch state {
                    case .ready:
                        self.failures = 0
                        let port = l.port?.rawValue ?? 0
                        self.current.withLock { $0 = port }
                        if self.choice != .fixed, port != 0, !HostLane.on {
                            HostLane.defaults.set(Int(port), forKey: HostServer.savedPortKey)
                            // A listener built again later (after a failure) asks for this same port.
                            self.choice = .saved
                        }
                        self.onAdvertising(.advertising)
                    case .waiting(let e):
                        self.onAdvertising(.refused("\(e)"))
                    case .failed(let e):
                        self.onAdvertising(.failed("\(e)"))
                        if case .posix(.EADDRINUSE) = e, self.choice != .any {
                            // Not another Ferry Host (the support-directory lock stops a second one at launch), so
                            // waiting would not free the port.
                            self.choice = self.choice == .fixed ? .saved : .any
                            self.restart(after: 0)
                        } else {
                            self.restart(after: self.retryDelay())
                        }
                    default:
                        break
                    }
                }
                l.newConnectionHandler = { [weak self] conn in self?.accept(conn) }
                l.start(queue: queue)
                listener = l
            } catch {
                onAdvertising(.failed("\(error)"))
                restart(after: retryDelay())
            }
        }
    }

    /// 0 asks the system for a free port.
    private func wantedPort() -> UInt16 {
        switch choice {
        case .fixed: return HostServer.defaultPort
        case .saved:
            let saved = HostLane.defaults.integer(forKey: HostServer.savedPortKey)
            if saved > 0, saved <= Int(UInt16.max), UInt16(saved) != HostServer.defaultPort { return UInt16(saved) }
            choice = .any
            return 0
        case .any: return 0
        }
    }

    private func retryDelay() -> Double {
        failures += 1
        return min(60, 2 * pow(2, Double(min(failures, 6) - 1)))
    }

    private func restart(after seconds: Double) {
        current.withLock { $0 = 0 }
        queue.asyncAfter(deadline: .now() + seconds) { [self] in
            listener?.cancel()
            listener = nil
            start()
        }
    }

    private func accept(_ conn: NWConnection) {
        let source: String
        if case let .hostPort(host, _) = conn.endpoint { source = "\(host)" } else { source = "\(conn.endpoint)" }
        guard limiter.allow(source: source, at: ProcessInfo.processInfo.systemUptime) else {
            conn.cancel()
            return
        }
        onConnection(TCPLink(connection: conn, label: "ferry.host.link"))
    }

    /// The Mac's IPv4 addresses on active interfaces, Wi-Fi and Ethernet first, tunnels last (CONN-17).
    static func localAddresses() -> [HostAddress] {
        var out: [HostAddress] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return [] }
        defer { freeifaddrs(ifaddr) }
        var p: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = p {
            defer { p = cur.pointee.ifa_next }
            let flags = Int32(cur.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0, let addr = cur.pointee.ifa_addr else { continue }
            let name = String(cString: cur.pointee.ifa_name)
            let kind: HostAddress.Kind
            if name.hasPrefix("en") { kind = .lan } else if name.hasPrefix("bridge") { kind = .bridge } else if name.hasPrefix("utun") { kind = .tunnel } else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let family = addr.pointee.sa_family
            guard family == UInt8(AF_INET) else { continue }
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                let address = String(decoding: host.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self)
                if !out.contains(where: { $0.address == address }) { out.append(HostAddress(address, kind: kind)) }
            }
        }
        let rank: [HostAddress.Kind: Int] = [.lan: 0, .bridge: 1, .tunnel: 2]
        return out.enumerated().sorted { (rank[$0.element.kind]!, $0.offset) < (rank[$1.element.kind]!, $1.offset) }.map(\.element)
    }
}
