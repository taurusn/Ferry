import Foundation
import Testing
@testable import FerryKit

/// The rules for typing into a Claude Code session in iTerm (CODE-TTY, `docs/design/terminal-typing.md` v2). The
/// screens are iTerm's own text of real Claude Code 2.1.32x sessions, recorded by spikes S15 and S15-full
/// (`spikes/code-term/out/`) and the C1 runs (`spikes/code-c1/out/`).
@Suite struct TerminalTypingTests {
    static let rule = String(repeating: "─", count: 80)

    /// The footer Claude Code draws while the input holds text (no empty-input hints), as S15b recorded it.
    static func screen(_ box: [String], footer: [String] = ["  ⏵⏵ auto mode on (shift+tab to cycle)                      ◐ medium · /effort"],
                       above: [String] = [" ", "⏺ Remote Control is disabled by your organization's policy. Contact your ", "  organization admin for access. ", " "]) -> String {
        (above + [rule] + box + [rule] + footer + ["", ""]).joined(separator: "\n")
    }

    // S15b's empty prompt, with Claude Code's grey suggestion.
    static let empty = screen(["❯ Try \"refactor MainShell.swift\" "], footer: ["  ⏵⏵ auto mode on (shift+tab to cycle) · ← for agents       ◐ medium · /effort"])
    static let bare = screen(["❯  "], footer: ["  ⏵⏵ auto mode on (shift+tab to cycle) · esc to interrupt"])
    static let draft = screen(["❯ half typed draft here "], footer: ["  ⏵⏵ auto mode on (shift+tab to cycle)                      ◐ medium · /effort"])
    static let twoLines = screen(["❯ Write a 2000-word story about a lighthouse keeper, in full, with no ", "  headings. "])

    // C1's permission dialog (`spikes/code-c1/out/default-allow/screens.txt`).
    static let dialog = """
    ⏺ Bash(touch c1-default-allow.txt)
      ⎿  Waiting…

    \(String(repeating: "─", count: 110))
     Bash command
     Tip: auto mode handles these prompts for you — choose "switch to auto mode" below
     Create empty file c1-default-allow.txt
    \(String(repeating: "╌", count: 110))
     touch c1-default-allow.txt
    \(String(repeating: "╌", count: 110))
     Do you want to proceed?
     ❯ 1. Yes
       2. Yes, and always allow access to /Users/hatim/Desktop/ferry/spikes/code-ws from this project
       3. Yes, and switch to auto mode · auto mode handles these prompts for you
       4. No

     Esc to cancel · Tab to amend
    """

    private func box(_ s: String) -> TerminalTyping.PromptBox? {
        if case .prompt(let b) = TerminalTyping.read(s) { return b }
        return nil
    }

    private func blocked(_ s: String) -> TerminalTyping.Obstacle? {
        if case .blocked(let o) = TerminalTyping.read(s) { return o }
        return nil
    }

    // MARK: Sanitiser

    @Test func sanitizeRemovesControls() {
        #expect(TerminalTyping.sanitize("a\u{1b}[201~b") == "a[201~b")
        #expect(TerminalTyping.sanitize("one\r\ntwo\rthree") == "one\ntwo\nthree")
        #expect(TerminalTyping.sanitize("tab\there\u{7f}\u{9b}31m\u{07}\u{15}") == "tab\there31m")
        #expect(TerminalTyping.sanitize("مرحبا 👋🏽 \"q\" \\b") == "مرحبا 👋🏽 \"q\" \\b")
    }

    @Test func shellAndCommands() {
        #expect(TerminalTyping.isShellCommand("  !ls -la"))
        #expect(!TerminalTyping.isShellCommand("hi !"))
        #expect(TerminalTyping.commandKind("/model") == .modelOrEffort)
        #expect(TerminalTyping.commandKind("/model sonnet") == .modelOrEffort)
        #expect(TerminalTyping.commandKind("/effort high") == .modelOrEffort)
        #expect(TerminalTyping.commandKind("/config") == .menu)
        #expect(TerminalTyping.commandKind("/resume") == .menu)
        #expect(TerminalTyping.commandKind("/compact") == .plain)
        #expect(TerminalTyping.commandKind("/compact keep the plan") == .plain)
        #expect(TerminalTyping.commandKind("/rename tty lane") == .plain)
        #expect(TerminalTyping.commandKind("/usr/bin/env is where?") == .plain)
        #expect(TerminalTyping.commandKind("/foo", terminalOnly: ["foo"]) == .menu)
        #expect(TerminalTyping.commandKind("why /config?") == .plain)
    }

