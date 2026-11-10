import Foundation
import FerryKit

/// One Claude Code account on this Mac (CODE-SET-1): a config folder, a name, and how to run `claude` for it.
struct ClaudeAccount: Sendable, Equatable {
    /// `~/.claude-humain`, or `~/.claude` for the plain folder.
    let id: String
    let folder: URL
    /// The value for CLAUDE_CONFIG_DIR, or nil for the plain `~/.claude`, which must run with the variable unset:
    /// setting it to `~/.claude` makes Claude Code look for `~/.claude/.claude.json` (seen 2026-11-10).
    let configDir: String?
    var name: String
    var plan: String?
    var canStart: Bool

    var wire: CodeAccount { CodeAccount(id: id, name: name, plan: plan, canStart: canStart) }

    /// The account's own settings file (on this Mac, a symlink to the shared one, spike S8).
    var settingsFile: URL { folder.appendingPathComponent("settings.json") }
    var projects: URL { folder.appendingPathComponent("projects", isDirectory: true) }
}

/// Finds `claude` through the owner's login shell, its version, the login environment Ferry runs it with, and the
/// accounts. Read once at start and again when the owner opens Settings.
struct ClaudeEnvironment: Sendable {
    var claudePath: String?
    var version: String?
    /// The owner's login-shell environment, without CLAUDE_* variables, so Ferry's runs behave like his.
    var environment: [String: String]
    var accounts: [ClaudeAccount]

    /// The oldest Claude Code Ferry's hooks were proven on (spikes S1 to S12).
    static let minimumVersion = [2, 1, 321]

    static let home = FileManager.default.homeDirectoryForCurrentUser

    static func tilde(_ url: URL) -> String {
        let p = url.standardizedFileURL.path, h = home.standardizedFileURL.path
        return p == h ? "~" : p.hasPrefix(h + "/") ? "~" + p.dropFirst(h.count) : p
    }

    static func expand(_ s: String) -> URL {
        s == "~" ? home : s.hasPrefix("~/") ? home.appendingPathComponent(String(s.dropFirst(2))) : URL(fileURLWithPath: s)
    }

    var versionSupported: Bool {
        guard let version else { return false }
        let parts = version.split(whereSeparator: { !$0.isNumber && $0 != "." }).first.map { $0.split(separator: ".").compactMap { Int($0) } } ?? []
        return parts.lexicographicallyPrecedes(ClaudeEnvironment.minimumVersion) == false
    }

