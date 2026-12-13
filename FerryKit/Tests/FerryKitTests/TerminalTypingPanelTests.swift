import Foundation
import Testing
@testable import FerryKit

/// Bug from Hatim's live use (2026-11-21 14:37, lane new-session): Claude Code 2.1.330 draws the agents panel (the
/// session's teammates) under the prompt box, so the box is no longer at the bottom and Ferry said "Ferry can't see
/// Claude's prompt in that iTerm window" for every session that has teammates, his master sessions included.
/// Fixtures in `Resources/s17`: `panel-rest.txt` and `panel-turn.txt` are a throwaway Haiku session with one named
/// background teammate, captured in a pseudo-terminal and drawn by FerryKit's own emulator (`spikes/code-new/pty_live.py`,
/// `render/`); `panel-five.txt` is a busy panel with sample names and shortened descriptions.
@Suite("Reading Claude Code's prompt box with the agents panel under it (2.1.330)")
struct TerminalTypingPanelTests {
    private func fixture(_ name: String) throws -> String {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "s17"))
        return try String(contentsOf: url, encoding: .utf8)
    }

    private func box(_ s: String) -> TerminalTyping.PromptBox? {
        if case .prompt(let b) = TerminalTyping.read(s) { return b }
        return nil
    }

    private func blocked(_ s: String) -> TerminalTyping.Obstacle? {
        if case .blocked(let o) = TerminalTyping.read(s) { return o }
        return nil
    }

    let rule = String(repeating: "─", count: 100)

    @Test("at rest, one teammate: the empty box is read, the footer stops before the panel")
    func rest() throws {
        let b = try #require(box(try fixture("panel-rest")))
        #expect(b.isBlank)
        #expect(b.isEmpty)
        #expect(b.footer == ["  ⏵⏵ bypass permissions on · 1 shell · ↓ to manage"])
        #expect(b.selectedCommand == nil)
    }

    @Test("in a turn, mid-draw: the box is read; the turn itself is the list's and the transcript's to say")
    func turn() throws {
        let b = try #require(box(try fixture("panel-turn")))
        #expect(b.isEmpty)
        #expect(b.footer.count == 1)
        #expect(b.footer[0].contains("esc to interrupt"))
    }

    @Test("Five teammates under a busy footer")
    func five() throws {
        let b = try #require(box(try fixture("panel-five")))
        #expect(b.isBlank)
        #expect(b.footer == ["  ⏵⏵ bypass permissions on · 3 background tasks · esc to interrupt · ↓ to manage"])
    }

    private func screen(box inside: [String], footer: [String], panel: [String]) -> String {
        (["⏺ done", "", rule] + inside + [rule] + footer + panel).joined(separator: "\n")
    }

    let panel = ["", "  ⏺ main", "  ◯ sleeper  Start sleeper teammate     idle"]

    @Test("a draft in the box is still a draft with the panel under it: gate 3 sees it")
    func draft() throws {
        let b = try #require(box(screen(box: ["❯ fix the tests", "  and the docs"], footer: ["  ⏵⏵ bypass permissions on · ↓ to manage"], panel: panel)))
        #expect(b.lines == ["fix the tests", "and the docs"])
        #expect(!b.isEmpty)
    }

    @Test("at rest with the panel: Claude Code's grey suggestion and a typed draft are both text in the box (2.1.330)")
    func suggestionAndDraft() throws {
        // Captured 15:27 in the throwaway session's own terminal: the suggestion "wait for done" shows with "↓ to manage"
        // in the footer; typing "draft words" takes that hint away. Neither footer has an empty-input hint, so both are
        // text Ferry does not type over: gate 3's probe tells a suggestion from a draft.
        let s = try #require(box(try fixture("panel-suggestion")))
        #expect(s.lines == ["wait for done"])
        #expect(!s.isEmpty)
        let d = try #require(box(try fixture("panel-draft")))
        #expect(d.lines == ["draft words"])
        #expect(!d.isEmpty)
        #expect(d.footer == ["  ⏵⏵ bypass permissions on · 1 shell"])
    }

    @Test("the panel never vouches for a box: no Claude Code footer words, rows that are not teammates, or too many rows")
    func failClosed() {
        // A table in Claude's answer above a shell prompt: no Claude Code footer.
        #expect(blocked(screen(box: ["❯ "], footer: ["  some text"], panel: panel)) == .unknown)
        // A shell prompt under what looks like a panel.
        #expect(blocked(screen(box: ["❯ "], footer: ["  ⏵⏵ bypass permissions on · ↓ to manage"],
                               panel: ["", "  ⏺ main", "hatim@MacBook plain % "])) == .unknown)
        // More rows than any panel Ferry knows.
        #expect(blocked(screen(box: ["❯ "], footer: ["  ⏵⏵ bypass permissions on · ↓ to manage"],
                               panel: [""] + (0..<30).map { "  ◯ t\($0)  idle" })) == .unknown)
        // A permission dialog in place of the box is still a menu, panel or not.
        #expect(blocked(screen(box: ["❯ 1. Yes", "  2. No"], footer: ["  ⏵⏵ bypass permissions on · ↓ to manage"], panel: panel)) == .menu)
    }

    @Test("focus in the footer's task pill or on a teammate row: keys would not reach the box, so it is a menu")
    func panelFocus() throws {
        // ↓ once: the footer's pill takes the focus ("enter to view tasks"); ↓ again: "↑/↓ to select" with "❯ ⏺ main";
        // ↓ again: "enter to view · x to stop" with "❯ ◯ sleeper" (captured in the throwaway session's own terminal).
        for name in ["panel-pill", "panel-select", "panel-row"] {
            #expect(blocked(try fixture(name)) == .menu, "\(name)")
        }
    }

    @Test("the panel's rows never reach the footer: the mode and the empty-input hint are read from the footer alone")
    func footerOnly() throws {
        let b = try #require(box(screen(box: ["❯ "], footer: ["  ⏸ manual mode on (shift+tab to cycle) · ↓ to manage"], panel: panel)))
        #expect(b.mode == TerminalTyping.mode(footer: "  ⏸ manual mode on (shift+tab to cycle) · ↓ to manage"))
        #expect(!b.footer.contains { $0.contains("sleeper") })
    }
}
