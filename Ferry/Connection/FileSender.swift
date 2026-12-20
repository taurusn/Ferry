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
    /// The one sending run; a new session while it runs asks for another run after it (single flight).
    private var runTask: Task<Void, Never>?
    private var readyWaiter: CheckedContinuation<Bool, Never>?
    private var isReady = false
    /// A new session started while a run was still finishing: run again when it ends (Codex C3/C4 6).
    private var restartWanted = false

    /// A Code reply must wait for the actual name chosen by Downloads, including
    /// any collision suffix. Never carry an unsent attachment to a new connection.
    func attach(_ url: URL, to connection: MacConnection) async throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true, let size = values.fileSize, size >= 0 else {
            throw CommandFailure(.failed, String(localized: "Could not read the file."))
        }
        let generation = connection.teardowns
        let id = add(name: url.lastPathComponent, source: .file(url), size: UInt64(size))
        defer {
            queue.removeAll { $0.0 == id }
            if let i = items.firstIndex(where: { $0.id == id }), items[i].state == .waiting {
                items.remove(at: i)
            }
        }
        while AppModel.shared.connection === connection, connection.teardowns == generation,
              let item = items.first(where: { $0.id == id }) {
            switch item.state {
            case .saved(let name): return name
            case .failed(let message): throw CommandFailure(.failed, message)
            case .waiting, .sending: try await Task.sleep(for: .milliseconds(100))
            }
        }
        throw CommandFailure(.failed, String(localized: "The connection closed before it finished. Send it again."))
    }

    @discardableResult
    func add(name: String, source: Source, size: UInt64) -> UInt32 {
        let id = nextID
        nextID += 1
        items.append(Item(id: id, name: name, size: size))
        queue.append((id, name, source))
        startRun()
        return id
    }

    private func startRun() {
        guard runTask == nil else { restartWanted = true; return }
        runTask = Task { @MainActor in
            await run()
            runTask = nil
            if restartWanted {
                restartWanted = false
                if !queue.isEmpty { startRun() }
            }
        }
    }

    private func run() async {
        guard let c = AppModel.shared.connection, let welcome = c.welcome, c.endpoint != nil else {
            failAll(String(localized: "Not connected to the Mac."))
            return
        }
        // Set when the run starts; if the session's link goes before the files are out, they wait for the next one.
        let generation = c.teardowns
        let moved = { AppModel.shared.connection !== c || c.teardowns != generation }
        do {
            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
            guard let link = c.openLink(serviceClass: .background) else { throw CommandFailure(.failed, String(localized: "Not connected to the Mac.")) }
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
                if !moved() { failAll(String(localized: "The Mac did not accept the files.")) }
                return
            }
            while !queue.isEmpty {
                // Files not started yet wait for the next session instead of failing (PRD CONN-27).
                guard channel === ch else { return }
                let (id, name, source) = queue.removeFirst()
                await send(id: id, name: name, source: source, over: ch)
            }
            ch.close()
            if channel === ch { channel = nil }
        } catch let f as CommandFailure {
            // The session moved on while the channel was being set up: the files wait for the new one.
            guard !moved() else { return }
            failAll(f.message)
        } catch {
            guard !moved() else { return }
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
                guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed before it finished. Send it again.")) }; return }
                await withCheckedContinuation { waiter = $0 }
            }
            guard channel === ch else { update(id) { $0.state = .failed(String(localized: "The connection closed before it finished. Send it again.")) }; return }
            hash.update(data: chunk)
            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
            offset += UInt64(chunk.count)
            update(id) { $0.sent = offset }
        }
        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
        let result = await withCheckedContinuation { c in
            if channel === ch { finished[id] = c } else { c.resume(returning: .failed(id: id, message: String(localized: "It may have reached the Mac. Check Downloads, or send it again."))) }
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
        // Every byte went, but the Mac's answer did not come back: it may have saved the file (Codex round 2).
        for (id, c) in finished {
            c.resume(returning: .failed(id: id, message: String(localized: "It may have reached the Mac. Check Downloads, or send it again.")))
        }
        finished = [:]
    }

    /// A new session started (PRD CONN-27): files still waiting go out on it.
    func sessionStarted() {
        guard !queue.isEmpty else { return }
        startRun()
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
