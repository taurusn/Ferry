# Ferry Code C1 to C4: code review (lane rest, 2026-11-10)

A fresh reader's review of the Ferry Code code as committed in `456cc34` (local): the helper (`FerryHook/main.c`), Ferry Host `FerryHost/Code/*` and the Code paths of `FerryHost/Session/ControlSession.swift`, FerryKit `Wire/Code*.swift` and `Terminal/`, and the phone's `Ferry/Modes/Code/`. Claude alone (the 06:01 rule); no Codex round.

Looked at: correctness, races, the policy (Answer, Steer, Terminal, the locked Mac), fail-open, privacy in logs, and leaks (ptys, helpers, file handles, timers). Line numbers are after the fixes.

## Summary

| ID | Pri | Where | What | State |
|---|---|---|---|---|
| R1 | P1 | `FerryHost/Code/Transcript.swift:122` | A repeated identical ask was withdrawn at once as "Answered on the Mac" | **Fixed, proven** |
| R2 | P1 | `FerryHost/Code/CodeRunner.swift:256`, `HostCore.swift:371` | A reply queued behind Claude's question was typed after Steer was turned off or the Mac locked | **Fixed, proven** |
| R6 | P2 | `FerryHost/Code/Transcript.swift:164` | A No at the terminal took about 2.2 s to withdraw (section 4 target 1.5 s) | **Fixed, proven** |
| R3 | P2 | `FerryHost/Code/CodeRunner.swift:12` | The reply terminal could write into a reused descriptor; attach never saw SIGHUP | **Fixed** (by inspection; exit cases rerun) |
| R4 | P2 | `CodeService.swift:294`, `HostCore.swift:384`, `CodeRunner.swift:626`, `CodeModel.swift:270`, History | Deny notes, Other answers, plan notes, prompts and commands written to logs and History | **Fixed** |
| R5 | P3 | `FerryHost/Code/CodeConversation.swift:543` | A session id from the phone named a file path unchecked | **Fixed** |
| R7 | P3 | `ControlSession.swift:717` | While the Mac is locked (switch off) the phone keeps the last list and cards on screen | Open |
| R8 | P3 | `CodeService.swift:189` | Asks stay held up to 10 minutes after the last phone loses its grant; `.revoked` is never sent | Open |
| R9 | P3 | `ControlSession.swift:620` | A snapshot cut to fit cuts a plan to 20,000 characters without telling the phone | Open |
| R10 | P3 | `ClaudeEnvironment.swift:160` | A `claude agents` that leaves a child holding stdout leaks one reader thread per read | Open |
| R11 | P3 | `HookServer.swift:24` | `helperGone` is unused and would read true at once on macOS (peer shut down its write side) | Open (dead code) |
| R12 | P3 | `CodeAsks.swift:206` | A plan approval's mode is not checked against the modes offered | Open (Steer covers mode switches) |
| R13 | P3 | `Ferry/Modes/Code/CodeTerminal.swift:146` | Output over 4 MB while a terminal opens is dropped, an `ended` with it | Open |

No P0. Every P0 and P1 is fixed and proven with a check that fails without the fix.

## P1

### R1. A repeated identical ask was withdrawn at once
`TranscriptWatch` (the held ask's witness, CODE-ASK-2) starts reading 256 KB before the end of the transcript and took the *last* matching `tool_use` (same tool, same input digest) as the held call. When the same command had been asked and answered earlier in that window (asked, denied with "not yet", asked again; or a cleanup `rm` run twice), the first poll found the old call and its old result and withdrew the new ask as "Answered on the Mac" within 250 ms. The hook then got no decision, so the phone lost the card while the terminal or background session still waited.
- **Fix.** The watch notes where each line ends; a matching call whose result line ends before the watch started was answered before this hold, and it and any later copy of its result are ignored. Only a call still without a result counts.
- **Proof.** `spikes/code-rest/watch/run.sh` builds `Transcript.swift` with a stub and runs five cases: before the fix "repeat" and "late" FAIL (the old denial came back at once), after it ALL PASS. On a real HUMAIN Haiku session, `spikes/code-c1/c1.py humain repeat` (new case): the first ask denied with "now run exactly the same command again", the second identical ask still held after 3 s, allowed by Ferry, marker written, transcript reject then accept, both `source: hook`.

### R2. A queued reply was typed after Steer was revoked or the Mac locked
A reply sent while Claude is asking waits in Ferry Host up to 10 minutes (CODE-SAY-1). The policy was checked once, when the command arrived. Turning Steer (or Claude Code) off for that phone, or locking the Mac, did not stop it: once the question was answered the phone's words were typed into the session. CODE-SET-5 says revoking stops anything using it within 1 s; CODE-SET-6 says Steer needs the Mac unlocked.
- **Fix.** `CodeRunner.say` takes an `allowed` check, read from the trust store and the lock state (`HostCore.codeSteerRefusal`) every second while queued, before the paste and before Enter; a paste already on the line is cleared. The phone gets "Not sent: Steer was turned off for this phone at the Mac…" or "…The Mac locked…" as Ferry's own line (both translated on the phone).
- **Proof.** `spikes/code-c2/c2.py revoke` (new case, real HUMAIN Haiku session in Manual): two replies wait behind one held ask, the phone's (`code-say-as`, a new Debug hook that runs the phone's check) and a control with no check (`code-say`, the path every reply took before the fix). Steer turned off: the phone's reply was let go 0.63 s later; after the answer the control reply was delivered and Claude answered KIWI; MANGO never reached the transcript.

