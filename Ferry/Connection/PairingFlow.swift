import Foundation
import Network
import FerryKit

/// Pairing from a scanned (or opened) invite: handshake with the Mac key from the QR, token in the first
/// encrypted message, match code on both screens, Allow at the Mac (PRD PAIR-2, PAIR-3).
@MainActor @Observable
final class PairingFlow {
    enum Step: Equatable {
        case connecting
        case waitingForAllow(code: String)
        case paired(PairedMac)
        case failed(String)
    }

    let invite: PairingInvite
    private(set) var step: Step = .connecting
    private var channel: SecureChannel?
    private var candidates: [NWEndpoint] = []
    private var index = 0
    private var matchCode = ""

    init(invite: PairingInvite) {
        self.invite = invite
    }

    func start() {
        var list: [NWEndpoint] = []
        if let port = NWEndpoint.Port(rawValue: invite.port) {
            list += invite.addresses.map { .hostPort(host: NWEndpoint.Host($0), port: port) }
        }
        // Discovered Macs too, in case the QR's addresses are stale; a wrong Mac fails the handshake.
        list += AppModel.shared.discovery.macs.map(\.endpoint)
        candidates = list
        index = 0
        tryNext()
    }

    func cancel() {
        channel?.close()
        channel = nil
    }

    private func tryNext() {
        guard index < candidates.count else {
            step = .failed(String(localized: "Ferry could not reach the Mac. Check that the phone and the Mac are on the same network."))
            return
        }
        let endpoint = candidates[index]
        index += 1
        let link = TCPLink(endpoint: endpoint)
        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .pair, remoteStatic: invite.hostPublicKey),
                                          localStatic: AppModel.shared.identity, handshakeTimeout: 3, label: "ferry.phone.pair") else { return }
        channel = ch
        ch.start(.init(ready: { [weak self] info in
            PairingFlow.onMain(self) { flow in if flow.channel === ch { flow.ready(info) } }
        }))
        ch.attach(
            frames: { [weak self] frame in PairingFlow.onMain(self) { flow in if flow.channel === ch { flow.handle(frame) } } },
            closed: { [weak self] _ in PairingFlow.onMain(self) { flow in flow.closed(ch) } }
        )
    }

    /// Runs on the main thread, on the flow the callback came from, and only while it is the live one.
    private nonisolated static func onMain(_ flow: PairingFlow?, _ body: @escaping @MainActor (PairingFlow) -> Void) {
        nonisolated(unsafe) let f = flow
        DispatchQueue.main.async { MainActor.assumeIsolated { if let f, AppModel.shared.pairing === f { body(f) } } }
    }

    private func ready(_ info: ChannelInfo) {
        matchCode = MatchCode.from(handshakeHash: info.handshakeHash)
        let hello = Hello(role: .pair, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
                          deviceModel: DeviceInfo.model, pairingToken: invite.token)
        channel?.send(.hello, json: hello)
    }

    private func handle(_ frame: Frame) {
        switch frame.type {
        case .event:
            guard case let .pairing(status)? = try? WireJSON.decode(HostEvent.self, from: frame.payload) else { return }
            switch status {
            case .waitingForAllow:
                step = .waitingForAllow(code: matchCode)
            case let .allowed(hostID, hostName, permissions):
                let mac = PairedMac(hostID: hostID, name: hostName, publicKey: invite.hostPublicKey, addresses: invite.addresses,
                                    port: invite.port, permissions: permissions, pairedAt: Date())
                step = .paired(mac)
                AppModel.shared.paired(mac)
            case .declined:
                step = .failed(String(localized: "The Mac declined. If you did not decline, pair again from the Ferry menu on the Mac."))
            case .tokenReused:
                step = .failed(String(localized: "Someone else used this pairing code. Start pairing again on the Mac, and check the code on both screens."))
            }
        case .goodbye:
            let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
            step = .failed(g?.message.isEmpty == false ? g!.message : "The Mac ended pairing. Start again from the Ferry menu on the Mac.")
        default:
            break
        }
    }

    private func closed(_ ch: SecureChannel) {
        guard ch === channel else { return }
        channel = nil
        switch step {
        case .connecting:
            tryNext()
        case .waitingForAllow:
            step = .failed(String(localized: "The Mac stopped pairing. Start again from the Ferry menu on the Mac."))
        default:
            break
        }
    }
}
