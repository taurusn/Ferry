# Review: lane busy-fix (uncommitted tree, 2026-11-16)

**Verdict.** No P0: `CodeTurn` matches what spike S16 measured, every former reader of busy or waiting now goes through it, `.waitingTurn` reaches only phones that send `turnWait`, and lane mode cannot touch the installed host. Installing is safe; fix the two P1s (a turn-start race that background shells now expose, and the untested wire-compat branch) before the commit.

## Findings

**1. P1: a reply can be entered while a turn is starting in a `shell` session.**
`CodeTurn.live` takes the file's `shell` or `idle` as rest without the transcript (`CodeTurn.swift:141-143`), and `CodeRunner.live` skips the transcript read for those words (`CodeRunner.swift:250`). S16 measured the transcript leading the file by 30 to 40 ms at a turn start. A `shell` session starts a turn by itself when its shell ends (phase b), and that is now the state Ferry types into; the check right before Enter (`ITermWriter.swift:730`) reads the same lagging file. The list's `busy` used to mask this. The session file carries `statusUpdatedAt` (seen in `~/.claude/sessions/*.json` and the spike samples).
Fix: when the newest mark is `.running`, its `timestamp` is newer than `statusUpdatedAt` and under about 2 s old, return `.turn`.

**2. P1: the wire-compat branch and the host glue have no tests.**
The self-review fix that keeps `.waitingTurn` away from older phones (`CodeRunner.swift:286-287`) is host code with no test, and an older phone would fail to decode that reply. Also untested: the session-id guard in `Transcript.liveStatus` (`Transcript.swift:122`), the newest-first scan and 2 MB fallback in `turnMark` (`Transcript.swift:99`), and these `CodeTurn.live` rows: list `busy` with no file and `.ended` (older Claude Code, a `/clear`ed id; now rest), list `waiting` with file `idle` (asking), file `shell` with `.running` (finding 1). `turnWaitOnTheWire` and `aFinishedOrFailedStepStaysTheLatest` pass on the old rules by design, which is fine for guards.
Fix: move the `behind` choice and the reversed-line scan into FerryKit as pure functions and add those cases.

**3. P2: the list row reads the transcript before the file.**
`CodeService.apply` reads the summary (`CodeService.swift:550`) and then the file (`:555`), the reverse of `CodeRunner.live`. A turn starting between the two reads gives `busy` plus a stale `.ended`, so one refresh shows "done" and the watchdog's `workingSince` restarts.
Fix: read the file first, then the summary.

**4. P2: background rows get the transcript rule without evidence.**
S16 measured interactive sessions only. A background row with `state: working` and an ended transcript is now rest (`CodeTurn.swift:141,146`): the row reads idle and Interrupt logs "nothing to interrupt" (`CodeRunner.swift:649`).
Fix: demote by transcript only for interactive rows until a background spike.

**5. P2: an end mark while the turn goes on reads as rest.**
File `busy` plus newest `.ended` is rest (`CodeTurn.swift:146`). A Stop hook that blocks (Claude continues) or a synthetic API error followed by an automatic retry leaves an end mark newest until the next assistant line; Ferry types and Claude Code queues it.
Fix: spike a blocking Stop hook; if it writes no `turn_duration`, require `turn_duration` or an interrupt as the end while the file says `busy` (c2 had `turn_duration`).

**6. P2: the phone's reason can be wrong or stale.**
`behind` defaults to `.waitingTurn` when nothing was told (`CodeRunner.swift:286`), so a reply behind a background-session reply (which never waits for a turn) reads "Sends when Claude finishes this turn". `told[key]` stays set when the reply ahead fails, so the next reply hears that reason. The phone keeps the first reason only (`CodeModel.swift:761-765`).
Fix: default `behind` by the session's kind; clear `told[key]` on every `runSay` exit.

**7. P2: Bring here has no way out while a long shell runs.**
`CodeControls.swift:167-169` refuses while any background shell runs. A dev server never ends, and Interrupt now answers "not working", so "Bring it here once that ends" can promise forever.
Fix: add "or type at the Mac" to the line; spike `/bg` with a running shell.

**8. P2: wording.**
- The draft bubble line (`CodeSessionView.swift:448`) repeats the draft banner just below it (`:779-781`). Keep the signal in one place.
- After an interrupt or an API error the row now says "Turn finished · at its prompt" (`CodeService.swift:608`). "At its prompt" alone is true in all three cases.
- Arabic is present for all four new phone strings in `Localizable.xcstrings` and `docs/loc/ar-translations.json`, in the repo's existing terms (مربع Claude, انقلها إلى هنا).

**9. P2: `Checks.live` defaults to the old list-only rule.**
`ITermWriter.swift:244-246`: a future `Checks(...)` built without `live` silently brings the bug back.
Fix: make `live` a required parameter.

**10. P2: the lane comment overstates its guard.**
`HostLane.swift:7-8` says Release builds never take the path, but `make host-app` installs a Debug build (`Makefile:31`), so only the two environment variables guard the installed app. That holds in practice (`open` and the login item pass no shell environment).
Fix: state the real guard in the comment.

## What is good

- `CodeTurn` is pure, small and written against measured rows. `waiting` from either source holds at every gate: writer gates 0 and 5, the Enter slot, the background `clear()`, Bring here and the list row.
- The audit is complete. No `working(` or `waiting(` callers remain; `"status"` and `"state"` reads are left only in `CodeTurn`, `CodeRunner.live` and an unrelated stopped/failed check.
- `CodeRunner.live` reads the file, then the transcript, which is the safe order, and `liveStatus` checks the session id, which covers pid reuse.
- `.waitingTurn` is gated at both send sites; `turnWait` is optional and omitted when nil; older hosts ignore it (JSON codec).
- Lane mode keeps its own lock, log, folder and defaults suite, listens on loopback only, and has no Bonjour, hotkey, windows or saved port.
- The stale step is fixed at its source (`Scan.stepID`), so every view that names the step inherits it.