    // MARK: Reading the screen

    @Test func emptyBoxWithSuggestion() throws {
        let b = try #require(box(Self.empty))
        #expect(b.isSuggestion && b.isEmpty && TerminalTyping.look(b, knownDraft: nil) == .empty)
        #expect(b.mode == "auto")
        #expect(!b.vim)
    }

    @Test func bareBoxIsEmpty() throws {
        let b = try #require(box(Self.bare))
        #expect(b.isEmpty && !b.isSuggestion)
    }

    @Test func draftIsADraft() throws {
        let b = try #require(box(Self.draft))
        #expect(TerminalTyping.look(b, knownDraft: nil) == .probe)
        #expect(b.text == "half typed draft here")
    }

    @Test func continuationLinesUnwrap() throws {
        let b = try #require(box(Self.twoLines))
        #expect(b.lines == ["Write a 2000-word story about a lighthouse keeper, in full, with no", "headings."])
        let e = TerminalTyping.Expected(text: "Write a 2000-word story about a lighthouse keeper, in full, with no headings.")
        #expect(TerminalTyping.match(b, expected: e) == .exact)
    }

    @Test func dialogIsBlocked() {
        #expect(blocked(Self.dialog) == .dialog)
    }

    @Test func menuRowsAreNotADraft() {
        // A menu drawn between two rules, its selected row with "❯".
        let s = Self.screen(["❯ 1. Default (recommended)", "  2. Opus", "  3. Haiku"], footer: ["  Enter to confirm · Esc to exit · shift+tab"])
        #expect(blocked(s) == .menu)
    }

    @Test func shellPromptAfterExitIsUnknown() {
        let s = "Resume this session with:\nclaude --resume 1234\n\nhatim@Air code-ws % "
        #expect(blocked(s) == .unknown)
    }

    @Test func ruleInAnAnswerAboveAShellIsNotAPrompt() {
        // Claude drew rules in its answer, then exited: the bottom rule has a shell prompt under it, no footer words.
        let s = [Self.rule, "❯ hi", Self.rule, "hatim@Air code-ws % "].joined(separator: "\n")
        #expect(blocked(s) == .unknown)
    }

    @Test func tooManyFooterLinesIsNotAPrompt() {
        let s = Self.screen(["❯ "], footer: ["a", "b", "c", "d", "e auto mode on"])
        #expect(box(s) == nil)
    }

    @Test func vimFooter() throws {
        let b = try #require(box(Self.screen(["❯ "], footer: ["  -- INSERT -- ⏵⏵ auto mode on (shift+tab to cycle)"])))
        #expect(b.vim)
    }

    @Test func shellModeIsADraft() throws {
        let b = try #require(box(Self.screen(["! ls"], footer: ["  ! for bash mode · auto mode on"])))
        #expect(TerminalTyping.look(b, knownDraft: nil) == .draft)
        #expect(TerminalTyping.match(b, expected: .init(text: "!ls")) == .exact)
    }

    @Test func badContinuationIsUnknown() {
        #expect(box(Self.screen(["❯ hi", "x not indented"])) == nil)
    }

    @Test func onlyTheLast40LinesCount() throws {
        let tall = Array(repeating: "line", count: 100).joined(separator: "\n") + "\n" + Self.empty
        #expect(box(tall) != nil)
    }

    // MARK: Exact box and taking back

    @Test func exactMatchAndOthers() throws {
        let e = TerminalTyping.Expected(text: "Reply with exactly: ALPHA 41")
        let ours = try #require(box(Self.screen(["❯ Reply with exactly: ALPHA 41"])))
        #expect(TerminalTyping.match(ours, expected: e) == .exact)
        let plus = try #require(box(Self.screen(["❯ Reply with exactly: ALPHA 41x"])))
        #expect(TerminalTyping.match(plus, expected: e) == .other)
        let before = try #require(box(Self.screen(["❯ hReply with exactly: ALPHA 41"])))
        #expect(TerminalTyping.match(before, expected: e) == .other)
        let empty = try #require(box(Self.bare))
        #expect(TerminalTyping.match(empty, expected: e) == .other)
    }

