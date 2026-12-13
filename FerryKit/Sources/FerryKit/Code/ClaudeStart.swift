import Foundation

/// How Ferry starts a Claude Code session and reads what Claude Code says back (lane new-session, spike S17
/// `docs/spikes/code-s17-new.md`, Claude Code 2.1.330). Pure rules, shared by Ferry Host and the phone.
public enum ClaudeStart {
    // MARK: The launch

    /// The flags for how careful a session is; Skip is the account's own launch on this Mac.
    public static func careFlags(_ care: CodeCare) -> [String] {
        switch care {
        case .skip: ["--dangerously-skip-permissions"]
        case .auto: ["--permission-mode", "auto"]
        case .askFirst: ["--permission-mode", "default"]
        case .planFirst: ["--permission-mode", "plan"]
        }
    }

    /// `claude` arguments for a new background session (CODE-NEW-2), the prompt last. `extra` (test runs only) goes
    /// before the prompt.
    public static func arguments(_ n: CodeNewSession, extra: [String] = []) -> [String] {
        var args = ["--bg"] + careFlags(n.care) + ["--chrome"]
        if let m = n.model?.trimmingCharacters(in: .whitespacesAndNewlines), !m.isEmpty { args += ["--model", m] }
        if let name = n.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty { args += ["--name", name] }
        args += extra
        let prompt = n.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        // A prompt that starts with "-" would read as a flag.
        args.append(prompt.hasPrefix("-") ? " " + prompt : prompt)
        return args
    }

    /// `claude` arguments to resume a past session in the background with the account's launch (CODE-NEW-6).
    public static func resumeArguments(_ sessionID: String, extra: [String] = []) -> [String] {
        ["--bg", "--resume", sessionID] + careFlags(.skip) + ["--chrome"] + extra
    }

    /// A session that still has a row in Claude Code's background list (stopped or done) resumes with no flags at all:
    /// Claude Code 2.1.330 wakes it "with its saved options", while any flag "started a copy" under a new id, with no
    /// conversation yet (S17, 14:09 and 14:10).
    public static func resumeArguments(_ sessionID: String, backgroundRow: Bool, extra: [String] = []) -> [String] {
        backgroundRow ? ["--bg", "--resume", sessionID] : resumeArguments(sessionID, extra: extra)
    }

    /// The same launch as one line for the owner's own shell ("Answer at the Mac"): every word single-quoted, so the
    /// prompt and the folder reach `claude` exactly as they are.
    public static func shellLine(claude: String, configDir: String?, folder: String, arguments: [String]) -> String {
        var parts = ["cd", quote(folder), "&&"]
        if let configDir { parts.append("CLAUDE_CONFIG_DIR=" + quote(configDir)) }
        parts.append(quote(claude))
        parts += arguments.map(quote)
        return parts.joined(separator: " ")
    }

    private static func quote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// How long the phone waits for a start's reply, and how long the Mac's own waits after `claude --bg` may take
    /// (`CodeRunner.launch` ends every wait by `macWait`). The phone waited 45 s while the Mac could take 50 (S17).
    public static let phoneWait: TimeInterval = 60
    public static let macWait: TimeInterval = 50

    // MARK: What it printed

