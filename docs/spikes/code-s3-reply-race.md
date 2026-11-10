# Spike S3: can a reply typed into a session approve a prompt that opens mid-send?

The only P0 any review raised (review 1, F1). Run 2026-11-10 06:33 to 06:55 +03 on the MacBook Air M4, Claude Code 2.1.322, Haiku 5.5, the plain `~/.claude` sign-in. Script `spikes/code-hook2/run_s3.py` with `harness.py` and the C helper; raw output in `spikes/code-hook2/out/s3/` (run 2: `result-run2.json`, `events-run2.log`, `screens-run2.txt`; run 3: `result.json`, `events.log`, `screens.txt`). Debug of the attach input in `debug_attach.py` and `out/s3-debug/`.

## Setup

A background session (`claude --bg`, Manual mode so every Bash call asks; hooks in the spike folder's local settings, Hatim's kept out). Ferry's terminal on it: `claude attach <id>` in a pseudo-terminal, read by a thread that stamps the moment "Do you want to proceed" appears. Ferry Host (the harness) holds every PermissionRequest and never allows; at the end of each trial it denies. Witness: the marker file each Bash call would create, and the transcript's tool results, which say who refused ("denied by the host" or "The user doesn't want to proceed").

## Results

| Part | Trials | What happened |
|---|---|---|
| **A** a reply through attach while idle | 1, plus 2 in the debug run | Each reply landed once in the transcript as a user prompt and was answered ("pong"; "one", "two"). Typed characters and a bracketed paste both work. Attaching posted no recap turn: the transcript goes straight from the last answer to the reply. Ending Ferry's terminal left the session running (`state: blocked` after the last refusal, `status: idle`). |
| **B** which comes first, the hook or the dialog | 6 | The hook reached Ferry Host **before** the dialog appeared on screen every time: 66 to 70 ms before it. |
| **C** the guarded sender, offsets spread around the dialog's moment | 12 (run 3) + 12 (run 2) | Run 3, with the sender's own record: the guard stopped all 12 replies the moment the host held a request, after 0 to 25 characters; no character was typed into an open dialog and no Enter was sent. Run 2's 12 trials lost the sender's record to a script bug (it copied the record before the sender filled it) but ran the same guard. **0 markers** in 24 trials. |
| **D** the control, an unguarded sender typing straight through | 8 | Characters went into open dialogs in 7 of 8 trials (18 to 39 each). In two trials (d1, d2) the unguarded Enter **answered the dialog**: the transcript records "The user doesn't want to proceed with this tool use". It came out as No only because the typed letters moved the selection there; a reply whose keys land on Yes, or on a digit shortcut, would approve the command. 0 markers, by that luck. |

**Claude Code holds a dialog back while keys are arriving.** In the trials where the sender was typing when the hook fired (run 3: c2, c3, c5, c9 and d0; run 2: six trials at about 1.59 s and one at 0.64 s), the dialog appeared 0.6 to 1.6 s after the hook instead of about 70 ms. That is Claude Code's own guard against typeahead. It does not protect a dialog that is already open (D: d1, d2), so Ferry's guard is still needed.

## Why the guard works

Ferry's hook fires before Claude Code draws the dialog, by at least 64.6 ms in every trial where nobody was typing (6 in B, 15 in C and D of run 3, 5 in run 2's C), and Ferry Host learns of it within about 2 ms of the helper starting (spike S2). A sender that checks "does Ferry Host hold a request for this session?" before each write can only be wrong within that 64 ms, and only if its own check-to-write gap exceeded it; in the harness the gap is microseconds.

## What this changes in the spec (CODE-SAY-1)

1. **A reply is sent whole**: one bracketed paste, then Enter, never character by character. The check runs immediately before the paste and again before Enter.
2. **Never while a request is held**: if Ferry Host holds any request for that session, or `claude agents --json` last said `waiting` (which also covers dialogs that fire no hook), the reply waits in Ferry's queue and the composer says "Waiting: Claude is asking you something".
3. **If a request arrives between the paste and Enter**, Ferry does not send Enter. Once the request is answered and the dialog has closed, it clears its own pasted line (Ctrl+U) and sends the reply again whole. The harness cleared its partial lines this way after every guarded abort.
4. **Confirmed only in the transcript**, as already written.
5. **Ferry's terminal must speak attach's terminal dialect**: attach turns on the kitty keyboard protocol, bracketed paste, focus and mouse reporting, and synchronised output, and sends private device-status queries. A reader that fails on one of these stops draining the terminal; attach then blocks on output and stops reading keys (the harness's first run failed exactly this way at 06:35). The phone's terminal view and Ferry Host's PTY reader both need a complete emulator and must never stop draining.

The P0 is closed for replies through attach. The same guard applies to Type at the Mac and Bring here (CODE-SAY-4), whose key path S4 covers.

## Not covered

- Dialogs that fire no hook (MCP elicitation, the sandbox's network prompt, a held cross-session message): only the `waiting` status from `claude agents --json` guards them, with that command's latency. Hatim's sessions use none of these today.
- The race in a skip-permissions session: Manual mode was used so that every Bash call asks; the dialog and key handling are the same component. S7 covers the skip countdown.
