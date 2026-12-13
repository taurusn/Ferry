import Foundation
import Network
import Testing
@testable import FerryKit

@Suite("Relay route and preamble (CONN-28 to CONN-31)")
struct RelayTests {
    @Test("dial ID matches the relay's own derivation (vector from relay/ferry_relay.py)")
    func dialVector() {
        let secret = Data(0..<32)
        #expect(RelayWire.base64url(secret) == "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8")
        #expect(RelayWire.dialID(secret: secret) == "6Py5CDkKMPqxTyaqhOwHQw")
    }

    @Test("preamble lines are one ASCII line each")
    func lines() {
        let secret = Data(0..<32)
        #expect(String(decoding: RelayWire.hostLine(secret: secret), as: UTF8.self)
            == "FERRY-RELAY/1 HOST AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8\n")
        #expect(String(decoding: RelayWire.dialLine(dial: "6Py5CDkKMPqxTyaqhOwHQw"), as: UTF8.self)
            == "FERRY-RELAY/1 DIAL 6Py5CDkKMPqxTyaqhOwHQw\n")
        #expect(String(decoding: RelayWire.acceptLine(cid: "abc_-9"), as: UTF8.self) == "FERRY-RELAY/1 ACCEPT abc_-9\n")
        #expect(RelayWire.hostLine(secret: Data(repeating: 0xFF, count: 32)).count < 256)
    }

    @Test("relay control lines parse, and a strange OPEN is never trusted")
    func parse() {
        #expect(RelayWire.parse("OK 6Py5CDkKMPqxTyaqhOwHQw\n") == .ok(dial: "6Py5CDkKMPqxTyaqhOwHQw"))
        #expect(RelayWire.parse("NO not-allowed 6Py5CDkKMPqxTyaqhOwHQw") == .no(reason: "not-allowed 6Py5CDkKMPqxTyaqhOwHQw"))
        #expect(RelayWire.parse("NO") == .no(reason: ""))
        #expect(RelayWire.parse("OPEN aB3_-x") == .open(cid: "aB3_-x"))
        #expect(RelayWire.parse("OPEN a\nb") == .unknown)
        #expect(RelayWire.parse("OPEN a b") == .unknown)
        #expect(RelayWire.parse("OPEN " + String(repeating: "a", count: 65)) == .unknown)
        #expect(RelayWire.parse("PING\n") == .ping)
        #expect(RelayWire.parse("PONG") == .pong)
        #expect(RelayWire.parse("HELLO") == .unknown)
        #expect(RelayWire.parse("") == .unknown)
    }

    @Test("away is its own permission, off by default and outside all")
    func awayPermission() throws {
        #expect(!Permissions.defaults.contains(.away))
        #expect(!Permissions.all.contains(.away))
        #expect(!Permissions.code.contains(.away))
        #expect(String(decoding: try WireJSON.encode(Permissions([.input, .away])), as: UTF8.self) == #"["input","away"]"#)
        #expect(Permissions([.away, .codeAnswer]).normalizedForCode.contains(.away))
    }

    @Test("welcome carries the relay route; an older welcome has none")
    func welcome() throws {
        let route = RelayRoute(host: "57.129.119.244", port: 47900, dial: "6Py5CDkKMPqxTyaqhOwHQw")
        let w = Welcome(hostID: "h", hostName: "Mac", hostModel: "MacBook Air", osVersion: "26.5", sessionID: Data([1]),
                        permissions: [.input, .away], capabilities: Capabilities(volumeAvailable: true, brightnessAvailable: true, hasBattery: true),
                        locked: false, paused: false, displays: [], channelTokens: [:], hostTime: 1,
                        features: [relayFeature], relay: route)
        let back = try WireJSON.decode(Welcome.self, from: WireJSON.encode(w))
        #expect(back == w)
        #expect(back.relay == route)
        var old = w
        old.relay = nil
        old.features = nil
        let json = try WireJSON.encode(old)
        #expect(!String(decoding: json, as: UTF8.self).contains("relay"))
        #expect(try WireJSON.decode(Welcome.self, from: json).relay == nil)
    }

    @Test("relay event round trips, with and without a route")
    func event() throws {
        let route = RelayRoute(host: "relay.example", port: 47900, dial: "d")
        for e in [HostEvent.relay(route), .relay(nil)] {
            #expect(try WireJSON.decode(HostEvent.self, from: WireJSON.encode(e)) == e)
        }
    }

    @Test("a relay link sends its preamble before anything else, and not over peer-to-peer")
    func preambleFirst() async throws {
        let listener = try NWListener(using: TCPLink.parameters(), on: .any)
        let got = SyncBox<Data>(Data())
        listener.newConnectionHandler = { conn in
            conn.start(queue: DispatchQueue(label: "test.relay.server"))
            func read() {
                conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, done, error in
                    if let data { got.with { $0.append(data) } }
                    if !done, error == nil { read() }
                }
            }
            read()
        }
        let port = SyncBox<UInt16>(0)
        listener.stateUpdateHandler = { state in
            if case .ready = state { port.with { $0 = listener.port?.rawValue ?? 0 } }
        }
        listener.start(queue: DispatchQueue(label: "test.relay.listener"))
        defer { listener.cancel() }
        try #require(await pollUntil(timeout: .seconds(5)) { port.current != 0 })

        let line = RelayWire.dialLine(dial: "6Py5CDkKMPqxTyaqhOwHQw")
        let link = TCPLink(endpoint: .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port.current)!), preamble: line)
        #expect(link.throughRelay)
        #expect(link.remoteDescription == "relay")
        #expect(link.connection.parameters.includePeerToPeer == false)
        let rKeys = NoiseKeyPair.generate()
        let initiator = try ChannelEnd(link: link, side: .initiator(role: .control, remoteStatic: rKeys.publicKey),
                                       keys: NoiseKeyPair.generate(), timeout: 5)
        initiator.start()
        try #require(await pollUntil(timeout: .seconds(5)) { got.current.count >= line.count + 3 })
        #expect(got.current.prefix(line.count) == line)
        // Behind the line comes the channel's role tag, then the first Noise message with its two-byte length.
        let head = got.current.dropFirst(line.count)
        #expect(head[head.startIndex] == SecureChannel.roleTags[.control])
        let length = Int(head[head.startIndex + 1]) << 8 | Int(head[head.startIndex + 2])
        #expect(length > 0)
        #expect(await pollUntil(timeout: .seconds(5)) { got.current.count == line.count + 3 + length })
        initiator.channel.close()
        #expect(!TCPLink(endpoint: .hostPort(host: "127.0.0.1", port: 1)).throughRelay)
    }
}
