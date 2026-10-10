import Foundation
import Testing
@testable import FerryKit

/// Why a channel closed, in a form tests can compare.
enum CloseReason: Equatable, Sendable, CustomStringConvertible {
    case clean
    case channel(ChannelError)
    case link
    case other(String)

    init(_ error: Error?) {
        switch error {
        case nil: self = .clean
        case let e as ChannelError: self = .channel(e)
        case is MemoryLinkError: self = .link
        case let e?: self = .other("\(e)")
        }
    }

    var isHandshakeFailure: Bool {
        if case .channel(.handshakeFailed) = self { return true }
        return false
    }

    var isProtocolError: Bool {
        if case .channel(.protocolError) = self { return true }
        return false
    }

    var description: String {
        switch self {
        case .clean: "clean"
        case .channel(let e): "\(e)"
        case .link: "link error"
        case .other(let s): s
        }
    }
}

/// One end of a test channel and everything its handlers saw.
final class ChannelEnd: @unchecked Sendable {
    let channel: SecureChannel
    let keys: NoiseKeyPair
    let ready = SyncBox<ChannelInfo?>(nil)
    let readyCount = SyncBox(0)
    /// Frames seen by the handler passed to `start`.
    let frames = SyncBox<[Frame]>([])
    let closes = SyncBox<[CloseReason]>([])
    let authorizeCalls = SyncBox<[(ChannelRole, Data)]>([])

    init(link: ByteLink, side: SecureChannel.Side, keys: NoiseKeyPair, timeout: TimeInterval) throws {
        self.keys = keys
        self.channel = try SecureChannel(link: link, side: side, localStatic: keys, handshakeTimeout: timeout,
                                         label: "test.channel")
    }

    func start(authorize: @escaping @Sendable (ChannelRole, Data) -> Bool = { _, _ in true }) {
        channel.start(SecureChannel.Handlers(
            authorize: { [authorizeCalls] role, key in
                authorizeCalls.with { $0.append((role, key)) }
                return authorize(role, key)
            },
            ready: { [ready, readyCount] info in
                ready.with { $0 = info }
                readyCount.with { $0 += 1 }
            },
            frame: { [frames] f in frames.with { $0.append(f) } },
            closed: { [closes] e in closes.with { $0.append(CloseReason(e)) } }
        ))
    }

    /// Frames delivered to the sink passed to `attach()`.
    let sink = SyncBox<[Frame]>([])

    /// Attaches a sink, as the apps do once a session owns the channel; closes keep going to `closes`.
    func attach() {
        channel.attach(frames: { [sink] f in sink.with { $0.append(f) } },
                       closed: { [closes] e in closes.with { $0.append(CloseReason(e)) } })
    }

    var isReady: Bool { ready.current != nil }
    var closeReasons: [CloseReason] { closes.current }
}

/// A ByteLink that hands what it sends to another link after an optional rewrite or re-chunking.
final class TamperLink: ByteLink, @unchecked Sendable {
    let inner: ByteLink
    private let transform: @Sendable (_ chunk: Data, _ index: Int) -> [Data]
    private let lock = NSLock()
    private var sent = 0
    let bytesSent = SyncBox(0)

    init(_ inner: ByteLink, transform: @escaping @Sendable (_ chunk: Data, _ index: Int) -> [Data] = { d, _ in [d] }) {
        self.inner = inner
        self.transform = transform
    }

    var remoteDescription: String { inner.remoteDescription }

    func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void) {
        inner.start(onReceive: onReceive, onClose: onClose)
    }

    func send(_ data: Data) {
        let index: Int = lock.withLock {
            defer { sent += 1 }
            return sent
        }
        bytesSent.with { $0 += data.count }
        for piece in transform(data, index) where !piece.isEmpty { inner.send(piece) }
    }

    func close() { inner.close() }
}

enum ChannelHarness {
    struct Pair {
        let initiator: ChannelEnd
        let responder: ChannelEnd
        let initiatorLink: ByteLink
    }

