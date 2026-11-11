import Foundation
import FerryKit

/// Turns a PermissionRequest hook's input into a card for the phone, and the phone's answer into the hook's reply.
enum CodeAsks {
    /// The largest input sent whole; beyond this the card says so and offers no Allow (principle 3).
    static let maxInputBytes = 96 * 1024
    static let maxDiffLines = 1500

    struct Context {
        var account: ClaudeAccount
        var sessionTitle: String
        var branch: String?
        var place: String
        var kind: CodeSessionInfo.Kind
        var modeBeforePlan: String?
    }

    static func make(id: String, hook: [String: Any], context c: Context, arrived: Date) -> CodeAsk {
        let tool = hook["tool_name"] as? String ?? "?"
        let input = hook["tool_input"] as? [String: Any] ?? [:]
        let mode = hook["permission_mode"] as? String
        let cwd = hook["cwd"] as? String ?? ""
        let kind: CodeAskKind = tool == "AskUserQuestion" ? .question : tool == "ExitPlanMode" ? .plan : .permission
        var ask = CodeAsk(id: id, digest: Transcript.digest(input), account: c.account.id, sessionID: hook["session_id"] as? String ?? "",
                          sessionTitle: c.sessionTitle, folder: cwd, branch: c.branch, place: c.place, kind: kind, tool: tool,
                          what: what(tool: tool, input: input), summary: input["description"] as? String,
                          permissionMode: mode, arrivedAt: arrived)
        if c.kind == .interactive { ask.alsoWaitingIn = c.place }
        switch kind {
        case .question:
            ask.questions = questions(input)
            ask.summary = nil
        case .plan:
            ask.plan = input["plan"] as? String
            let first = c.modeBeforePlan ?? "default"
            var modes = [first]
            for m in ["auto", "acceptEdits", "default"] where !modes.contains(m) { modes.append(m) }
            if first == "bypassPermissions" { modes = ["bypassPermissions", "acceptEdits", "default"] }
            ask.planModes = modes
            ask.summary = nil
        case .permission:
            ask.input = describe(tool: tool, input: input)
            if tool == "Bash", let cmd = input["command"] as? String {
                ask.danger = danger(command: cmd, cwd: cwd)
                // The countdown exists only in auto and skip mode, for the removals that still ask (spike S7).
                if ask.danger != nil, mode == "auto" || mode == "bypassPermissions" {
                    ask.blocksAt = arrived.addingTimeInterval(120)
                }
            }
            ask.allowAlways = allowAlwaysLabel(hook["permission_suggestions"])
            ask.canSwitchToAuto = mode == "default" || mode == "acceptEdits"
        }
        return ask
    }

