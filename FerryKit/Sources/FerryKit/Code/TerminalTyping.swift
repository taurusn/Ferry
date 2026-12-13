import Foundation

/// The rules for typing into a Claude Code session that lives in iTerm (PRD-code CODE-TTY-1 to 15,
/// `docs/design/terminal-typing.md` v2), as pure functions over strings and numbers so each one has tests and none
/// needs iTerm: the sanitiser, reading Claude Code's prompt box from the session's screen, the draft and the
/// exact-box checks, taking Ferry's own text back, the mode steps, the hold decision and the foreground decision.
///
/// Ferry Host's writer (`FerryHost/Code/ITermWriter.swift`) does the reading and writing; this file decides. It uses
/// Foundation only, so the spike tools compile it as it is.
public enum TerminalTyping {

    /// The Mac advertises typing into iTerm sessions (its welcome lists this).
    public static let feature = "codeTTY"

    // MARK: Text (F14)

    /// What may go into a bracketed paste: ESC and every other C0 control except newline and tab removed, so the text
    /// can never end its own paste or press a key; DEL and the C1 controls (U+0080 to U+009F, an 8-bit CSI among
    /// them) removed too. Carriage returns become newlines first ("\r\n" and a lone "\r" alike).
    public static func sanitize(_ text: String) -> String {
        let t = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var out = String.UnicodeScalarView()
        for u in t.unicodeScalars {
            let v = u.value
            if v == 0x0A || v == 0x09 { out.append(u); continue }
            if v < 0x20 || v == 0x7F || (0x80...0x9F).contains(v) { continue }
            out.append(u)
        }
        return String(out)
    }

    /// A reply that starts with `!` runs a shell command in that window (Claude Code's shell mode): the phone asks
    /// first.
    public static func isShellCommand(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("!")
    }

    // MARK: Slash commands (CODE-TTY circle, CODE-CMD-4)

    /// Menus Claude Code draws only in the terminal when given no argument (the phone's palette and the iTerm writer
    /// share this list).
    public static let menuCommands: Set<String> = ["config", "settings", "mcp", "permissions", "hooks", "agents", "memory", "status",
                                                   "theme", "statusline", "ide", "login", "keybindings", "privacy-settings",
                                                   "release-notes", "tasks", "plugin", "rewind", "checkpoint", "undo", "output-style",
                                                   "context", "usage", "cost", "stats", "help", "doctor", "skills", "export", "copy",
                                                   "resume", "continue"]

    public enum CommandKind: Equatable, Sendable {
        /// Words, or a slash command that runs without a menu (`/compact`, `/clear`, `/rename x`).
        case plain
        /// Opens a menu in the terminal: refused for an iTerm session ("Opens a menu in iTerm").
        case menu
        /// `/model` or `/effort`, in any form: an iTerm session keeps its model and effort (they would also save the
        /// account's default, review r1 F15).
        case modelOrEffort
        /// `/exit`, `/quit`, `/logout`: ending a session in someone's window is that window's job (review F14).
        case endsSession
        /// `/bg`, `/background`: Bring here does it, with its own checks and the move followed (review F14).
        case background
    }