    @Test func midWordWrapStillMatches() throws {
        // iTerm wraps a long path mid-word; whitespace does not count.
        let b = try #require(box(Self.screen(["❯ see /Users/hatim/Desktop/ferry/spikes/code-term/out/full/aaaa", "  bbbb.txt"])))
        #expect(TerminalTyping.match(b, expected: .init(text: "see /Users/hatim/Desktop/ferry/spikes/code-term/out/full/aaaabbbb.txt")) == .exact)
    }

    @Test func imagesThenWords() throws {
        let b = try #require(box(Self.screen(["❯ [Image #2] What word is in this picture?"])))
        #expect(TerminalTyping.match(b, expected: .init(images: [2], text: "What word is in this picture?")) == .exact)
        #expect(TerminalTyping.match(b, expected: .init(images: [3], text: "What word is in this picture?")) == .other)
        #expect(TerminalTyping.match(b, expected: .init(text: "What word is in this picture?")) == .other)
    }

    @Test func pastedTextLabel() throws {
        let b = try #require(box(Self.screen(["❯ [Pasted text #1 +118 lines]"])))
        let long = String(repeating: "word ", count: 1000)
        #expect(TerminalTyping.match(b, expected: .init(text: long)) == .exact)
        // A label that was already there before the paste is not Ferry's.
        #expect(TerminalTyping.match(b, expected: .init(text: long), pastedBefore: [1]) == .other)
        #expect(TerminalTyping.takeBack(b, expected: .init(text: long))! >= 1)
        // A label with the owner's words beside it is not ours to remove.
        let mixed = try #require(box(Self.screen(["❯ mine [Pasted text #1 +118 lines]"])))
        #expect(TerminalTyping.match(mixed, expected: .init(text: long)) == .other)
        #expect(TerminalTyping.takeBack(mixed, expected: .init(text: long)) == nil)
    }

    @Test func takeBackOnlyFerrysText() throws {
        let e = TerminalTyping.Expected(text: "Reply with exactly: ALPHA 41")
        let ours = try #require(box(Self.screen(["❯ Reply with exactly: ALPHA 41"])))
        let n = try #require(TerminalTyping.takeBack(ours, expected: e))
        #expect(n >= e.text.unicodeScalars.count)
        let partial = try #require(box(Self.screen(["❯ Reply with exa"])))
        #expect(TerminalTyping.takeBack(partial, expected: e) != nil)
        let his = try #require(box(Self.screen(["❯ his words"])))
        #expect(TerminalTyping.takeBack(his, expected: e) == nil)
        let mixed = try #require(box(Self.screen(["❯ xReply with exactly: ALPHA 41"])))
        #expect(TerminalTyping.takeBack(mixed, expected: e) == nil)
        #expect(TerminalTyping.takeBack(try #require(box(Self.bare)), expected: e) == 0)
        let img = try #require(box(Self.screen(["❯ [Image #4] Reply with exactly: ALPHA 41"])))
        #expect(TerminalTyping.takeBack(img, expected: .init(images: [4], text: e.text))! >= e.text.unicodeScalars.count + 1)
        // Someone else's picture stays.
        #expect(TerminalTyping.takeBack(img, expected: e) == nil)
    }

    @Test func arabicAndEmojiCountScalars() throws {
        let t = "مرحبا 👋🏽"
        let b = try #require(box(Self.screen(["❯ \(t)"])))
        #expect(TerminalTyping.match(b, expected: .init(text: t)) == .exact)
        #expect(TerminalTyping.takeBack(b, expected: .init(text: t))! >= t.unicodeScalars.count)
    }

    // MARK: Mode

    @Test func modeSteps() {
        #expect(TerminalTyping.mode(footer: "  ⏸ manual mode on · ? for shortcuts") == "default")
        #expect(TerminalTyping.modeStep(target: "plan", seen: ["auto"]) == .press)
        #expect(TerminalTyping.modeStep(target: "plan", seen: ["auto", "plan"]) == .done("plan"))
        #expect(TerminalTyping.modeStep(target: "manual", seen: ["default"]) == .done("default"))
        // Round the cycle back to where it began: not offered.
        #expect(TerminalTyping.modeStep(target: "bypassPermissions", seen: ["auto", "default", "acceptEdits", "plan", "auto"]) == .stop("auto"))
        // An unreadable footer stops at once.
        #expect(TerminalTyping.modeStep(target: "plan", seen: ["auto", nil]) == .stop(nil))
        #expect(TerminalTyping.modeStep(target: "plan", seen: []) == .press)
        // Never more than six presses.
        #expect(TerminalTyping.modeStep(target: "x", seen: ["a", "b", "c", "d", "e", "f", "g"]) == .stop("g"))
    }

