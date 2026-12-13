import Foundation

/// The wire protocol version. Both sides refuse a different major version with a clear goodbye.
public let ferryProtocolVersion = 1

/// What a connection is for. It is also bound into the Noise prologue, so roles can never be swapped.
public enum ChannelRole: String, Codable, Sendable, CaseIterable {
    case pair, control, video, bulk

    /// Noise prologue for this role: `ferry/1` plus the role.
    public var prologue: Data { Data("ferry/\(ferryProtocolVersion) \(rawValue)".utf8) }
}

/// What a paired phone may do on the Mac (PRD PAIR-6).
public struct Permissions: OptionSet, Sendable, Hashable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    public static let input = Permissions(rawValue: 1 << 0)
    public static let media = Permissions(rawValue: 1 << 1)
    public static let apps = Permissions(rawValue: 1 << 2)
    public static let lockAndDisplay = Permissions(rawValue: 1 << 3)
    public static let sleep = Permissions(rawValue: 1 << 4)
    public static let screen = Permissions(rawValue: 1 << 5)
    public static let clipboard = Permissions(rawValue: 1 << 6)
    public static let files = Permissions(rawValue: 1 << 7)
    public static let shortcuts = Permissions(rawValue: 1 << 8)
    public static let restart = Permissions(rawValue: 1 << 9)
    /// Claude Code (PRD-code CODE-SET-5): see every session and answer with the choices Claude Code offers.
    public static let codeAnswer = Permissions(rawValue: 1 << 10)
    /// Anything in the phone's own words or settings: notes, Other, Allow always, modes, replies, starts.
    public static let codeSteer = Permissions(rawValue: 1 << 11)
    /// The raw terminal; needs Steer.
    public static let codeTerminal = Permissions(rawValue: 1 << 12)
    /// Answer also while the Mac is locked (CODE-SET-6); Steer and Terminal never are.
    public static let codeWhileLocked = Permissions(rawValue: 1 << 13)
    /// Reach the Mac through the Ferry relay from another network (CONN-30). Off by default.
    public static let away = Permissions(rawValue: 1 << 14)

    /// Codex access is opt-in per phone. Existing Claude grants never imply it.
    public static let codexRead = Permissions(rawValue: 1 << 15)
    public static let codexReply = Permissions(rawValue: 1 << 16)
    public var seesCode: Bool { contains(.codeAnswer) || contains(.codexRead) }

    /// Granted on the Allow sheet unless the owner switches them off. Claude Code is off by default.
    public static let defaults: Permissions = [.input, .media, .apps, .lockAndDisplay, .sleep]
    public static let all: Permissions = [.input, .media, .apps, .lockAndDisplay, .sleep, .screen, .clipboard, .files, .shortcuts, .restart]
    public static let code: Permissions = [.codeAnswer, .codeSteer, .codeTerminal, .codeWhileLocked]

    public static let names: [(Permissions, String)] = [
        (.input, "input"), (.media, "media"), (.apps, "apps"), (.lockAndDisplay, "lockAndDisplay"),
        (.sleep, "sleep"), (.screen, "screen"), (.clipboard, "clipboard"), (.files, "files"),
        (.shortcuts, "shortcuts"), (.restart, "restart"),
        (.codeAnswer, "codeAnswer"), (.codeSteer, "codeSteer"), (.codeTerminal, "codeTerminal"), (.codeWhileLocked, "codeWhileLocked"),
        (.away, "away"), (.codexRead, "codexRead"), (.codexReply, "codexReply"),
    ]

    /// Terminal needs Steer and Steer needs Answer; the locked-Mac switch means nothing without Answer.
    public var normalizedForCode: Permissions {
        var p = self
        if !p.contains(.codeAnswer) { p.subtract([.codeSteer, .codeTerminal, .codeWhileLocked]) }
        if !p.contains(.codexRead) { p.remove(.codexReply) }
        if !p.contains(.codeSteer) { p.remove(.codeTerminal) }
        return p
    }
}

extension Permissions: Codable {
    public init(from decoder: Decoder) throws {
        let list = try decoder.singleValueContainer().decode([String].self)
        var p: Permissions = []
        for (flag, name) in Permissions.names where list.contains(name) { p.insert(flag) }
        self = p
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(Permissions.names.filter { contains($0.0) }.map(\.1))
    }
}

