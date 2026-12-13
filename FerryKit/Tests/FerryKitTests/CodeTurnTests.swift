import Foundation
import Testing
@testable import FerryKit

/// When a Claude Code session is in a turn (lane busy-fix, spike S16 `docs/spikes/code-s16-busy.md`). The transcript
/// lines are shaped like the ones the spike's throwaway sessions wrote (`spikes/code-busy/out/`, Claude Code 2.1.325)
/// and like the 11:57 turn end in Hatim's session d196019c; no words of his are kept.
@Suite struct CodeTurnTests {
    private func line(_ json: String) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]) ?? [:]
    }

    private func lines(_ jsons: [String]) -> [[String: Any]] { jsons.map(line) }

    // Lines as Claude Code 2.1.325 writes them.
    let prompt = #"{"type":"user","message":{"role":"user","content":"Use the Bash tool once, in the background"}}"#
    let promptWithImage = #"{"type":"user","message":{"role":"user","content":[{"type":"text","text":"What is this?"},{"type":"image","source":{"type":"base64","media_type":"image/png","data":"AAAA"}}]}}"#
    let meta = #"{"type":"user","isMeta":true,"message":{"role":"user","content":"<system-reminder>tools used</system-reminder>"}}"#
    let thinking = #"{"type":"assistant","message":{"model":"claude-haiku-4-5","stop_reason":"tool_use","content":[{"type":"thinking","thinking":""}]}}"#
    let bashCall = #"{"type":"assistant","message":{"model":"claude-haiku-4-5","stop_reason":"tool_use","content":[{"type":"tool_use","id":"toolu_bash","name":"Bash","input":{"command":"sleep 300","run_in_background":true}}]}}"#
    let bashStarted = #"{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_bash","content":"Command running in background with ID: b2l00r3fm.","is_error":false}]},"toolUseResult":{"backgroundTaskId":"b2l00r3fm"}}"#
    let endText = #"{"type":"assistant","message":{"model":"claude-haiku-4-5","stop_reason":"end_turn","content":[{"type":"text","text":"STARTED"}]}}"#
    let stopHooks = #"{"type":"system","subtype":"stop_hook_summary","hookCount":1}"#
    let duration = #"{"type":"system","subtype":"turn_duration","durationMs":2400}"#
    let away = #"{"type":"system","subtype":"away_summary","content":"…"}"#
    let menuCall = #"{"type":"assistant","message":{"model":"claude-opus","stop_reason":"tool_use","content":[{"type":"tool_use","id":"toolu_menu","name":"Bash","input":{"command":"osascript …","description":"List menu bar icons and their positions"}}]}}"#
    let menuRefused = #"{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_menu","content":"The user doesn't want to proceed with this tool use. The tool use was rejected (eg. if it was a file edit, the new_string was NOT written to the file). STOP what you are doing and wait for the user to tell you how to proceed.","is_error":true}]},"toolUseResult":"User rejected tool use"}"#
    let interrupted = #"{"type":"user","message":{"role":"user","content":[{"type":"text","text":"[Request interrupted by user for tool use]"}]}}"#
    let interruptedPlain = #"{"type":"user","message":{"role":"user","content":"[Request interrupted by user]"}}"#
    let dequeue = #"{"type":"queue-operation","operation":"dequeue"}"#
    let enqueue = #"{"type":"queue-operation","operation":"enqueue","content":"<task-notification>…</task-notification>"}"#
    let notice = #"{"type":"user","message":{"role":"user","content":"<task-notification>\n<task-id>bprue7qyr</task-id>\n<status>killed</status>\n</task-notification>"}}"#
    let cron = #"{"type":"system","subtype":"scheduled_task_fire"}"#
    let apiError = #"{"type":"assistant","isApiErrorMessage":true,"message":{"model":"<synthetic>","stop_reason":"stop_sequence","content":[{"type":"text","text":"API Error: Can't reach the API server"}]}}"#
    let noResponse = #"{"type":"assistant","message":{"model":"<synthetic>","stop_reason":"stop_sequence","content":[{"type":"text","text":"No response requested."}]}}"#
    let exitCommand = #"{"type":"user","message":{"role":"user","content":"<command-name>/exit</command-name>\n            <command-message>exit</command-message>\n            <command-args></command-args>"}}"#
    let exitOutput = #"{"type":"user","message":{"role":"user","content":"<local-command-stdout>Goodbye!</local-command-stdout>"}}"#
    let caveat = #"{"type":"user","isMeta":true,"message":{"role":"user","content":"<local-command-caveat>The command below was run directly</local-command-caveat>"}}"#

    // MARK: The transcript's turn mark

    @Test func turnEndsAreEnds() {
        #expect(CodeTurn.mark(line(endText)) == .ended)
        #expect(CodeTurn.mark(line(stopHooks)) == .ended)
        #expect(CodeTurn.mark(line(duration)) == .ended)
        #expect(CodeTurn.mark(line(interrupted)) == .ended)
        #expect(CodeTurn.mark(line(interruptedPlain)) == .ended)
        #expect(CodeTurn.mark(line(apiError)) == .ended)
        #expect(CodeTurn.mark(line(noResponse)) == .ended)
        #expect(CodeTurn.mark(line(exitOutput)) == .ended)
    }

    @Test func turnStartsAndWorkAreRunning() {
        #expect(CodeTurn.mark(line(prompt)) == .running)
        #expect(CodeTurn.mark(line(promptWithImage)) == .running)
        #expect(CodeTurn.mark(line(thinking)) == .running)
        #expect(CodeTurn.mark(line(bashCall)) == .running)
        #expect(CodeTurn.mark(line(bashStarted)) == .running)
        #expect(CodeTurn.mark(line(menuRefused)) == .running)
        // A dequeued message, a scheduled task and a typed slash command start a turn before any prompt line.
        #expect(CodeTurn.mark(line(dequeue)) == .running)
        #expect(CodeTurn.mark(line(cron)) == .running)
        #expect(CodeTurn.mark(line(notice)) == .running)
        #expect(CodeTurn.mark(line(exitCommand)) == .running)
    }

    @Test func otherLinesSayNothing() {
        // A subagent's line kept in the main transcript is not the session's turn.
        #expect(CodeTurn.mark(line(#"{"type":"assistant","isSidechain":true,"message":{"stop_reason":"tool_use","content":[]}}"#)) == nil)
        #expect(CodeTurn.mark(line(meta)) == nil)
        #expect(CodeTurn.mark(line(caveat)) == nil)
        #expect(CodeTurn.mark(line(away)) == nil)
        #expect(CodeTurn.mark(line(enqueue)) == nil)
        #expect(CodeTurn.mark(line(#"{"type":"attachment"}"#)) == nil)
        #expect(CodeTurn.mark(line(#"{"type":"last-prompt","lastPrompt":"x"}"#)) == nil)
        #expect(CodeTurn.mark(line(#"{"type":"system","subtype":"informational"}"#)) == nil)
    }

    /// Phase b: the turn that started a background Bash ended; the transcript ends on the turn's marks.
    @Test func backgroundBashTurnEnded() {
        let t = lines([prompt, thinking, bashCall, bashStarted, endText, stopHooks, duration])
        #expect(CodeTurn.newest(t) == .ended)
        // Meta lines and an away summary after the end change nothing.
        #expect(CodeTurn.newest(t + lines([meta, away, enqueue])) == .ended)
    }

    /// Hatim's 11:57: a tool refused with Esc, his next prompt, Claude's answer, the Stop hooks' summary.
    @Test func hatimsTurnEndAt1157() {
        let t = lines([menuCall, menuRefused, interrupted, prompt, endText, stopHooks])
        #expect(CodeTurn.newest(t) == .ended)
        // While the refused call's turn was open it read as running; the interrupt ends it.
        #expect(CodeTurn.newest(lines([menuCall, menuRefused])) == .running)
        #expect(CodeTurn.newest(lines([menuCall, menuRefused, interrupted])) == .ended)
    }

    /// A new turn shows at once in the transcript: the prompt, a dequeue, a scheduled task.
    @Test func aNewTurnAfterAnEnd() {
        let ended = lines([prompt, endText, stopHooks, duration])
        #expect(CodeTurn.newest(ended + lines([prompt])) == .running)
        #expect(CodeTurn.newest(ended + lines([dequeue, meta])) == .running)
        #expect(CodeTurn.newest(ended + lines([cron])) == .running)
        #expect(CodeTurn.newest(ended + lines([enqueue])) == .ended)
        // A local command runs and ends without a turn.
        #expect(CodeTurn.newest(ended + lines([caveat, exitCommand, exitOutput])) == .ended)
    }

    @Test func emptyOrSilentTranscriptIsUnknown() {
        #expect(CodeTurn.newest([[String: Any]]()) == nil)
        #expect(CodeTurn.newest(lines([meta, away])) == nil)
    }

    // MARK: The live state (gate 0, the list, the header, the watchdog)

    /// The bug: a session between turns with a background shell read as working, so a reply waited "for a question".
    @Test func backgroundShellBetweenTurnsIsAtRest() {
        #expect(CodeTurn.live(status: "busy", state: nil, file: "shell", transcript: .ended) == .rest)
        // The list alone says busy; the session file's `shell` is Claude Code's own word for it.
        #expect(CodeTurn.live(status: "busy", state: nil, file: "shell", transcript: nil) == .rest)
    }

    /// Phase c2: a background subagent keeps the file at busy after Stop; the transcript says the turn ended.
    @Test func backgroundAgentBetweenTurnsIsAtRest() {
        #expect(CodeTurn.live(status: "busy", state: nil, file: "busy", transcript: .ended) == .rest)
    }

    @Test func aRealTurnStillHolds() {
        #expect(CodeTurn.live(status: "busy", state: nil, file: "busy", transcript: .running) == .turn)
        // Nothing but the list: as careful as before.
        #expect(CodeTurn.live(status: "busy", state: nil, file: nil, transcript: nil) == .turn)
        #expect(CodeTurn.live(status: "busy", state: nil, file: "busy", transcript: nil) == .turn)
        // The list read before the turn began, the file after: the file is the fresher read.
        #expect(CodeTurn.live(status: "idle", state: nil, file: "busy", transcript: .running) == .turn)
        // A status Claude Code may add later counts as working unless the turn has ended.
        #expect(CodeTurn.live(status: "busy", state: nil, file: "compacting", transcript: .running) == .turn)
    }

    /// Asking always holds the reply, whatever else runs (phase w: a question over a background shell).
    @Test func askingWins() {
        #expect(CodeTurn.live(status: "waiting", state: nil, file: "waiting", transcript: .running) == .asking)
        #expect(CodeTurn.live(status: "waiting", state: nil, file: "shell", transcript: .ended) == .asking)
        #expect(CodeTurn.live(status: "busy", state: nil, file: "waiting", transcript: .ended) == .asking)
        #expect(CodeTurn.live(status: nil, state: "blocked", file: nil, transcript: nil) == .asking)
    }

    @Test func idleIsRest() {
        #expect(CodeTurn.live(status: "idle", state: nil, file: "idle", transcript: .ended) == .rest)
        #expect(CodeTurn.live(status: "idle", state: nil, file: nil, transcript: .running) == .rest)
        // The file turned idle after the list read (an interrupt): rest.
        #expect(CodeTurn.live(status: "busy", state: nil, file: "idle", transcript: .running) == .rest)
    }

    /// Background rows (kind background) carry `state` and sometimes no `status`.
    @Test func backgroundRows() {
        #expect(CodeTurn.live(status: nil, state: "working", file: nil, transcript: nil) == .turn)
        #expect(CodeTurn.live(status: nil, state: "working", file: nil, transcript: .ended) == .rest)
        #expect(CodeTurn.live(status: nil, state: "idle", file: nil, transcript: nil) == .rest)
        #expect(CodeTurn.live(status: nil, state: "done", file: nil, transcript: nil) == .rest)
        // After an interrupt a background row reads `state: working, status: idle` (C2): status wins.
        #expect(CodeTurn.live(status: "idle", state: "working", file: nil, transcript: nil) == .rest)
    }

    // MARK: The step the working line names (the stale spinning row)

    /// Hatim's 11:57: the refused tool must not stay the current step.
    @Test func refusedOrInterruptedStepIsNoLongerTheStep() {
        var s = CodeTurn.Scan()
        s.feed(line(menuCall))
        #expect(s.stepID == "toolu_menu")
        s.feed(line(menuRefused))
        #expect(s.stepID == nil)
        var i = CodeTurn.Scan()
        for l in lines([menuCall, interrupted]) { i.feed(l) }
        #expect(i.stepID == nil)
    }

    @Test func aNewTurnStartsWithNoStep() {
        var s = CodeTurn.Scan()
        for l in lines([bashCall, bashStarted, endText, stopHooks]) { s.feed(l) }
        #expect(s.stepID == "toolu_bash")
        s.feed(line(prompt))
        #expect(s.stepID == nil)
        #expect(s.mark == .running)
    }

    @Test func aFinishedOrFailedStepStaysTheLatest() {
        let failed = #"{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_bash","content":"Exit code 1","is_error":true}]}}"#
        var s = CodeTurn.Scan()
        for l in lines([bashCall, bashStarted]) { s.feed(l) }
        #expect(s.stepID == "toolu_bash")
        s.feed(line(failed))
        #expect(s.stepID == "toolu_bash")
    }

    // MARK: The words a waiting reply gets (CODE-TTY-10)

    @Test func busyIsNotAQuestion() {
        #expect(CodeSayOutcome.waiting(.busy, turnWords: true) == .waitingTurn)
        #expect(CodeSayOutcome.waiting(.asking, turnWords: true) == .queued)
        #expect(CodeSayOutcome.waiting(.draft, turnWords: true) == .waitingDraft)
        #expect(CodeSayOutcome.waiting(.typing, turnWords: true) == .waitingTyping)
        // A phone that cannot read `.waitingTurn` hears what it always heard.
        #expect(CodeSayOutcome.waiting(.busy, turnWords: false) == .queued)
    }

    @Test func turnWaitOnTheWire() throws {
        let ref = CodeSessionRef(account: "~/.claude", sessionID: "d196019c")
        // An older phone's reply carries no flag.
        let old = Data(#"{"session":{"account":"~/.claude","sessionID":"d196019c"},"text":"hi"}"#.utf8)
        #expect(try JSONDecoder().decode(CodeSay.self, from: old).turnWait == nil)
        let new = CodeSay(session: ref, text: "hi", turnWait: true)
        #expect(try JSONDecoder().decode(CodeSay.self, from: JSONEncoder().encode(new)).turnWait == true)
        let said = try JSONEncoder().encode(CodeSayOutcome.waitingTurn)
        #expect(try JSONDecoder().decode(CodeSayOutcome.self, from: said) == .waitingTurn)
    }
}