    // MARK: Hold

    @Test func holdDecisions() {
        typealias F = TerminalTyping.HoldFacts
        #expect(TerminalTyping.hold(F()) == .go)
        #expect(TerminalTyping.hold(F(locked: true, asking: true)) == .fail(nil))
        #expect(TerminalTyping.hold(F(asking: true, waited: 10)) == .wait(.asking))
        #expect(TerminalTyping.hold(F(asking: true, waited: 120)) == .fail(.asking))
        #expect(TerminalTyping.hold(F(draft: true)) == .wait(.draft))
        #expect(TerminalTyping.hold(F(draft: true, waited: 121)) == .fail(.draft))
        // The owner typing matters only when the session is the current one in the front app.
        #expect(TerminalTyping.hold(F(current: false, keyboardQuiet: 0.2)) == .go)
        #expect(TerminalTyping.hold(F(current: true, keyboardQuiet: 0.2)) == .wait(.typing))
        #expect(TerminalTyping.hold(F(current: true, keyboardQuiet: 5.1)) == .go)
        #expect(TerminalTyping.hold(F(current: true, keyboardQuiet: 1, typingWaited: 30)) == .fail(.typing))
        // Gate 0: a running turn waits, up to 10 minutes; a question outranks it.
        #expect(TerminalTyping.hold(F(busy: true, waited: 30)) == .wait(.busy))
        #expect(TerminalTyping.hold(F(busy: true, waited: 600)) == .fail(.busy))
        #expect(TerminalTyping.hold(F(asking: true, busy: true)) == .wait(.asking))
        #expect(TerminalTyping.hold(F(busy: true, draft: true)) == .wait(.busy))
        // A question outranks the owner's draft and typing.
        #expect(TerminalTyping.hold(F(asking: true, draft: true, current: true, keyboardQuiet: 0)) == .wait(.asking))
    }

    // MARK: Foreground

    @Test func foregroundDecisions() {
        typealias P = TerminalTyping.ProcessFacts
        #expect(TerminalTyping.foreground(P(alive: true, pgid: 500, tpgid: 500)) == .foreground)
        #expect(TerminalTyping.foreground(P(alive: false, pgid: 500, tpgid: 500)) == .exited)
        #expect(TerminalTyping.foreground(P(alive: true, zombie: true, pgid: 500, tpgid: 500)) == .exited)
        #expect(TerminalTyping.foreground(P(alive: true, stopped: true, pgid: 500, tpgid: 400)) == .suspended)
        // A shell command Claude started (or vi) leads the terminal now.
        #expect(TerminalTyping.foreground(P(alive: true, pgid: 500, tpgid: 612)) == .notInFront)
        #expect(TerminalTyping.foreground(P(alive: true, pgid: 0, tpgid: 0)) == .notInFront)
    }

    // MARK: Real screens from Claude Code 2.1.325 in iTerm 3.7.7 (S15-full, `spikes/code-term/out/full/screens/`)

    static let nb = "\u{00A0}"
    static func real(_ box: String, footer: String) -> String {
        [" ", rule, box, rule, footer, " ", " "].joined(separator: "\n")
    }

    @Test func realDraftAfterNoBreakSpace() throws {
        let b = try #require(box(Self.real("❯\(Self.nb)half typed draft here ", footer: "  ⏸ manual mode on                                   ")))
        #expect(TerminalTyping.look(b, knownDraft: nil) == .probe && b.text == "half typed draft here")
        #expect(TerminalTyping.match(b, expected: .init(text: "half typed draft here")) == .exact)
    }

    @Test func realEmptyBox() throws {
        let b = try #require(box(Self.real("❯\(Self.nb) ", footer: "  ⏸ manual mode on · ? for shortcuts · ← for agents         ◐ medium · /effort ")))
        #expect(b.isEmpty && b.mode == "default")
    }

