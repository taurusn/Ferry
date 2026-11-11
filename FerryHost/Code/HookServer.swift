import Foundation
import Security

/// One hook call from the helper: its header (mode, account, the Claude Code process) and Claude Code's JSON.
/// For a blocking call, `reply` must be called exactly once; it writes the answer (empty for "no decision") and
/// closes the connection, which ends the helper.
final class HookCall: @unchecked Sendable {
    let blocking: Bool
    /// The session's CLAUDE_CONFIG_DIR, empty for the plain `~/.claude`.
    let config: String
    /// The Claude Code process that ran the hook.
    let claudePID: Int32
    let body: Data
    let arrived = Date()
    private let fd: Int32
    private let lock = NSLock()
    private var done = false

    init(blocking: Bool, config: String, claudePID: Int32, body: Data, fd: Int32) {
        self.blocking = blocking; self.config = config; self.claudePID = claudePID; self.body = body; self.fd = fd
    }

    /// Whether the helper is still there to hear an answer (Claude Code ends it once the session moves on).
    var helperGone: Bool {
        lock.lock(); defer { lock.unlock() }
        if done { return true }
        var p = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
        guard poll(&p, 1, 0) > 0 else { return false }
        // Readable on a socket whose writer already shut down means EOF or an error: the helper closed.
        return p.revents & Int16(POLLHUP | POLLERR) != 0
    }

    /// Returns false when the helper was already gone (the answer reached nobody).
    @discardableResult
    func reply(_ data: Data) -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard !done else { return false }
        done = true
        var ok = true
        data.withUnsafeBytes { raw in
            var off = 0
            while off < raw.count {
                let w = write(fd, raw.baseAddress! + off, raw.count - off)
                if w < 0, errno == EINTR { continue }
                if w <= 0 { ok = false; break }
                off += w
            }
        }
        close(fd)
        return ok
    }

    deinit {
        lock.lock()
        if !done { close(fd) }
        lock.unlock()
    }
}

/// Ferry Host's end of the hook path (CODE-SET-7): a Unix socket in Ferry Host's own folder (mode 0700), accepting
/// only Ferry's helper signed by the same team, checked from the connection's audit token. No TCP port.
final class HookServer: @unchecked Sendable {
    private let path: String
    private let onCall: @Sendable (HookCall) -> Void
    private var listenFD: Int32 = -1
    private var source: DispatchSourceRead?
    private let queue = DispatchQueue(label: "ferry.host.hooks.accept")
    private let workers = DispatchQueue(label: "ferry.host.hooks.read", attributes: .concurrent)
    /// Debug test runs may accept an unsigned helper (spike harness); release builds never do.
    private let requirement: SecRequirement?

    /// Ferry's MCP server (`ferry-hook <socket> mcp`, lane rest): a long-lived connection after the header line.
    private let onMCP: @Sendable (MCPConnection) -> Void

    init(path: String, onCall: @escaping @Sendable (HookCall) -> Void, onMCP: @escaping @Sendable (MCPConnection) -> Void = { $0.close() }) {
        self.path = path
        self.onCall = onCall
        self.onMCP = onMCP
        var req: SecRequirement?
        SecRequirementCreateWithString(
            "identifier \"com.hatim.ferry.hook\" and anchor apple generic and certificate leaf[subject.OU] = \"2U8YZJV343\"" as CFString,
            [], &req)
        requirement = req
    }