    /// Two channels over a memory link. `wrapInitiator` can wrap the initiator's end of the link.
    static func make(plan: FaultPlan = .clean, role: ChannelRole = .control, allowed: Set<ChannelRole> = [.control, .pair],
                     responderKeyForInitiator: Data? = nil, timeout: TimeInterval = 3,
                     wrapInitiator: (ByteLink) -> ByteLink = { $0 }) throws -> Pair {
        let (a, b) = MemoryLink.pair(plan: plan)
        let iKeys = NoiseKeyPair.generate(), rKeys = NoiseKeyPair.generate()
        let link = wrapInitiator(a)
        let i = try ChannelEnd(link: link, side: .initiator(role: role, remoteStatic: responderKeyForInitiator ?? rKeys.publicKey),
                               keys: iKeys, timeout: timeout)
        let r = try ChannelEnd(link: b, side: .responder(allowed: allowed), keys: rKeys, timeout: timeout)
        return Pair(initiator: i, responder: r, initiatorLink: link)
    }

    static func numbered(_ i: Int, type: FrameType = .command, size: Int = 8) -> Frame {
        var w = ByteWriter()
        w.u32(UInt32(i))
        w.bytes(Data(repeating: UInt8(truncatingIfNeeded: i), count: max(0, size - 4)))
        return Frame(type, w.data)
    }

    static func number(_ f: Frame) -> Int {
        var r = ByteReader(f.payload)
        return Int((try? r.u32()) ?? UInt32.max)
    }
}

@Suite("Secure channel over a memory link")
struct SessionSecureChannelTests {
    typealias H = ChannelHarness

    static func connected(plan: FaultPlan = .clean, attach: Bool = true,
                          wrapInitiator: (ByteLink) -> ByteLink = { $0 }) async throws -> H.Pair {
        let p = try H.make(plan: plan, wrapInitiator: wrapInitiator)
        p.responder.start()
        p.initiator.start()
        let ok = await pollUntil { p.initiator.isReady && p.responder.isReady }
        try #require(ok, "handshake did not finish: initiator \(p.initiator.closeReasons), responder \(p.responder.closeReasons)")
        if attach {
            p.initiator.attach()
            p.responder.attach()
        }
        return p
    }

    @Test("the handshake completes on both sides with one hash and the right peer keys")
    func handshake() async throws {
        let p = try await Self.connected()
        let i = try #require(p.initiator.ready.current), r = try #require(p.responder.ready.current)
        #expect(i.handshakeHash == r.handshakeHash)
        #expect(i.handshakeHash.count == 32)
        #expect(i.remoteStaticKey == p.responder.keys.publicKey)
        #expect(r.remoteStaticKey == p.initiator.keys.publicKey)
        #expect(MatchCode.from(handshakeHash: i.handshakeHash) == MatchCode.from(handshakeHash: r.handshakeHash))
        #expect(p.responder.channel.role == .control)
        #expect(p.initiator.channel.role == .control)
        #expect(p.responder.channel.info == r)
        #expect(p.initiator.readyCount.current == 1 && p.responder.readyCount.current == 1)
        let calls = p.responder.authorizeCalls.current
        #expect(calls.count == 1)
        #expect(calls.first?.0 == .control)
        #expect(calls.first?.1 == p.initiator.keys.publicKey)
        #expect(p.initiator.authorizeCalls.current.isEmpty, "only the responder authorizes")
        #expect(p.initiator.closeReasons.isEmpty && p.responder.closeReasons.isEmpty)
    }

    @Test("two sessions with the same keys get different handshake hashes")
    func freshHashes() async throws {
        let a = try await Self.connected(), b = try await Self.connected()
        #expect(a.initiator.ready.current?.handshakeHash != b.initiator.ready.current?.handshakeHash)
    }

    @Test("frames flow both ways, in order")
    func framesBothWays() async throws {
        let p = try await Self.connected()
        defer { p.initiator.channel.close() }
        for n in 0..<500 { p.initiator.channel.send(H.numbered(n, size: 4 + n % 50)) }
        for n in 0..<300 { p.responder.channel.send(H.numbered(n, type: .event)) }
        #expect(await pollUntil { p.responder.frames.current.count == 500 && p.initiator.frames.current.count == 300 })
        #expect(p.responder.frames.current.map(H.number) == Array(0..<500))
        #expect(p.responder.frames.current.allSatisfy { $0.type == .command })
        #expect(p.initiator.frames.current.map(H.number) == Array(0..<300))
        #expect(p.responder.frames.current[37] == H.numbered(37, size: 4 + 37 % 50))
        #expect(p.responder.sink.current == p.responder.frames.current, "the attached sink saw the same frames")
    }