    @Test func realPromptSuggestionIsNotADraft() throws {
        // Claude Code's grey suggestion of the next prompt; the footer's empty-input hints give it away.
        let b = try #require(box(Self.real("❯\(Self.nb)touch s15-b6.txt ", footer: "  ⏸ manual mode on · ? for shortcuts                        ◐ medium · /effort ")))
        #expect(b.isSuggestion && TerminalTyping.look(b, knownDraft: nil) == .empty)
        let old = try #require(box(Self.real("❯\(Self.nb)Try \"how does FerryIntents.swift work?\" ", footer: "  ⏸ manual mode on · ? for shortcuts · ← for agents ")))
        #expect(old.isSuggestion)
    }

    @Test func realHistorySearchIsBlocked() {
        #expect(blocked(Self.real("❯\(Self.nb) ", footer: "  search prompts:   ⏸ manual mode on                        ◐ medium · /effort ")) == .history)
    }

    @Test func realPastedLabelIsADraft() throws {
        let b = try #require(box(Self.real("❯\(Self.nb)[Pasted text #1 +59 lines] ", footer: "  paste again to expand ")))
        #expect(TerminalTyping.look(b, knownDraft: nil) == .draft)
    }

    @Test func realMenusAndTranscript() {
        let model = """
        \(Self.rule)
          Select model
          Switch between Claude models. Your pick becomes the default for new
          sessions. For other/previous model names, specify with --model.

          ↑ 2.  Opus 5.5               For complex work and everyday tasks
            3.  Fable 5.2              For your toughest challenges
          ❯ 5.  Haiku 5.5 ✔            Fastest for quick answers

          ◐ Medium effort (default) ←/→ to adjust

          Enter to set as default · s to use this session only · Esc to cancel
        """
        #expect(blocked(model) == .menu)
        let rewind = "\n\(Self.rule)\n  Rewind \n \n  Restore the code and/or conversation to the point before… \n \n    Reply with exactly: READY \n \n  ❯ (current) \n \n  Enter to continue · Esc to cancel "
        #expect(blocked(rewind) == .menu)
        let transcript = "❯ /model  \n  ⎿  Kept model as Haiku 5.5 \n \n\(Self.rule)\n  Showing detailed transcript · ctrl+o to toggle · ctrl+e to show all   verbose "
        #expect(blocked(transcript) == .transcript)
    }

    @Test func realSlashCommandList() throws {
        let s = [Self.rule, "❯\(Self.nb)/bg ", Self.rule, "  ❯ /background (bg)            Send this session to the background and free ",
                 "                                the terminal "].joined(separator: "\n")
        let b = try #require(box(s))
        #expect(b.selectedCommand == ["background", "bg"])
        #expect(TerminalTyping.match(b, expected: .init(text: "/bg")) == .exact)
        // The box must still hold exactly what was typed.
        #expect(TerminalTyping.match(b, expected: .init(text: "/background")) == .other)
        // Enter would run another command than the one typed: no.
        let other = [Self.rule, "❯\(Self.nb)/co ", Self.rule, "  ❯ /compact     Clear history but keep a summary", "    /config     Open config"].joined(separator: "\n")
        let o = try #require(box(other))
        #expect(TerminalTyping.match(o, expected: .init(text: "/co")) == .other)
        let full = [Self.rule, "❯\(Self.nb)/compact ", Self.rule, "  ❯ /compact     Clear history but keep a summary"].joined(separator: "\n")
        #expect(TerminalTyping.match(try #require(box(full)), expected: .init(text: "/compact")) == .exact)
    }

    // MARK: Gate 3, the probe (lead decision 2026-11-15 05:21)

    // Auto and plan mode draw no empty-input hint (`out/full/screens/auto-after-turn.txt`); manual mode drops its hint
    // while the input holds text (`screen-draft.txt`).
    static let autoFooter = "  ⏵⏵ auto mode on (shift+tab to cycle)"
    static let planFooter = "  ⏸ plan mode on (shift+tab to cycle)"
    static let manualFooter = "  ⏸ manual mode on"
    static let manualEmptyFooter = "  ⏸ manual mode on · ? for shortcuts"

    private func real(_ box: String, _ footer: String) throws -> TerminalTyping.PromptBox {
        try #require(self.box(Self.real(box, footer: footer)))
    }

