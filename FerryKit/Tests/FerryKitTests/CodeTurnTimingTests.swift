import Foundation
import Testing
@testable import FerryKit

/// The busy-fix review's two P1s (`docs/reviews/busy-fix-review.md`, findings 1 and 2), fixed in lane new-session.
/// Finding 1: a turn that starts in a `shell` (or `idle`) session writes its transcript line 30 to 40 ms before the
/// session file turns `busy` (S16), so in that window the file says rest while a turn has begun. Finding 2: the host
/// glue had no tests; the reversed transcript scan with its 2 MB fallback, the session file's id guard and the reason a
/// reply behind another hears now live here as pure functions.
@Suite("Code turns: the turn-start window and the host glue (busy-fix review P1s)")
struct CodeTurnTimingTests {
    let t0 = Date(timeIntervalSince1970: 1_794_820_420)

    // MARK: Finding 1

    @Test("a turn that started after the file last changed, under 2 s ago, is a turn even while the file says shell or idle")
    func turnStartWindow() {
        for word in ["shell", "idle"] {
            // S16: the transcript leads the file by 30 to 40 ms at a turn start.
            #expect(CodeTurn.live(status: "busy", state: nil, file: word, transcript: .running,
                                  fileUpdatedAt: t0, markAt: t0.addingTimeInterval(0.035), now: t0.addingTimeInterval(0.1)) == .turn, "\(word)")
            // The same running mark, older than the file's change: background work between turns, at rest.
            #expect(CodeTurn.live(status: "busy", state: nil, file: word, transcript: .running,
                                  fileUpdatedAt: t0.addingTimeInterval(1), markAt: t0, now: t0.addingTimeInterval(1.5)) == .rest, "\(word)")
            // Newer than the file but 3 s old: the file would have turned busy by now; it did not, so at rest.
            #expect(CodeTurn.live(status: "busy", state: nil, file: word, transcript: .running,
                                  fileUpdatedAt: t0, markAt: t0.addingTimeInterval(0.035), now: t0.addingTimeInterval(3)) == .rest, "\(word)")
            // An ended mark is never a turn.
            #expect(CodeTurn.live(status: "busy", state: nil, file: word, transcript: .ended,
                                  fileUpdatedAt: t0, markAt: t0.addingTimeInterval(0.035), now: t0.addingTimeInterval(0.1)) == .rest, "\(word)")
        }
        // No times known: as before (the file's word decides).
        #expect(CodeTurn.live(status: "busy", state: nil, file: "shell", transcript: .running) == .rest)
    }

    @Test("the rows the review named: list busy with no file and an ended mark, list waiting with file idle")
    func reviewRows() {
        // Older Claude Code with no session file, or a `/clear`ed id: the list's busy with an ended turn is at rest.
        #expect(CodeTurn.live(status: "busy", state: nil, file: nil, transcript: .ended) == .rest)
        #expect(CodeTurn.live(status: "busy", state: nil, file: nil, transcript: .running) == .turn)
        // A dialog from either source is asking.
        #expect(CodeTurn.live(status: "waiting", state: nil, file: "idle", transcript: .ended) == .asking)
        #expect(CodeTurn.live(status: "idle", state: nil, file: "waiting", transcript: nil) == .asking)
    }

    // MARK: Finding 2: the transcript scan

    private func line(_ json: String) -> String { json }
    private let prompt = #"{"type":"user","timestamp":"2026-11-16T09:13:40.475Z","message":{"role":"user","content":"go"}}"#
    private let end = #"{"type":"assistant","timestamp":"2026-11-16T09:13:44.000Z","message":{"stop_reason":"end_turn","content":[{"type":"text","text":"done"}]}}"#
    private let meta = #"{"type":"user","isMeta":true,"message":{"role":"user","content":"<system-reminder>x</system-reminder>"}}"#
    private let title = #"{"type":"ai-title","aiTitle":"x"}"#

    private func scan(_ text: String) -> CodeTurn.Stamped? {
        let data = Data(text.utf8)
        return CodeTurn.newestMark(size: UInt64(data.count)) { from in data.subdata(in: Int(from)..<data.count) }
    }

    @Test("the newest line that says anything decides, read newest first, with its time")
    func newestFirst() {
        let s = scan([prompt, end, meta, title].joined(separator: "\n") + "\n")
        #expect(s?.mark == .ended)
        #expect(s?.at == Date(timeIntervalSince1970: 1_794_820_424))
        let r = scan([end, prompt, meta].joined(separator: "\n"))
        #expect(r?.mark == .running)
        #expect(abs((r?.at?.timeIntervalSince1970 ?? 0) - 1_794_820_420.475) < 0.001)
        #expect(scan([meta, title].joined(separator: "\n")) == nil)
        #expect(scan("") == nil)
    }

    @Test("a mark further back than 128 KB is found by the 2 MB read; the cut first line is never read")
    func fallbackWindow() {
        let filler = String(repeating: title + "\n", count: (200 * 1024) / (title.count + 1))
        let s = scan(prompt + "\n" + filler)
        #expect(s?.mark == .running)
        // A file larger than 2 MB with no mark in its last 2 MB says nothing.
        let big = String(repeating: title + "\n", count: (2_200 * 1024) / (title.count + 1))
        #expect(scan(prompt + "\n" + big) == nil)
    }

    // MARK: Finding 2: the session file

    @Test("the session file counts only for the same session, and gives its status time")
    func sessionFile() {
        let good = Data(#"{"pid":55694,"sessionId":"s1","status":"shell","statusUpdatedAt":1795256313700}"#.utf8)
        let f = CodeTurn.sessionFile(good, sessionID: "s1")
        #expect(f?.status == "shell")
        #expect(f?.updatedAt == Date(timeIntervalSince1970: 1_795_256_313.7))
        // A pid used again, or `/clear` gave a new id.
        #expect(CodeTurn.sessionFile(good, sessionID: "s2") == nil)
        #expect(CodeTurn.sessionFile(Data(repeating: 0x20, count: 70 * 1024), sessionID: "s1") == nil)
        #expect(CodeTurn.sessionFile(Data(#"{"sessionId":"s1","status":"busy"}"#.utf8), sessionID: "s1")?.updatedAt == nil)
    }

    // MARK: Finding 2: the reason a reply behind another hears

    @Test("a reply behind another hears its reason; a phone that cannot read waitingTurn never gets it")
    func behind() {
        #expect(CodeSayOutcome.behind(told: nil, turnWords: true) == .waitingTurn)
        #expect(CodeSayOutcome.behind(told: nil, turnWords: false) == .queued)
        #expect(CodeSayOutcome.behind(told: .waitingTurn, turnWords: false) == .queued)
        #expect(CodeSayOutcome.behind(told: .queued, turnWords: true) == .queued)
        #expect(CodeSayOutcome.behind(told: .waitingDraft, turnWords: false) == .waitingDraft)
        #expect(CodeSayOutcome.behind(told: .waitingTyping, turnWords: true) == .waitingTyping)
    }
}
