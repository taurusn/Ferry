import Synchronization
import Foundation

/// Facts about a finished handshake.
public struct ChannelInfo: Sendable, Equatable {
    /// The Noise handshake hash: channel binding and the source of the pairing match code.
    public var handshakeHash: Data
    /// The other device's long-term public key, as proven by the handshake.
    public var remoteStaticKey: Data
}

public enum ChannelError: Error, Equatable, Sendable {
    case handshakeTimeout
    case handshakeFailed(String)
    case rejectedPeer
    case notReady
    case closed
    case protocolError(String)
}

/// A Noise IK channel over a byte link: handshake, then encrypted, framed messages.
///
/// The initiator (the phone) knows the responder's (the Mac's) public key in advance. All state lives on one
/// serial queue; callbacks run on that queue, in order.
public final class SecureChannel: @unchecked Sendable {
    /// The initiator knows its role and the responder's key; the responder learns the role from the first
    /// byte (a cleartext role tag that the prologue then binds, so a changed tag breaks the handshake).
    public enum Side: Sendable { case initiator(role: ChannelRole, remoteStatic: Data), responder(allowed: Set<ChannelRole>) }

    public struct Handlers: Sendable {
        /// Responder only: decide whether a proven peer key may continue in this role (for example, is it paired?).
        public var authorize: @Sendable (ChannelRole, Data) -> Bool
        public var ready: @Sendable (ChannelInfo) -> Void
        /// Frames before `attach(frames:closed:)`, if the owner wants them here instead.
        public var frame: (@Sendable (Frame) -> Void)?
        public var closed: @Sendable (Error?) -> Void

        public init(authorize: @escaping @Sendable (ChannelRole, Data) -> Bool = { _, _ in true },
                    ready: @escaping @Sendable (ChannelInfo) -> Void = { _ in },
                    frame: (@Sendable (Frame) -> Void)? = nil,
                    closed: @escaping @Sendable (Error?) -> Void = { _ in }) {
            self.authorize = authorize
            self.ready = ready
            self.frame = frame
            self.closed = closed
        }
    }

    /// Largest plaintext in one Noise message.
    public static let maxNoisePlaintext = 65_519

    private let roleBox = Mutex<ChannelRole?>(nil)
    /// The channel's role: known up front for the initiator, from the role tag for the responder.
    public var role: ChannelRole? { roleBox.withLock { $0 } }
    private let link: ByteLink
    private let localStatic: NoiseKeyPair
    private let queue: DispatchQueue
    private let side: Side
    private let handshakeTimeout: TimeInterval

    private var handshake: NoiseHandshake?
    private var transport: NoiseTransport?
    private var streamDecoder = NoiseStreamDecoder()
    private var frameDecoder = FrameDecoder()
    private var handlers = Handlers()
    private var frameSink: (@Sendable (Frame) -> Void)?
    private var buffered: [Frame] = []
    private var bufferedBytes = 0
    /// Most bytes of frames held for an owner that has not attached yet.
    public static let maxBufferedBytes = 1_048_576
    private var finished = false
    private let infoBox = Mutex<ChannelInfo?>(nil)
    /// Facts about the finished handshake, readable from any thread.
    public var info: ChannelInfo? { infoBox.withLock { $0 } }

    public init(link: ByteLink, side: Side, localStatic: NoiseKeyPair,
                handshakeTimeout: TimeInterval = 5, label: String = "ferry.channel") throws {
        self.link = link
        self.side = side
        self.localStatic = localStatic
        self.handshakeTimeout = handshakeTimeout
        self.queue = DispatchQueue(label: label)
        if case let .initiator(role, remoteStatic) = side {
            roleBox.withLock { $0 = role }
            handshake = try NoiseHandshake(pattern: .IK, role: .initiator, prologue: role.prologue,
                                           localStatic: localStatic, remoteStatic: remoteStatic)
        }
    }

    /// One-byte cleartext role tags sent before the handshake.
    static let roleTags: [ChannelRole: UInt8] = [.pair: 1, .control: 2, .video: 3, .bulk: 4]

    public func start(_ handlers: Handlers) {
        queue.async { [self] in
            if finished {
                handlers.closed(ChannelError.closed)
                return
            }
            self.handlers = handlers
            link.start(
                onReceive: { [weak self] data in
                    guard let self else { return }
                    self.queue.async { self.received(data) }
                },
                onClose: { [weak self] error in
                    guard let self else { return }
                    self.queue.async { self.end(error ?? ChannelError.closed) }
                }
            )
            if case let .initiator(role, _) = side {
                do {
                    let msg1 = try handshake!.writeMessage(payload: Data())
                    var out = Data([SecureChannel.roleTags[role]!])
                    out.append(NoiseFramer.frame(msg1))
                    link.send(out)
                } catch {
                    end(ChannelError.handshakeFailed("\(error)"))
                    return
                }
            }
            queue.asyncAfter(deadline: .now() + handshakeTimeout) { [weak self] in
                guard let self, self.transport == nil, !self.finished else { return }
                self.end(ChannelError.handshakeTimeout)
            }
        }
    }

    /// Sends a frame, splitting it across Noise messages when it is larger than one.
    public func send(_ frame: Frame) {
        queue.async { [self] in
            guard !finished else { return }
            guard transport != nil else { end(ChannelError.notReady); return }
            if let out = sealed(frame) { link.send(out) }
        }
    }

    public func close() {
        queue.async { [self] in end(nil) }
    }