    @Test func probeLooks() throws {
        // A suggestion in auto or plan mode reads like a draft: only the probe can tell.
        let auto = try real("❯\(Self.nb)run the tests again ", Self.autoFooter)
        #expect(!auto.isEmpty && TerminalTyping.look(auto, knownDraft: nil) == .probe)
        #expect(TerminalTyping.look(try real("❯\(Self.nb)run the tests again ", Self.planFooter), knownDraft: nil) == .probe)
        // Nothing drawn, or the empty-input hint: clearly empty, no key typed.
        #expect(TerminalTyping.look(try real("❯", Self.autoFooter), knownDraft: nil) == .empty)
        #expect(TerminalTyping.look(try real("❯\(Self.nb) ", Self.planFooter), knownDraft: nil) == .empty)
        // A two-line suggestion under the hint is a suggestion too (the hint, not the line count, decides).
        let two = try real("❯\(Self.nb)Add a test for the probe, then run the whole FerryKit suite and report what \n  failed ", Self.manualEmptyFooter)
        #expect(two.isSuggestion && TerminalTyping.look(two, knownDraft: nil) == .empty)
        // The reading a probe found to be his draft is not probed again; a changed reading is.
        #expect(TerminalTyping.look(auto, knownDraft: auto.lines) == .draft)
        #expect(TerminalTyping.look(auto, knownDraft: ["run the tests"]) == .probe)
        // After a probe found only a suggestion, the writer reads every gate again: the same reading counts as empty
        // (no second key), another reading is probed.
        #expect(TerminalTyping.look(auto, knownDraft: nil, knownSuggestion: auto.lines) == .empty)
        #expect(TerminalTyping.look(auto, knownDraft: nil, knownSuggestion: ["yes"]) == .probe)
        // A draft found later in the same reading still wins over an older suggestion verdict.
        #expect(TerminalTyping.look(auto, knownDraft: auto.lines, knownSuggestion: auto.lines) == .draft)
        // A draft that looks like Claude Code's old suggestion is not taken as one without the hint.
        #expect(TerminalTyping.look(try real("❯\(Self.nb)Try \"fix the build\" ", Self.autoFooter), knownDraft: nil) == .probe)
    }

    @Test func probeFindsASuggestion() throws {
        let one = try real("❯\(Self.nb)run the tests again ", Self.autoFooter)
        let two = try real("❯\(Self.nb)Add a test for the probe, then run the whole FerryKit suite and report what \n  failed ", Self.autoFooter)
        let x = try real("❯\(Self.nb)x ", Self.autoFooter)
        #expect(TerminalTyping.probe(before: one, after: x) == .suggestion)
        #expect(TerminalTyping.probe(before: two, after: x) == .suggestion)
        #expect(TerminalTyping.probe(before: try real("❯\(Self.nb)run the tests again ", Self.planFooter), after: try real("❯\(Self.nb)x", Self.planFooter)) == .suggestion)
        // After the one Backspace the box must read empty (or the same suggestion drawn again), never still "x".
        #expect(TerminalTyping.probeUndone(.suggestion, before: two, after: try real("❯", Self.autoFooter)))
        #expect(TerminalTyping.probeUndone(.suggestion, before: two, after: two))
        #expect(!TerminalTyping.probeUndone(.suggestion, before: two, after: x))
        #expect(!TerminalTyping.probeUndone(.suggestion, before: two, after: nil))
    }

