# Lane tty log

## CHECKPOINT (lane tty-ferry-3, Broadcast Input guard, lead decision 06:23)
- Updated: 2026-11-15 06:54 +0300 (DONE). Started 06:23; read BRIEF, LEAD-NOTES (06:23 entry), this log, ITermWriter,
  ITermChannel, TerminalTyping, design 8c, PRD-code build log.
- Found on start: the installed Ferry Host was not running (tty-ferry-2's host5 run started a Debug host 06:21:53 and
  its log stops 06:23 mid-run). Relaunched with `open -g -j` at 06:31 (pid 81007). That run's test window is still
  open (unique id 91E50D22-B993-413F-8182-D776DB93CA02, ttys001, test claude pid 77250 in `ws-host`): not mine, not
  touched; lead asked.
- Plan: FerryKit `TerminalTyping` broadcast rules (echo detection from before/after screen tails, restore check, the
  plan per write, the 10-minute memory) with tests and mutants; ITermChannel handlers (session count, other sessions'
  text in one call); ITermWriter around the probe key, every paste and before Enter; Esc and Shift+Tab rule; EN/AR
  sentences; live two panes and two tabs with broadcast off; docs.
- 06:44 built: FerryKit broadcast rules + 8 tests (TerminalTypingTests 49 of 49, 06:37); ITermChannel `sessionsIn`,
  `othersIn` (script compiles, osacompile 06:44); ITermWriter watch around the probe, each paste, Esc/Shift+Tab rule,
  `code-tty-broadcast:<tty>` Debug hook; 2 sentences EN/AR (merge_ar.py: 2 new); Debug host builds (06:40).
  Live run `spikes/code-term/bcast_live.sh` started 06:45 (Mac idle 34 min; Debug host swapped in, installed one put
  back by the script's trap). Next: mutants, full FerryKit tests, docs.
- 06:49 live try 1 (06:44 to 06:48, `out/bcast-live-try1/`): NOT a valid broadcast check. iTerm was the front app
  (the lead's window) and the split left the Claude pane current; at 39 columns Claude Code cuts the `← for agents`
  hint to `←…`, so the startup suggestion read unclear and review F5 made it a draft: the first reply waited and every
  later one queued behind it (no probe, no broadcast code reached). Valid in it: the remembered window refused the
  mode and Interrupt with the sentence, nothing typed in either session; the read cost (below). Found: a remembered
  window let a reply wait instead of refusing at once: fixed (`type()` checks the memory before any wait). The final
  `close w` on the two-tab window raised iTerm's "Close Window #3?" sheet and timed out: I confirmed the sheet was on
  my window (id 785, my two sessions) and pressed its OK through System Events at 06:49; window gone. Harness now
  selects the shell pane after the split and closes the second tab's session first. Debug host rebuilt, 49 of 49.
  Try 2 started 06:49. The installed Ferry Host was put back by the trap at 06:48 (pid 88695).
- 06:51 live try 2 (06:49 to 06:51, `out/bcast-live/`): 69 of 70. Two panes and two tabs, broadcast off: replies
  (long, "hi", next to 1,023 lines of output), the draft probe, the mode, Interrupt mid-answer: no false refusal, each
  exact in the transcript, the other session byte-for-byte the same, no Broadcast Input line in the host log, front app
  unchanged. The probe ran once on the startup suggestion (cut hint) in the two-pane window and read it as a suggestion.
  Memory via the hook: reply, mode, Interrupt refused at once with the sentence, nothing typed; one session left: not
  refused. Miss: the harness's own clean-up read in the tab case (next reply exact). Cost: count p50 4.5 to 7.4 ms, max
  37; read of the other session (1,023 lines) p50 43 ms, max 67. Window closed (no sheet), installed host back 06:51:15
  (pid 91214).
- 06:52 mutants `mutants.py F7`: 20 of 20 caught, baseline passes, copy restored. 06:52 FerryKit 347 of 347 (9 new);
  06:53 Debug host builds; phone simulator build (compile only, no install) succeeds.
- Docs: design v2.2 (CODE-TTY-16 in section 3, CODE-TTY-11/12 notes, risk row, 8 "still not tested", 8c pointer, new
  8d with results and Hatim's two-minute check, decisions 06:23 and 06:40, Appendix B F7); PRD-code lane tty entry's
  F7 lines and Left list corrected, new entry "Lane tty-ferry-3, Broadcast Input".
- Left: Broadcast Input ON live (Hatim, design 8d); the 36 earlier mutants not re-run (their lines unchanged); the
  previous lane's test window 91E50D22 still open at 06:54 (no reply from the lead yet). Nothing committed.

## CHECKPOINT (lane tty-ferry-2)
- Updated: 2026-11-15 06:20 +0300. tty-ferry-2 took over from tty-ferry (stopped after its report).
- Verified on takeover: FerryKit 329 tests pass (`~/.lanes/xlock.sh make test`, 05:22). The installed Ferry Host
  (running since 2026-11-14 23:16, serving Hatim's iPhone) had been down since the 04:45 swap and was not put back;
  relaunched with `open -g -j` at 05:23 (pid 47856).
- Gate 3 probe built (05:23 to 05:31): FerryKit `TerminalTyping.look`, `probe(before:after:)`, `probeUndone`,
  `probeKey`, `probeLimit`; the reader's suggestion rule is now the empty-input hint alone (any line count; the old
  `Try "…"` guess dropped). Writer: `ITermWriter.waitForGates` probes only after every other gate passed, with gates
  1, 4, 5 re-checked in the same exclusive slot as the key; a found draft is remembered and never probed again;
  at most 6 probes per reply. New sentence (EN/AR): "Claude's prompt changed while Ferry checked it, so nothing was
  sent. Check it at the Mac." TerminalTyping tests 36 of 36; mutants 29 of 29 caught (9 new, `mutants.json`); Debug
  host builds.
- Live probe runs, Debug host swapped in by exact PID and the installed one put back after each (`probe.sh`):
  run 1 05:32 to 05:34, 36 of 37 (`spikes/code-term/out/probe/`): one-line suggestion "yes" in auto mode probed once,
  read as a suggestion, reply exact; auto startup `Try "…"` under the hint: no probe, exact; plan and default with a
  blank box: no probe, exact; drafts at the end and mid-line: waitingDraft, one probe, byte-for-byte unchanged after
  5 s and after Cancel, the cursor unmoved. Run 2 05:35 to 05:37, 5 of 7 (`out/probe2/`): auto blank box exact; no
  suggestion appeared. Run 3 05:38 to 05:40, 0 of 1 (`out/probe3/`): 4 fresh sessions at 40 columns, no suggestion.
  Two-line suggestion NOT reproduced (1 suggestion in 17 inviting turns over 6 sessions); undo-after-Backspace drawing
  not observed. Stopped eliciting there (caps).
- Docs in progress: design doc v2.1 (gate 0, the probe, CODE-TTY-3 measured, 8a S15-full, 8b live host and sim, 8c
  probe, 10 decisions); PRD-code principle 2 amendment, CODE-SAY-4 and CODE-CMD-6 pointers, Appendix A design-review
  rows, the dated S3 note. Build-log entry next.
- Night screenshots 05:43 to 05:45 (`out/sim-night/`): 13 of 13, Night in English and Arabic, a phone reply in Night
  exact, ground brightness 44 (Paper 243). Try 1 at 05:41 was Paper (wrong settings domain; kept in
  `out/sim-night/try1-paper-wrong-domain/`, see Entries).
- Self-review fix 05:46: after a probe finds a suggestion, the writer reads every gate once more before the paste
  (`TerminalTyping.look(..., knownSuggestion:)`, test added, mutant added). TerminalTyping 36 of 36; Debug host
  rebuilt.
- Final live run on the re-read fix 05:45 to 05:48 (`out/probe-final/`): 36 of 37 (the two-line suggestion again
  did not appear); mutants 30 of 30.
- CODE REVIEW (`docs/reviews/tty-code-review.md`, lead decisions 05:46) worked 05:50 to now:
  ITermWriter rewritten (waits hold no lock; per-session NSLock only for write sequences; Interrupt cancels waiting
  replies by a per-session generation, then Esc; Bring here fails at once (Mode.failAtOnce) with ControlSession's real
  `allowed`; every key, paste and Enter through `guardedWrite` (gates 1, 4, 5, 6 in one slot); obstacles judged only
  at rest; WaitClock per reason; relocate on .moved; take-back never retypes on a box found empty; stops after a
  paste take Ferry's text back; F15, F21, F34). FerryKit: look() drafts for `/`, `!`, labels, command list, and in
  front (current); WaitClock + reason(); vimEditor(claudeJSON:); commandKind .endsSession/.background on sanitised
  text; takeBack(before:) with blank-only empty. CodeRunner/CodeControls/ControlSession/CodeService plumbing; phone
  palette cases; 9 new or changed strings EN/AR (old probe sentence removed from catalog and translations, backups
  in build/backups/*.pre-review-*); Info.plist purpose text (F25). Dispositions: design doc Appendix B.
  Checks so far: FerryKit 338 of 338; Debug host and simulator builds succeed (06:0x).
- Live on the new writer: `out/host3/` 06:07 to 06:09, 67 of 70 (Interrupt over a waiting reply: answered at once,
  turn stopped, reply never typed, "Interrupted, so this reply was not sent."; Bring here busy fails at once, at rest
  moves; /exit and /bg refused). Misses: a reply sent while /model is open now waits and goes once the menu closes
  (lead's F4 rule; the test expected a refusal), which also disturbed the vim and exited checks. Rerun with the
  expectation fixed 06:19 to 06:20, `out/host4/` 14 of 14.
- Broadcast Input (F7) NOT settled: two tries (`out/bcast/`, `bcast-run.txt`, `bcast-run2.txt`); real keys never
  reached the panes, so broadcast was never confirmed on; iTerm cannot report it; documented as open (design 8c).
- Lead must-fixes 05:46: take-back with gate 4 before Backspaces (done in the rewrite); `<pasted_content>` unwrapped in
  CodeConversation and the phone compares bubbles by CodeDelivery.squash (done). F17 fixed on the phone.
- Final checks: FerryKit 338 of 338 (06:0x, no FerryKit change after); 36 of 36 mutants; Debug host build 06:1x and
  simulator build 06:13 succeed. Installed Ferry Host running (pid 76632). Nothing committed.
- DONE (06:20); final report sent. Left: see design Appendix B and the build log's "Left".

## CHECKPOINT (lane tty-ferry, final)
- Updated: 2026-11-15 05:19 +03
- S15-full run 04:36 to 04:41 DONE (`spikes/code-term/out/full/s15full-gap-screens-race-extra-bg.json`, `run-s15full.txt`):
  - One-event Enter (lead 03:31): check-to-arrival p50 14.5, p95 18.3, max 23.6 ms, 200 Enters (`out/full/gap1.json`).
    Two-event: p50 50.5, p95 53.4, max 58.0 (`gap.json`). Target was under 10 ms: not met; the race decides.
  - RACE PASSES the lead's rule: guarded C (all gates incl. gate 0) 12 trials: 0 markers, 0 terminal answers, 0 Enters
    on a dialog (12 stopped by gate 0 before any key); C0 (guard without gate 0) 12 trials: 0 markers, 0 terminal
    answers, 0 Enters on a dialog (7 held before paste, 2 held before Enter, 2 saw the dialog after the paste, 1 Enter
    sent 204 ms before the hook); unguarded D 8 trials: 7 Enters landed on the open dialog, 7 markers created (the
    dialog's Yes ran the command). B 6 order trials: hook ahead of the dialog on iTerm's screen 22.5 to 1552 ms over
    38 trials (poller upper bound).
  - Front app unchanged (Chrome before, during, after).
  - Extras: Arabic+emoji exact and delivered; reply while busy refused by gate 0, delivered without it (Claude Code
    queued it); one Esc stopped the turn (idle in 8 s, box empty); one Backspace removed a whole `[Pasted text #3 +39
    lines]` label; Ctrl+Z refused by gate 1, `fg` back to foreground; split pane: reply reached the Claude pane, the
    other pane untouched.
  - FOUND, product bugs to fix next: (1) 2.1.325 stores a long paste as `<pasted_content id="…">…</pasted_content>` in
    the transcript, so delivery checks (FerryKit CodeDelivery, used by the background path too) miss it; (2) a slash
    command shows Claude Code's command list under the box, which the reader calls unknown, so `/bg` and plain
    commands were refused. Spike-only bug: the spike's exact-box used the unsanitised text (the ESC case).
- Fixed after the race (FerryKit 328 tests pass): CodeDelivery unwraps `<pasted_content>`; the reader takes Claude
  Code's slash-command list under the box and Enter goes only when its selected row is the typed command.
  `ITermWriter.raceProven = true` in source (05:00); the Debug host binary is rebuilt after the live run.
- Live host checks, Debug Ferry Host (FERRY_TTY_ON=1) against a real iTerm window and Haiku session, 04:45 to 04:48
  (`spikes/code-term/out/host/events.log`, `result.json`): 50 of 61 reported; every failure read and explained:
  8 "delivered" checks parsed the record wrongly (the records say delivered; script fixed); the 5,000-character
  check compared the wrapped transcript text (content intact, script fixed); the photo case used a 300 KB file the
  Mac rightly refused (script now resizes); the busy case read the previous record (record 14 says queued); the
  front app read com.apple.UserNotificationCenter once during Bring here (a notification banner; Chrome was front
  again right after). Proven there: single line, two lines, Arabic with an emoji, quotes and backslashes, a reply
  holding ESC (sanitised), draft waits untouched then Cancel then goes once the box is empty, menu and model
  commands refused, mode plan and back read from the footer, editor and menu over the box refused, vim account
  refused, a permission dialog: reply queued, dialog untouched, goes after the answer, no marker; owner typing
  through the test hook: waits, goes 8.7 s later; Interrupt before the answer: putBack and the box empty; Interrupt
  mid-answer: done, transcript says interrupted; Ctrl+Z refused; Bring here through the writer: background session;
  after it left, a reply was refused and the shell got nothing; front app unchanged around every write.
- Rerun of the fixed live cases 05:15 to 05:16 (`out/host2/events.log`): 18 of 19; the one miss is the photo reply's
  first answer, waitingDraft (a two-line prompt suggestion read as a draft, which fails toward waiting by the lead's
  rule); the photo then arrived as one image block with the words. 5,000 characters delivered and exact once the
  wrapper is read; busy reply queued, nothing typed during the turn, went 2.2 s after it; Bring here through the
  writer: background session, front app unchanged; afterwards a reply refused and the shell got nothing.
- Phone on the simulator against the Debug host, 05:16 to 05:17 (`out/sim/result.json`, `out/sim/*.png`): 9 of 9.
  The iTerm session in the list, composer "Reply in iTerm on the Mac", the first-time line, the reply typed into the
  iTerm session exactly, Claude answered. Latency Send to the prompt in the transcript: 1.53 s. Screenshots Paper
  English and Arabic. NOT captured: Night (the simulator's Ferry is set to Paper, so the system dark switch did not
  change it). The first sim run (05:11) failed honestly: a named session carries its name in the box's top rule;
  fixed in the reader (test and mutant added).
- FerryKit 329 tests pass; 20 of 20 mutants caught (`docs/lanes/tty/mutants.json`).
- Feature ON in source (`raceProven = true`); Debug host rebuilt with it. Nothing committed.

## Entries
- 02:46 started; read BRIEF.md, LEAD-NOTES.md, terminal-typing.md v2, PRD-code, CodeControls, CodeRunner, CodeService,
  the S15 spikes, S3's harness and write-up, C1's harness.
- 02:52 channel and tool built; 02:58 gap.py started (idle wait).
- 03:07 FerryKit TerminalTyping + 24 tests pass.
- Design note: iTerm names a session `session id "<uid>" of tab k of window id w`. The channel addresses it exactly
  that way and re-checks the tty in the same handler, so a stale window or tab number makes the call fail
  (error 7001/-1728, "moved") instead of reaching another session. The old `repeat with s in sessions` loop
  re-resolves `item k of …` at each use, so a window reordered between the id check and the write could have sent the
  text to another session (the S15 spikes and `writeToITerm` both had this shape).
- 05:22 (tty-ferry-2) took over; FerryKit 329 pass; the installed Ferry Host found stopped since 04:45, relaunched 05:23.
- 05:31 gate 3 probe in FerryKit and the writer; TerminalTyping 36 of 36; mutants 29 of 29; Debug host built.
- 05:32 to 05:40 three live probe runs (`out/probe/`, `probe2/`, `probe3/`): every write case passed; the two-line
  suggestion never appeared (1 suggestion in 17 inviting turns over 6 sessions). Stopped eliciting there.
- Harness note: `tw.write` and `tw.contents` act on a loop item AppleScript re-resolves by index (the shape the design
  note above warns about); `probe_tty.py` and `sim_night.py` fetch the test session as `session id <uid> of tab k of
  window id w` instead.
- 05:41 Night try 1 came out in **Paper** (`out/sim-night/try1-paper-wrong-domain/`): `simctl spawn defaults write
  com.hatim.ferry` writes the device-wide domain, while Ferry reads its own container's plist, so the setting never
  reached the app; the driver's read-back check passed on the same wrong domain. Fixed: the domain is the container
  plist's path, and the witness is now the screenshot's own ground brightness (Paper reads 243). The same witness reads
  243 on the first lane's `out/sim/05-after-night-en.png` and `07-session-night-ar.png`: Paper too, although Ferry's
  container says "Follow the phone" and the system was set dark 2 s earlier. Open: whether Follow the phone misses a
  live change of the system appearance, or the switch had not applied yet.
- 06:23 (tty-ferry-3) started on the lead's F7 decision; 06:31 relaunched the installed Ferry Host (down since about
  06:23, tty-ferry-2's host5 run stopped mid-run) and asked the lead about that run's open test window.
- 06:37 FerryKit broadcast rules and tests; 06:40 Debug host; 06:44 to 06:48 live try 1 (not valid, see CHECKPOINT);
  06:49 to 06:51 live try 2, 69 of 70; 06:52 mutants 20 of 20, FerryKit 347 of 347; 06:53 Debug host and phone build.
- Harness note: a split pane near 40 columns cuts Claude Code's `← for agents` hint to `←…`; with that pane current in
  the front iTerm, review F5 treats the startup suggestion as a draft. Select another pane (or keep iTerm behind) in
  live runs. Closing a window with two tabs makes iTerm ask; close the extra sessions first.