    /// Encodes and seals a frame across as many Noise messages as it needs. Runs on `queue`. A frame over its
    /// type's size limit is refused here, before it can make the other side drop the channel.
    private func sealed(_ frame: Frame) -> Data? {
        guard frame.payload.count <= frame.type.maxPayload else { return nil }
        let bytes = frame.encoded()
        var offset = 0
        do {
            var out = Data()
            while offset < bytes.count {
                let stop = min(offset + SecureChannel.maxNoisePlaintext, bytes.count)
                out.append(NoiseFramer.frame(try transport!.seal(bytes.subdata(in: offset..<stop))))
                offset = stop
            }
            return out
        } catch {
            end(ChannelError.protocolError("seal: \(error)"))
            return nil
        }
    }

    /// Sends a frame, then closes once it is on its way.
    /// Sends a frame, then closes once its bytes have left (or after 2 s at most), so a final result such as a
    /// pairing decision is never cut off by the close.
    public func send(_ frame: Frame, thenClose: Bool) {
        guard thenClose else { send(frame); return }
        queue.async { [self] in
            guard !finished, transport != nil else { end(nil); return }
            guard let out = sealed(frame) else { return }
            let once = Mutex(false)
            let finish: @Sendable () -> Void = { [weak self] in
                guard once.withLock({ done in defer { done = true }; return !done }), let self else { return }
                self.queue.async { self.end(nil) }
            }
            link.send(out, completion: finish)
            queue.asyncAfter(deadline: .now() + 2, execute: finish)
        }
    }

    /// Routes frames (and the close) to a new owner. Frames that arrived before this call are delivered first,
    /// so a hello sent right after the handshake is never lost.
    public func attach(frames: @escaping @Sendable (Frame) -> Void, closed: @escaping @Sendable (Error?) -> Void) {
        queue.async { [self] in
            let early = buffered
            buffered = []
            bufferedBytes = 0
            if finished {
                // Already over: deliver what came, then the close, and keep no reference to the owner's closures.
                early.forEach(frames)
                closed(ChannelError.closed)
                return
            }
            handlers.closed = closed
            frameSink = frames
            early.forEach(frames)
        }
    }

    private func received(_ data: Data) {
        guard !finished else { return }
        var data = data
        if handshake == nil, transport == nil, case let .responder(allowed) = side {
            // The first byte names the role; build the handshake with that role's prologue.
            guard let tag = data.first,
                  let role = SecureChannel.roleTags.first(where: { $0.value == tag })?.key,
                  allowed.contains(role) else {
                end(ChannelError.rejectedPeer)
                return
            }
            data = data.dropFirst()
            roleBox.withLock { $0 = role }
            do {
                handshake = try NoiseHandshake(pattern: .IK, role: .responder, prologue: role.prologue,
                                               localStatic: localStatic, remoteStatic: nil)
            } catch {
                end(ChannelError.handshakeFailed("\(error)"))
                return
            }
            if data.isEmpty { return }
        }
        let messages: [Data]
        do {
            messages = try streamDecoder.append(Data(data))
        } catch {
            end(ChannelError.protocolError("stream: \(error)"))
            return
        }
        for message in messages {
            guard !finished else { return }
            if transport == nil {
                handshakeMessage(message)
            } else {
                transportMessage(message)
            }
        }
    }

    private func handshakeMessage(_ message: Data) {
        guard let hs = handshake else { return }
        do {
            _ = try hs.readMessage(message)
            if case .responder = side {
                guard let peer = hs.remoteStaticKey, let role, handlers.authorize(role, peer) else {
                    handshake = hs
                    end(ChannelError.rejectedPeer)
                    return
                }
                let msg2 = try hs.writeMessage(payload: Data())
                link.send(NoiseFramer.frame(msg2))
            }
            guard hs.isComplete, let peer = hs.remoteStaticKey else {
                handshake = hs
                end(ChannelError.handshakeFailed("incomplete"))
                return
            }
            let hash = hs.handshakeHash
            transport = try hs.finish()
            handshake = nil
            let info = ChannelInfo(handshakeHash: hash, remoteStaticKey: peer)
            infoBox.withLock { $0 = info }
            handlers.ready(info)
        } catch {
            end(ChannelError.handshakeFailed("\(error)"))
        }
    }

    private func transportMessage(_ message: Data) {
        do {
            let plain = try transport!.open(message)
            for frame in try frameDecoder.append(plain) {
                // The attached sink gets every frame; until it exists, frames wait in a buffer capped by bytes.
                // A start handler, when given, also sees each frame as it arrives (the apps pass none).
                if let frameSink {
                    frameSink(frame)
                } else if bufferedBytes + frame.payload.count <= SecureChannel.maxBufferedBytes {
                    buffered.append(frame)
                    bufferedBytes += frame.payload.count
                } else {
                    end(ChannelError.protocolError("too much before attach"))
                    return
                }
                handlers.frame?(frame)
                if finished { return }
            }
        } catch {
            end(ChannelError.protocolError("\(error)"))
        }
    }

    private func end(_ error: Error?) {
        guard !finished else { return }
        finished = true
        transport = nil
        handshake = nil
        link.close()
        handlers.closed(error)
        handlers = Handlers()
        // The owner's frame closure usually captures this channel; dropping it ends that cycle (Codex C3/C4 review 8).
        // Frames not yet delivered stay: a later attach() still gets them, then the close.
        frameSink = nil
    }
}

extension SecureChannel {
    /// Encodes a JSON frame and sends it.
    public func send<T: Encodable>(_ type: FrameType, json value: T) {
        do {
            send(Frame(type, try WireJSON.encode(value)))
        } catch {
            close()
        }
    }
}