    func start() throws {
        let fm = FileManager.default
        let dir = (path as NSString).deletingLastPathComponent
        try fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
        chmod(dir, 0o700)
        // Ferry Host holds the single-instance lock, so a socket file left here belongs to an earlier run.
        unlink(path)
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: addr.sun_path) else { close(fd); throw POSIXError(.ENAMETOOLONG) }
        withUnsafeMutableBytes(of: &addr.sun_path) { raw in
            for (i, b) in bytes.enumerated() { raw[i] = b }
        }
        let bound = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
        guard bound == 0 else { let e = errno; close(fd); throw POSIXError(.init(rawValue: e) ?? .EIO) }
        chmod(path, 0o600)
        guard listen(fd, 64) == 0 else { let e = errno; close(fd); throw POSIXError(.init(rawValue: e) ?? .EIO) }
        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) | O_NONBLOCK)
        listenFD = fd
        let src = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        src.setEventHandler { [weak self] in self?.acceptAll() }
        src.setCancelHandler { close(fd) }
        source = src
        src.resume()
        HostLog.write("code hook socket listening at \(path)")
    }

    func stop() {
        source?.cancel()
        source = nil
        unlink(path)
    }

    private func acceptAll() {
        while true {
            let c = accept(listenFD, nil, nil)
            if c < 0 { return }
            var one: Int32 = 1
            setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout<Int32>.size))
            workers.async { [weak self] in self?.handle(c) }
        }
    }

    private func handle(_ fd: Int32) {
        // Blocking reads with a deadline: the helper sends everything at once, then shuts down its side.
        _ = fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) & ~O_NONBLOCK)
        var tv = timeval(tv_sec: 3, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        guard peerIsHelper(fd) else {
            HostLog.write("code hook refused a peer that is not Ferry's signed helper")
            close(fd)
            return
        }
        let cap = (1 << 20) + 4096
        var data = Data()
        var buf = [UInt8](repeating: 0, count: 65536)
        // The header line first: an MCP connection stays open and is handed over as it is.
        while data.count < cap, data.firstIndex(of: 0x0A) == nil {
            let r = read(fd, &buf, buf.count)
            if r < 0, errno == EINTR { continue }
            if r <= 0 { break }
            data.append(buf, count: r)
        }
        if let nl = data.firstIndex(of: 0x0A),
           let header = try? JSONSerialization.jsonObject(with: data[data.startIndex..<nl]) as? [String: Any],
           header["mode"] as? String == "mcp" {
            var none = timeval(tv_sec: 0, tv_usec: 0)
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &none, socklen_t(MemoryLayout<timeval>.size))
            onMCP(MCPConnection(fd: fd, config: header["config"] as? String ?? "", claudePID: Int32(header["ppid"] as? Int ?? 0),
                                leftover: Data(data[data.index(after: nl)...])))
            return
        }
        while data.count < cap {
            let r = read(fd, &buf, buf.count)
            if r < 0, errno == EINTR { continue }
            if r <= 0 { break }
            data.append(buf, count: r)
        }
        guard let nl = data.firstIndex(of: 0x0A),
              let header = try? JSONSerialization.jsonObject(with: data[data.startIndex..<nl]) as? [String: Any] else {
            close(fd)
            return
        }
        let body = Data(data[data.index(after: nl)...])
        let call = HookCall(blocking: (header["mode"] as? String) == "block", config: header["config"] as? String ?? "",
                            claudePID: Int32(header["ppid"] as? Int ?? 0), body: body, fd: fd)
        if !call.blocking { call.reply(Data()) }
        onCall(call)
    }

    /// The connecting process must be Ferry's helper, signed by this team (CODE-SET-7, review r2 R2-9).
    private func peerIsHelper(_ fd: Int32) -> Bool {
        var token = audit_token_t()
        var len = socklen_t(MemoryLayout<audit_token_t>.size)
        guard getsockopt(fd, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &len) == 0 else { return false }
        let tokenData = withUnsafeBytes(of: &token) { Data($0) }
        var code: SecCode?
        guard SecCodeCopyGuestWithAttributes(nil, [kSecGuestAttributeAudit: tokenData] as CFDictionary, [], &code) == errSecSuccess,
              let code, let requirement else { return false }
        return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
    }
}

/// One MCP client (a Claude Code session running Ferry's `report_progress` server through the helper): newline-delimited
/// JSON-RPC both ways. A thread reads requests and hands each to `handle`; replies are written under a lock.
final class MCPConnection: @unchecked Sendable {
    let config: String
    let claudePID: Int32
    private let fd: Int32
    private let lock = NSLock()
    private var closed = false
    private var pending: Data

    init(fd: Int32, config: String, claudePID: Int32, leftover: Data) {
        self.fd = fd; self.config = config; self.claudePID = claudePID; self.pending = leftover
    }

    /// Reads requests until the client goes; `handle` returns the reply object for a request with an id.
    func run(_ handle: @escaping @Sendable ([String: Any]) -> [String: Any]?) {
        let t = Thread { [self] in
            var buf = [UInt8](repeating: 0, count: 65536)
            while true {
                while let nl = pending.firstIndex(of: 0x0A) {
                    let line = Data(pending[pending.startIndex..<nl])
                    pending = Data(pending[pending.index(after: nl)...])
                    guard let req = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { continue }
                    if let reply = handle(req) { send(reply) }
                }
                if pending.count > (1 << 20) { break }
                let r = read(fd, &buf, buf.count)
                if r < 0, errno == EINTR { continue }
                if r <= 0 { break }
                pending.append(buf, count: r)
            }
            close()
        }
        t.name = "ferry.host.code.mcp"
        t.start()
    }

    func send(_ obj: [String: Any]) {
        guard var data = try? JSONSerialization.data(withJSONObject: obj, options: [.withoutEscapingSlashes]) else { return }
        data.append(0x0A)
        lock.lock(); defer { lock.unlock() }
        guard !closed else { return }
        data.withUnsafeBytes { raw in
            var off = 0
            while off < raw.count {
                let w = write(fd, raw.baseAddress! + off, raw.count - off)
                if w < 0, errno == EINTR { continue }
                if w <= 0 { break }
                off += w
            }
        }
    }

    func close() {
        lock.lock(); defer { lock.unlock() }
        guard !closed else { return }
        closed = true
        Darwin.close(fd)
    }
}
