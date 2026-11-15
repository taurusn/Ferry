import Foundation
import Testing
@testable import FerryKit

/// Broadcast Input (review F7, lead decision 2026-11-15 06:23): Ferry's text showing up in another session of the
/// target's window. The shell screens are iTerm's own text of a test window's shell pane (Hatim's zsh prompt with its
/// right-hand clock, `spikes/code-term/out/bcast/pane-b.txt`); the Claude Code screens are the suite's recorded ones.
extension TerminalTypingTests {
    /// A shell pane at rest: the prompt, padding, and the right-hand clock (iTerm joins a full-width line onto the next).
    static let shell = "Last login: Sun Nov 15 06:09:26 on ttys002 \n~ ❯                         06:09:26 ص"
    static func shellWith(_ typed: String) -> String {
        "Last login: Sun Nov 15 06:09:26 on ttys002 \n~ ❯ \(typed)" + String(repeating: " ", count: max(1, 25 - typed.count)) + "06:09:26 ص"
    }

    /// Another Claude Code session that is answering: the answer grows and the spinner ticks between two readings.
    static let streamingBefore = screen(["❯  "], footer: ["  ⏵⏵ auto mode on (shift+tab to cycle) · esc to interrupt"], above: [
        "⏺ Here is the plan for the logbook export:",
        "  1. Read every entry from the database",
        "  2. Write them out as CSV",
        "  3. Check the export against the tide table, then say",
        "",
        "✻ Cogitating… (9s · ↓ 312 tokens)",
    ])
    static let streamingAfter = screen(["❯  "], footer: ["  ⏵⏵ auto mode on (shift+tab to cycle) · esc to interrupt"], above: [
        "⏺ Here is the plan for the logbook export:",
        "  1. Read every entry from the database",
        "  2. Write them out as CSV",
        "  3. Check the export against the tide table, then say yes",
        "",
        "✻ Cogitating… (10s · ↓ 388 tokens)",
    ])

    static let longReply = "Please write the complete migration guide for the logbook database with rollback steps"

    // MARK: The plan per write

    @Test func broadcastPlanByWindow() {
        // One session in the window: nothing to watch, whatever was seen.
        #expect(TerminalTyping.broadcastPlan(paste: true, sessions: 1, seenRecently: false) == .none)
        #expect(TerminalTyping.broadcastPlan(paste: true, sessions: 1, seenRecently: true) == .none)
        #expect(TerminalTyping.broadcastPlan(paste: false, sessions: 1, seenRecently: true) == .none)
        // More sessions: pastes are watched; Esc and Shift+Tab go unwatched.
        #expect(TerminalTyping.broadcastPlan(paste: true, sessions: 2, seenRecently: false) == .watch)
        #expect(TerminalTyping.broadcastPlan(paste: false, sessions: 3, seenRecently: false) == .none)
        // Broadcast seen there in the last 10 minutes: every write refused, keys included.
        #expect(TerminalTyping.broadcastPlan(paste: true, sessions: 2, seenRecently: true) == .refuse)
        #expect(TerminalTyping.broadcastPlan(paste: false, sessions: 2, seenRecently: true) == .refuse)
    }

