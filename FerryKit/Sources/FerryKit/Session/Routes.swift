import Foundation

/// A saved way to reach a paired Mac (PRD CONN-17): where it came from, and when it was last seen and last worked.
public struct SavedRoute: Codable, Sendable, Equatable {
    /// Where the phone learned the route. A later, better source replaces an earlier one, never the other way; a
    /// route the person typed in (`manual`, PRD CONN-2) is never replaced and never expires.
    public enum Source: String, Codable, Sendable, Comparable {
        case pairing, host, success, manual

        private var rank: Int { switch self { case .pairing: 0; case .host: 1; case .success: 2; case .manual: 3 } }
        public static func < (a: Source, b: Source) -> Bool { a.rank < b.rank }
    }

    public var address: String
    public var kind: HostAddress.Kind
    public var source: Source
    public var lastSeen: Date
    public var lastSuccess: Date?

    public init(address: String, kind: HostAddress.Kind, source: Source, lastSeen: Date, lastSuccess: Date? = nil) {
        self.address = address
        self.kind = kind
        self.source = source
        self.lastSeen = lastSeen
        self.lastSuccess = lastSuccess
    }
}

/// One route to try in a race, with when to start it (PRD CONN-15).
public struct PlannedRoute: Sendable, Equatable {
    public var address: String
    /// Seconds after the race starts.
    public var delay: TimeInterval
    /// LAN and hotspot routes must not go out over cellular, where they can only hang.
    public var prohibitCellular: Bool
    /// For logs: "last", "lan", "away" (a LAN route for another place) or "tunnel".
    public var via: String
}

/// The rules for keeping and ranking a Mac's saved routes. Pure, so they are tested on their own.
public enum RouteBook {
    public static let maxRoutes = 8
    public static let maxAge: TimeInterval = 30 * 86_400
    public static let stagger: TimeInterval = 0.15
    /// Routes for another place, and tunnels, wait this long, after Bonjour and the local routes had their chance.
    public static let laterDelay: TimeInterval = 1.0
    public static let maxPlanned = 5
    /// The relay joins a race this long after it starts (CONN-28): at home the local routes have won by then, so the
    /// relay is only dialled when they cannot answer.
    public static let relayDelay: TimeInterval = 1.5

    /// The kind of an address from a source that does not say (the pairing QR, older saved lists).
    /// 100.64.0.0/10 is shared address space: tunnels such as Tailscale and work VPNs use it, home networks never do.
    public static func kind(guessingFrom address: String) -> HostAddress.Kind {
        guard let ip = IPv4Subnet.parse(address) else { return .lan }
        return (ip & 0xFFC0_0000) == 0x6440_0000 ? .tunnel : .lan
    }

    /// The address as it can be saved: an IPv4 address without its interface scope ("10.2.30.15%en0" becomes
    /// "10.2.30.15"). Nil for IPv6, whose link-local addresses change and only mean something on one link; for
    /// loopback, which only the simulator ever reaches; and for IPv4 link-local (169.254.0.0/16), such as the USB cable
    /// link, which exists only while it is plugged in and is found again by Bonjour when it is.
    public static func saveable(_ address: String) -> String? {
        let bare = String(address.split(separator: "%", maxSplits: 1).first ?? "")
        guard let ip = IPv4Subnet.parse(bare), ip >> 24 != 127, ip >> 16 != 0xA9FE else { return nil }
        return bare
    }

    /// Drops routes that should never have been saved (older builds kept link-local addresses).
    public static func clean(_ routes: [SavedRoute]) -> [SavedRoute] {
        routes.filter { $0.source == .manual || saveable($0.address) != nil }
    }

    /// Routes from an older saved list of plain addresses.
    public static func migrate(addresses: [String], pairedAt: Date) -> [SavedRoute] {
        var out: [SavedRoute] = []
        for a in addresses {
            guard let s = saveable(a), !out.contains(where: { $0.address == s }) else { continue }
            out.append(SavedRoute(address: s, kind: kind(guessingFrom: s), source: .pairing, lastSeen: pairedAt))
        }
        return out
    }

    /// Adds what the Mac reports now. Merges, never replaces: routes for other places stay (fresh review 10).
    public static func merge(_ routes: [SavedRoute], host: [HostAddress], now: Date) -> [SavedRoute] {
        var out = routes
        for h in host {
            guard let s = saveable(h.address) else { continue }
            if let i = out.firstIndex(where: { $0.address == s }) {
                out[i].kind = h.kind
                out[i].lastSeen = now
                out[i].source = max(out[i].source, .host)
            } else {
                out.append(SavedRoute(address: s, kind: h.kind, source: .host, lastSeen: now))
            }
        }
        return prune(out, now: now)
    }

    /// Records the route a session actually used.
    public static func recordSuccess(_ routes: [SavedRoute], address: String, now: Date) -> [SavedRoute] {
        guard let s = saveable(address) else { return routes }
        var out = routes
        if let i = out.firstIndex(where: { $0.address == s }) {
            out[i].source = max(out[i].source, .success)
            out[i].lastSeen = now
            out[i].lastSuccess = now
        } else {
            out.append(SavedRoute(address: s, kind: kind(guessingFrom: s), source: .success, lastSeen: now, lastSuccess: now))
        }
        return prune(out, now: now)
    }