    static func read() -> ClaudeEnvironment {
        let env = loginEnvironment()
        let path = locateClaude(env)
        var version: String?
        if let path {
            let (code, out) = CodeProcess.run(path, ["--version"], env: env, timeout: 10)
            if code == 0 { version = out.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: " ").first }
        }
        return ClaudeEnvironment(claudePath: path, version: version, environment: env, accounts: discoverAccounts())
    }

    /// The owner's shell started as a login shell prints its environment; profile noise before the marker is skipped.
    private static func loginEnvironment() -> [String: String] {
        let shell = ProcessInfo.processInfo.environment["SHELL"].flatMap { $0.isEmpty ? nil : $0 } ?? "/bin/zsh"
        let (code, out) = CodeProcess.run(shell, ["-l", "-c", "echo __FERRY_ENV__; /usr/bin/env"], env: ProcessInfo.processInfo.environment, timeout: 15)
        var env: [String: String] = [:]
        if code == 0, let r = out.range(of: "__FERRY_ENV__\n") {
            for line in out[r.upperBound...].split(separator: "\n") {
                guard let eq = line.firstIndex(of: "=") else { continue }
                env[String(line[..<eq])] = String(line[line.index(after: eq)...])
            }
        }
        if env.isEmpty { env = ProcessInfo.processInfo.environment }
        // Never inherit a Claude Code session's own variables (a child session would turn transcripts off, spike S1).
        for k in env.keys where k.hasPrefix("CLAUDE_CODE_") || ["CLAUDECODE", "CLAUDE_CONFIG_DIR", "CLAUDE_PID", "CLAUDE_EFFORT"].contains(k) {
            env[k] = nil
        }
        env["TERM"] = env["TERM"] ?? "xterm-256color"
        return env
    }

    private static func locateClaude(_ env: [String: String]) -> String? {
        let fm = FileManager.default
        for dir in (env["PATH"] ?? "").split(separator: ":") {
            let p = "\(dir)/claude"
            if fm.isExecutableFile(atPath: p) { return p }
        }
        for p in ["\(home.path)/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"] where fm.isExecutableFile(atPath: p) {
            return p
        }
        return nil
    }

    /// The plain `~/.claude` (Default, read and answer only) and every `~/.claude-<name>` that holds a sign-in.
    static func discoverAccounts() -> [ClaudeAccount] {
        let fm = FileManager.default
        let names = UserDefaults.standard.dictionary(forKey: "codeAccountNames") as? [String: String] ?? [:]
        var list: [ClaudeAccount] = []
        let entries = (try? fm.contentsOfDirectory(atPath: home.path)) ?? []
        for e in entries.sorted() where e.hasPrefix(".claude-") {
            let folder = home.appendingPathComponent(e, isDirectory: true)
            guard fm.fileExists(atPath: folder.appendingPathComponent(".claude.json").path) else { continue }
            let suffix = String(e.dropFirst(".claude-".count))
            let name = names[suffix] ?? suffix.prefix(1).uppercased() + suffix.dropFirst()
            list.append(ClaudeAccount(id: "~/\(e)", folder: folder, configDir: folder.path, name: name,
                                      plan: plan(folder.appendingPathComponent(".claude.json")), canStart: true))
        }
        let plain = home.appendingPathComponent(".claude", isDirectory: true)
        if fm.fileExists(atPath: plain.path) {
            list.append(ClaudeAccount(id: "~/.claude", folder: plain, configDir: nil, name: names[""] ?? "Default",
                                      plan: plan(home.appendingPathComponent(".claude.json")), canStart: false))
        }
        return list
    }

    private static func plan(_ file: URL) -> String? {
        guard let data = try? Data(contentsOf: file), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let account = obj["oauthAccount"] as? [String: Any], let type = account["organizationType"] as? String else { return nil }
        switch type {
        case "claude_max": return "Claude Max"
        case "claude_pro": return "Claude Pro"
        case "claude_team": return "Claude Team"
        case "claude_enterprise": return "Claude Enterprise"
        default: return nil
        }
    }

    func account(forConfig config: String) -> ClaudeAccount? {
        if config.isEmpty { return accounts.first { $0.configDir == nil } }
        let want = URL(fileURLWithPath: config).standardizedFileURL.path
        return accounts.first { $0.configDir.map { URL(fileURLWithPath: $0).standardizedFileURL.path } == want }
    }

    /// The environment for running `claude` under an account.
    func environment(for account: ClaudeAccount) -> [String: String] {
        var env = environment
        env["CLAUDE_CONFIG_DIR"] = account.configDir
        return env
    }
}

/// Runs tools with an argument array (never a shell string) and a deadline.
enum CodeProcess {
    static func run(_ path: String, _ args: [String], env: [String: String], cwd: String? = nil, timeout: TimeInterval) -> (Int32, String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.environment = env
        if let cwd { p.currentDirectoryURL = URL(fileURLWithPath: cwd) }
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch { return (-1, "") }
        let box = Box()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .utility).async {
            box.data = out.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        if group.wait(timeout: .now() + timeout) == .timedOut {
            p.terminate()
            _ = group.wait(timeout: .now() + 1)
            return (-2, "")
        }
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: box.data, as: UTF8.self))
    }

    private final class Box: @unchecked Sendable { var data = Data() }
}
