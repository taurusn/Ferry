import Foundation
import Network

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

    public init(connection: NWConnection, label: String = "ferry.link") {
        self.connection = connection
        self.queue = DispatchQueue(label: label)
    }

    /// Opens an outgoing TCP connection with no-delay and keepalive.
    public convenience init(endpoint: NWEndpoint, serviceClass: NWParameters.ServiceClass = .interactiveVoice) {
        self.init(connection: NWConnection(to: endpoint, using: TCPLink.parameters(serviceClass: serviceClass)))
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

    public var remoteDescription: String { "\(connection.endpoint)" }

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
        }
    }

    private func receiveLoop(_ onReceive: @escaping @Sendable (Data) -> Void) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] data, _, isComplete, error in
            guard let self else { return }
            if let data, !data.isEmpty { onReceive(data) }
            if let error { self.finish(error); return }
            if isComplete { self.finish(nil); return }
            if !self.closed { self.receiveLoop(onReceive) }
        }
    }

    private func finish(_ error: Error?) {
        guard !closed else { return }
        closed = true
        connection.cancel()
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
