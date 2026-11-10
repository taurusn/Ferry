import Foundation
import FerryKit

/// Adds and removes Ferry's hook entries in Claude Code's settings files, with the owner's click (CODE-SET-2, 7, 9).
///
/// - Writes through symlinks: on this Mac every account's `settings.json` is a link to `~/.claude/settings.json`
///   (spike S8); replacing a link with a file would silently split the accounts. Ferry resolves the link, writes a
///   temporary file beside the real file and renames it over the real file.
/// - Keeps the owner's file as written: key order, numbers, his own hooks; only Ferry's groups change.
/// - Backs up the file before every write, to `~/Library/Application Support/Ferry Host/backups/`.
/// - Copies the signed helper to a stable path, so moving or deleting Ferry Host.app never leaves hooks that cannot
///   start (review r2 R2-3).
enum HookInstaller {
    /// Every hook Ferry adds (CODE-SET-9). Only PermissionRequest blocks.
    static let events: [(name: String, blocks: Bool)] = [
        ("PermissionRequest", true),
        ("PermissionDenied", false),
        ("PostToolUse", false),
        ("Notification", false),
        ("SessionStart", false),
        ("TaskCreated", false),
        ("TaskCompleted", false),
        ("Stop", false),
        ("StopFailure", false),
    ]
    /// Ferry holds a prompt up to 10 minutes; the hook's own limit is longer, so Ferry's always comes first (CODE-ASK-3).
    static let blockTimeout = 900