## P2

### R6. A No at the terminal withdrew in about 2.2 s
The C1 race fix (13:11) made the watch wait 1.5 s for the decided copy of a tool result. A No at the terminal writes only the bare copy, so every such withdraw took about 2 s; C1's 0.50 s was measured at 12:56, before that fix. **Fix:** while Ferry still holds the ask, nobody but the Mac can have answered it, so the first copy counts at once; after a phone's answer the decided copy is still needed to tell whose answer won. **Proof:** `c1.py humain withdraw-no` 2.222 s before, 0.472 s after (withdraw-yes 0.290 s); the watch check's "bare" case; `race.py`: 31 of 31 races with 0 double answers and Ferry's account matching the transcript before the home line dropped (the API stalled from trial 31).

### R3. The reply terminal and reused descriptors
`AttachTerminal` (replies and interrupts) closed its pty when attach exited by itself, while `write` could still run: a key or a paste could land in whatever descriptor the system handed out next (a phone's link, a held hook). It also forked on a dispatch worker without unblocking signals, so attach never saw SIGHUP and every detach ended by SIGKILL after 2.5 s (the C3 finding, left then). **Fix:** spawned through `PhoneTerminal.spawn` (signals reset), the descriptor closed once, under the write lock, after the reader stopped; writes give up after 2 s of a full queue. No reproducer for the reuse; `c2.py` b, c, d, revoke pass on the new spawn and no `claude attach` is left after them.

### R4. Private words in logs and History
The host log took the decision as Swift printed it (a deny note, every Other answer, a plan note), the pill's phrase with the first 40 characters of the command, and `claude --bg`'s arguments with the first 40 characters of the prompt; the phone's connection journal took the decision too; History's decision words carried the command although its own comment says inputs are kept as digests. Host logs are copied into spike evidence folders. **Fix:** `CodeDecision.logWord` (kind only, tested in `WireCodeTests`), the pill's verb only in the log, prompt and name shown as `<prompt>` and `<name>`, History keeps the verb ("allowed", "denied") beside its tool and digest. The pill on screen keeps the command.

## P3

- **R5.** `Transcripts.find` built `<sessionID>.jsonl` from the phone's id: `../` could name another `.jsonl` file, and a resumed id starting with `-` would read as a flag. Ids are now letters, digits, `-` and `_` only.
- **R7.** `ControlSession.locked()` closes the terminal and stops entries, but the phone without "Also while the Mac is locked" keeps its last list, chip and cards under the lock notice; answers are refused at the Mac. Nothing new is shown; a stale picture is.
- **R8.** Holding starts only when some phone has the grant, but a hold is not released when the last grant goes; the terminal's own dialog still works, so nothing is blocked, and the menu counts it for up to 10 minutes.
- **R9.** When a snapshot is over the event limit, `sendCodeNow` cuts inputs (marked truncated) and plans (not marked). An Approve on such a plan approves text the phone did not show whole. Only with a very large snapshot.
- **R10.** `CodeProcess.run` reads stdout to EOF on a global queue; if a daemon started by `claude agents` inherits stdout, the read never ends and the thread stays after the 10 s timeout.
- **R11.** `HookCall.helperGone` is unused; on macOS a peer's `shutdown(SHUT_WR)` sets POLLHUP, so it would read true at once if used.
- **R12.** `approvePlan(mode)` is applied as sent; it needs Steer, which already allows mode switches, but checking it against `planModes` would keep a phone to Claude Code's offer.
- **R13.** The phone holds up to 4 MB of terminal output while a terminal opens and drops the rest, an `ended` included.

## Checked and fine
- Fail-open: every hook path replies or closes; a host that dies closes the helper's socket and the helper prints nothing (`main.c`). The helper and the host check each other's signature before any byte.
- Answers: digest and ask id both checked; truncated inputs cannot be allowed; Steer checked against the ask's own questions; the locked switch passes only Claude Code's own choices.
- Terminal: one per phone, closed on lock, revoke and session end; input frames only for the open id; the reader never stops draining. The emulator survived a seeded fuzz of 240,000 random chunks with resizes down to 1x1 (`FerryKit/Tests/FerryKitTests/TerminalFuzzTests.swift`).
- Queues: no service-queue sync onto a session queue or the follow queue; the follow queue's sync onto the service queue is one way.

## Reruns on the fixed build (2026-11-10, 19:20 to 19:44)
`swift test` 269 pass (267 + fuzz + log word). `c1.py humain` allow, deny, always, question, plan, withdraw-yes, withdraw-no, repeat: PASS. `race.py`: 31 of 31 before the API stalled. `c2.py` revoke, c, b, d, a, f, e: PASS. `mac_term.py`: PASS. Evidence in each script's `out/` folder (local, git-ignored).
