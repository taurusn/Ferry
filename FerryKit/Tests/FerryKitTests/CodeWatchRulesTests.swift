import Foundation
import Testing
@testable import FerryKit

/// The sticky false "Stopped unexpectedly" (Hatim's live use, 2026-11-21): Ferry Host's watchdog said it at its first
/// look after a restart, before Claude Code's lists were read, and never took it back (lane log 15:17, proven on a lane
/// host). A session is stopped only after two good reads of its account's list in a row without it (or with its
/// process gone); being seen alive takes the notice back.
@Suite("Watchdog: when a watched session has stopped")
struct CodeWatchRulesTests {
    @Test("no read yet (a restart), and one missing read, never say stopped")
    func needsTwoGoodReads() {
        #expect(!CodeWatchRules.stopped(missed: nil))
        #expect(!CodeWatchRules.stopped(missed: 0))
        let one = CodeWatchRules.missed(after: nil, seen: false, pidGone: false)
        #expect(one == 1)
        #expect(!CodeWatchRules.stopped(missed: one))
        let two = CodeWatchRules.missed(after: one, seen: false, pidGone: false)
        #expect(two == 2)
        #expect(CodeWatchRules.stopped(missed: two))
    }

    @Test("seen in a good read starts the count again; seen with its process gone counts as a miss")
    func seenResets() {
        #expect(CodeWatchRules.missed(after: 1, seen: true, pidGone: false) == 0)
        #expect(CodeWatchRules.missed(after: 1, seen: true, pidGone: true) == 2)
        #expect(CodeWatchRules.missed(after: nil, seen: true, pidGone: false) == 0)
    }

    @Test("seen alive takes back Stopped unexpectedly, and lets it be said again; other notices stay")
    func clears() {
        let a = CodeWatchRules.seenAlive(notice: "Stopped unexpectedly", said: ["Stopped unexpectedly", "Working memory past 80%"])
        #expect(a.notice == nil)
        #expect(a.said == ["Working memory past 80%"])
        let b = CodeWatchRules.seenAlive(notice: "Working memory past 80%", said: ["Working memory past 80%"])
        #expect(b.notice == "Working memory past 80%")
        #expect(b.said == ["Working memory past 80%"])
        let c = CodeWatchRules.seenAlive(notice: "Quiet for 10 min", said: ["Quiet for 10 min", "Stopped unexpectedly"])
        #expect(c.notice == "Quiet for 10 min")
        #expect(c.said == ["Quiet for 10 min"])
    }
}