/// First transport message from the phone on every channel.
public struct Hello: Codable, Sendable, Equatable {
    public var protocolVersion: Int
    public var role: ChannelRole
    public var appVersion: String
    public var deviceName: String
    public var deviceModel: String
    /// Pairing only: the one-time token from the QR code.
    public var pairingToken: Data?
    /// Video and bulk only: the control session this channel belongs to, and its single-use channel token.
    public var sessionID: Data?
    public var channelToken: Data?
    /// Control only: a one-shot connection for Siri or the Action button. It never replaces the phone's own
    /// session, never takes over from another phone and never holds input (PRD INT-1).
    public var oneShot: Bool?
    public var supportsCodex: Bool?

    public init(role: ChannelRole, appVersion: String, deviceName: String, deviceModel: String,
                pairingToken: Data? = nil, sessionID: Data? = nil, channelToken: Data? = nil, oneShot: Bool? = nil) {
        self.protocolVersion = ferryProtocolVersion
        self.role = role
        self.appVersion = appVersion
        self.deviceName = deviceName
        self.deviceModel = deviceModel
        self.pairingToken = pairingToken
        self.sessionID = sessionID
        self.channelToken = channelToken
        self.oneShot = oneShot
    }
}

/// A Mac display as the phone needs to know it. Bounds are in global points, top-left origin.
public struct DisplayInfo: Codable, Sendable, Equatable, Identifiable {
    public var id: UInt32
    public var name: String
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var scale: Double
    public var isMain: Bool

    public init(id: UInt32, name: String, x: Double, y: Double, width: Double, height: Double, scale: Double, isMain: Bool) {
        self.id = id; self.name = name; self.x = x; self.y = y
        self.width = width; self.height = height; self.scale = scale; self.isMain = isMain
    }

    /// The display to show: the chosen one while the Mac still has it, else the main display, else the first.
    public static func resolve(_ chosen: UInt32?, in displays: [DisplayInfo]) -> DisplayInfo? {
        if let chosen, let d = displays.first(where: { $0.id == chosen }) { return d }
        return displays.first(where: \.isMain) ?? displays.first
    }
}

/// What works on this Mac right now, so the phone can disable what does not.
public struct Capabilities: Codable, Sendable, Equatable {
    public var canPostEvents: Bool
    public var canReadAccessibility: Bool
    public var canCaptureScreen: Bool
    public var volumeAvailable: Bool
    public var brightnessAvailable: Bool
    public var hasBattery: Bool

    public init(canPostEvents: Bool = false, canReadAccessibility: Bool = false, canCaptureScreen: Bool = false,
                volumeAvailable: Bool = false, brightnessAvailable: Bool = false, hasBattery: Bool = false) {
        self.canPostEvents = canPostEvents
        self.canReadAccessibility = canReadAccessibility
        self.canCaptureScreen = canCaptureScreen
        self.volumeAvailable = volumeAvailable
        self.brightnessAvailable = brightnessAvailable
        self.hasBattery = hasBattery
    }
}

/// The host's answer to a control hello.
public struct Welcome: Codable, Sendable, Equatable {
    public var protocolVersion: Int
    public var hostID: String
    public var hostName: String
    public var hostModel: String
    public var osVersion: String
    public var sessionID: Data
    public var permissions: Permissions
    public var capabilities: Capabilities
    public var locked: Bool
    public var paused: Bool
    public var displays: [DisplayInfo]
    /// Single-use tokens for the secondary channels, valid for 10 s.
    public var channelTokens: [String: Data]
    /// Host monotonic clock (ns) when this was sent, for the first clock estimate.
    public var hostTime: UInt64
    /// The Mac's addresses right now, so the phone's saved routes stay fresh (CONN-17). Absent from older hosts.
    public var addresses: [HostAddress]?
    /// The port Ferry Host listens on now; it falls back to another port when 47800 is taken. Absent from older hosts.
    public var port: UInt16?
    /// Optional features this Mac serves, such as `codeFeature`. Absent from older hosts: nothing optional.
    public var features: [String]?
    /// The way to this Mac through the Ferry relay, for a phone with Allow from away (CONN-28). With `relayFeature`
    /// listed and this absent, the phone forgets its saved relay route.
    public var relay: RelayRoute?

