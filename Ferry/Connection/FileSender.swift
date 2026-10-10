import CryptoKit
import Foundation
import Network
import FerryKit

/// Sends photos and files to the Mac's Downloads on the bulk channel (PRD FILE-1), keeping at most 4 MB
/// unconfirmed so even large files never pile up in memory.
@MainActor @Observable
final class FileSender {
    struct Item: Identifiable, Equatable {
        enum State: Equatable { case waiting, sending, saved(String), failed(String) }
        var id: UInt32
        var name: String
        var size: UInt64
        var sent: UInt64 = 0
        var state: State = .waiting
        var fraction: Double { size == 0 ? 1 : Double(sent) / Double(size) }
    }

    enum Source { case data(Data), file(URL) }

    private(set) var items: [Item] = []
    private var queue: [(UInt32, String, Source)] = []
    private var channel: SecureChannel?
    private var nextID: UInt32 = 1
    private var confirmed: [UInt32: UInt64] = [:]
    private var waiter: CheckedContinuation<Void, Never>?
    private var finished: [UInt32: CheckedContinuation<BulkMessage, Never>] = [:]
    private var busy = false
    private var readyWaiter: CheckedContinuation<Bool, Never>?
    private var isReady = false

    func add(name: String, source: Source, size: UInt64) {
        let id = nextID
        nextID += 1
        items.append(Item(id: id, name: name, size: size))
        queue.append((id, name, source))
        if !busy { Task { await run() } }
    }

    private func run() async {
        busy = true
        defer { busy = false }
        guard let c = AppModel.shared.connection, let welcome = c.welcome, let endpoint = c.endpoint else {
            failAll(String(localized: "Not connected to the Mac."))
            return
        }
        do {
            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
            let link = TCPLink(endpoint: endpoint, serviceClass: .background)
            let ch = try SecureChannel(link: link, side: .initiator(role: .bulk, remoteStatic: c.mac.publicKey),
                                       localStatic: AppModel.shared.identity, label: "ferry.phone.bulk")
            channel = ch
            isReady = false
            ch.start(.init(ready: { _ in
                // The hello goes out only once the handshake is done; offers wait for the Mac's ready below.
                ch.send(.hello, json: Hello(role: .bulk, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
            }))
            // Messages and the close are matched to this exact channel, so an old one never touches a new send.
            ch.attach(frames: { [weak ch] frame in
                guard let ch, frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m, on: ch) } }
            }, closed: { [weak ch] _ in
                guard let ch else { return }
                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed(ch) } }
            })
            let ready = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
                if isReady || channel !== ch { c.resume(returning: isReady && channel === ch) } else { readyWaiter = c }
                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
                    MainActor.assumeIsolated {
                        guard let self, self.channel === ch, let w = self.readyWaiter else { return }
                        self.readyWaiter = nil
                        w.resume(returning: false)
                    }
                }
            }
            guard ready else {
                ch.close()
                if channel === ch { channel = nil }
                failAll(String(localized: "The Mac did not accept the files."))
                return
            }
            while !queue.isEmpty {
                let (id, name, source) = queue.removeFirst()
                guard channel === ch else {
                    update(id) { $0.state = .failed(String(localized: "The connection closed.")) }
                    continue
                }
                await send(id: id, name: name, source: source, over: ch)
            }
            ch.close()
            if channel === ch { channel = nil }
        } catch let f as CommandFailure {
            failAll(f.message)
        } catch {
            failAll(String(localized: "Could not send to the Mac."))
        }
    }

    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
        update(id) { $0.state = .sending }
        var hash = SHA256()
        var offset: UInt64 = 0
        let size = items.first { $0.id == id }?.size ?? 0
        ch.send(Frame(.bulk, BulkMessage.offer(id: id, size: size, name: name).encoded()))
        let reader: (Int) -> Data?
        switch source {
        case .data(let d):
            var pos = 0
            reader = { n in
                guard pos < d.count else { return nil }
                let end = min(pos + n, d.count)
                defer { pos = end }
                return d.subdata(in: pos..<end)
            }
        case .file(let url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed(String(localized: "Could not read the file.")) }; return }
            reader = { n in
                let d = (try? h.read(upToCount: n)) ?? nil
                return d?.isEmpty == false ? d : nil
            }
        }
        while let chunk = reader(BulkMessage.chunkSize) {
            if case .failed = items.first(where: { $0.id == id })?.state { return }
            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
                // A closed channel never answers, so never wait on one.
                guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed.")) }; return }
                await withCheckedContinuation { waiter = $0 }
            }
            guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed.")) }; return }
            hash.update(data: chunk)
            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
            offset += UInt64(chunk.count)
            update(id) { $0.sent = offset }
        }
        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
        let result = await withCheckedContinuation { c in
            if channel === ch { finished[id] = c } else { c.resume(returning: .failed(id: id, message: String(localized: "The connection closed."))) }
        }
        switch result {
        case .saved(_, let n): update(id) { $0.state = .saved(n); $0.sent = $0.size }
        case .failed(_, let msg): update(id) { $0.state = .failed(msg) }
        default: break
        }
    }

    func received(_ m: BulkMessage, on ch: SecureChannel) {
        guard channel === ch else { return }
        switch m {
        case .ready:
            isReady = true
            readyWaiter?.resume(returning: true)
            readyWaiter = nil
        case let .progress(id, received):
            confirmed[id] = received
            waiter?.resume()
            waiter = nil
        case let .saved(id, _), let .failed(id, _):
            if case .failed(_, let msg) = m { update(id) { $0.state = .failed(msg) } }
            finished.removeValue(forKey: id)?.resume(returning: m)
            waiter?.resume()
            waiter = nil
        default:
            break
        }
    }

    private func channelClosed(_ ch: SecureChannel) {
        guard channel === ch else { return }
        channel = nil
        readyWaiter?.resume(returning: false)
        readyWaiter = nil
        waiter?.resume()
        waiter = nil
        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
        finished = [:]
    }

    private func failAll(_ message: String) {
        for i in items.indices where items[i].state == .waiting || items[i].state == .sending { items[i].state = .failed(message) }
        queue = []
    }

    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
    }

    func clearDone() {
        items.removeAll { if case .saved = $0.state { return true }; return false }
    }
}
