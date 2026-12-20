import Foundation
import Synchronization
import FerryKit

/// A second provider for the existing Code tab. The worker owns the readers and
/// follows. Only the small list crosses queues, never the local file paths.
final class CodexSessions: @unchecked Sendable {
    private let worker = DispatchQueue(label: "ferry.host.codex", qos: .utility)
    private let visible = Mutex<[CodeSessionInfo]>([])
    var rows: [CodeSessionInfo] { visible.withLock { $0 } }
    private var watchers: Set<ObjectIdentifier> = []
    private var timer: DispatchSourceTimer?
    private var files: [String: Reader] = [:]
    private struct Follow {
        let ref: CodeSessionRef
        var count: Int
        let send: @Sendable (CodeEntriesDelta) -> Void
    }
    private var follows: [ObjectIdentifier: Follow] = [:]
    private let home: URL
    private var socketPath: String { home.appendingPathComponent("app-server-control/app-server-control.sock").path }

    init() {
        #if DEBUG
        if let dir = HostLane.dir, ProcessInfo.processInfo.environment["FERRY_TEST_CODEX"] == "1" {
            home = dir.appendingPathComponent("codex")
            return
        }
        #endif
        home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
    }

    func watch(_ owner: ObjectIdentifier, on: Bool, changed: @escaping @Sendable () -> Void) {
        worker.async { [self] in
            if !on {
                watchers.remove(owner)
                follows[owner] = nil
                if watchers.isEmpty {
                    timer?.cancel()
                    timer = nil
                    files.removeAll()
                    visible.withLock { $0 = [] }
                }
                return
            }
            watchers.insert(owner)
            guard timer == nil else { return }
            let t = DispatchSource.makeTimerSource(queue: worker)
            t.schedule(deadline: .now(), repeating: 2, leeway: .milliseconds(100))
            t.setEventHandler { [weak self] in
                guard let self, !self.watchers.isEmpty else { return }
                if self.refresh() { changed() }
            }
            timer = t
            t.resume()
        }
    }