    static var support: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Ferry Host", isDirectory: true)
    }
    static var helperPath: URL { support.appendingPathComponent("bin/ferry-hook") }
    static var socketPath: URL { support.appendingPathComponent("hook.sock") }
    static var bundledHelper: URL { Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/ferry-hook") }

    enum InstallError: LocalizedError {
        case noHelper, unreadable(String), notJSON(String), changedWhileWriting, writeFailed(String)
        var errorDescription: String? {
            switch self {
            case .noHelper: "Ferry Host's hook helper is missing from the app. Reinstall Ferry Host."
            case .unreadable(let why): "Could not read the settings file: \(why)"
            case .notJSON(let why): "The settings file is not valid JSON, so Ferry left it alone (\(why))."
            case .changedWhileWriting: "The settings file changed while Ferry was writing it. Try again."
            case .writeFailed(let why): "Could not write the settings file: \(why)"
            }
        }
    }

    /// The hook entry Ferry writes for one event: an exec-form command (no shell), absolute paths.
    static func entry(blocks: Bool) -> OJSON {
        var pairs: [(String, OJSON)] = [
            ("type", .string("command")),
            ("command", .string(helperPath.path)),
            ("args", .array([.string(socketPath.path), .string(blocks ? "block" : "async")])),
        ]
        if blocks { pairs.append(("timeout", .number(String(blockTimeout)))) } else {
            pairs.append(("async", .bool(true)))
            pairs.append(("timeout", .number("5")))
        }
        return .object(pairs)
    }

    /// The exact lines Connect adds, for the preview the owner approves (CODE-SET-2).
    static func preview() -> String {
        var hooks: [(String, OJSON)] = []
        for (name, blocks) in events { hooks.append((name, .array([.object([("hooks", .array([entry(blocks: blocks)]))])]))) }
        return String(decoding: OJSON.object([("hooks", .object(hooks))]).serialized(), as: UTF8.self)
    }

    /// Is this hook one of Ferry's? Matched on the helper's file name, so an entry left by an older install at
    /// another path is still found and replaced.
    private static func isFerry(_ hook: OJSON) -> Bool {
        guard let cmd = hook["command"]?.string else { return false }
        return cmd == helperPath.path || cmd.hasSuffix("/ferry-hook")
    }

    // MARK: State

    struct FileState: Sendable, Equatable {
        /// The real file behind the accounts' links.
        var file: URL
        var accounts: [String]
        var connected: Bool
        /// Some but not all of Ferry's entries are present.
        var partial: Bool
        var managedOnly: Bool
        var error: String?
    }

    /// One state per real settings file, with the accounts that share it.
    static func states(for accounts: [ClaudeAccount]) -> [FileState] {
        var byFile: [String: (URL, [String])] = [:]
        var order: [String] = []
        for a in accounts {
            let real = a.settingsFile.resolvingSymlinksInPath()
            if byFile[real.path] == nil { order.append(real.path); byFile[real.path] = (real, []) }
            byFile[real.path]!.1.append(a.name)
        }
        let managed = managedHooksOnly()
        return order.map { path in
            let (url, names) = byFile[path]!
            var s = FileState(file: url, accounts: names, connected: false, partial: false, managedOnly: managed, error: nil)
            do {
                let root = try read(url)
                let present = events.filter { ev in groups(root, ev.name).contains { group in (group["hooks"]?.array ?? []).contains(where: isFerry) } }
                s.connected = present.count == events.count
                s.partial = !present.isEmpty && !s.connected
            } catch {
                s.error = error.localizedDescription
            }
            return s
        }
    }

    /// `allowManagedHooksOnly` in managed settings stops user hooks from running (risk 2).
    static func managedHooksOnly() -> Bool {
        for p in ["/Library/Application Support/ClaudeCode/managed-settings.json"] {
            guard let d = FileManager.default.contents(atPath: p), let root = try? OJSON.parse(d) else { continue }
            if root["allowManagedHooksOnly"]?.bool == true { return true }
        }
        return false
    }

    static var helperRuns: Bool { FileManager.default.isExecutableFile(atPath: helperPath.path) }

    private static func groups(_ root: OJSON, _ event: String) -> [OJSON] { root["hooks"]?[event]?.array ?? [] }

    private static func read(_ url: URL) throws -> OJSON {
        guard FileManager.default.fileExists(atPath: url.path) else { return .object([]) }
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw InstallError.unreadable(error.localizedDescription) }
        if data.allSatisfy({ [0x20, 0x09, 0x0A, 0x0D].contains($0) }) { return .object([]) }
        do {
            let v = try OJSON.parse(data)
            guard case .object = v else { throw InstallError.notJSON("not an object") }
            return v
        } catch let e as InstallError { throw e } catch { throw InstallError.notJSON("\(error)") }
    }

    // MARK: Connect and remove

    /// Adds Ferry's entries to one settings file (the real file behind any link). Idempotent.
    static func connect(file: URL) throws {
        try installHelper()
        try rewrite(file) { root in
            var root = removed(root)
            var hooks = root["hooks"] ?? .object([])
            for (name, blocks) in events {
                var list = hooks[name]?.array ?? []
                list.append(.object([("hooks", .array([entry(blocks: blocks)]))]))
                hooks.set(name, .array(list))
            }
            root.set("hooks", hooks)
            return root
        }
    }

    /// Takes out only Ferry's entries; everything else stays as it was.
    static func remove(file: URL) throws {
        try rewrite(file) { removed($0) }
    }

    private static func removed(_ root: OJSON) -> OJSON {
        guard var hooks = root["hooks"], case .object(let pairs) = hooks else { return root }
        for (event, value) in pairs {
            guard let list = value.array else { continue }
            var kept: [OJSON] = []
            for group in list {
                var g = group
                guard let hs = g["hooks"]?.array else { kept.append(group); continue }
                let others = hs.filter { !isFerry($0) }
                if others.count == hs.count { kept.append(group); continue }
                if others.isEmpty { continue }
                g.set("hooks", .array(others))
                kept.append(g)
            }
            hooks.set(event, kept.isEmpty ? nil : .array(kept))
        }
        var out = root
        if case .object(let left) = hooks, left.isEmpty { out.set("hooks", nil) } else { out.set("hooks", hooks) }
        return out
    }

    private static func rewrite(_ given: URL, _ change: (OJSON) throws -> OJSON) throws {
        let fm = FileManager.default
        let real = given.resolvingSymlinksInPath()
        for _ in 0..<3 {
            let before = fm.contents(atPath: real.path)
            let root = try read(real)
            let next = try change(root)
            if next == root { return }
            if let before { try backup(before, of: real) }
            let data = next.serialized()
            let tmp = real.deletingLastPathComponent().appendingPathComponent(".\(real.lastPathComponent).ferry-\(getpid())")
            do {
                try data.write(to: tmp)
                if let mode = (try? fm.attributesOfItem(atPath: real.path))?[.posixPermissions] {
                    try? fm.setAttributes([.posixPermissions: mode], ofItemAtPath: tmp.path)
                }
            } catch {
                try? fm.removeItem(at: tmp)
                throw InstallError.writeFailed(error.localizedDescription)
            }
            // Claude Code may have written the file meanwhile (a /config change): then read again and redo.
            if fm.contents(atPath: real.path) != before {
                try? fm.removeItem(at: tmp)
                continue
            }
            guard rename(tmp.path, real.path) == 0 else {
                let why = String(cString: strerror(errno))
                try? fm.removeItem(at: tmp)
                throw InstallError.writeFailed(why)
            }
            HostLog.write("code hooks rewrote \(real.path) (\(data.count) bytes)")
            return
        }
        throw InstallError.changedWhileWriting
    }

    private static func backup(_ data: Data, of file: URL) throws {
        let fm = FileManager.default
        let dir = support.appendingPathComponent("backups", isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmmss"
        f.locale = Locale(identifier: "en_US_POSIX")
        let name = "\(file.lastPathComponent)-\(f.string(from: Date()))-\(UInt32.random(in: 0...0xFFFF))"
        try data.write(to: dir.appendingPathComponent(name))
        // Keep the latest 20.
        let all = ((try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [])
            .sorted { ($0.lastPathComponent) > ($1.lastPathComponent) }
        for old in all.dropFirst(20) { try? fm.removeItem(at: old) }
    }

    /// The helper at its stable path, replaced atomically so a session running it never sees half a file.
    static func installHelper() throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: bundledHelper.path) else { throw InstallError.noHelper }
        let dir = helperPath.deletingLastPathComponent()
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        if let a = fm.contents(atPath: bundledHelper.path), a == fm.contents(atPath: helperPath.path) { return }
        let tmp = dir.appendingPathComponent(".ferry-hook-\(getpid())")
        try? fm.removeItem(at: tmp)
        try fm.copyItem(at: bundledHelper, to: tmp)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tmp.path)
        guard rename(tmp.path, helperPath.path) == 0 else {
            try? fm.removeItem(at: tmp)
            throw InstallError.writeFailed(String(cString: strerror(errno)))
        }
        HostLog.write("code helper installed at \(helperPath.path)")
    }
}