    public init(hostID: String, hostName: String, hostModel: String, osVersion: String, sessionID: Data,
                permissions: Permissions, capabilities: Capabilities, locked: Bool, paused: Bool,
                displays: [DisplayInfo], channelTokens: [String: Data], hostTime: UInt64, addresses: [HostAddress]? = nil,
                port: UInt16? = nil, features: [String]? = nil, relay: RelayRoute? = nil) {
        self.protocolVersion = ferryProtocolVersion
        self.hostID = hostID; self.hostName = hostName; self.hostModel = hostModel; self.osVersion = osVersion
        self.sessionID = sessionID; self.permissions = permissions; self.capabilities = capabilities
        self.locked = locked; self.paused = paused; self.displays = displays
        self.channelTokens = channelTokens; self.hostTime = hostTime; self.addresses = addresses; self.port = port
        self.features = features
        self.relay = relay
    }
}

/// One address the Mac listens on, with what kind of network it is on (CONN-17).
public struct HostAddress: Codable, Sendable, Equatable, Hashable {
    public enum Kind: String, Codable, Sendable {
        /// Wi-Fi or Ethernet, including the iPhone's Personal Hotspot as seen from the Mac.
        case lan
        /// The Mac sharing its connection (Internet Sharing), `bridge` interfaces.
        case bridge
        /// A tunnel (`utun`): Tailscale, or a work VPN such as Zscaler that a phone usually cannot reach.
        case tunnel
    }
    public var address: String
    public var kind: Kind

    public init(_ address: String, kind: Kind) {
        self.address = address
        self.kind = kind
    }
}

/// Why a channel is closing.
public struct Goodbye: Codable, Sendable, Equatable {
    public enum Reason: String, Codable, Sendable {
        case versionMismatch, notPaired, blocked, declined, tokenInvalid, takenOver, revoked, locked, paused, hostQuitting, userStopped, protocolError
        /// A newer connection from the same phone replaced this one; the phone carries on with the newer one (CONN-23).
        case superseded
    }
    public var reason: Reason
    public var message: String

    public init(_ reason: Reason, _ message: String = "") {
        self.reason = reason
        self.message = message
    }
}

// MARK: - Pairing

/// Host to phone during pairing.
public enum PairingStatus: Codable, Sendable, Equatable {
    /// The Allow sheet is open on the Mac; both screens show the match code.
    case waitingForAllow
    case allowed(hostID: String, hostName: String, permissions: Permissions)
    case declined
    /// Someone else presented this QR's token: the pairing was cancelled.
    case tokenReused
}

/// The 6-digit match code both screens show, derived from the Noise handshake hash.
public enum MatchCode {
    public static func from(handshakeHash: Data) -> String {
        let prefix = handshakeHash.prefix(8)
        let value = prefix.reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        let code = value % 1_000_000
        let s = String(format: "%06llu", code)
        return "\(s.prefix(3)) \(s.suffix(3))"
    }
}

/// What the QR code on the Mac carries.
public struct PairingInvite: Codable, Sendable, Equatable {
    public var version: Int
    public var hostPublicKey: Data
    public var token: Data
    public var port: UInt16
    public var addresses: [String]
    public var hostName: String

    public init(hostPublicKey: Data, token: Data, port: UInt16, addresses: [String], hostName: String) {
        self.version = ferryProtocolVersion
        self.hostPublicKey = hostPublicKey
        self.token = token
        self.port = port
        self.addresses = addresses
        self.hostName = hostName
    }

    /// `ferry://pair?d=<base64url JSON>`
    public func url() throws -> URL {
        let json = try JSONEncoder().encode(self)
        var c = URLComponents()
        c.scheme = "ferry"
        c.host = "pair"
        c.queryItems = [URLQueryItem(name: "d", value: json.base64URLEncoded())]
        guard let url = c.url else { throw WireError.invalidValue("invite url") }
        return url
    }

    public init(url: URL) throws {
        guard url.scheme == "ferry", url.host == "pair",
              let d = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "d" })?.value,
              let json = Data(base64URLEncoded: d)
        else { throw WireError.invalidValue("not a Ferry pairing code") }
        self = try JSONDecoder().decode(PairingInvite.self, from: json)
        guard hostPublicKey.count == 32, token.count == 16 else { throw WireError.invalidValue("invite fields") }
        guard version == ferryProtocolVersion else { throw WireError.invalidValue("This pairing code is from a different version of Ferry.") }
    }
}

extension Data {
    public func base64URLEncoded() -> String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    public init?(base64URLEncoded s: String) {
        var b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b.append("=") }
        self.init(base64Encoded: b)
    }
}