    /// Standalone CLI sessions hold their rollout open, but are absent from the
    /// daemon's loaded list. Do not enumerate archived or recently edited files.
    private func openFiles() -> [String] {
        let (status, out) = CodeProcess.run("/usr/sbin/lsof", ["-nP", "-Fpcn", "-c", "/^codex$/"],
                                                  env: ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin"], timeout: 2)
        guard status == 0 else { return [] }
        return out.split(separator: "\n").compactMap {
            $0.hasPrefix("n/") && $0.contains("/rollout-") && $0.hasSuffix(".jsonl") ? String($0.dropFirst()) : nil
        }
    }

    private typealias Object = CodexSocket.Object

    private func thread(_ id: String, on sock: CodexSocket) throws -> Object {
        let result = try sock.call("thread/read", ["threadId": id, "includeTurns": false])
        guard let t = result["thread"] as? Object, t["id"] as? String == id,
              t["parentThreadId"] as? String == nil, t["ephemeral"] as? Bool != true,
              t["source"] is String else { throw CodexSocket.Failure.invalid }
        return t
    }

    @discardableResult
    private func refresh() -> Bool {
        var loaded: [String: Object] = [:]
        var paths = Set(openFiles())
        if let sock = try? CodexSocket(path: socketPath),
           let ids = try? sock.call("thread/loaded/list")["data"] as? [String] {
            for id in ids.prefix(64) {
                guard let t = try? thread(id, on: sock), let path = t["path"] as? String else { continue }
                loaded[id] = t
                paths.insert(path)
            }
        }
        let root = home.appendingPathComponent("sessions").resolvingSymlinksInPath().path + "/"
        var next: [String: Reader] = [:]
        var list: [CodeSessionInfo] = []
        for path in paths.sorted() {
            let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
            guard url.path.hasPrefix(root), url.lastPathComponent.hasPrefix("rollout-"), url.pathExtension == "jsonl" else { continue }
            let id = String(url.deletingPathExtension().lastPathComponent.suffix(36))
            guard UUID(uuidString: id) != nil, next[id] == nil else { continue }
            let existing = files[id].flatMap { $0.url == url ? $0 : nil }
            guard let file = existing ?? Reader(url, id: id), file.update() else { continue }
            let t = loaded[id]
            let status = (t?["status"] as? Object).flatMap(CodexRollout.status)
            let state = status ?? file.contents.state
            let title = (t?["name"] as? String).flatMap { $0.isEmpty ? nil : String($0.prefix(100)) }
            let date = Date(timeIntervalSince1970: t?["updatedAt"] as? Double ?? file.modified.timeIntervalSince1970)
            let since = file.info?.state == state ? file.info?.since ?? date : date
            var info = CodeSessionInfo(account: CodeSessionRef.codexAccount, sessionID: id,
                title: title ?? file.contents.firstPrompt ?? "Codex", folder: t?["cwd"] as? String ?? file.folder,
                branch: (t?["gitInfo"] as? Object)?["branch"] as? String, kind: .interactive,
                place: status == nil ? "Terminal" : "Mac", state: state,
                waitingFor: state == .needsYou ? "Answer in Codex on the Mac." : nil,
                since: since, model: t?["model"] as? String)
            info.codexCanReply = status == .idle || status == .working
            file.info = info
            next[id] = file
            list.append(info)
        }
        files = next
        for (owner, var follow) in follows {
            guard let file = files[follow.ref.sessionID] else { continue }
            let entries = file.contents.entries
            if entries.count < follow.count { follow.count = 0 }
            for e in entries.dropFirst(follow.count) {
                follow.send(CodeEntriesDelta(session: follow.ref, entries: [e]))
            }
            follow.count = entries.count
            follows[owner] = follow
        }
        return visible.withLock {
            if $0 == list { return false }
            $0 = list
            return true
        }
    }

    func read(_ ref: CodeSessionRef, before: String?, limit: Int) -> Result<ReplyValue, CommandFailure> {
        worker.sync {
            if files[ref.sessionID] == nil, !watchers.isEmpty { refresh() }
            guard let file = files[ref.sessionID], let info = file.info, file.update(),
                  let (page, more) = ConversationReader.page(file.contents.entries, before: before, limit: limit) else {
                return .failure(CommandFailure(.notFound, "That Codex conversation is no longer available."))
            }
            let facts = CodeSessionFacts(model: info.model, folder: info.folder, branch: info.branch)
            var conv = CodeConversation(session: ref, entries: page, hasMore: more, facts: facts)
            while conv.entries.count > 1, (try? WireJSON.encode(conv).count) ?? 0 > 240_000 {
                conv.entries.removeFirst(max(1, conv.entries.count / 10))
                conv.hasMore = true
            }
            return .success(.codeConversation(conv))
        }
    }

    func follow(_ ref: CodeSessionRef?, owner: ObjectIdentifier, send: @escaping @Sendable (CodeEntriesDelta) -> Void) {
        worker.async { [self] in
            follows[owner] = nil
            guard let ref, watchers.contains(owner) else { return }
            let count = files[ref.sessionID]?.contents.entries.count ?? 0
            follows[owner] = Follow(ref: ref, count: max(0, count - 20), send: send)
        }
    }

    // Only accept IDs uploaded by this phone for this exact thread. The Mac
    // chooses a fresh storage name, separate from the IDs used by Claude.
    private struct Upload: Hashable {
        let owner: String
        let thread: String
        let id: String
    }
    private var uploads: [Upload: String] = [:]

    func save(_ photo: CodePhoto, owner: String, allowed: @escaping CodeRunner.Allowed, done: @escaping CodeRunner.Done) {
        worker.async { [self] in
            guard photo.session.isCodex, CodePhoto.validID(photo.id), files[photo.session.sessionID] != nil else {
                return done(.failure(CommandFailure(.failed, "Reply in Codex on the Mac.")))
            }
            if let why = allowed() { return done(.failure(CommandFailure(.notPermitted, why))) }
            let key = Upload(owner: owner, thread: photo.session.sessionID, id: photo.id)
            uploads = uploads.filter { CodePhotos.url($0.value) != nil }
            guard uploads.count < 64 || uploads[key] != nil else {
                return done(.failure(CommandFailure(.busy, "Too many unsent photos on the Mac.")))
            }
            var local = photo
            local.id = UUID().uuidString
            if let failure = CodePhotos.save(local) { return done(.failure(failure)) }
            if let old = uploads.updateValue(local.id, forKey: key) { CodePhotos.discard([old]) }
            done(.success(.done))
        }
    }

    /// Address the thread that is already running. Never resume a second copy,
    /// inject keys, override settings, or retry a write with an uncertain outcome.
    func say(_ say: CodeSay, owner: String, allowed: @escaping CodeRunner.Allowed, done: @escaping CodeRunner.Done) {
        worker.async { [self] in
            let id = say.session.sessionID
            let text = say.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let keys = (say.photos ?? []).map { Upload(owner: owner, thread: id, id: $0) }
            guard !text.isEmpty || !keys.isEmpty, text.utf8.count <= 32_768,
                  keys.count <= CodePhoto.maxPerReply, Set(keys).count == keys.count else {
                return done(.failure(CommandFailure(.unsupported, "Send up to 32 KB of text and four photos to Codex.")))
            }
            let stored = keys.compactMap { uploads[$0] }
            let urls = stored.compactMap(CodePhotos.url)
            guard urls.count == keys.count else {
                return done(.failure(CommandFailure(.failed, "A photo is missing. Send the reply again.")))
            }
            guard let file = files[id], let sock = try? CodexSocket(path: socketPath),
                  let ids = try? sock.call("thread/loaded/list")["data"] as? [String], ids.contains(id),
                  let t = try? thread(id, on: sock), t["path"] as? String == file.url.path,
                  let status = t["status"] as? Object, let state = CodexRollout.status(status),
                  state == .idle || state == .working else {
                return done(.failure(CommandFailure(.busy, "Reply in Codex on the Mac.")))
            }
            if let why = allowed() { return done(.failure(CommandFailure(.notPermitted, why))) }
            do {
                var inputs: [Object] = urls.map { ["type": "localImage", "path": $0.path] }
                if !text.isEmpty { inputs.append(["type": "text", "text": text, "text_elements": []]) }
                // After a socket error the turn may already be running. Never delete
                // or overwrite an image it might still be reading.
                for key in keys { uploads.removeValue(forKey: key) }
                CodePhotos.markPasted(stored)
                let result = try sock.call("turn/start", ["threadId": id, "input": inputs])
                guard let turn = result["turn"] as? Object, turn["id"] is String,
                      turn["status"] as? String != "failed" else { throw CodexSocket.Failure.rejected }
                done(.success(.codeSaid(.delivered)))
            } catch CodexSocket.Failure.rejected {
                done(.failure(CommandFailure(.failed, "Codex declined the reply. Check the session on the Mac.")))
            } catch {
                done(.failure(CommandFailure(.failed, "Check Codex on the Mac before sending again. Delivery is uncertain.")))
            }
        }
    }

    private final class Reader {
        let url: URL
        let folder: String
        var info: CodeSessionInfo?
        var contents = CodexRollout()
        var modified = Date.distantPast
        var offset: UInt64 = 0

        init?(_ url: URL, id: String) {
            guard let f = try? FileHandle(forReadingFrom: url) else { return nil }
            defer { try? f.close() }
            guard let data = try? f.read(upToCount: 1024 * 1024), let end = data.firstIndex(of: 10),
                  let first = try? JSONSerialization.jsonObject(with: data[..<end]) as? Object,
                  first["type"] as? String == "session_meta", let meta = first["payload"] as? Object,
                  meta["id"] as? String == id, let source = meta["source"] as? String,
                  ["cli", "vscode", "appServer"].contains(source) else { return nil }
            self.url = url
            folder = meta["cwd"] as? String ?? ""
        }

        func update() -> Bool {
            guard let h = try? FileHandle(forReadingFrom: url) else { return false }
            defer { try? h.close() }
            do {
                let size = try h.seekToEnd()
                if size < offset { contents = CodexRollout(); offset = 0 }
                if size == offset { return true }
                try h.seek(toOffset: offset)
                while offset < size {
                    guard let data = try h.read(upToCount: Int(min(size - offset, 512 * 1024))), !data.isEmpty else { return false }
                    contents.append(data)
                    offset += UInt64(data.count)
                }
                modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
                return true
            } catch { return false }
        }
    }
}