    @Test func probeFindsADraftAtTheEndOrMidLine() throws {
        let before = try real("❯\(Self.nb)half typed draft here ", Self.manualFooter)
        let end = try real("❯\(Self.nb)half typed draft herex ", Self.manualFooter)
        let mid = try real("❯\(Self.nb)half typxed draft here ", Self.manualFooter)
        let start = try real("❯\(Self.nb)xhalf typed draft here ", Self.manualFooter)
        #expect(TerminalTyping.probe(before: before, after: end) == .draft)
        #expect(TerminalTyping.probe(before: before, after: mid) == .draft)
        #expect(TerminalTyping.probe(before: before, after: start) == .draft)
        // A draft ending in "x" already: the key makes "xx".
        #expect(TerminalTyping.probe(before: try real("❯\(Self.nb)fix", Self.autoFooter), after: try real("❯\(Self.nb)fixx", Self.autoFooter)) == .draft)
        // A wrapped draft: the key moves the wrap, still his draft.
        let w0 = try real("❯\(Self.nb)\(String(repeating: "a", count: 76))\n  bbbb ", Self.manualFooter)
        let w1 = try real("❯\(Self.nb)aaaax\(String(repeating: "a", count: 71))\n  abbbb ", Self.manualFooter)
        #expect(TerminalTyping.probe(before: w0, after: w1) == .draft)
        // After the Backspace: exactly as before, line for line, or Ferry stops.
        #expect(TerminalTyping.probeUndone(.draft, before: before, after: before))
        #expect(!TerminalTyping.probeUndone(.draft, before: before, after: end))
        #expect(!TerminalTyping.probeUndone(.draft, before: before, after: try real("❯\(Self.nb)half typed draft her ", Self.manualFooter)))
        #expect(!TerminalTyping.probeUndone(.draft, before: before, after: try real("❯", Self.manualFooter)))
        #expect(!TerminalTyping.probeUndone(.draft, before: w0, after: try real("❯\(Self.nb)\(String(repeating: "a", count: 75))\n  abbbb ", Self.manualFooter)))
    }

    @Test func probeOtherReadingsStop() throws {
        let before = try real("❯\(Self.nb)half typed draft here ", Self.manualFooter)
        // A dialog or any other screen drew: not a prompt box.
        #expect(TerminalTyping.probe(before: before, after: nil) == .other)
        // Someone's key landed as well, or instead.
        #expect(TerminalTyping.probe(before: before, after: try real("❯\(Self.nb)half typed draft herexy ", Self.manualFooter)) == .other)
        #expect(TerminalTyping.probe(before: before, after: try real("❯\(Self.nb)half typed draft herey ", Self.manualFooter)) == .other)
        #expect(TerminalTyping.probe(before: before, after: try real("❯\(Self.nb)half typed draft herx ", Self.manualFooter)) == .other)
        // The key did not show: Ferry cannot know where it went.
        #expect(TerminalTyping.probe(before: before, after: before) == .other)
        #expect(TerminalTyping.probe(before: try real("❯\(Self.nb)run the tests again ", Self.autoFooter), after: try real("❯\(Self.nb)xx", Self.autoFooter)) == .other)
        // Vim's footer, or the command list under the box.
        #expect(TerminalTyping.probe(before: before, after: try real("❯\(Self.nb)half typed draft herex ", "  -- INSERT -- ⏸ manual mode on")) == .other)
        let list = [Self.rule, "❯\(Self.nb)/bgx ", Self.rule, "  ❯ /background (bg)            Send this session to the background"].joined(separator: "\n")
        #expect(TerminalTyping.probe(before: try real("❯\(Self.nb)/bg ", Self.manualFooter), after: try #require(box(list))) == .other)
        #expect(!TerminalTyping.probeUndone(.other, before: before, after: before))
    }

    // MARK: Review fixes (docs/reviews/tty-code-review.md)

    @Test func neverProbedLooksAreDrafts() throws {
        // F5: a slash command, a shell command or a label is his, never a suggestion; no key goes into it.
        #expect(TerminalTyping.look(try real("❯\(Self.nb)/comp ", Self.autoFooter), knownDraft: nil) == .draft)
        let list = [Self.rule, "❯\(Self.nb)/co ", Self.rule, "  ❯ /compact     Clear history but keep a summary"].joined(separator: "\n")
        #expect(TerminalTyping.look(try #require(box(list)), knownDraft: nil) == .draft)
        #expect(TerminalTyping.look(try real("❯\(Self.nb)[Image #1] what is this ", Self.autoFooter), knownDraft: nil) == .draft)
        // The session is iTerm's current one in front: the owner may be writing; an unclear box is his draft.
        let sug = try real("❯\(Self.nb)run the tests again ", Self.autoFooter)
        #expect(TerminalTyping.look(sug, knownDraft: nil, current: true) == .draft)
        #expect(TerminalTyping.look(sug, knownDraft: nil, current: false) == .probe)
        // A clearly empty box is empty in front too.
        #expect(TerminalTyping.look(try real("❯", Self.autoFooter), knownDraft: nil, current: true) == .empty)
    }