    @Test func broadcastMemoryLastsTenMinutesPerWindow() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var m = TerminalTyping.BroadcastMemory()
        #expect(!m.recent(window: 7, at: t0))
        m.note(window: 7, at: t0)
        #expect(m.recent(window: 7, at: t0))
        #expect(m.recent(window: 7, at: t0.addingTimeInterval(599)))
        #expect(!m.recent(window: 7, at: t0.addingTimeInterval(600)))
        #expect(!m.recent(window: 8, at: t0.addingTimeInterval(1)))
        // Seen again: ten minutes from then.
        m.note(window: 7, at: t0.addingTimeInterval(500))
        #expect(m.recent(window: 7, at: t0.addingTimeInterval(1_000)))
        #expect(!m.recent(window: 7, at: t0.addingTimeInterval(1_100)))
        // A clock that went back counts as recent.
        #expect(m.recent(window: 7, at: t0))
    }

    // MARK: Ferry's text in another session

    @Test func echoInAShellPane() {
        // A short reply, a command and the probe key: inserted after the prompt, the clock kept.
        #expect(TerminalTyping.echoed("yes", before: Self.shell, after: Self.shellWith("yes")))
        #expect(TerminalTyping.echoed("/bg", before: Self.shell, after: Self.shellWith("/bg")))
        #expect(TerminalTyping.echoed("x", before: Self.shell, after: Self.shellWith("x")))
        // A long reply pushes the right-hand clock away: what followed the prompt replaced.
        let long = "Last login: Sun Nov 15 06:09:26 on ttys002 \n~ ❯ \(Self.longReply)"
        #expect(TerminalTyping.echoed(Self.longReply, before: Self.shell, after: long))
        // Several lines, wrapped by the shell.
        let lines = "Last login: Sun Nov 15 06:09:26 on ttys002 \n~ ❯ first line of the reply\nsecond line of the reply"
        #expect(TerminalTyping.echoed("first line of the reply\nsecond line of the reply", before: Self.shell, after: lines))
        // A photo's path.
        let path = "/var/folders/xy/T/ferry-photo-1.jpg"
        #expect(TerminalTyping.echoed(path, before: Self.shell, after: Self.shellWith(path)))
    }

    @Test func echoInAClaudePane() {
        // A blank box takes the words; a grey suggestion is replaced by them, the probe key too.
        #expect(TerminalTyping.echoed("yes", before: Self.bare, after: Self.screen(["❯ yes "])))
        #expect(TerminalTyping.echoed("/bg", before: Self.empty, after: Self.screen(["❯ /bg "])))
        #expect(TerminalTyping.echoed("x", before: Self.empty, after: Self.screen(["❯ x "])))
        // His draft there: the words land after it.
        #expect(TerminalTyping.echoed("yes", before: Self.draft, after: Self.screen(["❯ half typed draft hereyes "])))
        // A long reply wrapped in a narrow box.
        let wrapped = Self.screen(["❯ Please write the complete migration guide for the logbook", "  database with rollback steps "])
        #expect(TerminalTyping.echoed(Self.longReply, before: Self.bare, after: wrapped))
        // A long paste shown as a label, a photo's path as a picture.
        #expect(TerminalTyping.echoed(Self.longReply, before: Self.bare, after: Self.screen(["❯ [Pasted text #1 +12 lines] "])))
        #expect(TerminalTyping.echoed("/var/folders/xy/T/ferry-photo-1.jpg", before: Self.bare, after: Self.screen(["❯ [Image #1] "])))
    }

    @Test func noEchoWithoutFerrysText() {
        // Nothing changed.
        for t in ["x", "yes", "/bg", Self.longReply] {
            #expect(!TerminalTyping.echoed(t, before: Self.shell, after: Self.shell))
            #expect(!TerminalTyping.echoed(t, before: Self.empty, after: Self.empty))
        }
        // Another session answering: new lines, the spinner ticking, even a line gaining the word "yes".
        for t in ["x", "yes", "1", "10", "/bg", Self.longReply] {
            #expect(!TerminalTyping.echoed(t, before: Self.streamingBefore, after: Self.streamingAfter))
        }
        // The owner typing something else in a shell.
        #expect(!TerminalTyping.echoed("yes", before: Self.shell, after: Self.shellWith("ls -la")))
        // Ferry's words already on that screen, only moved up by a new line: not new.
        let shown = Self.screen(["❯  "], above: ["❯ \(Self.longReply)", "", "⏺ Done."])
        let moved = Self.screen(["❯  "], above: ["", "❯ \(Self.longReply)", "", "⏺ Done.", "⏺ Anything else?"])
        #expect(!TerminalTyping.echoed(Self.longReply, before: shown, after: moved))
        // A line that held Ferry's words before and is drawn again changed: as many of them as before.
        let asked = Self.screen(["❯  "], above: ["⏺ You asked: \(Self.longReply)"])
        let said = Self.screen(["❯  "], above: ["⏺ You said: \(Self.longReply)"])
        #expect(!TerminalTyping.echoed(Self.longReply, before: asked, after: said))
        // A label already on the screen, drawn on a new line, is not a new one.
        let labelled = Self.screen(["❯  "], above: ["⏺ Read [Image #1] [Pasted text #2 +12 lines]"])
        let labelledLater = Self.screen(["❯  "], above: ["⏺ Read [Image #1] [Pasted text #2 +12 lines] and the notes"])
        #expect(!TerminalTyping.echoed("/var/folders/xy/T/ferry-photo-1.jpg", before: labelled, after: labelledLater))
        #expect(!TerminalTyping.echoed(Self.longReply, before: labelled, after: labelledLater))
        // A blank line scrolled away while a printing session drew a line that is just "x".
        #expect(!TerminalTyping.echoed("x", before: "build\n\nstep 1", after: "step 1\nx"))
    }

    @Test func echoesNamesTheSessions() {
        let before = ["A": Self.shell, "B": Self.streamingBefore, "C": Self.bare]
        let after = ["A": Self.shellWith("yes"), "B": Self.streamingAfter, "D": Self.screen(["❯ yes "])]
        // A took it, B is answering, C closed meanwhile, D opened meanwhile: only A.
        #expect(TerminalTyping.echoes(["yes"], before: before, after: after) == ["A"])
        // Any of the material counts (a photo's path, then the words).
        #expect(TerminalTyping.echoes(["/var/folders/xy/T/ferry-photo-1.jpg", " yes"], before: before, after: after) == ["A"])
        #expect(TerminalTyping.echoes(["no"], before: before, after: after).isEmpty)
        // A session that opened after the first reading, already showing the words (a tab opened at the Mac): not judged.
        #expect(TerminalTyping.echoes([Self.longReply], before: ["A": Self.shell], after: ["A": Self.shell, "D": Self.screen(["❯ \(Self.longReply)"])]).isEmpty)
    }

    /// The shell pane and the shell tab exactly as iTerm gave them in the live run with Broadcast Input off
    /// (`spikes/code-term/out/bcast-live/screens/`, 2026-11-15 06:49 to 06:51): unchanged around a reply, so no echo;
    /// the same screens with the reply drawn on their prompt line, as broadcast would draw it: an echo.
    @Test func realShellPanesFromTheLiveRun() {
        let pane = "Last login: Sun Nov 15 06:49:45 on ttys002 \n~ ❯                         06:49:45 ص"
        let tab = "Last login: Sun Nov 15 06:49:45 on ttys003 \n~ ❯" + String(repeating: " ", count: 66) + "06:50:40 ص"
        for (screen, width) in [(pane, 25), (tab, 66)] {
            #expect(!TerminalTyping.echoed("Reply with exactly: BCAST PANES ONE", before: screen, after: screen))
            #expect(!TerminalTyping.echoed("hi", before: screen, after: screen))
            let head = screen.components(separatedBy: "\n")[0]
            let stamp = String(screen.suffix(10))
            let short = head + "\n~ ❯ hi" + String(repeating: " ", count: width - 3) + stamp
            #expect(TerminalTyping.echoed("hi", before: screen, after: short))
            #expect(TerminalTyping.echoed("Reply with exactly: BCAST PANES ONE", before: screen, after: head + "\n~ ❯ Reply with exactly: BCAST PANES ONE"))
        }
    }

    // MARK: Taking it back

    @Test func restoredAfterTheBackspaces() {
        // The shell back as it was.
        #expect(TerminalTyping.restored(["yes"], before: Self.shell, now: Self.shell))
        // Still there.
        #expect(!TerminalTyping.restored(["yes"], before: Self.shell, now: Self.shellWith("yes")))
        // A Claude box that showed a grey suggestion and is blank now (the suggestion may not come back).
        #expect(TerminalTyping.restored(["yes"], before: Self.empty, now: Self.bare))
        // His draft lost letters to the Backspaces (a long paste shown as one label needs one Backspace there).
        #expect(!TerminalTyping.restored([Self.longReply], before: Self.draft, now: Self.screen(["❯ half typed "])))
    }

    @Test func probeKeyBroadcast() {
        // The x showed in the shell and went again with the Backspace.
        #expect(TerminalTyping.probeBroadcast(before: Self.shell, afterKey: Self.shellWith("x"), afterBackspace: Self.shell))
        // It showed and stayed: not the probe's doing undone, not counted.
        #expect(!TerminalTyping.probeBroadcast(before: Self.shell, afterKey: Self.shellWith("x"), afterBackspace: Self.shellWith("x")))
        // Nothing showed.
        #expect(!TerminalTyping.probeBroadcast(before: Self.shell, afterKey: Self.shell, afterBackspace: Self.shell))
        #expect(!TerminalTyping.probeBroadcast(before: Self.streamingBefore, afterKey: Self.streamingAfter, afterBackspace: Self.streamingAfter))
    }
}
