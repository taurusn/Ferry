# Lane rest: Ferry Code, what is left that needs no one's hands

Started 2026-11-10 by the lead (session 47e42d38, past its context line; it only relays). Hatim: "commit it and do the rest". C1 to C4 are built, committed as `456cc34` (local, not pushed) and installed on his iPhone "Eight", where a real question was answered from the phone (18:04). **Do not create agents. No commits and no pushes** (his go covered one commit). Plain commands only: absolute paths, no `cd` chains, no `$(...)`. Decide, record, continue; ask nothing.

## Read first
`/Users/hatim/Desktop/ferry/CLAUDE.md`; `docs/CHECKPOINT-code.md`; `docs/PRD-code.md` (sections 6.3 to 6.13, 12, Appendix C); the lane logs in `docs/lanes/` (c2-mac, c2-phone, c3, c4) and their briefs for the rules that held (build lock `scripts/lanes/xb.sh`, simulator rules, test host `spikes/code-c1/host.sh`, Haiku only, cleanup, records).

## Work, in this order (finish and verify each before the next)
1. **Review** the C1 to C4 code as a fresh reader (FerryHost/Code, FerryHost/Session/ControlSession.swift, FerryHook, FerryKit Wire/Code*.swift and Terminal, Ferry/Modes/Code): correctness, races, the policy (Answer, Steer, Terminal, locked Mac), fail-open, privacy (nothing private in logs), resource leaks (ptys, helpers, file handles, timers). Write `docs/reviews/code-c4-review.md` with P0 to P3 findings (file:line, failure scenario). Fix every P0 and P1; prove each fix with a check that fails without it; rerun the affected exit cases (`spikes/code-c1/c1.py`, `code-c2/c2.py`, `code-c3/mac_term.py`) and `swift test`.
2. **C2 leftovers**: Bring here (CODE-SAY-4, spike S4: iTerm session by tty, `/bg` written by session id, macOS asks once for iTerm automation at the Mac; follow `continued-in`), the slash command palette (CODE-CMD-1 to 6, spike S6: `initialize` per account and trusted folder, merged with the reference list, matching like the terminal, native pickers for model and effort, confirm for commands that end or move a session), and quick controls (CODE-SAY-3).
3. **Where the work is and the watchdog, without push** (CODE-PROG-1 to 7, 10, 11 and CODE-WATCH-1 to 3, 5, 6, 8, 9 as far as they need no APNs key): Ferry's `report_progress` MCP tool served by Ferry Host (spike S12), the status table and progress in the list and header, the watchdog on the Mac. Adding the MCP server entry and the CLAUDE.md line to Hatim's accounts is his click (show it in Settings like Connect; never write his settings or CLAUDE.md yourself).
4. If time remains: anything else in the PRD marked L that needs neither his iPhone in hand, his push key, nor Linen 2.1; list what you skipped and why.

## Not yours
Lock-screen alerts and Live Activity pushes (need his APNs key), Dynamic Island and widgets on the device, the Linen loop (needs Linen 2.1), the on-iPhone checklist `docs/lanes/c4/IPHONE-CHECKLIST.md` (his taps).

## Rules
- Builds only through the lock; disk check before each build (stop under 3 GB). Screenshot before every simulator tap (Ferry's Mac keyboard can open toward iTerm). Never edit `~/.claude/settings.json` or any account's CLAUDE.md; never answer a trust dialog; never change a phone's grant except turning test grants off.
- At the end: Ferry Host (Debug) into /Applications and open it (stop the test host by exact PID first); Ferry onto Eight if reachable (`xcrun devicectl device install app --device 00008130-000E719C2E3A001C build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app`).
- Records: `docs/CHECKPOINT-code.md`, `docs/PRD-code.md` Appendix C, the vault daily note and log, the Ferry vault note, `~/.claude/projects/-Users-hatim/memory/project_ferry.md`. Times from `date`.
- Keep `docs/lanes/rest/LOG.md` with a `## CHECKPOINT` block at the top, every milestone and at least every 20 minutes. Measure your own context with `~/Desktop/Kit/ctx-meter/ctx.py` on your transcript at each milestone; at 80% stop at the end of the current item and write a hand-off in your log.

## Report (under 250 words)
What is done with evidence, what was found and fixed, what is left and why.