    @Test func eachWaitHasItsOwnClock() {
        // F3: three minutes of a turn, then a question: the question gets its own two minutes.
        typealias F = TerminalTyping.HoldFacts
        var c = TerminalTyping.WaitClock()
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        #expect(c.tick(.busy, at: t0) == 0)
        let busy = c.tick(.busy, at: t0.addingTimeInterval(300))
        #expect(busy == 300 && TerminalTyping.hold(F(busy: true, waited: busy)) == .wait(.busy))
        let asking = c.tick(TerminalTyping.reason(F(asking: true)), at: t0.addingTimeInterval(301))
        #expect(asking == 0 && TerminalTyping.hold(F(asking: true, waited: asking)) == .wait(.asking))
        #expect(c.tick(.asking, at: t0.addingTimeInterval(421)) == 120)
        #expect(c.tick(nil, at: t0.addingTimeInterval(422)) == 0)
        #expect(c.tick(.draft, at: t0.addingTimeInterval(423)) == 0)
        // The reason follows hold's order.
        #expect(TerminalTyping.reason(F(asking: true, busy: true, draft: true)) == .asking)
        #expect(TerminalTyping.reason(F(busy: true, draft: true)) == .busy)
        #expect(TerminalTyping.reason(F(current: true, keyboardQuiet: 1)) == .typing)
        #expect(TerminalTyping.reason(F(current: false, keyboardQuiet: 1)) == nil)
        #expect(TerminalTyping.reason(F(locked: true, asking: true)) == nil)
    }

    @Test func vimFromTheAccountConfig() {
        // F16: the real check, from a `.claude.json` body.
        #expect(TerminalTyping.vimEditor(claudeJSON: Data(#"{"editorMode":"vim","numStartups":3}"#.utf8)))
        #expect(TerminalTyping.vimEditor(claudeJSON: Data(#"{"editorMode":"Vim"}"#.utf8)))
        #expect(!TerminalTyping.vimEditor(claudeJSON: Data(#"{"editorMode":"normal"}"#.utf8)))
        #expect(!TerminalTyping.vimEditor(claudeJSON: Data(#"{}"#.utf8)))
        #expect(!TerminalTyping.vimEditor(claudeJSON: Data("not json".utf8)))
    }

    @Test func commandsThatEndOrMoveTheSession() {
        // F14: classified on the sanitised text; ending and moving the session are not typed.
        #expect(TerminalTyping.commandKind("/exit") == .endsSession)
        #expect(TerminalTyping.commandKind("/quit") == .endsSession)
        #expect(TerminalTyping.commandKind("/logout") == .endsSession)
        #expect(TerminalTyping.commandKind("/bg") == .background)
        #expect(TerminalTyping.commandKind("/background") == .background)
        #expect(TerminalTyping.commandKind("\u{07}/model sonnet") == .modelOrEffort)
        #expect(TerminalTyping.commandKind("\u{1b}/exit") == .endsSession)
        #expect(TerminalTyping.commandKind("how do I /exit vim?") == .plain)
    }

    @Test func takeBackAfterAPaste() throws {
        // F22: after a paste the hint alone is not "empty"; F8: the suggestion drawn back counts as empty.
        let e = TerminalTyping.Expected(text: "Reply with exactly: ALPHA 41")
        let hinted = try real("❯\(Self.nb)his draft Reply with exactly: ALPHA 41 ", Self.manualEmptyFooter)
        #expect(hinted.isEmpty)
        #expect(TerminalTyping.takeBack(hinted, expected: e) == nil)
        let sug = try real("❯\(Self.nb)run the tests again ", Self.autoFooter)
        #expect(TerminalTyping.takeBack(sug, expected: e, before: sug) == 0)
        #expect(TerminalTyping.takeBack(sug, expected: e) == nil)
    }

    @Test func realNamedSessionRule() throws {
        // A session with a name (`--name`, /rename) carries it in the box's top rule (2.1.325).
        let s = ["", "\(String(repeating: "─", count: 62)) ferry-tty-phone ─", "❯\(Self.nb)Reply with exactly: PHONE TTY OK", Self.rule,
                 "  ⏵⏵ auto mode on (shift+tab to cycle)                      ◐ medium · /effort"].joined(separator: "\n")
        let b = try #require(box(s))
        #expect(TerminalTyping.match(b, expected: .init(text: "Reply with exactly: PHONE TTY OK")) == .exact)
    }
}
