import Foundation
import Testing
@testable import FerryKit

@Suite("Wire messages: permissions, hello, welcome, pairing invite, match code")
struct WireMessagesTests {
    // MARK: Permissions (PRD PAIR-6)

    @Test("permissions encode as a list of names and decode back")
    func permissionsAsStrings() throws {
        let p: Permissions = [.input, .screen, .restart]
        let json = try WireJSON.encode(p)
        #expect(String(decoding: json, as: UTF8.self) == #"["input","screen","restart"]"#)
        #expect(try WireJSON.decode(Permissions.self, from: json) == p)
        #expect(String(decoding: try WireJSON.encode(Permissions()), as: UTF8.self) == "[]")
        #expect(try WireJSON.decode(Permissions.self, from: Data("[]".utf8)) == [])
    }

    @Test("every single permission and every subset round trips")
    func permissionsSubsets() throws {
        for bits in 0..<(1 << Permissions.names.count) {
            let p = Permissions(rawValue: UInt32(bits))
            #expect(try WireJSON.decode(Permissions.self, from: WireJSON.encode(p)) == p)
        }
    }

    @Test("unknown permission names are ignored, so a newer host does not break an older phone")
    func permissionsForwardCompatible() throws {
        let p = try WireJSON.decode(Permissions.self, from: Data(#"["media","teleport","files"]"#.utf8))
        #expect(p == [.media, .files])
        #expect(throws: DecodingError.self) { try WireJSON.decode(Permissions.self, from: Data(#"{"media":true}"#.utf8)) }
    }

    @Test("defaults and all are what PAIR-6 says")
    func permissionDefaults() {
        // On by default: Input, Media, Apps, Lock and display off, Sleep and keep awake.
        #expect(Permissions.defaults == [.input, .media, .apps, .lockAndDisplay, .sleep])
        // Off by default: Screen, Clipboard, Files, Shortcuts, Restart and shut down.
        let off: Permissions = [.screen, .clipboard, .files, .shortcuts, .restart]
        #expect(Permissions.defaults.intersection(off).isEmpty)
        #expect(Permissions.all == Permissions.defaults.union(off))
        #expect(Permissions.all.rawValue == (1 << 10) - 1)
    }

    @Test("the name table names every flag once")
    func permissionNames() {
        let names = Permissions.names.map(\.1)
        #expect(Set(names).count == names.count)
        #expect(Permissions.names.reduce(Permissions()) { $0.union($1.0) } == Permissions.all.union(.code).union([.away, .codexRead, .codexReply]))
        #expect(Set(Permissions.names.map(\.0.rawValue)).count == names.count)
        for (flag, _) in Permissions.names { #expect(flag.rawValue.nonzeroBitCount == 1) }
    }

    // MARK: Hello, Welcome, Goodbye, PairingStatus

    @Test("hello round trips with and without tokens")
    func hello() throws {
        let plain = Hello(role: .control, appVersion: "1.0", deviceName: "Hatim’s iPhone", deviceModel: "iPhone16,1")
        #expect(plain.protocolVersion == ferryProtocolVersion)
        #expect(try WireJSON.decode(Hello.self, from: WireJSON.encode(plain)) == plain)
        let pair = Hello(role: .pair, appVersion: "1.0", deviceName: "هاتف", deviceModel: "x",
                         pairingToken: Data(repeating: 1, count: 16))
        #expect(try WireJSON.decode(Hello.self, from: WireJSON.encode(pair)) == pair)
        let video = Hello(role: .video, appVersion: "1.0", deviceName: "p", deviceModel: "m",
                          sessionID: Data(repeating: 2, count: 16), channelToken: Data(repeating: 3, count: 32))
        #expect(try WireJSON.decode(Hello.self, from: WireJSON.encode(video)) == video)
    }

    @Test("welcome round trips, permissions as names and large clock values exactly")
    func welcome() throws {
        let w = Welcome(hostID: "H1", hostName: "Hatim’s MacBook Air", hostModel: "Mac16,12", osVersion: "26.5",
                        sessionID: Data(repeating: 9, count: 16), permissions: .defaults,
                        capabilities: Capabilities(canPostEvents: true, canCaptureScreen: true, hasBattery: true),
                        locked: false, paused: true,
                        displays: [DisplayInfo(id: 1, name: "Beyond TV", x: 0, y: 0, width: 1920, height: 1080, scale: 2, isMain: true),
                                   DisplayInfo(id: 2, name: "Built-in", x: -1470, y: 120.5, width: 1470, height: 956, scale: 2, isMain: false)],
                        channelTokens: ["video": Data(repeating: 4, count: 32), "bulk": Data(repeating: 5, count: 32)],
                        hostTime: UInt64.max - 12_345)
        let json = try WireJSON.encode(w)
        #expect(try WireJSON.decode(Welcome.self, from: json) == w)
        let object = try JSONSerialization.jsonObject(with: json) as? [String: Any]
        #expect(object?["permissions"] as? [String] == ["input", "media", "apps", "lockAndDisplay", "sleep"])
    }

    @Test("welcome carries the Mac's addresses with their kind, and an older welcome without them still decodes (CONN-17)")
    func welcomeAddresses() throws {
        let addresses = [HostAddress("192.168.8.20", kind: .lan), HostAddress("192.168.2.1", kind: .bridge),
                         HostAddress("100.101.102.103", kind: .tunnel)]
        let w = Welcome(hostID: "H1", hostName: "Mac", hostModel: "Mac16,12", osVersion: "26.5", sessionID: Data(repeating: 1, count: 16),
                        permissions: .defaults, capabilities: Capabilities(canPostEvents: true, canCaptureScreen: true, hasBattery: true),
                        locked: false, paused: false, displays: [], channelTokens: [:], hostTime: 7, addresses: addresses)
        let back = try WireJSON.decode(Welcome.self, from: WireJSON.encode(w))
        #expect(back.addresses == addresses)
        // An older host's welcome has no addresses field at all.
        var object = try #require(try JSONSerialization.jsonObject(with: WireJSON.encode(w)) as? [String: Any])
        object["addresses"] = nil
        let older = try WireJSON.decode(Welcome.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(older.addresses == nil)
        #expect(older.hostID == "H1")
        let event = HostEvent.addresses(addresses)
        #expect(try WireJSON.decode(HostEvent.self, from: WireJSON.encode(event)) == event)
    }

    @Test("the chosen display holds while the Mac has it, else the main one, else the first (PRD SCR-5)")
    func resolveDisplay() {
        let main = DisplayInfo(id: 1, name: "Built-in", x: 0, y: 0, width: 1470, height: 956, scale: 2, isMain: true)
        let side = DisplayInfo(id: 3, name: "27-V1", x: 1047, y: -1080, width: 1920, height: 1080, scale: 1, isMain: false)
        #expect(DisplayInfo.resolve(3, in: [main, side]) == side)
        #expect(DisplayInfo.resolve(nil, in: [side, main]) == main)
        #expect(DisplayInfo.resolve(3, in: [main]) == main)
        #expect(DisplayInfo.resolve(9, in: [side]) == side)
        #expect(DisplayInfo.resolve(1, in: []) == nil)
    }

    @Test("goodbye and every pairing status round trip")
    func goodbyeAndPairing() throws {
        let reasons: [Goodbye.Reason] = [.versionMismatch, .notPaired, .blocked, .declined, .tokenInvalid, .takenOver,
                                         .revoked, .locked, .paused, .hostQuitting, .userStopped, .protocolError, .superseded]
        for r in reasons {
            let g = Goodbye(r, "because")
            #expect(try WireJSON.decode(Goodbye.self, from: WireJSON.encode(g)) == g)
        }
        let statuses: [PairingStatus] = [.waitingForAllow, .allowed(hostID: "h", hostName: "Mac", permissions: [.input, .files]),
                                         .declined, .tokenReused]
        for s in statuses {
            #expect(try WireJSON.decode(PairingStatus.self, from: WireJSON.encode(s)) == s)
        }
    }

    @Test("channel roles have distinct prologues that start with ferry/1")
    func prologues() {
        let all = ChannelRole.allCases.map(\.prologue)
        #expect(Set(all).count == ChannelRole.allCases.count)
        #expect(ChannelRole.control.prologue == Data("ferry/1 control".utf8))
        for p in all { #expect(p.starts(with: Data("ferry/1 ".utf8))) }
    }

    // MARK: PairingInvite

    static func invite() -> PairingInvite {
        PairingInvite(hostPublicKey: Data((0..<32).map { UInt8(truncatingIfNeeded: $0 &* 37 &+ 251) }), token: Data((0..<16).map { UInt8($0 | 0xF0) }),
                      port: 47_800, addresses: ["192.168.1.20", "172.20.10.2"], hostName: "Hatim’s MacBook Air — مكتب")
    }

    @Test("url() then init(url:) gives back the same invite")
    func inviteRoundTrip() throws {
        let i = Self.invite()
        let url = try i.url()
        #expect(url.scheme == "ferry")
        #expect(url.host == "pair")
        #expect(url.absoluteString.hasPrefix("ferry://pair?d="))
        let d = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value)
        #expect(!d.contains("+") && !d.contains("/") && !d.contains("="), "base64url, unpadded")
        #expect(try PairingInvite(url: url) == i)
        // The QR scanner hands the app a string; the same string parses again.
        #expect(try PairingInvite(url: try #require(URL(string: url.absoluteString))) == i)
    }

    static func url(_ s: String) -> URL { URL(string: s)! }

    static func inviteURL(json: Data) -> URL { url("ferry://pair?d=" + json.base64URLEncoded()) }

    @Test("wrong scheme, host, missing or broken data are rejected")
    func inviteRejects() throws {
        let good = try Self.invite().url().absoluteString
        let d = String(good.dropFirst("ferry://pair?d=".count))
        let bad: [String] = [
            "https://pair?d=" + d,
            "ferryx://pair?d=" + d,
            "ferry://pairing?d=" + d,
            "ferry://pair",
            "ferry://pair?x=" + d,
            "ferry://pair?d=",
            "ferry://pair?d=!!!notbase64!!!",
            "ferry://pair?d=" + Data("not json".utf8).base64URLEncoded(),
            "ferry://pair?d=" + Data(#"{"version":1}"#.utf8).base64URLEncoded(),
        ]
        for s in bad {
            #expect(throws: (any Error).self, "\(s)") { try PairingInvite(url: Self.url(s)) }
        }
    }

    @Test("a public key that is not 32 bytes or a token that is not 16 bytes is rejected",
          arguments: [(31, 16), (33, 16), (0, 16), (32, 15), (32, 17), (32, 0)])
    func inviteFieldSizes(keyLength: Int, tokenLength: Int) throws {
        var i = Self.invite()
        i.hostPublicKey = Data(repeating: 7, count: keyLength)
        i.token = Data(repeating: 8, count: tokenLength)
        #expect(throws: WireError.invalidValue("invite fields")) { try PairingInvite(url: try i.url()) }
    }

    @Test("base64url round trips every length and rejects junk")
    func base64URL() {
        var rng = SeededRandom(seed: 99)
        for n in 0..<70 {
            let d = Data((0..<n).map { _ in UInt8.random(in: 0...255, using: &rng) })
            let s = d.base64URLEncoded()
            #expect(!s.contains("=") && !s.contains("+") && !s.contains("/"))
            #expect(Data(base64URLEncoded: s) == d)
        }
        #expect(Data(base64URLEncoded: "a") == nil)
        #expect(Data(base64URLEncoded: "ab$d") == nil)
    }

    // MARK: MatchCode (PRD PAIR-3)

    @Test("the match code is six digits split by a space")
    func matchCodeShape() throws {
        var rng = SeededRandom(seed: 3)
        let regex = /^[0-9]{3} [0-9]{3}$/
        for _ in 0..<500 {
            let hash = Data((0..<32).map { _ in UInt8.random(in: 0...255, using: &rng) })
            let code = MatchCode.from(handshakeHash: hash)
            #expect(code.wholeMatch(of: regex) != nil, "\(code)")
        }
    }

    @Test("known values: the first 8 bytes big-endian, modulo a million, with leading zeros")
    func matchCodeValues() {
        func hash(_ v: UInt64) -> Data {
            var be = v.bigEndian
            return Data(bytes: &be, count: 8) + Data(repeating: 0xEE, count: 24)
        }
        #expect(MatchCode.from(handshakeHash: hash(0)) == "000 000")
        #expect(MatchCode.from(handshakeHash: hash(123_456)) == "123 456")
        #expect(MatchCode.from(handshakeHash: hash(999_999)) == "999 999")
        #expect(MatchCode.from(handshakeHash: hash(1_000_007)) == "000 007")
        #expect(MatchCode.from(handshakeHash: hash(.max)) == "551 615")
    }

    @Test("the match code is deterministic and differs for different hashes")
    func matchCodeDeterministic() {
        var rng = SeededRandom(seed: 4)
        var codes = Set<String>()
        for _ in 0..<1000 {
            let hash = Data((0..<32).map { _ in UInt8.random(in: 0...255, using: &rng) })
            let a = MatchCode.from(handshakeHash: hash), b = MatchCode.from(handshakeHash: Data(hash))
            #expect(a == b)
            codes.insert(a)
        }
        // A million codes, 1000 draws: collisions are possible but rare (expected about 0.5).
        #expect(codes.count >= 995)
        var h1 = Data(repeating: 0, count: 32), h2 = h1
        h2[7] = 1
        #expect(MatchCode.from(handshakeHash: h1) != MatchCode.from(handshakeHash: h2))
        h1[0] = 0x80
        #expect(MatchCode.from(handshakeHash: h1) != MatchCode.from(handshakeHash: Data(repeating: 0, count: 32)))
    }

    @Test("a hash slice with a non-zero start index gives the same code")
    func matchCodeSlice() {
        let hash = Data((0..<32).map { UInt8(truncatingIfNeeded: $0 &* 13) })
        let padded = Data([1, 2, 3]) + hash
        #expect(MatchCode.from(handshakeHash: padded[3...]) == MatchCode.from(handshakeHash: hash))
    }
}
