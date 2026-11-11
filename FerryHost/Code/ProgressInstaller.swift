import Foundation

/// Ferry's `report_progress` MCP server and the one CLAUDE.md line that asks Claude to use it (CODE-PROG-6), added to
/// each account with the owner's click in Settings, like Connect (lane rest). Nothing here runs on its own.
enum ProgressInstaller {
    /// The tool must be named: in Claude Code 2.1.322 MCP tools sit behind ToolSearch, and a line that only says
    /// "the ferry report_progress tool" was never acted on (lane rest, 20:12).
    static let line = "When work has more than one step, call the mcp__ferry__report_progress tool each time a step finishes (step, finished, done, total, next_visible), at most once a minute, so Hatim's phone shows where the work is without asking."

    /// `claude mcp add` for one account, as an argument array (no shell).
    static func addArguments() -> [String] {
        ["mcp", "add", "--scope", "user", "ferry", "--", HookInstaller.helperPath.path, HookInstaller.socketPath.path, "mcp"]
    }

    /// The account's CLAUDE.md, through any link.
    static func memoryFile(_ a: ClaudeAccount) -> URL { a.folder.appendingPathComponent("CLAUDE.md").resolvingSymlinksInPath() }

    struct State: Sendable, Equatable {
        var account: String
        var server: Bool
        var line: Bool
    }

    /// Whether each account has the server (its `.claude.json`) and the line (its CLAUDE.md). Read only.
    static func states(_ accounts: [ClaudeAccount]) -> [State] {
        accounts.map { a in
            let json = a.configDir == nil ? ClaudeEnvironment.home.appendingPathComponent(".claude.json") : a.folder.appendingPathComponent(".claude.json")
            let obj = (try? Data(contentsOf: json)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let server = (obj?["mcpServers"] as? [String: Any])?["ferry"] != nil
            let md = (try? String(contentsOf: memoryFile(a), encoding: .utf8)) ?? ""
            return State(account: a.name, server: server, line: md.contains("mcp__ferry__report_progress"))
        }
    }

    /// The exact changes, for the preview the owner approves.
    static func preview(_ accounts: [ClaudeAccount]) -> String {
        var out: [String] = []
        for a in accounts {
            let env = a.configDir.map { "CLAUDE_CONFIG_DIR=\(ClaudeEnvironment.tilde(URL(fileURLWithPath: $0))) " } ?? ""
            out.append("\(a.name):\n  \(env)claude \(addArguments().map { $0.contains(" ") ? "'\($0)'" : $0 }.joined(separator: " "))")
        }
        var files: [String] = []
        for a in accounts where !files.contains(memoryFile(a).path) { files.append(memoryFile(a).path) }
        out.append("\nAdded at the end of \(files.map { ClaudeEnvironment.tilde(URL(fileURLWithPath: $0)) }.joined(separator: ", ")):\n  \(line)")
        return out.joined(separator: "\n")
    }

    /// Adds the server through Claude Code's own command and the line to each CLAUDE.md (backed up first).
    static func add(_ accounts: [ClaudeAccount], env: ClaudeEnvironment) throws {
        try HookInstaller.installHelper()
        guard let claude = env.claudePath else { throw HookInstaller.InstallError.writeFailed("Claude Code was not found.") }
        for a in accounts where !(states([a]).first?.server ?? false) {
            let (code, _, err) = CodeLaunch.run(claude, addArguments(), env: env.environment(for: a), cwd: ClaudeEnvironment.home.path, timeout: 30)
            HostLog.write("code progress tool added to \(a.name): exit=\(code)")
            if code != 0 { throw HookInstaller.InstallError.writeFailed(CodeRunner.firstLine(err) ?? "claude mcp add failed for \(a.name).") }
        }
        var done: Set<String> = []
        for a in accounts {
            let f = memoryFile(a)
            guard done.insert(f.path).inserted else { continue }
            let old = (try? String(contentsOf: f, encoding: .utf8)) ?? ""
            guard !old.contains("mcp__ferry__report_progress") else { continue }
            if !old.isEmpty {
                let backups = HookInstaller.support.appendingPathComponent("backups", isDirectory: true)
                try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
                try Data(old.utf8).write(to: backups.appendingPathComponent("CLAUDE.md-\(Int(Date().timeIntervalSince1970))"))
            }
            let next = old.isEmpty ? line + "\n" : old + (old.hasSuffix("\n") ? "" : "\n") + "\n" + line + "\n"
            try Data(next.utf8).write(to: f, options: .atomic)
            HostLog.write("code progress line added to \(ClaudeEnvironment.tilde(f))")
        }
    }
}
