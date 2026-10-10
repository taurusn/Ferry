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
    private var limiter = HandshakeLimiter()
    private let identity: HostIdentity
    private let onConnection: @Sendable (TCPLink) -> Void
    private let onAdvertising: @Sendable (Advertising) -> Void
    let serviceName: String
    private(set) var port: UInt16 = 0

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
                if let p = NWEndpoint.Port(rawValue: HostServer.defaultPort), let fixed = try? NWListener(using: TCPLink.parameters(), on: p) {
                    l = fixed
                } else {
                    l = try NWListener(using: TCPLink.parameters())
                }
                l.service = NWListener.Service(name: serviceName, type: HostServer.serviceType,
                                               txtRecord: NWTXTRecord(["v": "\(ferryProtocolVersion)", "id": String(identity.hostID.prefix(8))]))
                l.serviceRegistrationUpdateHandler = { [weak self] change in
                    if case .add = change { self?.onAdvertising(.advertising) }
                }
                l.stateUpdateHandler = { [weak self] state in
                    guard let self else { return }
                    switch state {
                    case .ready:
                        self.port = l.port?.rawValue ?? 0
                        self.onAdvertising(.advertising)
                    case .waiting(let e):
                        self.onAdvertising(.refused("\(e)"))
                    case .failed(let e):
                        self.onAdvertising(.failed("\(e)"))
                        self.restart(after: 2)
                    default:
                        break
                    }
                }
                l.newConnectionHandler = { [weak self] conn in self?.accept(conn) }
                l.start(queue: queue)
                listener = l
            } catch {
                onAdvertising(.failed("\(error)"))
                restart(after: 2)
            }
        }
    }

    private func restart(after seconds: Double) {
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

    /// The Mac's addresses on active interfaces, for the pairing QR code.
    static func localAddresses() -> [String] {
        var out: [String] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return [] }
        defer { freeifaddrs(ifaddr) }
        var p: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = p {
            defer { p = cur.pointee.ifa_next }
            let flags = Int32(cur.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0, let addr = cur.pointee.ifa_addr else { continue }
            let name = String(cString: cur.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("bridge") || name.hasPrefix("utun") else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let family = addr.pointee.sa_family
            guard family == UInt8(AF_INET) else { continue }
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                out.append(String(decoding: host.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self))
            }
        }
        return out
    }
}