    @Test("a 300 KB frame spans several Noise messages and arrives whole, both ways")
    func largeFrame() async throws {
        let spy = SyncBox<TamperLink?>(nil)
        let p = try await Self.connected(wrapInitiator: { link in
            let t = TamperLink(link)
            spy.with { $0 = t }
            return t
        })
        let tamper = try #require(spy.current)
        let payload = Data((0..<300_000).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) })
        let before = tamper.bytesSent.current
        p.initiator.channel.send(Frame(.bulk, payload))
        p.initiator.channel.send(H.numbered(1))
        p.responder.channel.send(Frame(.bulk, payload))
        #expect(await pollUntil { p.responder.frames.current.count == 2 && p.initiator.frames.current.count == 1 })
        #expect(p.responder.frames.current.first == Frame(.bulk, payload))
        #expect(p.responder.frames.current.last == H.numbered(1))
        #expect(p.initiator.frames.current.first == Frame(.bulk, payload))
        // 300,005 frame bytes in pieces of at most 65,519: five Noise messages, each with a 2-byte length and a 16-byte tag.
        let large = 300_005
        let messages = (large + SecureChannel.maxNoisePlaintext - 1) / SecureChannel.maxNoisePlaintext
        #expect(messages == 5)
        let small = Frame.headerSize + 8 + 18
        #expect(tamper.bytesSent.current - before == large + messages * 18 + small)
    }

    @Test("frames at the Noise message boundary", arguments: [65_514, 65_515, 65_516, 131_033, 131_034])
    func boundaries(payloadSize: Int) async throws {
        let p = try await Self.connected()
        let f = Frame(.bulk, Data(repeating: 0xA5, count: payloadSize))
        p.initiator.channel.send(f)
        p.initiator.channel.send(H.numbered(2))
        #expect(await pollUntil { p.responder.frames.current.count == 2 })
        #expect(p.responder.frames.current == [f, H.numbered(2)])
    }

    @Test("a stream re-chunked into random pieces, starting with the lone role byte, still works", arguments: [UInt64(1), 2, 3, 4])
    func rechunked(seed: UInt64) async throws {
        let p = try await Self.connected(wrapInitiator: { link in
            TamperLink(link) { chunk, index in
                var rng = SeededRandom(seed: seed &+ UInt64(index))
                var pieces: [Data] = []
                var i = chunk.startIndex
                if index == 0 { pieces.append(chunk[i...i]); i += 1 }
                while i < chunk.endIndex {
                    let n = min(chunk.endIndex - i, Int.random(in: 1...40, using: &rng))
                    pieces.append(Data(chunk[i..<(i + n)]))
                    i += n
                }
                return pieces
            }
        })
        for n in 0..<50 { p.initiator.channel.send(H.numbered(n, size: 100)) }
        #expect(await pollUntil { p.responder.frames.current.count == 50 })
        #expect(p.responder.frames.current.map(H.number) == Array(0..<50))
    }

    @Test("attach() delivers frames that arrived before it, then later ones, in order")
    func attachBuffers() async throws {
        let p = try await Self.connected(attach: false)
        for n in 0..<5 { p.initiator.channel.send(H.numbered(n)) }
        // The start handler sees them as they arrive; nothing is attached yet.
        #expect(await pollUntil { p.responder.frames.current.count == 5 })
        let attached = SyncBox<[Int]>([]), attachedCloses = SyncBox<[CloseReason]>([])
        p.responder.channel.attach(frames: { f in attached.with { $0.append(H.number(f)) } },
                                   closed: { e in attachedCloses.with { $0.append(CloseReason(e)) } })
        #expect(await pollUntil { attached.current.count == 5 })
        for n in 5..<10 { p.initiator.channel.send(H.numbered(n)) }
        #expect(await pollUntil { attached.current.count == 10 })
        #expect(attached.current == Array(0..<10))
        // attach() takes over the close: the start handler's closed is no longer called.
        p.initiator.channel.close()
        #expect(await pollUntil { attachedCloses.current.count == 1 })
        #expect(attachedCloses.current == [.channel(.closed)])
        #expect(p.responder.closeReasons.isEmpty)
        // The start handler's frame callback kept seeing every frame alongside the attached sink.
        #expect(p.responder.frames.current.count == 10)
    }

    @Test("attach() on a channel that already closed delivers the early frames, then the close")
    func attachAfterClose() async throws {
        let p = try await Self.connected(attach: false)
        for n in 0..<3 { p.initiator.channel.send(H.numbered(n)) }
        #expect(await pollUntil { p.responder.frames.current.count == 3 })
        p.initiator.channel.close()
        #expect(await pollUntil { p.responder.closeReasons.count == 1 })
        let events = SyncBox<[String]>([])
        p.responder.channel.attach(frames: { f in events.with { $0.append("frame \(H.number(f))") } },
                                   closed: { e in events.with { $0.append("closed \(CloseReason(e))") } })
        #expect(await pollUntil { events.current.count == 4 })
        #expect(events.current == ["frame 0", "frame 1", "frame 2", "closed closed"])
    }

    @Test("more than 1 MB of frames before attach() closes the channel")
    func attachOverflow() async throws {
        let p = try await Self.connected(attach: false)
        // Many small frames under the cap are fine.
        for n in 0..<200 { p.initiator.channel.send(H.numbered(n)) }
        #expect(await pollUntil { p.responder.frames.current.count == 200 })
        #expect(p.responder.closeReasons.isEmpty)
        // Then bulk frames past 1 MB with nobody attached.
        for _ in 0..<5 { p.initiator.channel.send(Frame(.bulk, Data(repeating: 1, count: 300_000))) }
        #expect(await pollUntil { !p.responder.closeReasons.isEmpty })
        #expect(p.responder.closeReasons == [.channel(.protocolError("too much before attach"))])
        #expect(await pollUntil { !p.initiator.closeReasons.isEmpty })
    }

    @Test("authorize returning false closes the channel with rejectedPeer")
    func authorizeFalse() async throws {
        let p = try H.make()
        p.responder.start(authorize: { _, _ in false })
        p.initiator.start()
        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
        #expect(p.responder.closeReasons == [.channel(.rejectedPeer)])
        #expect(p.initiator.closeReasons == [.channel(.closed)])
        #expect(p.responder.authorizeCalls.current.map(\.1) == [p.initiator.keys.publicKey])
        #expect(!p.initiator.isReady && !p.responder.isReady)
    }

    @Test("a role the responder does not allow is rejected before authorize runs", arguments: [ChannelRole.control, .video, .bulk])
    func roleNotAllowed(role: ChannelRole) async throws {
        let p = try H.make(role: role, allowed: [.pair])
        p.responder.start()
        p.initiator.start()
        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
        #expect(p.responder.closeReasons == [.channel(.rejectedPeer)])
        #expect(p.responder.authorizeCalls.current.isEmpty)
        #expect(!p.initiator.isReady && !p.responder.isReady)
    }

    @Test("each allowed role is accepted and reported", arguments: ChannelRole.allCases)
    func everyRole(role: ChannelRole) async throws {
        let p = try H.make(role: role, allowed: Set(ChannelRole.allCases))
        p.responder.start()
        p.initiator.start()
        #expect(await pollUntil { p.initiator.isReady && p.responder.isReady })
        #expect(p.responder.channel.role == role)
        #expect(p.responder.authorizeCalls.current.first?.0 == role)
    }

    @Test("a wrong responder key on the initiator fails the handshake")
    func wrongResponderKey() async throws {
        let p = try H.make(responderKeyForInitiator: NoiseKeyPair.generate().publicKey)
        p.responder.start()
        p.initiator.start()
        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
        #expect(p.responder.closeReasons.first?.isHandshakeFailure == true, "\(p.responder.closeReasons)")
        #expect(p.initiator.closeReasons == [.channel(.closed)])
        #expect(p.responder.authorizeCalls.current.isEmpty)
        #expect(!p.initiator.isReady && !p.responder.isReady)
    }

    @Test("a role tag changed in transit breaks the handshake, because the prologue binds it")
    func roleTagTampered() async throws {
        let p = try H.make(role: .control, allowed: [.control, .pair], wrapInitiator: { link in
            TamperLink(link) { chunk, index in
                guard index == 0 else { return [chunk] }
                var d = Data(chunk)
                d[0] = SecureChannel.roleTags[.pair]!
                return [d]
            }
        })
        p.responder.start()
        p.initiator.start()
        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
        #expect(p.responder.closeReasons.first?.isHandshakeFailure == true, "\(p.responder.closeReasons)")
        #expect(p.responder.authorizeCalls.current.isEmpty, "authorize never sees a pair-role claim")
        #expect(!p.responder.isReady)
    }

    @Test("an unknown role tag is rejected")
    func unknownRoleTag() async throws {
        let p = try H.make(wrapInitiator: { link in
            TamperLink(link) { chunk, index in
                guard index == 0 else { return [chunk] }
                var d = Data(chunk)
                d[0] = 0x77
                return [d]
            }
        })
        p.responder.start()
        p.initiator.start()
        #expect(await pollUntil { p.responder.closeReasons.count == 1 })
        #expect(p.responder.closeReasons == [.channel(.rejectedPeer)])
    }

    @Test("the handshake times out on a half-open link")
    func handshakeTimeout() async throws {
        let p = try H.make(plan: FaultPlan(halfOpenAfter: 0), timeout: 0.15)
        let started = ContinuousClock.now
        p.responder.start()
        p.initiator.start()
        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
        #expect(p.initiator.closeReasons == [.channel(.handshakeTimeout)])
        #expect(p.responder.closeReasons == [.channel(.handshakeTimeout)])
        #expect(ContinuousClock.now - started >= .milliseconds(140))
        #expect(!p.initiator.isReady && !p.responder.isReady)
    }

    @Test("a frame larger than its type allows is refused by the sender; the channel stays up")
    func oversizedFromPeer() async throws {
        let p = try await Self.connected()
        p.initiator.channel.send(Frame(.ping, Data(repeating: 0, count: FrameType.ping.maxPayload + 1)))
        p.initiator.channel.send(H.numbered(7))
        #expect(await pollUntil { p.responder.frames.current.count == 1 })
        #expect(p.responder.frames.current.map(H.number) == [7])
        #expect(p.responder.closeReasons.isEmpty)
        // The receiver's own check (a peer that ignores the limit) is covered by the FrameDecoder tests.
    }

    @Test("a corrupted transport message closes the channel")
    func corruptedTransport() async throws {
        let p = try await Self.connected(wrapInitiator: { link in
            TamperLink(link) { chunk, index in
                guard index == 3 else { return [chunk] }
                var d = Data(chunk)
                d[d.count - 1] ^= 0x01
                return [d]
            }
        })
        for n in 0..<4 { p.initiator.channel.send(H.numbered(n)) }
        #expect(await pollUntil { !p.responder.closeReasons.isEmpty })
        #expect(p.responder.frames.current.map(H.number) == [0, 1])
        #expect(p.responder.closeReasons.first?.isProtocolError == true, "\(p.responder.closeReasons)")
    }

    @Test("sending before the handshake finishes closes the channel with notReady")
    func sendBeforeReady() async throws {
        let p = try H.make(plan: FaultPlan(halfOpenAfter: 0))
        p.initiator.start()
        p.initiator.channel.send(H.numbered(0))
        #expect(await pollUntil { !p.initiator.closeReasons.isEmpty })
        #expect(p.initiator.closeReasons == [.channel(.notReady)])
    }

    @Test("close() reports a clean close here and a closed channel there, once each")
    func closeBothSides() async throws {
        let p = try await Self.connected()
        p.responder.channel.close()
        p.responder.channel.close()
        #expect(await pollUntil { p.initiator.closeReasons.count == 1 })
        try? await Task.sleep(for: .milliseconds(30))
        #expect(p.responder.closeReasons == [.clean])
        #expect(p.initiator.closeReasons == [.channel(.closed)])
        // Sends after the close go nowhere and change nothing.
        p.initiator.channel.send(H.numbered(1))
        try? await Task.sleep(for: .milliseconds(20))
        #expect(p.responder.frames.current.isEmpty)
        #expect(p.initiator.closeReasons.count == 1)
    }

    @Test("a dropped link closes both sides with the link's error")
    func linkDrop() async throws {
        let p = try await Self.connected(plan: FaultPlan(dropAfter: 3))
        for n in 0..<5 { p.initiator.channel.send(H.numbered(n)) }
        #expect(await pollUntil { p.initiator.closeReasons.count == 1 && p.responder.closeReasons.count == 1 })
        #expect(p.initiator.closeReasons == [.link])
        #expect(p.responder.closeReasons == [.link])
        // A link error can overtake chunks still in flight, as a reset can on TCP: what arrived is a prefix.
        #expect([0, 1].starts(with: p.responder.frames.current.map(H.number)))
    }

    @Test("send(thenClose:) gets the frame out before closing")
    func sendThenClose() async throws {
        let p = try await Self.connected()
        p.responder.channel.send(Frame(.goodbye, try WireJSON.encode(Goodbye(.userStopped))), thenClose: true)
        #expect(await pollUntil { p.initiator.closeReasons.count == 1 })
        #expect(p.initiator.frames.current.map(\.type) == [.goodbye])
        #expect(p.responder.closeReasons == [.clean])
    }
}
