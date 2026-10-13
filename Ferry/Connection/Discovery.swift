import Foundation
import Network
import FerryKit

/// A Ferry Host seen on this network by Bonjour. Its service name is neutral; the TXT record carries a short
/// host ID that a paired phone matches to the Mac's real name (PRD PAIR-1).
struct DiscoveredMac: Identifiable, Equatable, Sendable {
    var serviceName: String
    var shortID: String
    var endpoint: NWEndpoint
    var id: String { serviceName }
}

@MainActor @Observable
final class Discovery {
    enum Status: Equatable { case idle, browsing, denied(String), failed(String) }

    private(set) var macs: [DiscoveredMac] = []
    private(set) var status: Status = .idle
    private var browser: NWBrowser?

    func start() {
        guard browser == nil else { return }
        let b = NWBrowser(for: .bonjourWithTXTRecord(type: "_ferry._tcp", domain: nil), using: TCPLink.parameters())
        b.stateUpdateHandler = { state in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let d = AppModel.shared.discovery
                    switch state {
                    case .ready: d.status = .browsing
                    case .waiting(let e):
                        d.status = Discovery.isPolicyDenied(e) ? .denied("Local Network is off for Ferry.") : .failed("\(e)")
                    case .failed(let e):
                        d.status = Discovery.isPolicyDenied(e) ? .denied("Local Network is off for Ferry.") : .failed("\(e)")
                        d.restart()
                    default: break
                    }
                }
            }
        }
        b.browseResultsChangedHandler = { results, _ in
            ConnectionLog.write("bonjour " + (results.isEmpty ? "none" : results.map { r in
                if case let .service(name, _, _, _) = r.endpoint { return "\(name)@\(ConnectionLog.interfaces(r.interfaces))" }
                return "\(r.endpoint)"
            }.sorted().joined(separator: " ")))
            let found: [DiscoveredMac] = results.compactMap { r in
                guard case let .service(name, _, _, _) = r.endpoint else { return nil }
                var short = ""
                if case let .bonjour(txt) = r.metadata, let id = txt["id"] { short = id }
                return DiscoveredMac(serviceName: name, shortID: short, endpoint: r.endpoint)
            }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    let model = AppModel.shared
                    model.discovery.macs = found.sorted { $0.serviceName < $1.serviceName }
                    // The Mac appeared or moved: try it now instead of waiting for the next retry (PRD CONN-16).
                    if let c = model.connection, found.contains(where: { $0.shortID == c.mac.shortID }) { c.kick(reason: "bonjour") }
                }
            }
        }
        b.start(queue: DispatchQueue(label: "ferry.discovery"))
        browser = b
    }

    func stop() {
        browser?.cancel()
        browser = nil
        status = .idle
    }

    private func restart() {
        stop()
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { MainActor.assumeIsolated { AppModel.shared.discovery.start() } }
    }

    func endpoint(for mac: PairedMac) -> NWEndpoint? {
        macs.first { $0.shortID == mac.shortID }?.endpoint
    }

    nonisolated static func isPolicyDenied(_ e: NWError) -> Bool {
        if case let .dns(code) = e, code == DNSServiceErrorType(kDNSServiceErr_PolicyDenied) { return true }
        return false
    }
}