    /// A route the person typed in: an IPv4 address or a hostname (a Tailscale name, say), kept as given.
    public static func manual(_ address: String, now: Date) -> SavedRoute? {
        let a = address.trimmingCharacters(in: .whitespaces)
        guard !a.isEmpty, a.count <= 253, !a.contains(" ") else { return nil }
        return SavedRoute(address: a, kind: IPv4Subnet.parse(a) == nil ? .tunnel : kind(guessingFrom: a), source: .manual, lastSeen: now)
    }

    /// Drops routes unseen for 30 days and keeps the 8 most recently useful; manual routes always stay.
    public static func prune(_ routes: [SavedRoute], now: Date) -> [SavedRoute] {
        let fresh = clean(routes).filter { $0.source == .manual || now.timeIntervalSince($0.lastSeen) < maxAge }
        let automatic = fresh.filter { $0.source != .manual }
        guard automatic.count > maxRoutes else { return fresh }
        let keep = automatic.sorted { recency($0) > recency($1) }.prefix(maxRoutes)
        return fresh.filter { r in r.source == .manual || keep.contains(where: { $0.address == r.address }) }
    }

    private static func recency(_ r: SavedRoute) -> Date { max(r.lastSuccess ?? .distantPast, r.lastSeen) }

    /// The order to try saved routes in. The last route that worked goes first if it fits the network the phone is
    /// on now; then LAN and hotspot routes on one of the phone's subnets, 150 ms apart; then, after 1 s, routes for
    /// other places and tunnels. A LAN route for another place is tried late so the phone does not knock on some
    /// stranger's device on a hotel network straight away.
    public static func plan(_ routes: [SavedRoute], onLocalSubnet: (String) -> Bool) -> [PlannedRoute] {
        let ranked = routes.sorted { a, b in
            if (a.lastSuccess ?? .distantPast) != (b.lastSuccess ?? .distantPast) { return (a.lastSuccess ?? .distantPast) > (b.lastSuccess ?? .distantPast) }
            if a.source != b.source { return a.source > b.source }
            return a.lastSeen > b.lastSeen
        }
        var first: [PlannedRoute] = [], local: [PlannedRoute] = [], later: [PlannedRoute] = []
        for (i, r) in ranked.enumerated() {
            // A typed-in hostname is resolved by the system; treat it like a tunnel route.
            let near = r.kind != .tunnel && onLocalSubnet(r.address)
            let prohibit = r.kind != .tunnel
            if i == 0, r.lastSuccess != nil, near || r.kind == .tunnel {
                first.append(PlannedRoute(address: r.address, delay: 0, prohibitCellular: prohibit, via: "last"))
            } else if near {
                local.append(PlannedRoute(address: r.address, delay: 0, prohibitCellular: true, via: "lan"))
            } else {
                later.append(PlannedRoute(address: r.address, delay: 0, prohibitCellular: prohibit, via: r.kind == .tunnel ? "tunnel" : "away"))
            }
        }
        for i in local.indices { local[i].delay = stagger * Double(i + 1) }
        // Tunnels after LAN routes for other places.
        later.sort { ($0.via == "tunnel" ? 1 : 0) < ($1.via == "tunnel" ? 1 : 0) }
        for i in later.indices { later[i].delay = laterDelay + stagger * Double(i) }
        return Array((first + local + later).prefix(maxPlanned))
    }
}

/// An IPv4 network and mask, for "is this saved address on the network I am on?".
public struct IPv4Subnet: Sendable, Equatable {
    public var network: UInt32
    public var mask: UInt32

    public init(address: UInt32, mask: UInt32) {
        self.network = address & mask
        self.mask = mask
    }

    public func contains(_ address: String) -> Bool {
        guard let ip = IPv4Subnet.parse(address) else { return false }
        return ip & mask == network
    }

    /// Dotted IPv4 to a host-order number; nil for anything else.
    public static func parse(_ s: String) -> UInt32? {
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var value: UInt32 = 0
        for p in parts {
            guard !p.isEmpty, p.count <= 3, p.allSatisfy(\.isASCII), let n = UInt32(p), n <= 255 else { return nil }
            value = value << 8 | n
        }
        return value
    }

    /// This device's IPv4 subnets on Wi-Fi, Ethernet and hotspot interfaces (`en`, `bridge`), not cellular or tunnels.
    public static func current() -> [IPv4Subnet] {
        var out: [IPv4Subnet] = []
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return [] }
        defer { freeifaddrs(ifaddr) }
        var p: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = p {
            defer { p = cur.pointee.ifa_next }
            let flags = Int32(cur.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0, let addr = cur.pointee.ifa_addr, let mask = cur.pointee.ifa_netmask,
                  addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            let name = String(cString: cur.pointee.ifa_name)
            guard name.hasPrefix("en") || name.hasPrefix("bridge") else { continue }
            let a = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            let m = mask.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { UInt32(bigEndian: $0.pointee.sin_addr.s_addr) }
            if m != 0 { out.append(IPv4Subnet(address: a, mask: m)) }
        }
        return out
    }
}
