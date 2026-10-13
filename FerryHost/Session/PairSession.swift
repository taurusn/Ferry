import Foundation
import FerryKit

/// One pairing attempt: token check in the first transport message, then the Allow sheet (PRD PAIR-3).
final class PairSession: @unchecked Sendable {
    let id = UUID()
    let info: ChannelInfo
    let matchCode: String
    private(set) var phoneName = "A phone"
    private(set) var phoneModel = ""
    private(set) var awaitingAllow = false
    private unowned let core: HostCore
    private let channel: SecureChannel
    private var gotHello = false
    var hasHello: Bool { gotHello }
    /// The core's pre-hello place, given back on the first message or on close (Codex C1/C2 review 4).
    var preHelloSlot: PreHelloSlot?
    private var done = false

    init(core: HostCore, channel: SecureChannel, info: ChannelInfo) {
        self.core = core
        self.channel = channel
        self.info = info
        self.matchCode = MatchCode.from(handshakeHash: info.handshakeHash)
    }

    func start() {
        channel.attach(
            frames: { [weak self] frame in
                guard let self else { return }
                self.core.queue.async { self.handle(frame) }
            },
            closed: { [weak self] _ in
                guard let self else { return }
                self.done = true
                self.core.queue.async { self.core.giveBack(self.preHelloSlot) }
                self.core.pairSessionEnded(self)
            }
        )
    }

    /// Runs on the core queue.
    private func handle(_ frame: Frame) {
        guard !gotHello else { return }
        gotHello = true
        core.giveBack(preHelloSlot)
        guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
              hello.role == .pair, let token = hello.pairingToken else {
            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.protocolError))) ?? Data()), thenClose: true)
            return
        }
        phoneName = String(hello.deviceName.prefix(60))
        phoneModel = String(hello.deviceModel.prefix(60))
        switch core.checkToken(token, from: self) {
        case .accepted:
            awaitingAllow = true
            channel.send(.event, json: HostEvent.pairing(.waitingForAllow))
            core.requestAllow(self)
        case .reused:
            finish(.tokenReused)
        case .wrong, .expired, .closed:
            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid, "This pairing code is no longer valid. Start pairing again on the Mac."))) ?? Data()), thenClose: true)
        }
    }

    func finish(_ status: PairingStatus) {
        awaitingAllow = false
        channel.send(Frame(.event, (try? WireJSON.encode(HostEvent.pairing(status))) ?? Data()), thenClose: true)
    }
}
