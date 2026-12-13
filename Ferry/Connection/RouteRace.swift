import Foundation
import Network
import FerryKit

/// Races several routes to one Mac (PRD CONN-15): each candidate starts at its delay, the first to finish the Noise
/// handshake wins, and every other one is closed before it can send hello. Noise IK with the Mac's pinned key makes a
/// wrong host fail by itself, so trying more routes is safe. Candidates are deduplicated by key; one added while the
/// race runs joins it, and so does one that failed earlier in this race, so a slow candidate never holds a quick one
/// back. Lives on the main actor; channel callbacks hop here and are matched by identity.
@MainActor
final class RouteRace {
    struct Candidate: Sendable {
        var endpoint: NWEndpoint
        /// For logs: "last", "bonjour", "lan", "away", "tunnel", "test".
        var via: String
        /// Seconds after the race started.
        var delay: TimeInterval
        var prohibitCellular: Bool
        /// Two candidates with one key are one route.
        var key: String
        /// The relay's DIAL line for a route through the relay (CONN-28); nil for a direct route.
        var preamble: Data? = nil
    }

    struct Win {
        let channel: SecureChannel
        let link: TCPLink
        let candidate: Candidate
        /// The address the winning connection actually reached (for a Bonjour service, the resolved one).
        let route: NWEndpoint?
        let path: String
        /// Seconds from the start of the race.
        let elapsed: TimeInterval
    }

    /// Every route worth trying to one Mac now: the Bonjour service if one is seen, and the saved routes in plan
    /// order (PRD CONN-15). Shared by the app's connection and by Siri's one-shots.
    static func candidates(for mac: PairedMac, bonjour: NWEndpoint?, relay: Bool = true) -> [Candidate] {
        let relayCandidate = relay ? relayCandidate(for: mac) : nil
        #if DEBUG
        if TestOverrides.relayOnly { return relayCandidate.map { [$0] } ?? [] }
        if !TestOverrides.endpoints.isEmpty {
            return TestOverrides.endpoints.enumerated().map { i, e in
                Candidate(endpoint: e, via: "test\(i)", delay: RouteBook.stagger * Double(i), prohibitCellular: false, key: "\(e)")
            }
        }
        #endif
        var list: [Candidate] = []
        if let bonjour { list.append(Candidate(endpoint: bonjour, via: "bonjour", delay: 0, prohibitCellular: false, key: "bonjour")) }
        guard let port = NWEndpoint.Port(rawValue: mac.port) else { return list }
        let subnets = IPv4Subnet.current()
        // Routes unseen for 30 days drop out even while the Mac stays away (Codex C1/C2 review 6).
        let routes = RouteBook.prune(mac.routeBook, now: Date())
        for r in RouteBook.plan(routes, onLocalSubnet: { a in subnets.contains { $0.contains(a) } }) {
            list.append(Candidate(endpoint: .hostPort(host: NWEndpoint.Host(r.address), port: port), via: r.via,
                                  delay: r.delay, prohibitCellular: r.prohibitCellular, key: r.address))
        }
        if let relayCandidate { list.append(relayCandidate) }
        return list
    }

    /// The route through the Ferry relay, last in the race (CONN-28). Cellular is fine: the relay is on the internet.
    static func relayCandidate(for mac: PairedMac) -> Candidate? {
        guard let r = mac.relay, let port = NWEndpoint.Port(rawValue: r.port) else { return nil }
        // With no Wi-Fi or Ethernet at all (cellular only), no local route can answer: go at once.
        let delay = IPv4Subnet.current().isEmpty ? 0 : RouteBook.relayDelay
        return Candidate(endpoint: .hostPort(host: NWEndpoint.Host(r.host), port: port), via: "relay", delay: delay,
                         prohibitCellular: false, key: "relay", preamble: RelayWire.dialLine(dial: r.dial))
    }