    /// A terminal's bytes as text: escape sequences out (Claude Code places words with cursor moves, so each becomes
    /// a space), runs of spaces folded, one line per drawn line, blank lines dropped.
    public static func plainText(_ data: Data) -> String {
        let s = String(decoding: data, as: UTF8.self)
        var out = ""
        out.reserveCapacity(s.count)
        var it = Array(s.unicodeScalars)[...]
        while let c = it.first {
            it = it.dropFirst()
            if c == "\u{1B}" {
                guard let n = it.first else { break }
                it = it.dropFirst()
                switch n {
                case "[":
                    // CSI: parameters and intermediates, then one final byte (0x40 to 0x7E).
                    while let x = it.first {
                        it = it.dropFirst()
                        if (0x40...0x7E).contains(x.value) { break }
                    }
                    out.append(" ")
                case "]", "P", "_", "^":
                    // OSC, DCS, APC, PM: up to BEL or ESC \.
                    while let x = it.first {
                        it = it.dropFirst()
                        if x == "\u{07}" { break }
                        if x == "\u{1B}", it.first == "\\" { it = it.dropFirst(); break }
                    }
                case "(", ")", "*", "+":
                    it = it.dropFirst()
                default:
                    break
                }
            } else if c == "\r" || c == "\n" {
                out.append("\n")
            } else if c.value < 0x20 || c.value == 0x7F {
                continue
            } else {
                out.unicodeScalars.append(c)
            }
        }
        var lines: [String] = []
        for raw in out.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = raw.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
            if !line.isEmpty, lines.last != line { lines.append(line) }
        }
        return lines.joined(separator: "\n")
    }

    /// "backgrounded · f7c33593 · name" (spike S8; unchanged on 2.1.330, S17), also with colour codes removed.
    public static func backgroundID(_ text: String) -> String? {
        for line in text.split(whereSeparator: \.isNewline) where line.contains("backgrounded") {
            let parts = line.components(separatedBy: CharacterSet(charactersIn: "·•")).map { $0.trimmingCharacters(in: .whitespaces) }
            if let i = parts.firstIndex(where: { $0.hasSuffix("backgrounded") }), i + 1 < parts.count {
                let id = parts[i + 1].split(separator: " ").first.map(String.init) ?? ""
                if !id.isEmpty, id.allSatisfy(\.isHexDigit) { return id }
            }
        }
        return nil
    }

    /// What Claude Code asks before a start, recognised from its own words on the start's terminal.
    public enum Question: String, Codable, Sendable, Equatable {
        /// The workspace trust dialog for a folder.
        case trust
        /// The same dialog for the home folder, whose Yes lasts for that session only.
        case home
        /// Something Ferry does not recognise, still waiting after a while: shown as it is.
        case other
    }

    /// The question on the screen, or nil when Claude Code shows none (yet). Recognising is all Ferry does with it:
    /// the answer is the owner's keys.
    public static func question(onScreen text: String) -> Question? {
        let t = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard t.contains("Yes, I trust this folder") || (t.contains("Accessing workspace") && t.contains("Quick safety check")) else {
            return nil
        }
        return t.contains("This is your home folder") ? .home : .trust
    }

    /// How a start with no terminal was refused (stdout and stderr together).
    public enum Refusal: Equatable, Sendable {
        case notTrusted
        case home
        /// `--bg` with skipped permissions before the owner accepted Claude Code's warning.
        case disclaimer
        /// Anything else, as Claude Code's own line.
        case other(String)
    }

    /// Lines Claude Code prints on the way that are not a reason.
    private static let chatter = ["Starting background service"]

    public static func refusal(_ output: String) -> Refusal? {
        if output.contains("Workspace not trusted") {
            return output.contains("home directory is trusted one session at a time") ? .home : .notTrusted
        }
        if output.contains("requires accepting the disclaimer") { return .disclaimer }
        let line = output.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { l in !l.isEmpty && !chatter.contains { l.hasPrefix($0) } }
        return line.map { .other(String($0.prefix(300))) }
    }

    /// The Mac's sentence for a refusal (the phone translates it, `MacWords`). Each names Claude Code's reason and
    /// where the owner can answer; the phone adds its own way when it has one.
    public static func sentence(_ r: Refusal, account: String) -> String {
        switch r {
        case .notTrusted:
            "\(account) has not trusted this folder yet, so Claude Code asks you first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac."
        case .home:
            "Claude Code asks about the home folder at every start, so \(account) needs your answer first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac."
        case .disclaimer:
            "Claude Code wants you to accept its warning about skipping permissions first. Answer it at the Mac: Ferry Host's menu has Answer at the Mac. Or pick Auto or Ask first."
        case .other(let line):
            "Claude Code did not start the session. It said: \(line)"
        }
    }

    /// The Mac's sentence when Claude Code exited without a session and printed nothing.
    public static func silentSentence(exit: Int32) -> String {
        "Claude Code ended (exit \(exit)) without starting the session and gave no reason."
    }

    /// A start with pipes that gave no session: the Mac's sentence, and whether it needs the owner's answer to Claude
    /// Code (offered as Answer at the Mac). `exit` -2 is Ferry Host's own timeout (30 s), not Claude Code's exit.
    public static func noSession(exit: Int32, output: String, account: String) -> (needsAnswer: Bool, sentence: String) {
        if exit == -2 { return (false, timeoutSentence) }
        switch refusal(output) {
        case .some(let r):
            let answer: Bool
            switch r {
            case .notTrusted, .home, .disclaimer: answer = true
            case .other: answer = false
            }
            return (answer, sentence(r, account: account))
        case nil:
            return (false, silentSentence(exit: exit))
        }
    }

    public static let timeoutSentence = "Claude Code did not finish starting within 30 seconds. Look in agent view at the Mac before you start it again."

    /// The Mac's sentence for a folder that is no longer on the Mac.
    public static func goneSentence(folder: String) -> String {
        "\((folder as NSString).lastPathComponent) is no longer on the Mac. Pick another folder."
    }

    /// The Mac's word when a start that asked ended with no session: his No, or Claude Code stopping; its own words
    /// stay on the phone's terminal.
    public static let nothingStarted = "Nothing was started."

    // MARK: Folders (CODE-NEW-5)

    /// Ferry's own test folders: `~/Desktop/.ferry-*`, the lane folders inside the Ferry repository (`build`, `spikes`),
    /// and temporary folders. Hidden from the folder list by default.
    public static func isTestFolder(_ path: String, home: String) -> Bool {
        let p = URL(fileURLWithPath: path).standardizedFileURL.path
        for tmp in ["/tmp/", "/private/tmp/", "/var/folders/", "/private/var/folders/"] where (p + "/").hasPrefix(tmp) { return true }
        let desktop = URL(fileURLWithPath: home).appendingPathComponent("Desktop").standardizedFileURL.path + "/"
        guard p.hasPrefix(desktop) else { return false }
        let rest = p.dropFirst(desktop.count).split(separator: "/")
        guard let top = rest.first else { return false }
        if top.hasPrefix(".ferry-") { return true }
        if top == "ferry", rest.count >= 2, rest[1] == "build" || rest[1] == "spikes" { return true }
        return false
    }

    /// Whether `account` trusts the folder: from the Mac's per-account list when it sent one, else from the row of the
    /// account that ran there; nil when unknown.
    public static func trusts(_ account: String, _ folder: CodeFolder) -> Bool? {
        if let by = folder.trustedBy { return by.contains(account) }
        return folder.account == account ? folder.trusted : nil
    }

    /// The folder the New sheet starts on for this account (its own folders): its newest trusted folder, so the start
    /// needs no answer; when it trusts none (Personal, whose launch is the home folder), its newest folder, if the
    /// phone can show Claude Code's question; never a test folder.
    public static func defaultFolder(_ own: [CodeFolder], account: String, home: String, canAnswer: Bool) -> String? {
        let usable = own.filter { !isTestFolder($0.path, home: home) }.sorted { $0.lastUsed > $1.lastUsed }
        if let t = usable.first(where: { trusts(account, $0) == true }) { return t.path }
        return canAnswer ? usable.first?.path : nil
    }
}
