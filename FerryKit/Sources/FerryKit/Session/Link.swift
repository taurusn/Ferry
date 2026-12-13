import Foundation
import Network
import Synchronization

/// A reliable, ordered byte pipe: TCP in the apps, memory in tests.
public protocol ByteLink: AnyObject, Sendable {
    /// Starts delivery. Handlers are called on the link's own queue, in order, never concurrently.
    func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void)
    func send(_ data: Data)
    /// Sends, then calls `completion` once the bytes have left this process (or the link failed).
    func send(_ data: Data, completion: @escaping @Sendable () -> Void)
    func close()
    /// A short human description of the far end, for logs.
    var remoteDescription: String { get }
}

extension ByteLink {
    public func send(_ data: Data, completion: @escaping @Sendable () -> Void) {
        send(data)
        completion()
    }
}

/// `ByteLink` over a Network.framework TCP connection.
public final class TCPLink: ByteLink, @unchecked Sendable {
    public let connection: NWConnection
    private let queue: DispatchQueue
    private var closed = false
    private var onClose: (@Sendable (Error?) -> Void)?
    private let receivedAt = Mutex<TimeInterval>(ProcessInfo.processInfo.systemUptime)

    /// Bytes sent first, before anything the link's owner sends: the relay's DIAL or ACCEPT line (CONN-28, CONN-29).
    private let preamble: Data?

    public init(connection: NWConnection, label: String = "ferry.link", preamble: Data? = nil) {
        self.connection = connection
        self.queue = DispatchQueue(label: label)
        self.preamble = preamble
    }

    /// True when this link runs through the Ferry relay.
    public var throughRelay: Bool { preamble != nil }

    /// System uptime when bytes last arrived, stamped on the link's own queue as they arrive, so a hang elsewhere in
    /// the app cannot make a live link look silent (PRD CONN-14). Starts at the link's creation.
    public var lastReceived: TimeInterval { receivedAt.withLock { $0 } }

    /// Network.framework's view of this connection's path: `viable` false means it cannot move data right now;
    /// `better` true means a better path exists and a new connection would use it (PRD CONN-16).
    public func watchPath(viable: @escaping @Sendable (Bool) -> Void, better: @escaping @Sendable (Bool) -> Void) {
        queue.async { [self] in
            guard !closed else { return }
            connection.viabilityUpdateHandler = { v in viable(v) }
            connection.betterPathUpdateHandler = { b in better(b) }
        }
    }

    /// Opens an outgoing TCP connection with no-delay and keepalive. `prohibitCellular` keeps a LAN route off the
    /// cellular network, where it could only hang until the timeout (PRD CONN-15).
    public convenience init(endpoint: NWEndpoint, serviceClass: NWParameters.ServiceClass = .interactiveVoice, prohibitCellular: Bool = false,
                            preamble: Data? = nil, label: String = "ferry.link") {
        let p = TCPLink.parameters(serviceClass: serviceClass)
        if prohibitCellular { p.prohibitedInterfaceTypes = [.cellular] }
        // The relay is on the internet: never over the peer-to-peer radio, which only reaches nearby devices.
        if preamble != nil { p.includePeerToPeer = false }
        self.init(connection: NWConnection(to: endpoint, using: p), label: label, preamble: preamble)
    }

    public static func parameters(serviceClass: NWParameters.ServiceClass = .interactiveVoice) -> NWParameters {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 2
        tcp.keepaliveInterval = 1
        tcp.keepaliveCount = 3
        tcp.connectionTimeout = 4
        let p = NWParameters(tls: nil, tcp: tcp)
        p.serviceClass = serviceClass
        p.includePeerToPeer = true
        return p
    }

    public var remoteDescription: String { preamble != nil ? "relay" : "\(connection.endpoint)" }

    /// The address the connection actually reached, once ready: for a Bonjour service this is the resolved address
    /// on the chosen interface, so other channels can follow the same route (PRD CONN-15).
    public var effectiveRemote: NWEndpoint? { connection.currentPath?.remoteEndpoint }

    /// Which way the connection runs, for connection logs: "awdl0/other fe80::1%awdl0.51234 > fe80::2%awdl0.47800".
    public var pathSummary: String {
        guard let path = connection.currentPath else { return "no-path" }
        // The interface in use is the available one whose type the path uses; the first in the list is only a preference.
        let used = path.availableInterfaces.first { path.usesInterfaceType($0.type) } ?? path.availableInterfaces.first
        let iface = used.map { "\($0.name)/\(TCPLink.kind($0.type))" } ?? "?"
        let local = path.localEndpoint.map { "\($0)" } ?? "?"
        let remote = path.remoteEndpoint.map { "\($0)" } ?? "?"
        let flags = (path.isExpensive ? " expensive" : "") + (path.isConstrained ? " constrained" : "")
        return "\(preamble != nil ? "relay " : "")\(iface) \(local) > \(remote)\(flags)"
    }

    static func kind(_ type: NWInterface.InterfaceType) -> String {
        switch type {
        case .wifi: "wifi"
        case .cellular: "cellular"
        case .wiredEthernet: "wired"
        case .loopback: "loopback"
        case .other: "other"
        @unknown default: "unknown"
        }
    }

    public func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void) {
        queue.async { [self] in
            self.onClose = onClose
            connection.stateUpdateHandler = { [weak self] state in
                guard let self else { return }
                switch state {
                case .failed(let e): self.finish(e)
                case .cancelled: self.finish(nil)
                case .waiting(let e): self.finish(e)
                default: break
                }
            }
            receiveLoop(onReceive)
            connection.start(queue: queue)
            // Queued sends run in order, so the preamble always leads.
            if let preamble {
                connection.send(content: preamble, completion: .contentProcessed { [weak self] error in
                    if let error { self?.finish(error) }
                })
            }
        }
    }

    private func receiveLoop(_ onReceive: @escaping @Sendable (Data) -> Void) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                self.receivedAt.withLock { $0 = ProcessInfo.processInfo.systemUptime }
                onReceive(data)
            }
            if let error { self.finish(error); return }
            if isComplete { self.finish(nil); return }
            if !self.closed { self.receiveLoop(onReceive) }
        }
    }

    private func finish(_ error: Error?) {
        guard !closed else { return }
        closed = true
        connection.cancel()
        // Handlers capture their owners; a finished link lets them go.
        connection.viabilityUpdateHandler = nil
        connection.betterPathUpdateHandler = nil
        onClose?(error)
        onClose = nil
    }

    public func send(_ data: Data) {
        queue.async { [self] in
            guard !closed else { return }
            connection.send(content: data, completion: .contentProcessed { [weak self] error in
                if let error { self?.finish(error) }
            })
        }
    }

    public func send(_ data: Data, completion: @escaping @Sendable () -> Void) {
        queue.async { [self] in
            guard !closed else { completion(); return }
            connection.send(content: data, completion: .contentProcessed { [weak self] error in
                if let error { self?.finish(error) }
                completion()
            })
        }
    }

    public func close() {
        queue.async { [self] in finish(nil) }
    }
}
