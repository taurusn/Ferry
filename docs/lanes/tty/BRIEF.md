# Lane tty: type into Claude Code sessions that live in iTerm (brief, 2026-11-15)

You build one feature in Ferry (`~/Desktop/ferry`). The lead is the main Claude session. Do NOT create agents, subagents, or use the Agent tool for any reason; do all the work yourself.

## Read first
1. `CLAUDE.md`, `docs/BUILD.md`, `~/vault/wiki/concepts/Product build method.md` (the way we work).
2. **The spec you build: `docs/design/terminal-typing.md`** (CODE-TTY-1 to 10, the circle table, the spike S15 results) and the lead's decisions on the design review in `docs/lanes/tty/LEAD-NOTES.md` (they override the design where they differ).
3. `docs/PRD-code.md`: CODE-SAY-1 to 4, CODE-CMD-*, the principles, Appendix B (S3, S4, S14) and the last build-log entries.
4. Code you extend: `FerryHost/Code/CodeControls.swift` (`bringHere`, `writeToITerm`, `tty(of:)`, the quick controls), `FerryHost/Code/CodeRunner.swift` (the reply path, its guard, photo pastes, delivery checks), `FerryHost/Code/CodeService.swift`, FerryKit `Wire/CodeSession.swift`, `Wire/CodeDelivery.swift`, the phone's `Ferry/Modes/Code/CodeSessionView.swift`, `CodeModel.swift`, `CodePalette.swift`.
5. Spike code that already works against a real iTerm window: `spikes/code-term/s15.py`, `s15b.py`, `s15c.py` (how to open a test window, find the session, write by unique id, read `contents`, the foreground check).

## What to build
**Ferry Host**
- The iTerm writer exactly as `docs/design/terminal-typing.md` v2 says (CODE-TTY-1 to 7, 11 to 13): the in-process `NSAppleScript` channel with handlers taking parameters, the running check and 5 s timeout, the six gates before every write in their order, the exact-box check before Enter, photos with a new `[Image #n]`, counted Backspaces to take Ferry's own text back, one Esc for Interrupt, mode by reading the footer, Bring here through the same writer, one serial lane per session for every write. Drafts are never cut: the reply waits. Typing off for vim-mode accounts.
- Text reaches AppleScript only as handler parameters, never inside script source. Sanitise ESC and C0 controls except newline and tab. Nothing read from iTerm and no reply text goes into logs.
- Pure logic (draft decision from two box readings, prompt-box extraction from iTerm text, mode stepping, the hold decision, the foreground decision from `ps`-style values) goes in FerryKit with unit tests, so it is testable without iTerm.
- A welcome feature (like `codePhotosFeature`) so the phone shows the new composer only to a Mac that has it.
- Errors map to one sentence each (CODE-TTY-10), English and Arabic, including the macOS Automation permission case (the existing `writeToITerm` mapping).

**Phone**
- For an iTerm session on a Mac with the feature and with Steer granted: the composer, photos and Interrupt as for a background session, one quiet line "Types into iTerm on the Mac" (first time per session), plain slash commands typed, menu commands saying "Opens a menu in iTerm" with Type at the Mac, mode switching, no model or effort change (one line why), no Terminal tab (one line why).
- Bring here and Type at the Mac move into the session's menu (the bar's ⋯ or the Facts sheet, use Apple's own menu); the full "Lives in iTerm" panel stays only for terminals Ferry cannot type into.
- English and Arabic for every new string (`docs/loc/ar-translations.json` and the catalog).

## How to prove it (staged: quick checks per change, the full set once at the end)
- FerryKit unit tests for every pure rule, each shown to fail with its fix removed.
- **S15-full first, before the product code relies on it**: measure the in-process channel's check-to-Enter gap; re-run the S3 race through iTerm with Ferry's hooks installed in the test session (reuse the C1 harness in `spikes/code-c1/` for a hooked test account; guarded sender against the unguarded control, S3's trial counts); and every case in design section 8 "Not yet tested", each with its expected outcome (most are "nothing written").
- A live script like `spikes/code-photo/host_photo.py` that drives the real Debug Ferry Host's test hooks against a real iTerm test window with a real Haiku session: single line, two lines, Arabic with an emoji, quotes and backslashes, a reply holding ESC (sanitised), a 5,000-character reply, a photo, a draft present (waits, nothing typed), Ferry's own interrupted text taken back, Interrupt mid-answer, a dialog in the session (refused), Claude exited and suspended (refused), an editor and a menu over the box (refused), the vim-mode account (refused; a test config, never Hatim's), the owner-typing gate (through a test hook, not by faking his keyboard), the front app unchanged around every write. Every result read from the transcript or iTerm's text, never from what was sent.
- The phone on the simulator against the Debug host: open the iTerm session, send a reply, see it arrive; screenshots in Paper and Night, English and Arabic.
- Report latency: phone Send to the prompt appearing in the transcript.

## Shared Mac rules
- Only ever write into iTerm sessions your own script opened, found by unique id. Never into any other iTerm session: Hatim's own sessions, including the lead's, live in iTerm.
- Opening a test window brings iTerm forward: before opening one, check the keyboard has been idle 60 s (`ioreg -c IOHIDSystem`, HIDIdleTime) and close the window when done.
- Heavy builds through `~/.lanes/xlock.sh`; the simulator only behind `scripts/lanes/threads/sim.sh take &&`, dropped after; simulator media only from `~/.lanes/ferry-media/`; never answer a macOS privacy prompt; Mac apps launch with `open -g -j`; stop processes by exact PID only; if you swap the Debug Ferry Host in for `/Applications/Ferry Host.app`, keep it short and put the installed one back (`open -g -j`).
- Disk is tight (about 3 GB free): no new simulators, clear your own build leftovers.
- No commits, no pushes, no vault edits: the lead does those.

## Checkpoints
`docs/lanes/tty/LOG.md` with a `## CHECKPOINT` block at the top, rewritten at every milestone and at least every 20 minutes (times from `date`). Read `docs/lanes/tty/LEAD-NOTES.md` at every milestone. Never leave a half-done edit across a pause. Hand off at about 20% context left. Final message: what is built, every check with its evidence path and numbers, what is not done and why, every file changed.
