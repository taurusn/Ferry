import Foundation
import Testing
@testable import FerryKit

@Suite("Saved routes: merging, pruning and the race plan (PRD CONN-15, CONN-17)")
struct RouteBookTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let home = IPv4Subnet(address: IPv4Subnet.parse("192.168.8.0")!, mask: 0xFFFF_FF00)

    @Test("addresses parse strictly; subnets match only their own network")
    func parsing() {
        #expect(IPv4Subnet.parse("10.2.30.15") == 0x0A02_1E0F)
        for bad in ["10.2.30", "10.2.30.256", "a.b.c.d", "10..30.15", "1.2.3.4.5", "", "fe80::1", "１.2.3.4"] {
            #expect(IPv4Subnet.parse(bad) == nil, "\(bad)")
        }
        #expect(home.contains("192.168.8.20"))
        #expect(!home.contains("192.168.1.140"))
        #expect(!home.contains("fe80::1%awdl0"))
    }

    @Test("shared address space counts as a tunnel; scopes are stripped; IPv6 is never saved")
    func kindsAndSaving() {
        #expect(RouteBook.kind(guessingFrom: "100.64.0.1") == .tunnel)
        #expect(RouteBook.kind(guessingFrom: "100.127.255.254") == .tunnel)
        #expect(RouteBook.kind(guessingFrom: "100.128.0.1") == .lan)
        #expect(RouteBook.kind(guessingFrom: "192.168.1.140") == .lan)
        #expect(RouteBook.saveable("10.2.30.15%en0") == "10.2.30.15")
        #expect(RouteBook.saveable("fe80::1c2d%awdl0") == nil)
        #expect(RouteBook.saveable("Ferry-0CCD._ferry._tcp.local.") == nil)
        #expect(RouteBook.saveable("127.0.0.1") == nil)
        #expect(RouteBook.saveable("169.254.87.100") == nil)
        let old = [SavedRoute(address: "169.254.87.100", kind: .lan, source: .host, lastSeen: now),
                   SavedRoute(address: "172.20.10.2", kind: .lan, source: .success, lastSeen: now, lastSuccess: now)]
        #expect(RouteBook.prune(old, now: now).map(\.address) == ["172.20.10.2"])
    }

    @Test("an older list migrates once per address, the Zscaler address as a tunnel")
    func migration() {
        let routes = RouteBook.migrate(addresses: ["192.168.1.140", "100.64.0.1", "192.168.1.140"], pairedAt: now)
        #expect(routes.map(\.address) == ["192.168.1.140", "100.64.0.1"])
        #expect(routes.map(\.kind) == [.lan, .tunnel])
        #expect(routes.allSatisfy { $0.source == .pairing && $0.lastSuccess == nil })
    }

    @Test("the Mac's report merges in; it never removes routes for other places and never downgrades a source")
    func merging() {
        var routes = RouteBook.migrate(addresses: ["192.168.8.20"], pairedAt: now.addingTimeInterval(-86_400))
        routes = RouteBook.recordSuccess(routes, address: "192.168.8.20", now: now.addingTimeInterval(-3600))
        routes = RouteBook.merge(routes, host: [HostAddress("10.2.30.15", kind: .lan), HostAddress("100.64.0.1", kind: .tunnel),
                                                HostAddress("fe80::1", kind: .lan)], now: now)
        #expect(routes.map(\.address) == ["192.168.8.20", "10.2.30.15", "100.64.0.1"])
        #expect(routes[0].source == .success)
        #expect(routes[1].source == .host)
        // Seen again from the host: the success stays a success.
        routes = RouteBook.merge(routes, host: [HostAddress("192.168.8.20", kind: .lan)], now: now)
        #expect(routes[0].source == .success)
        #expect(routes[0].lastSeen == now)
    }

    @Test("routes unseen for 30 days drop out, and at most 8 stay, the most recently useful")
    func pruning() {
        var routes: [SavedRoute] = []
        for i in 0..<12 {
            routes.append(SavedRoute(address: "10.0.0.\(i)", kind: .lan, source: .host, lastSeen: now.addingTimeInterval(-Double(i) * 3600)))
        }
        routes.append(SavedRoute(address: "10.0.1.1", kind: .lan, source: .host, lastSeen: now.addingTimeInterval(-31 * 86_400)))
        routes.append(SavedRoute(address: "10.0.1.2", kind: .lan, source: .success, lastSeen: now.addingTimeInterval(-20 * 86_400),
                                 lastSuccess: now.addingTimeInterval(-60)))
        let kept = RouteBook.prune(routes, now: now)
        #expect(kept.count == 8)
        #expect(!kept.contains { $0.address == "10.0.1.1" })
        #expect(kept.contains { $0.address == "10.0.1.2" })
        #expect(kept.contains { $0.address == "10.0.0.0" })
        #expect(!kept.contains { $0.address == "10.0.0.11" })
    }

    @Test("plan: the last route that worked first, local routes 150 ms apart, other places and tunnels after 1 s")
    func planAtHome() {
        let routes = [
            SavedRoute(address: "100.64.0.1", kind: .tunnel, source: .host, lastSeen: now),
            SavedRoute(address: "10.2.30.15", kind: .lan, source: .success, lastSeen: now, lastSuccess: now.addingTimeInterval(-7200)),
            SavedRoute(address: "192.168.8.20", kind: .lan, source: .success, lastSeen: now, lastSuccess: now.addingTimeInterval(-60)),
            SavedRoute(address: "192.168.8.33", kind: .lan, source: .host, lastSeen: now),
        ]
        let plan = RouteBook.plan(routes, onLocalSubnet: home.contains)
        #expect(plan.map(\.address) == ["192.168.8.20", "192.168.8.33", "10.2.30.15", "100.64.0.1"])
        #expect(plan.map(\.via) == ["last", "lan", "away", "tunnel"])
        #expect(plan.map(\.delay) == [0, 0.15, 1.0, 1.15])
        #expect(plan.map(\.prohibitCellular) == [true, true, true, false])
    }

    @Test("plan away from home: a stale home route never goes first")
    func planElsewhere() {
        let office = IPv4Subnet(address: IPv4Subnet.parse("10.2.16.0")!, mask: 0xFFFF_F000)
        let routes = [SavedRoute(address: "192.168.8.20", kind: .lan, source: .success, lastSeen: now, lastSuccess: now)]
        let plan = RouteBook.plan(routes, onLocalSubnet: office.contains)
        #expect(plan == [PlannedRoute(address: "192.168.8.20", delay: 1.0, prohibitCellular: true, via: "away")])
        // No Wi-Fi at all: nothing is local, nothing goes first.
        #expect(RouteBook.plan(routes, onLocalSubnet: { _ in false }).first?.delay == 1.0)
    }

    @Test("manual routes never expire, never lose their source and take hostnames")
    func manualRoutes() throws {
        let m = try #require(RouteBook.manual("macbook.tail1234.ts.net", now: now.addingTimeInterval(-90 * 86_400)))
        #expect(m.kind == .tunnel)
        #expect(RouteBook.manual("  ", now: now) == nil)
        var routes = [m]
        routes = RouteBook.recordSuccess(routes, address: "192.168.8.20", now: now)
        routes = RouteBook.prune(routes, now: now)
        #expect(routes.contains { $0.address == "macbook.tail1234.ts.net" && $0.source == .manual })
        let ip = try #require(RouteBook.manual("192.168.8.20", now: now))
        routes = RouteBook.recordSuccess([ip], address: "192.168.8.20", now: now)
        #expect(routes[0].source == .manual)
        #expect(routes[0].lastSuccess == now)
        var many = [m]
        for i in 0..<10 { many.append(SavedRoute(address: "10.0.0.\(i)", kind: .lan, source: .host, lastSeen: now)) }
        let kept = RouteBook.prune(many, now: now)
        #expect(kept.count == RouteBook.maxRoutes + 1)
        #expect(kept.contains { $0.source == .manual })
    }

    @Test("plan: a tunnel that worked last goes first, and the plan is capped")
    func planTunnelAndCap() {
        var routes = [SavedRoute(address: "100.101.102.103", kind: .tunnel, source: .success, lastSeen: now, lastSuccess: now)]
        for i in 0..<7 { routes.append(SavedRoute(address: "192.168.8.\(40 + i)", kind: .lan, source: .host, lastSeen: now)) }
        let plan = RouteBook.plan(routes, onLocalSubnet: home.contains)
        #expect(plan.count == RouteBook.maxPlanned)
        #expect(plan[0] == PlannedRoute(address: "100.101.102.103", delay: 0, prohibitCellular: false, via: "last"))
    }
}