    static func what(tool: String, input: [String: Any]) -> String {
        switch tool {
        case "Bash":
            let c = (input["command"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            if c.hasPrefix("rm ") || c.contains(" rm ") || c.hasPrefix("rmdir ") { return "Claude wants to remove files" }
            return "Claude wants to run a command"
        case "Edit", "MultiEdit", "NotebookEdit": return "Claude wants to edit a file"
        case "Write": return "Claude wants to write a file"
        case "WebFetch": return "Claude wants to open a web page"
        case "WebSearch": return "Claude wants to search the web"
        case "AskUserQuestion": return "Claude is asking"
        case "ExitPlanMode": return "Claude has a plan"
        default:
            if tool.hasPrefix("mcp__") {
                let parts = tool.components(separatedBy: "__")
                if parts.count >= 3 { return "Claude wants to use \(parts[1]): \(parts[2...].joined(separator: "__"))" }
            }
            return "Claude wants to use \(tool)"
        }
    }

    static func questions(_ input: [String: Any]) -> [CodeQuestion] {
        (input["questions"] as? [[String: Any]] ?? []).map { q in
            CodeQuestion(question: q["question"] as? String ?? "", header: q["header"] as? String,
                         options: (q["options"] as? [[String: Any]] ?? []).map { .init(label: $0["label"] as? String ?? "", description: $0["description"] as? String) },
                         multiSelect: q["multiSelect"] as? Bool ?? false)
        }
    }

    /// The exact input: the whole command, the diff, the URL, or the arguments (principle 3).
    static func describe(tool: String, input: [String: Any]) -> CodeInput {
        switch tool {
        case "Bash":
            let c = input["command"] as? String ?? ""
            return c.utf8.count > maxInputBytes ? CodeInput(kind: .command, text: String(c.prefix(maxInputBytes / 2)), truncated: true)
                                                : CodeInput(kind: .command, text: c)
        case "WebFetch":
            return CodeInput(kind: .url, text: input["url"] as? String ?? "")
        case "Edit":
            return diff(path: input["file_path"] as? String, edits: [(input["old_string"] as? String ?? "", input["new_string"] as? String ?? "")])
        case "MultiEdit":
            let edits = (input["edits"] as? [[String: Any]] ?? []).map { ($0["old_string"] as? String ?? "", $0["new_string"] as? String ?? "") }
            return diff(path: input["file_path"] as? String, edits: edits)
        case "Write":
            return diff(path: input["file_path"] as? String, edits: [("", input["content"] as? String ?? "")])
        default:
            let data = (try? JSONSerialization.data(withJSONObject: input, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])) ?? Data()
            let text = String(decoding: data, as: UTF8.self)
            return text.utf8.count > maxInputBytes ? CodeInput(kind: .text, text: String(text.prefix(maxInputBytes / 2)), truncated: true)
                                                   : CodeInput(kind: .text, text: text)
        }
    }

    private static func diff(path: String?, edits: [(String, String)]) -> CodeInput {
        var lines: [CodeDiffLine] = []
        var removed = 0, added = 0, bytes = 0
        var truncated = false
        for (n, (old, new)) in edits.enumerated() {
            if n > 0 { lines.append(.init(.context, "⋯")) }
            for l in old.isEmpty ? [] : old.components(separatedBy: "\n") { lines.append(.init(.removed, l)); removed += 1; bytes += l.utf8.count }
            for l in new.components(separatedBy: "\n") { lines.append(.init(.added, l)); added += 1; bytes += l.utf8.count }
            if lines.count > maxDiffLines || bytes > maxInputBytes { truncated = true; break }
        }
        if truncated { lines = Array(lines.prefix(maxDiffLines)) }
        return CodeInput(kind: .diff, text: "+\(added) −\(removed)", path: path, lines: lines, truncated: truncated)
    }

    /// Ferry's own line on why a removal still asks with permissions skipped; the hook carries no reason (spike S7).
    static func danger(command: String, cwd: String) -> String? {
        let words = command.split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" }).map(String.init)
        guard let i = words.firstIndex(where: { $0 == "rm" || $0.hasSuffix("/rm") || $0 == "rmdir" }) else {
            if command.contains("git push") && (command.contains("--force") || command.contains(" -f")) { return "Rewrites history on the remote" }
            return nil
        }
        let home = ClaudeEnvironment.home.path
        for raw in words[(i + 1)...] where !raw.hasPrefix("-") {
            let t = raw.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            if t == "/" || t == "/*" { return "Removes from the root of the disk" }
            if t == "~" || t == "~/" || t == "$HOME" || t == "${HOME}" || t == home || t == home + "/" { return "Removes your home folder" }
            if t == "." || t == "./" || t == "*" || t == "./*" || t == cwd || t == cwd + "/" || t == ".." || t == "../" {
                return "Removes the working folder or the folder above it"
            }
            if t.contains("$"), t.hasSuffix("/*") || t.hasSuffix("/") {
                return "A folder named by a shell variable: if it is empty, this removes from the root"
            }
            if t.hasPrefix(home + "/"), t.split(separator: "/").count <= 3 { return "Removes a folder at the top of your home folder" }
            if cwd.hasPrefix(t + "/") { return "Removes a folder that holds the working folder" }
        }
        return nil
    }

    /// "Always allow npm run lint in this project", from Claude Code's own suggestion; nil when it offers none.
    static func allowAlwaysLabel(_ suggestions: Any?) -> String? {
        guard let list = suggestions as? [[String: Any]] else { return nil }
        for s in list where s["type"] as? String == "addRules" && (s["behavior"] as? String ?? "allow") == "allow" {
            let rules = (s["rules"] as? [[String: Any]] ?? []).map { r -> String in
                let tool = r["toolName"] as? String ?? "?"
                if let c = r["ruleContent"] as? String, !c.isEmpty { return "\(tool): \(c)" }
                return "every \(tool) call"
            }
            guard !rules.isEmpty else { continue }
            let place: String
            switch s["destination"] as? String {
            case "session": place = "for this session"
            case "localSettings": place = "in this project, on this Mac"
            case "projectSettings": place = "in this project"
            case "userSettings": place = "everywhere"
            default: place = ""
            }
            return "Always allow \(rules.joined(separator: ", ")) \(place)".trimmingCharacters(in: .whitespaces)
        }
        // For file commands Claude Code suggests the folder instead: the terminal's "Yes, and always allow access
        // to this folder" (spike S1's hook input).
        for s in list where s["type"] as? String == "addDirectories" {
            let dirs = (s["directories"] as? [String] ?? []).map { ($0 as NSString).lastPathComponent }
            guard !dirs.isEmpty else { continue }
            let scope = (s["destination"] as? String) == "session" ? " for the rest of this session" : ""
            return "Always allow access to \(dirs.joined(separator: ", "))\(scope)"
        }
        return nil
    }

    /// The suggestions Allow always applies: the rules when Claude Code offers any, else the folder.
    static func allowAlwaysUpdates(_ suggestions: Any?) -> [[String: Any]] {
        let list = suggestions as? [[String: Any]] ?? []
        let rules = list.filter { $0["type"] as? String == "addRules" && ($0["behavior"] as? String ?? "allow") == "allow" }
        return rules.isEmpty ? list.filter { $0["type"] as? String == "addDirectories" } : rules
    }

    // MARK: The hook's reply

    /// The PermissionRequest reply for an answer. `hook` is the original input (questions and plans echo it).
    static func reply(_ d: CodeDecision, hook: [String: Any], phoneName: String) -> Data {
        let input = hook["tool_input"] as? [String: Any] ?? [:]
        var decision: [String: Any]
        switch d {
        case .allowOnce:
            decision = ["behavior": "allow"]
        case .allowAlways:
            decision = ["behavior": "allow", "updatedPermissions": allowAlwaysUpdates(hook["permission_suggestions"])]
        case .allowAndAuto:
            decision = ["behavior": "allow", "updatedPermissions": [["type": "setMode", "mode": "auto", "destination": "session"]]]
        case .deny(let note):
            let n = (note ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            decision = ["behavior": "deny", "message": n.isEmpty ? "Denied from Ferry on \(phoneName)." : n]
        case .answers(let map):
            var updated = input
            updated["answers"] = map
            decision = ["behavior": "allow", "updatedInput": updated]
        case .approvePlan(let mode):
            decision = ["behavior": "allow", "updatedInput": input]
            if let mode { decision["updatedPermissions"] = [["type": "setMode", "mode": mode, "destination": "session"]] }
        case .keepPlanning(let note):
            decision = ["behavior": "deny", "message": note]
        }
        let out: [String: Any] = ["hookSpecificOutput": ["hookEventName": "PermissionRequest", "decision": decision]]
        return (try? JSONSerialization.data(withJSONObject: out, options: [.withoutEscapingSlashes])) ?? Data()
    }

    /// What the pill says: "allowed git push", "answered a question". History passes `target: false` and keeps only
    /// the verb, because it records the input as a digest, never its text (CODE-HOST-4; review rest R4).
    static func phrase(_ d: CodeDecision, ask: CodeAsk, target named: Bool = true) -> String {
        let target: String = {
            guard named else { return "" }
            if let i = ask.input, i.kind == .command { return " " + String(i.text.prefix(40)) }
            if let p = ask.input?.path { return " " + (p as NSString).lastPathComponent }
            return " " + ask.tool
        }()
        switch d {
        case .allowOnce, .allowAndAuto: return "allowed\(target)"
        case .allowAlways: return "always allowed\(target)"
        case .deny: return "denied\(target)"
        case .answers: return "answered a question"
        case .approvePlan: return "approved a plan"
        case .keepPlanning: return "sent a plan back"
        }
    }
}
