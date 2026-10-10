import Foundation
import Network
import Testing
@testable import FerryKit

@Suite("TCP link (light)")
struct SessionLinkTests {
    @Test("connection parameters: no delay, fast keepalive, short connect timeout")
    func parameters() throws {
        let p = TCPLink.parameters()
        let tcp = try #require(p.defaultProtocolStack.transportProtocol as? NWProtocolTCP.Options)
        #expect(tcp.noDelay)
        #expect(tcp.enableKeepalive)
        #expect(tcp.keepaliveIdle == 2 && tcp.keepaliveInterval == 1 && tcp.keepaliveCount == 3)
        #expect(tcp.connectionTimeout == 4)
        #expect(p.serviceClass == .interactiveVoice)
        #expect(p.includePeerToPeer)
        #expect(TCPLink.parameters(serviceClass: .background).serviceClass == .background)
    }

    @Test("a secure channel works over a real loopback TCP connection")
    func loopback() async throws {
        let listener = try NWListener(using: TCPLink.parameters(), on: .any)
        let accepted = SyncBox<TCPLink?>(nil)
        listener.newConnectionHandler = { conn in accepted.with { $0 = TCPLink(connection: conn, label: "test.tcp.server") } }
        let port = SyncBox<UInt16>(0)
        listener.stateUpdateHandler = { state in
            if case .ready = state { port.with { $0 = listener.port?.rawValue ?? 0 } }
        }
        listener.start(queue: DispatchQueue(label: "test.tcp.listener"))
        defer { listener.cancel() }
        try #require(await pollUntil(timeout: .seconds(5)) { port.current != 0 })

        let iKeys = NoiseKeyPair.generate(), rKeys = NoiseKeyPair.generate()
        let clientLink = TCPLink(endpoint: .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port.current)!))
        let initiator = try ChannelEnd(link: clientLink, side: .initiator(role: .control, remoteStatic: rKeys.publicKey),
                                       keys: iKeys, timeout: 5)
        initiator.start()
        _ = await pollUntil(timeout: .seconds(5)) { accepted.current != nil }
        let serverLink = try #require(accepted.current)
        let responder = try ChannelEnd(link: serverLink, side: .responder(allowed: [.control]), keys: rKeys, timeout: 5)
        responder.start()
        try #require(await pollUntil(timeout: .seconds(5)) { initiator.isReady && responder.isReady },
                     "initiator \(initiator.closeReasons), responder \(responder.closeReasons)")
        #expect(initiator.ready.current?.handshakeHash == responder.ready.current?.handshakeHash)
        initiator.attach()
        responder.attach()
        let big = Frame(.bulk, Data((0..<300_000).map { UInt8(truncatingIfNeeded: $0 &* 13) }))
        initiator.channel.send(big)
        for n in 0..<100 { initiator.channel.send(ChannelHarness.numbered(n)) }
        #expect(await pollUntil(timeout: .seconds(5)) { responder.sink.current.count == 101 })
        #expect(responder.sink.current.first == big)
        #expect(responder.sink.current.dropFirst().map(ChannelHarness.number) == Array(0..<100))
        initiator.channel.close()
        #expect(await pollUntil(timeout: .seconds(5)) { responder.closeReasons.count == 1 })
        #expect(initiator.closeReasons == [.clean])
    }

    @Test("connecting to a port nobody listens on reports a close")
    func refused() async throws {
        // Nothing listens on port 1 of the loopback interface, so the connection is refused at once.
        let link = TCPLink(endpoint: .hostPort(host: "127.0.0.1", port: 1))
        let closes = SyncBox<[Bool]>([])
        link.start(onReceive: { _ in }, onClose: { e in closes.with { $0.append(e != nil) } })
        #expect(await pollUntil(timeout: .seconds(6)) { !closes.current.isEmpty })
        #expect(closes.current == [true], "an error, reported once")
        link.close()
    }
}