    private let remoteKey: Data
    private let identity: NoiseKeyPair
    private let role: ChannelRole
    private let label: String
    private let tag: String
    private let startedAt = ProcessInfo.processInfo.systemUptime
    private var keys: Set<String> = []
    /// Keys tried and failed earlier in this race; when they come back they go out as a fresh, staggered wave.
    private var tried: Set<String> = []
    private var live: [String: SecureChannel] = [:]
    private var scheduled = 0
    private(set) var finished = false
    private let onWin: (Win) -> Void
    private let onExhausted: () -> Void
    private let onCandidateFailed: () -> Void

    init(remoteKey: Data, identity: NoiseKeyPair, role: ChannelRole = .control, label: String, tag: String,
         onWin: @escaping (Win) -> Void, onExhausted: @escaping () -> Void, onCandidateFailed: @escaping () -> Void = {}) {
        self.remoteKey = remoteKey
        self.identity = identity
        self.role = role
        self.label = label
        self.tag = tag
        self.onWin = onWin
        self.onExhausted = onExhausted
        self.onCandidateFailed = onCandidateFailed
    }

    private var elapsed: TimeInterval { ProcessInfo.processInfo.systemUptime - startedAt }

    /// Adds candidates; a key already running or waiting in this race is ignored. Returns how many were added.
    @discardableResult
    func add(_ candidates: [Candidate]) -> Int {
        var added = 0
        var wave = 0
        for c in candidates where !finished && keys.insert(c.key).inserted {
            added += 1
            let wait: TimeInterval
            if tried.contains(c.key) {
                // A retry: 150 ms apart from now, so a wave never lands on the Mac all at once (Codex C1/C2 review 5).
                wait = RouteBook.stagger * Double(wave)
                wave += 1
            } else {
                wait = max(0, c.delay - elapsed)
            }
            scheduled += 1
            if wait == 0 {
                launch(c)
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self] in
                    MainActor.assumeIsolated { self?.launch(c) }
                }
            }
        }
        return added
    }

    /// Ends the race without a winner; every candidate closes.
    func cancel() {
        finished = true
        live.values.forEach { $0.close() }
        live = [:]
    }

    private func launch(_ c: Candidate) {
        scheduled -= 1
        guard !finished else { return }
        let link = TCPLink(endpoint: c.endpoint, serviceClass: .interactiveVoice, prohibitCellular: c.prohibitCellular, preamble: c.preamble)
        guard let ch = try? SecureChannel(link: link, side: .initiator(role: role, remoteStatic: remoteKey),
                                          localStatic: identity, handshakeTimeout: 4, label: label) else {
            checkExhausted()
            return
        }
        live[c.key] = ch
        ConnectionLog.write(String(format: "try %@ via=%@ to=%@ at=%.0fms", tag, c.via, "\(c.endpoint)", elapsed * 1000))
        ch.start(.init(
            ready: { [weak self] _ in
                let route = link.effectiveRemote, path = link.pathSummary
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.ready(c, ch, link, route, path) } }
            },
            closed: { [weak self] error in
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.failed(c, ch, error) } }
            }
        ))
    }

    private func ready(_ c: Candidate, _ ch: SecureChannel, _ link: TCPLink, _ route: NWEndpoint?, _ path: String) {
        guard !finished, live[c.key] === ch else { ch.close(); return }
        finished = true
        live[c.key] = nil
        for (key, other) in live {
            ConnectionLog.write("drop \(tag) key=\(key)")
            other.close()
        }
        live = [:]
        onWin(Win(channel: ch, link: link, candidate: c, route: route, path: path, elapsed: elapsed))
    }

    private func failed(_ c: Candidate, _ ch: SecureChannel, _ error: Error?) {
        guard live[c.key] === ch else { return }
        live[c.key] = nil
        // It may be added again on the next retry tick while slower candidates are still out.
        keys.remove(c.key)
        tried.insert(c.key)
        ConnectionLog.write(String(format: "fail %@ via=%@ at=%.0fms error=%@", tag, c.via, elapsed * 1000, error.map { "\($0)" } ?? "closed"))
        checkExhausted()
        if !finished { onCandidateFailed() }
    }

    private func checkExhausted() {
        guard !finished, live.isEmpty, scheduled == 0 else { return }
        finished = true
        onExhausted()
    }
}
