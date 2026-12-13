import Foundation
import CryptoKit

/// The welcome lists this when the Mac serves the relay route (CONN-28): its `relay` field and `relay` event are then
/// authoritative, so a missing route means the phone should forget the one it saved.
public let relayFeature = "relay1"

/// How a phone reaches its Mac through the Ferry relay (CONN-28). Sent only to phones with Allow from away.
public struct RelayRoute: Codable, Sendable, Equatable, Hashable {
    /// The relay's address: a hostname or IPv4 address.
    public var host: String
    public var port: UInt16
    /// The Mac's dial ID at that relay; it lets a phone ask for the Mac and nothing more.
    public var dial: String

    public init(host: String, port: UInt16, dial: String) {
        self.host = host
        self.port = port
        self.dial = dial
    }
}

/// The relay's preamble lines (docs/design/away-relay.md, "Wire"). Each is ASCII, ends in a newline and comes before
/// any Noise byte on its connection.
public enum RelayWire {
    public static let magic = "FERRY-RELAY/1 "
    public static let secretBytes = 32

    /// The Mac's control connection: registers with its secret.
    public static func hostLine(secret: Data) -> Data { Data("\(magic)HOST \(base64url(secret))\n".utf8) }

    /// The phone's line on each channel it opens through the relay.
    public static func dialLine(dial: String) -> Data { Data("\(magic)DIAL \(dial)\n".utf8) }

    /// The Mac's line on the connection it opens for one `OPEN`.
    public static func acceptLine(cid: String) -> Data { Data("\(magic)ACCEPT \(cid)\n".utf8) }

    /// What phones dial: the first 16 bytes of SHA-256("ferry-relay-dial/1" + secret), base64url. Knowing it is not
    /// enough to register as the Mac.
    public static func dialID(secret: Data) -> String {
        var h = SHA256()
        h.update(data: Data("ferry-relay-dial/1".utf8))
        h.update(data: secret)
        return base64url(Data(h.finalize().prefix(16)))
    }

    /// What the relay says on the Mac's control connection.
    public enum Line: Equatable, Sendable {
        case ok(dial: String)
        case no(reason: String)
        case open(cid: String)
        case ping
        case pong
        case unknown
    }

    public static func parse(_ line: Substring) -> Line {
        let parts = line.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ", maxSplits: 1).map(String.init)
        switch (parts.first, parts.count) {
        case ("OK"?, 2): return .ok(dial: parts[1])
        case ("NO"?, _): return .no(reason: parts.count == 2 ? parts[1] : "")
        case ("OPEN"?, 2) where isToken(parts[1]): return .open(cid: parts[1])
        case ("PING"?, 1): return .ping
        case ("PONG"?, 1): return .pong
        default: return .unknown
        }
    }

    /// Connection IDs are short base64url tokens; anything else is never echoed back into an ACCEPT line.
    static func isToken(_ s: String) -> Bool {
        !s.isEmpty && s.count <= 64 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }

    public static func base64url(_ d: Data) -> String {
        d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