    /// What a reply typed into an iTerm session would do. `terminalOnly` names the commands the session's own list
    /// marks as terminal-only (they draw a menu too).
    public static func commandKind(_ text: String, terminalOnly: Set<String> = []) -> CommandKind {
        // Judged on what would be typed: a control character in front must not hide a command (review F14).
        let t = sanitize(text).trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.hasPrefix("/"), !t.contains("\n") else { return .plain }
        let name = String(t.dropFirst().prefix { !$0.isWhitespace }).lowercased()
        guard !name.isEmpty, !name.contains("/") else { return .plain }  // a path such as /usr/bin is words
        let arg = t.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces)
        if name == "model" || name == "effort" || name == "fast" { return .modelOrEffort }
        if name == "exit" || name == "quit" || name == "logout" { return .endsSession }
        if name == "bg" || name == "background" { return .background }
        if arg.isEmpty, menuCommands.contains(name) || terminalOnly.contains(name) { return .menu }
        return .plain
    }

    // MARK: Reading the screen (gate 2, CODE-TTY-2)

    /// What sits over Claude Code's prompt when it is not the prompt box, named when it can be.
    public enum Obstacle: String, Codable, Sendable, Equatable {
        /// A permission dialog, a question, a plan.
        case dialog
        /// `/model` or another of Claude Code's menus, the rewind list.
        case menu
        /// Ctrl+G's editor.
        case editor
        /// Ctrl+R's history search.
        case history
        /// Ctrl+O's transcript view.
        case transcript
        /// Not Claude Code's prompt at all (a shell, another program, a look Ferry does not know).
        case unknown
    }

    public struct PromptBox: Equatable, Sendable {
        /// Each line inside the box, the `❯ ` and the two-space continuation indents taken off.
        public var lines: [String]
        /// The lines below the box (the mode, effort, hints).
        public var footer: [String]
        /// The footer shows a hint Claude Code draws only while the input is empty, so whatever the box draws is its
        /// grey suggestion of the next prompt, not text in the input.
        public var isSuggestion: Bool
        /// While the input starts with "/", Claude Code lists matching commands under the box; Enter runs the selected
        /// one: its name and aliases ("❯ /background (bg)" gives ["background", "bg"]).
        public var selectedCommand: [String]?

        public init(lines: [String], footer: [String], isSuggestion: Bool, selectedCommand: [String]? = nil) {
            self.lines = lines; self.footer = footer; self.isSuggestion = isSuggestion; self.selectedCommand = selectedCommand
        }

        /// The box's text, lines joined by newlines (a wrapped line reads as two lines: compare with `same`).
        public var text: String { lines.joined(separator: "\n") }
        /// Nothing drawn in the box.
        public var isBlank: Bool { lines.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty } }
        /// Clearly empty: nothing drawn, or the empty-input hint shows. Any other text may be a suggestion (auto and
        /// plan mode show no hint) or the owner's draft: only gate 3's probe tells them apart.
        public var isEmpty: Bool { isSuggestion || isBlank }
        /// The permission mode the footer names, as `cycleMode` reads it.
        public var mode: String? { TerminalTyping.mode(footer: footer.joined(separator: "\n")) }
        /// The footer shows vim's mode (`-- INSERT --`, `-- NORMAL --`): typing is off for that account.
        public var vim: Bool { footer.contains { $0.contains("-- INSERT --") || $0.contains("-- NORMAL --") || $0.contains("-- VISUAL") } }
    }

    public enum Screen: Equatable, Sendable {
        case prompt(PromptBox)
        case blocked(Obstacle)
    }

    /// How many lines of the session's screen are read (section 6: the last 40, never logged).
    public static let tailLines = 40
    /// At most this many lines under the box's lower rule (mode line, a hint, a notice).
    static let maxFooter = 4
    /// At most this many lines inside the box; a taller one is a long draft, which counts as unknown.
    static let maxBox = 30

    /// A rule of `─`, or one carrying the session's name ("──── ferry-tty-phone ─", a named session's top rule).
    static func isRule(_ line: Substring) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.count >= 20 else { return false }
        if t.allSatisfy({ $0 == "─" }) { return true }
        return t.wholeMatch(of: /─{4,} [^─]+ ─+/) != nil
    }

    /// Words only Claude Code's own footer shows. A footer with none of them is not trusted as Claude Code's prompt
    /// (a table rule in Claude's answer above a shell prompt, say): fail closed.
    static let footerWords = ["mode on", "shift+tab", "? for shortcuts", "esc to interrupt", "/effort", "for agents",
                              "ctrl+y to paste", "ctrl+t", "-- insert --", "-- normal --", "-- visual", "bypass permissions",
                              "accept edits", "plan mode", "auto mode", "manual mode", "for newline", "to cycle", "paste again to expand"]

    /// Hints Claude Code's footer shows only while the input is empty (2.1.325): with one of them, text in the box is
    /// its grey prompt suggestion ("❯ touch s15-b6.txt"), not the owner's draft.
    static let emptyInputHints = ["? for shortcuts", "← for agents"]

    /// A space or a no-break space (2.1.325 draws "❯\u{00A0}" before the input).
    static func isGap(_ c: Character) -> Bool { c == " " || c == "\u{00A0}" }

    /// Reads iTerm's text of the session (what `contents` returns) as Claude Code's prompt box at the bottom: the
    /// last pair of `─` rules with at most four lines under them, `❯` on the first line inside, two-space
    /// continuation lines. Anything else is an obstacle, named when the screen says what it is.
    public static func read(_ screen: String) -> Screen {
        var lines = screen.split(separator: "\n", omittingEmptySubsequences: false).map { l -> Substring in
            var s = l
            while let last = s.last, last == " " || last == "\r" || last == "\u{00A0}" { s.removeLast() }
            return s
        }
        while let last = lines.last, last.isEmpty { lines.removeLast() }
        lines = Array(lines.suffix(tailLines))
        guard let bottom = lines.lastIndex(where: isRule) else { return .blocked(obstacle(lines)) }
        var footer = lines[(bottom + 1)...].map(String.init)
        // Claude Code 2.1.330 draws the session's teammates under the footer ("⏺ main", "◯ name  what  idle"; lane
        // new-session, 2026-11-21). Taken off before the footer is judged; anything under it that is not a teammate row
        // (a selected row, a shell) fails closed.
        switch agentsPanel(footer) {
        case .none: break
        case .panel(let start): footer = Array(footer[..<start])
        case .invalid: return .blocked(footer.contains { $0.hasPrefix("❯ ") } ? .menu : obstacle(lines))
        }
        // The focus left the box for the footer's task pill or the panel ("enter to view tasks", "↑/↓ to select"):
        // keys would not reach the box.
        if footer.contains(where: { f in panelFocusWords.contains { f.lowercased().contains($0) } }) { return .blocked(.menu) }
        // A slash command's list under the box (2.1.325): "  ❯ /background (bg)   Send this session to the background".
        let command = commandList(footer)
        guard command != nil || (footer.count <= maxFooter && footer.contains(where: { f in footerWords.contains { f.lowercased().contains($0) } })) else {
            return .blocked(obstacle(lines))
        }
        // Ctrl+R keeps the box drawn and puts its search line in the footer: keys would go to the search.
        if footer.contains(where: { $0.lowercased().contains("search prompts") || $0.lowercased().contains("reverse-i-search") }) {
            return .blocked(.history)
        }
        guard let top = lines[..<bottom].lastIndex(where: isRule), bottom - top - 1 >= 1, bottom - top - 1 <= maxBox else {
            return .blocked(obstacle(lines))
        }
        let inside = lines[(top + 1)..<bottom]
        // Claude Code's shell mode shows `!` where the prompt's `❯` was: a box holding a shell command (a draft).
        func lead(_ mark: Character, _ l: Substring) -> Bool { l == String(mark) || (l.first == mark && l.dropFirst().first.map(isGap) == true) }
        let shell = inside.first.map { lead("!", $0) } ?? false
        guard let first = inside.first, lead("❯", first) || shell else { return .blocked(obstacle(lines)) }
        // A menu's selected row reads "❯ 1. Yes": with more numbered rows under it, it is a menu, not a draft.
        let numbered = inside.filter { $0.trimmingCharacters(in: .whitespaces).range(of: #"^(❯ )?\d+\.\s"#, options: .regularExpression) != nil }
        if numbered.count >= 2 { return .blocked(.menu) }
        var out: [String] = []
        let plain = { (x: Substring) in String(x).replacingOccurrences(of: "\u{00A0}", with: " ") }
        for (i, l) in inside.enumerated() {
            if i == 0 { out.append((shell ? "!" : "") + plain(l.dropFirst(min(2, l.count)))); continue }
            if l.isEmpty { out.append(""); continue }
            guard l.count >= 2, isGap(l[l.startIndex]), isGap(l[l.index(after: l.startIndex)]) else { return .blocked(obstacle(lines)) }
            out.append(plain(l.dropFirst(2)))
        }
        // Only the footer's empty-input hint says the box's text is a suggestion (in any number of lines). The older
        // guess from the text's look (`Try "…"`) is gone: a draft can read like that, and the probe settles the rest.
        let hinted = footer.contains { f in emptyInputHints.contains { f.lowercased().contains($0) } }
        let suggestion = !shell && hinted && out.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        return .prompt(PromptBox(lines: out, footer: command == nil ? footer : [], isSuggestion: suggestion, selectedCommand: command))
    }

    /// The agents panel under the footer: where it starts in the lines under the box's lower rule.
    enum Panel: Equatable { case none, panel(start: Int), invalid }

    /// At most this many teammate rows (and blank lines) in the panel.
    static let maxPanel = 16

    /// What Claude Code's footer says while the focus is in its task pill or the agents panel, not in the box.
    static let panelFocusWords = ["enter to view", "↑/↓ to select"]

    /// A teammate row: "  ⏺ main", "  ◯ sleeper  Start sleeper teammate   idle" (no `❯`: a selected row is a menu).
    static func isAgentRow(_ l: String) -> Bool {
        l.wholeMatch(of: /\s{0,4}[⏺◯●○◉◎◐◑◒◓]\s+\S.*/) != nil
    }

    /// The panel starts at the first teammate row after the footer's first line (with the blank lines before it), and
    /// everything from there on must be teammate rows or blank lines.
    static func agentsPanel(_ under: [String]) -> Panel {
        guard under.count >= 2, let first = under.indices.dropFirst().first(where: { i in
            isAgentRow(under[i]) || (under[i].hasPrefix("❯ ") && isAgentRow(String(under[i].dropFirst(2))))
        }) else { return .none }
        var start = first
        while start > 1, under[start - 1].trimmingCharacters(in: .whitespaces).isEmpty { start -= 1 }
        let rest = under[start...]
        guard rest.count <= maxPanel, rest.allSatisfy({ $0.trimmingCharacters(in: .whitespaces).isEmpty || isAgentRow($0) }) else {
            return .invalid
        }
        return .panel(start: start)
    }

    /// The selected row of Claude Code's command list under the box, as its name and aliases; nil when the lines
    /// under the box are not that list.
    static func commandList(_ footer: [String]) -> [String]? {
        guard footer.count <= 16, let row = footer.first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }),
              let m = row.firstMatch(of: /^\s*❯\s\/([\w:.-]+)(?:\s+\(([^)]*)\))?/) else { return nil }
        let aliases = m.output.2.map { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } } ?? []
        return [String(m.output.1)] + aliases
    }

    /// Names what is on the screen when it is not the prompt box.
    static func obstacle(_ lines: [Substring]) -> Obstacle {
        let t = lines.suffix(24).joined(separator: "\n").lowercased()
        // Menus first: they also say "Esc to cancel".
        if t.contains("select model") || t.contains("\n  rewind") || t.contains("(current)") || t.contains("restore the code") { return .menu }
        if t.contains("do you want to proceed") || t.contains("esc to cancel") || t.contains("would you like to proceed")
            || t.contains("enter to select") || t.contains("tab to amend") { return .dialog }
        if t.contains("detailed transcript") || t.contains("ctrl+o to toggle") || t.contains("ctrl+e to show all") { return .transcript }
        if t.contains("search prompts") || t.contains("reverse-i-search") || t.contains("bck-i-search") || t.contains("history search") { return .history }
        if t.contains("select model") || t.contains("rewind") || t.contains("restore the code") || t.contains("↑/↓ to") || t.contains("enter to confirm") { return .menu }
        // vi or vim over the screen: a column of "~" lines, or its own status line.
        let tildes = lines.suffix(24).filter { $0 == "~" || $0.hasPrefix("~ ") }.count
        if tildes >= 3 || t.contains("-- insert --") || t.contains("\"/tmp/") || t.contains("claude-prompt") { return .editor }
        return .unknown
    }

    // MARK: The box before and after a paste (gate 3, CODE-TTY-4, 5, 6)

    // MARK: Gate 3, the probe (lead decision 2026-11-15 05:21)

    /// What gate 3 makes of one reading of the box.
    public enum BoxLook: Equatable, Sendable {
        /// Clearly empty (nothing drawn, or the empty-input hint shows): go on.
        case empty
        /// The very reading the last probe found to be the owner's draft: wait, and never probe his words again.
        case draft
        /// The foreground pane has no reliable empty-input hint. Do not send a probe.
        case unclear
        /// Text that may be a suggestion or a draft: probe, once every gate before the key has passed.
        case probe
    }

    /// Gate 3 for one reading. `knownDraft` is the box's lines when a probe last found the owner's draft in it: the
    /// same reading again is still his draft (no second key into it); a changed one is probed afresh.
    /// `knownSuggestion` is the box's lines when a probe last found only a suggestion: the same reading again is still
    /// that suggestion (the writer goes round every gate once more after a probe, so the paste follows fresh reads).
    /// `current`: the session is iTerm's current one and iTerm is the front app, so the owner may be writing there right
    /// now. An unclear box gets no key (review F5).
    public static func look(_ box: PromptBox, knownDraft: [String]?, knownSuggestion: [String]? = nil, current: Bool = false) -> BoxLook {
        if let knownDraft, knownDraft == box.lines { return .draft }
        // Claude Code never suggests these, so they are his words (lead decision on review F5): a slash command (its list
        // may show under the box), a shell command, a picture or pasted-text label.
        let t = box.text.trimmingCharacters(in: .whitespaces)
        if box.selectedCommand != nil || t.hasPrefix("/") || t.hasPrefix("!") || !imageLabels(t).isEmpty || !pastedLabels(t).isEmpty {
            return .draft
        }
        if box.isEmpty { return .empty }
        if current { return .unclear }
        if let knownSuggestion, knownSuggestion == box.lines { return .empty }
        return .probe
    }

    /// The probe's key: one plain letter, typed unbracketed. In Claude Code's prompt it only inserts itself (vim
    /// accounts, where `x` deletes, are refused before any write); it never touches the kill ring.
    public static let probeKey = "x"
    /// At most this many probes for one reply; past it an unclear box counts as a draft (Ferry waits).
    public static let probeLimit = 6

    public enum ProbeReading: Equatable, Sendable {
        /// The box now reads exactly the probe's key: it held only Claude Code's suggestion. One Backspace; the box
        /// must then read empty.
        case suggestion
        /// The owner's draft with the key inserted at the cursor (at the end or mid-line): one Backspace; the box must
        /// then read exactly as before the probe.
        case draft
        /// Anything else (a dialog drew, someone typed, the key did not show): stop, leave the box, say so.
        case other
    }

    /// What the box read after the probe's key says about what it held before. `after` is nil when the screen is no
    /// longer Claude's prompt box. A wrapped line reads as two, so the draft check ignores whitespace; the check after
    /// the Backspace is exact.
    public static func probe(before: PromptBox, after: PromptBox?) -> ProbeReading {
        guard let after, after.selectedCommand == nil, !after.vim else { return .other }
        let a = Array(letters(after.text)), b = Array(letters(before.text))
        if after.lines.count == 1, after.lines[0].trimmingCharacters(in: .whitespaces) == probeKey { return .suggestion }
        // The key inserted at one place in the owner's text: the longest common start, then the key, then the rest.
        guard a.count == b.count + 1 else { return .other }
        var p = 0
        while p < b.count, a[p] == b[p] { p += 1 }
        guard String(a[p]) == probeKey, Array(a[(p + 1)...]) == Array(b[p...]) else { return .other }
        return .draft
    }

    /// After the probe's one Backspace: a suggestion's box must read empty (nothing drawn, the hint back, or the very
    /// suggestion drawn again); a draft's box must read exactly as before the probe, line for line.
    public static func probeUndone(_ reading: ProbeReading, before: PromptBox, after: PromptBox?) -> Bool {
        guard let after, after.selectedCommand == nil else { return false }
        switch reading {
        case .suggestion: return after.isEmpty || after.lines == before.lines
        case .draft: return after.lines == before.lines
        case .other: return false
        }
    }

    /// Claude Code's labels in the box: `[Image #n]` and `[Pasted text #n …]`.
    public static func imageLabels(_ s: String) -> Set<Int> {
        Set(s.matches(of: /\[Image #(\d+)\]/).compactMap { Int($0.output.1) })
    }

    public static func pastedLabels(_ s: String) -> Set<Int> {
        Set(s.matches(of: /\[Pasted text #(\d+)[^\]]*\]/).compactMap { Int($0.output.1) })
    }

    static func letters(_ s: String) -> String { String(s.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) }.map(Character.init)) }

    /// What a box should hold after Ferry's pastes: the new image labels (in order) and Ferry's words.
    public struct Expected: Equatable, Sendable {
        public var images: [Int]
        public var text: String
        public init(images: [Int] = [], text: String) { self.images = images; self.text = text }
    }

    public enum Match: Equatable, Sendable {
        /// Exactly Ferry's material: Enter may follow (after gates 1, 4 and 5).
        case exact
        /// Something else is there too, or instead: no Enter.
        case other
    }

    /// CODE-TTY-4: the box holds exactly `expected` (whitespace aside, since iTerm shows a wrapped line as two), or
    /// the new image labels and one new `[Pasted text #n …]` label for a long paste (`pastedBefore`: the label numbers
    /// the screen showed before the paste), and nothing else.
    public static func match(_ box: PromptBox, expected: Expected, pastedBefore: Set<Int> = []) -> Match {
        guard !box.isSuggestion else { return expected.images.isEmpty && letters(expected.text).isEmpty ? .exact : .other }
        // With Claude Code's command list open, Enter runs its selected row: it must be the very command typed.
        if let sel = box.selectedCommand {
            let t = expected.text.trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("/") else { return .other }
            let name = String(t.dropFirst().prefix { !$0.isWhitespace })
            guard sel.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else { return .other }
        }
        let have = letters(box.text)
        let labels = expected.images.map { "[Image#\($0)]" }.joined()
        if have == labels + letters(expected.text) { return .exact }
        // Claude Code may show a long paste as one label; it must be new, alone with the image labels.
        let newPasted = pastedLabels(box.text).subtracting(pastedBefore)
        if !expected.text.isEmpty, newPasted.count == 1, pastedLabels(box.text).count == 1,
           let r = box.text.firstMatch(of: /\[Pasted text #\d+[^\]]*\]/) {
            let rest = letters(box.text.replacingCharacters(in: r.range, with: ""))
            if rest == labels { return .exact }
        }
        return .other
    }

    /// CODE-TTY-6: how many Backspaces take Ferry's own material back out of the box, or nil when the box holds
    /// anything that is not Ferry's (then Ferry leaves it and says so). Counted generously: a Backspace on an empty
    /// box does nothing, and the box is read again afterwards and must be empty. A label (`[Image #n]`,
    /// `[Pasted text #n …]`) goes with one Backspace each, its letters counted too in case it does not.
    /// `before`: the box as read before Ferry's first paste; reading exactly that again (Claude Code's suggestion drawn
    /// back once the box is empty) counts as empty. After a paste only a blank box is empty, never the hint alone: a
    /// Claude Code that kept its hint over text must fail closed (review F8, F22).
    public static func takeBack(_ box: PromptBox, expected: Expected, pastedBefore: Set<Int> = [], before: PromptBox? = nil) -> Int? {
        if box.isBlank || (before.map { box.lines == $0.lines } ?? false) { return 0 }
        var rest = box.text
        var count = 0
        // Ferry's labels first: the new image labels and one new pasted-text label.
        for n in expected.images {
            let label = "[Image #\(n)]"
            if rest.contains(label) { rest = rest.replacingOccurrences(of: label, with: ""); count += 1 + label.count }
        }
        if !expected.text.isEmpty {
            let newPasted = pastedLabels(rest).subtracting(pastedBefore)
            if newPasted.count == 1, let r = rest.firstMatch(of: /\[Pasted text #\d+[^\]]*\]/) {
                count += 1 + rest[r.range].count
                rest.replaceSubrange(r.range, with: "")
            }
        }
        // What remains must be a beginning of Ferry's words (all of them, or the part that arrived).
        let left = letters(rest)
        guard left.isEmpty || letters(expected.text).hasPrefix(left) else { return nil }
        guard imageLabels(rest).isEmpty, pastedLabels(rest).isEmpty else { return nil }
        count += rest.unicodeScalars.count + expected.text.unicodeScalars.count - letters(expected.text).unicodeScalars.count
        return max(count, 1)
    }

    // MARK: Mode (CODE-TTY-12)

    /// The permission mode Claude Code's footer names ("⏸ manual mode on").
    public static func mode(footer text: String) -> String? {
        let t = text.lowercased()
        if t.contains("bypass permissions on") { return "bypassPermissions" }
        if t.contains("accept edits on") { return "acceptEdits" }
        if t.contains("plan mode on") { return "plan" }
        if t.contains("auto mode on") { return "auto" }
        if t.contains("manual mode on") { return "default" }
        return nil
    }

    public enum ModeStep: Equatable, Sendable {
        /// The footer names the target: stop.
        case done(String)
        /// Press Shift+Tab once more, then read the footer again.
        case press
        /// Not offered in this session (a full cycle went round), or the footer could not be read: stop and report
        /// the mode read from the screen, never the one asked for.
        case stop(String?)
    }

    /// The next step towards `target` ("manual" means "default"), given every footer reading so far, oldest first,
    /// the first taken before any key. At most one full cycle: Claude Code has at most five modes.
    public static func modeStep(target want: String, seen: [String?]) -> ModeStep {
        let target = want == "manual" ? "default" : want
        guard let last = seen.last else { return .press }
        guard let now = last else { return .stop(nil) }
        if now == target { return .done(now) }
        let presses = seen.count - 1
        if presses >= 1, let first = seen.first ?? nil, now == first { return .stop(now) }   // back where it began
        if presses >= 6 { return .stop(now) }
        return .press
    }

    // MARK: Waiting (gates 4 to 6, CODE-TTY-10)

    /// A reply to an iTerm session waits at most this long behind a question or a draft (review F23).
    public static let queueLimit: TimeInterval = 120
    /// Gate 0 (lead decision 03:35, after S15-full measured the hook only 7.4 ms ahead of a dialog on Claude Code
    /// 2.1.325): Ferry types only while Claude is idle at its prompt. A reply sent during a turn waits this long for it.
    public static let busyLimit: TimeInterval = 600
    /// The owner's keyboard must have been quiet this long when the session is the current one in the front app.
    public static let quietNeeded: TimeInterval = 5
    /// After this long of the owner typing, the reply fails with its words kept on the phone.
    public static let typingLimit: TimeInterval = 30

    public struct HoldFacts: Equatable, Sendable {
        public var locked: Bool
        public var asking: Bool
        /// A turn is running (gate 0): `CodeTurn.live` says `.turn`. Background shells or a subagent running between
        /// turns are not a turn (lane busy-fix, spike S16).
        public var busy: Bool
        public var draft: Bool
        public var unclear = false
        /// The session is iTerm's current one and iTerm is the front app.
        public var current: Bool
        /// Seconds since the last key-down on the Mac's own keyboard.
        public var keyboardQuiet: TimeInterval
        /// How long this reply has waited so far, and how long of that for the owner's typing.
        public var waited: TimeInterval
        public var typingWaited: TimeInterval
        public init(locked: Bool = false, asking: Bool = false, busy: Bool = false, draft: Bool = false, current: Bool = false,
                    keyboardQuiet: TimeInterval = .infinity, waited: TimeInterval = 0, typingWaited: TimeInterval = 0) {
            self.locked = locked; self.asking = asking; self.busy = busy; self.draft = draft; self.current = current
            self.keyboardQuiet = keyboardQuiet; self.waited = waited; self.typingWaited = typingWaited
        }
    }

    public enum Wait: String, Codable, Sendable, Equatable { case asking, busy, draft, typing, unclear }

    public enum Hold: Equatable, Sendable {
        case go
        case wait(Wait)
        /// Give up: the reason it waited (`nil`: the Mac is locked, refused at once).
        case fail(Wait?)
    }

    /// The reason `hold` would wait for, its limits aside (nil: go, or the Mac is locked).
    public static func reason(_ f: HoldFacts) -> Wait? {
        if f.locked { return nil }
        if f.asking { return .asking }
        if f.busy { return .busy }
        if f.draft { return .draft }
        if f.current, f.keyboardQuiet < quietNeeded { return .typing }
        if f.unclear { return .unclear }
        return nil
    }

    /// One clock per reason a reply waits (review F3): a reply that waited minutes for a turn gets its full two minutes
    /// when the turn ends in a question or meets a draft. A change of reason starts the new reason's clock.
    public struct WaitClock: Equatable, Sendable {
        public private(set) var reason: Wait?
        public private(set) var since: Date?
        public init() {}
        /// How long `reason` has held without a break, as of `now`.
        public mutating func tick(_ r: Wait?, at now: Date) -> TimeInterval {
            if r != reason { reason = r; since = r == nil ? nil : now }
            return since.map { now.timeIntervalSince($0) } ?? 0
        }
    }

    /// The account turned vim keys on (`"editorMode": "vim"` in its `.claude.json`): typing is off for it, since the
    /// probe's `x` deletes a character in vim's normal mode (review F16).
    public static func vimEditor(claudeJSON d: Data) -> Bool {
        guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return false }
        return (o["editorMode"] as? String)?.lowercased() == "vim"
    }

    /// Gates 0 and 3 to 6 as one decision, in order of severity: a locked Mac refuses at once; a question waits
    /// (CODE-SAY-1); a running turn waits (gate 0); a draft waits (it is never cut); the owner typing in that window
    /// waits for 5 quiet seconds; each wait has its limit.
    public static func hold(_ f: HoldFacts) -> Hold {
        if f.locked { return .fail(nil) }
        if f.asking { return f.waited >= queueLimit ? .fail(.asking) : .wait(.asking) }
        if f.busy { return f.waited >= busyLimit ? .fail(.busy) : .wait(.busy) }
        if f.draft { return f.waited >= queueLimit ? .fail(.draft) : .wait(.draft) }
        if f.current, f.keyboardQuiet < quietNeeded {
            return f.typingWaited >= typingLimit ? .fail(.typing) : .wait(.typing)
        }
        if f.unclear { return f.waited >= queueLimit ? .fail(.unclear) : .wait(.unclear) }
        return .go
    }

    // MARK: Broadcast Input (review F7, lead decision 2026-11-15 06:23)

    // iTerm's AppleScript `write text` writes with broadcasting allowed (`writeTask:` with canBroadcast YES, iTerm's
    // sources/Applescript/PTYSession+Scripting.m), so with Broadcast Input on, every key and paste Ferry writes reaches
    // every session in the window's broadcast group, and iTerm's scripting has no property that says it is on. Ferry
    // watches instead: in a window holding more than one session it reads the other sessions' text right before and
    // right after each paste (and the probe key), and again before Enter. Ferry's text showing up in another session
    // means broadcast: no Enter, Ferry's text taken back (the Backspaces broadcast too), and the window refused for 10
    // minutes.

    public enum BroadcastPlan: Equatable, Sendable {
        /// One session in the window: nothing can be copied anywhere.
        case none
        /// Read the other sessions before and after the write.
        case watch
        /// Ferry's text showed up in another session of this window in the last 10 minutes: refuse, write nothing.
        case refuse
    }

    /// What one write into a window holding `sessions` sessions needs. `paste`: a reply, a command, Bring here or the
    /// probe key (watched); otherwise Esc or Shift+Tab, which go unwatched unless broadcast was seen there lately (the
    /// lead's rule: a key cannot be seen in another session the way words can).
    public static func broadcastPlan(paste: Bool, sessions: Int, seenRecently: Bool) -> BroadcastPlan {
        guard sessions > 1 else { return .none }
        if seenRecently { return .refuse }
        return paste ? .watch : .none
    }

    /// How long a window where Ferry's text showed up in another session stays refused.
    public static let broadcastMemory: TimeInterval = 600

    /// The windows (iTerm window ids) where Ferry's text showed up in another session, and when.
    public struct BroadcastMemory: Equatable, Sendable {
        private var seen: [Int: Date] = [:]
        public init() {}

        public mutating func note(window: Int, at now: Date) {
            seen = seen.filter { now.timeIntervalSince($0.value) < TerminalTyping.broadcastMemory }
            seen[window] = now
        }

        /// Seen in the last 10 minutes (a clock that went back counts as recent).
        public func recent(window: Int, at now: Date) -> Bool {
            guard let t = seen[window] else { return false }
            return now.timeIntervalSince(t) < TerminalTyping.broadcastMemory
        }
    }

    /// Below this many letters, words are only matched as an edit of one line: short words turn up by chance in a
    /// session that is printing (a streaming answer, a log).
    public static let echoMinimum = 8
    /// The marks a prompt ends with (Claude Code's `❯`, shells): what follows one may be replaced as a whole by a key or
    /// a paste (Claude Code's grey suggestion, a shell's right-hand prompt pushed away by a long line).
    static let promptMarks: Set<Unicode.Scalar> = ["❯", "›", ">", "$", "%", "#", "➜", "λ"]

    /// A session's text as lines, trailing spaces and blank lines off, the last `tailLines` only.
    static func tail(_ screen: String) -> [String] {
        var lines = screen.split(separator: "\n", omittingEmptySubsequences: false).map { l -> String in
            var s = Substring(l)
            while let last = s.last, last == " " || last == "\r" || last == "\u{00A0}" { s.removeLast() }
            return String(s)
        }
        while let last = lines.last, last.isEmpty { lines.removeLast() }
        return Array(lines.suffix(tailLines))
    }

    /// The lines `after` has that `before` did not (in `after`'s order) and the lines `before` had that `after` lost, as
    /// multisets: lines that only moved up do not count.
    static func lineChange(before: [String], after: [String]) -> (added: [String], removed: [String]) {
        func minus(_ a: [String], _ b: [String]) -> [String] {
            var pool: [String: Int] = [:]
            for l in b { pool[l, default: 0] += 1 }
            var out: [String] = []
            for l in a {
                if let n = pool[l], n > 0 { pool[l] = n - 1 } else { out.append(l) }
            }
            return out
        }
        return (minus(after, before), minus(before, after))
    }

    static func scalars(_ s: String) -> [Unicode.Scalar] { Array(letters(s).unicodeScalars) }

    /// `a` is `r` with `n` inserted at one place, or `r` up to a prompt mark followed by exactly `n` (what followed the
    /// mark replaced). Letters only: a wrapped or re-spaced line reads the same. Words shorter than `echoMinimum` count
    /// as inserted only after a prompt mark (an input line), never into a line that is just growing (a streaming answer
    /// gaining the word "yes").
    static func edited(_ a: [Unicode.Scalar], from r: [Unicode.Scalar], by n: [Unicode.Scalar]) -> Bool {
        guard !r.isEmpty, !n.isEmpty, a != r else { return false }
        var p = 0
        while p < min(a.count, r.count), a[p] == r[p] { p += 1 }
        if a.count == r.count + n.count {
            var s = 0
            while s < r.count, a[a.count - 1 - s] == r[r.count - 1 - s] { s += 1 }
            let lo = max(0, r.count - s), hi = min(p, r.count)
            if lo <= hi {
                for i in lo...hi where Array(a[i..<(i + n.count)]) == n {
                    if n.count >= echoMinimum || a[..<i].contains(where: { promptMarks.contains($0) }) { return true }
                }
            }
        }
        // What followed a prompt mark replaced by exactly `n`: `a` ends with `n` right after a mark both lines share.
        if a.count > n.count, Array(a.suffix(n.count)) == n {
            let m = a.count - n.count - 1
            if m < p, promptMarks.contains(a[m]) { return true }
        }
        return false
    }

    static func occurrences(_ needle: String, in hay: String) -> Int {
        needle.isEmpty ? 0 : hay.components(separatedBy: needle).count - 1
    }

    /// Did what Ferry just typed (`typed`: the sanitised words, a photo's path or the probe key, without the paste
    /// brackets) show up in another session whose text was `before` right before the write and is `after` now?
    /// 1. A line now holds it as an edit of a line that was there (inserted at one place, or replacing what followed a
    ///    prompt mark): any length, one key included.
    /// 2. Words of at least `echoMinimum` letters: more of them (their last 200 letters, the end of a paste longer than
    ///    the screen) on the new lines than on the lines they replaced.
    /// 3. Words of at least `echoMinimum` letters: a new `[Pasted text #n]` or `[Image #n]` label (Claude Code shows a
    ///    long paste or a picture's path that way).
    public static func echoed(_ typed: String, before: String, after: String) -> Bool {
        let n = scalars(typed)
        guard !n.isEmpty else { return false }
        let (b, a) = (tail(before), tail(after))
        let (added, removed) = lineChange(before: b, after: a)
        guard !added.isEmpty else { return false }
        let rs = removed.map(scalars)
        for line in added {
            let x = scalars(line)
            if rs.contains(where: { edited(x, from: $0, by: n) }) { return true }
        }
        guard n.count >= echoMinimum else { return false }
        let end = String(String.UnicodeScalarView(n.suffix(200)))
        if occurrences(end, in: letters(added.joined())) > occurrences(end, in: letters(removed.joined())) { return true }
        let old = b.joined(separator: "\n"), new = added.joined(separator: "\n")
        return !pastedLabels(new).subtracting(pastedLabels(old)).isEmpty || !imageLabels(new).subtracting(imageLabels(old)).isEmpty
    }

    /// The other sessions (by unique id) where any of `typed` showed up: `before` read right before Ferry's first write,
    /// `after` now. A session missing from either reading is not judged (it opened or closed meanwhile).
    public static func echoes(_ typed: [String], before: [String: String], after: [String: String]) -> [String] {
        after.keys.sorted().filter { id in
            guard let b = before[id], let a = after[id] else { return false }
            return typed.contains { echoed($0, before: b, after: a) }
        }
    }

    /// After Ferry's Backspaces, that session reads as before: none of `typed` shows any more, and it lost nothing of
    /// its own (no fewer letters than before), or it is Claude Code's prompt box, empty before and empty now (its grey
    /// suggestion may not come back).
    public static func restored(_ typed: [String], before: String, now: String) -> Bool {
        guard !typed.contains(where: { echoed($0, before: before, after: now) }) else { return false }
        if letters(tail(now).joined()).unicodeScalars.count >= letters(tail(before).joined()).unicodeScalars.count { return true }
        if case .prompt(let x) = read(before), case .prompt(let y) = read(now) { return x.isEmpty && y.isEmpty }
        return false
    }

    /// The probe key reached another session: its `x` showed there after the key and went again with the Backspace.
    /// Both halves are needed: a session that is printing can gain an `x` by chance, but does not lose it again.
    public static func probeBroadcast(before: String, afterKey: String, afterBackspace: String) -> Bool {
        echoed(probeKey, before: before, after: afterKey) && restored([probeKey], before: before, now: afterBackspace)
    }

    // MARK: The process (gate 1)

    /// The kernel's facts about the session's Claude process and its terminal.
    public struct ProcessFacts: Equatable, Sendable {
        public var alive: Bool
        /// Stopped (Ctrl+Z, `SSTOP`).
        public var stopped: Bool
        public var zombie: Bool
        /// Its process group and its terminal's foreground process group.
        public var pgid: Int32
        public var tpgid: Int32
        public init(alive: Bool, stopped: Bool = false, zombie: Bool = false, pgid: Int32, tpgid: Int32) {
            self.alive = alive; self.stopped = stopped; self.zombie = zombie; self.pgid = pgid; self.tpgid = tpgid
        }
    }

    public enum Foreground: String, Codable, Sendable, Equatable {
        /// Claude leads its terminal's foreground group: keys reach it.
        case foreground
        /// Gone or a zombie: Claude has exited in that window.
        case exited
        /// Ctrl+Z.
        case suspended
        /// Something else runs in front of it (a shell command it started, an editor), or it is in the background.
        case notInFront
    }

    public static func foreground(_ f: ProcessFacts) -> Foreground {
        guard f.alive, !f.zombie else { return .exited }
        if f.stopped { return .suspended }
        guard f.pgid > 0, f.pgid == f.tpgid else { return .notInFront }
        return .foreground
    }
}
