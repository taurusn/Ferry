# Typing into iTerm sessions (CODE-TTY), fresh-eyes design review (Claude, no prior context)

Date 2026-11-15 02:41. Design: `docs/design/terminal-typing.md` (draft 2026-11-15, saved 02:30).

Read: the design in full; `docs/PRD-code.md` sections 0 to 5, 6.5 (CODE-SAY-1 to 6), 6.5a (CODE-CMD-1 to 6), CODE-SET-5, 6, CODE-WATCH-7, Appendix B (S3, S4) and the build log lines on Bring here, the palette, quick controls and photos; `docs/spikes/code-s3-reply-race.md`, `docs/spikes/code-s4-bring-here.md`; `FerryHost/Code/CodeControls.swift` (whole), `FerryHost/Code/CodeRunner.swift` (whole), `FerryHost/Code/CodeService.swift` `place(pid:)`; `Ferry/Modes/Code/CodeSessionView.swift` (bottom, composer, terminal-app panel, Type at the Mac); `spikes/code-term/s15.py`, `s15b.py`, `s15c.py`; `spikes/code-term/out/log.txt`, `result.json`, `result-b.json`, `result-c.json`; the s15 test session's transcript (`~/.claude/projects/-Users-hatim-Desktop-ferry-spikes-code-ws/9552a8a1-….jsonl`, read only); the owner's Claude Code settings for `editorMode` and `statusLine` (neither set). Measured here: a bare `osascript -e 'return 1'` takes 31 ms (median of 10, no Apple Event sent). Nothing built; iTerm not touched; no script that types was run.

**Verdict.** The core idea holds up: find the session by tty, write by unique id, never the front window, paste and Enter as separate writes, delivery only from the transcript. Three things make it unsafe as written. Enter is pressed without reading what it will submit, and the spike already caught that sending unintended text to Claude (F1). The S3 guard's proof does not carry over to an osascript write path, and S15 never ran with Ferry's hooks installed (F2). The foreground check passes when an editor or one of Claude Code's own menus holds the keys (F3). The draft-keeping trick with Ctrl+U and Ctrl+Y loses or misplaces text on the retry paths (F4). An early Interrupt, the common case on a phone, puts the reply back in the Mac's prompt while the phone says it was delivered (F5). Most fixes come down to one rule: read Claude's prompt box before every write and before every Enter, and stop if it is not exactly what Ferry expects.

**Counts:** P0 3, P1 6, P2 9, P3 7.

---

## P0

**F1. P0. Enter is pressed without checking what it will submit, so leftover text, a partial clear, the owner's keys or a shell line go out with the reply.** CODE-TTY-5, 6; section 7 "Found on the way".
What goes wrong: Ferry's last check before Enter is the CODE-SAY-1 hold check plus the foreground check. Nothing checks that the prompt box holds Ferry's text and nothing else. The spike already shows the result. In the s15 run the transcript holds `USER 23:26:52 "Write the numbers from 1 to 600, each on its own line, with no other text."`, then the early Esc put it back in the box, then the script's `/exit` joined it: `USER 23:26:57 "…with no other text./exit"`, and Claude ran it as a new turn (it answered with the numbers). The design files this under s15b only, but s15 did it as well. With permissions skipped, any text that reaches Claude is a command (review r1 F2). Other routes to the same outcome:
- Ctrl+U deletes only from the cursor back to the line start (readline-style editing, which Claude Code's prompt follows; to verify). If the owner left the cursor mid-draft ("fix the |login bug"), Ctrl+U removes "fix the ", the box changes, Ferry decides "draft cut", and "login bug" joins the reply. S15 Q5 only tried a draft with the cursor at the end.
- The owner's key lands between the paste and Enter (see F10); his character goes out inside the reply.
- Claude exits between the check and Enter (he types `/exit` or Ctrl+C twice at the Mac, or it crashes). The paste sits on the zsh line (bracketed paste keeps it unexecuted) and the separate Enter runs it as a shell command. A reply like "make release after the tests pass" runs `make`. The gap is the `ps` check plus an osascript launch (31 ms floor, more with the window search). Narrow, but the outcome is a shell command.
- Messages queued in Claude Code that an interrupt pulls back into the box (F5).

Change: before Enter, read the box and require that (a) the screen ends in Claude's prompt box (F8), and (b) the box holds exactly what Ferry pasted: its text after unwrapping, plus one new `[Image #n]` per photo, or Claude Code's `[Pasted text #n …]` label for a long paste. If either fails, send no Enter. Take Ferry's text back only when the box holds nothing but Ferry's text, then tell the phone what was found. Run the same check after Ctrl+U: the box must read as empty or as the plain suggestion. A box that still holds text means the draft was not fully cut: put back what was cut and stop.

**F2. P0. The S3 guarantee does not carry over to the iTerm write path, and S15 never exercised CODE-TTY-3.** CODE-TTY-3; the risk table's "already proven 12 of 12".
What goes wrong: S3's own write-up bounds the guard: "A sender that checks … can only be wrong within that 64 ms, and only if its own check-to-write gap exceeded it; in the harness the gap is microseconds." In the background path the last check is an in-memory `ctx.holds(ref)`, followed at once by a write to a descriptor (`CodeRunner.swift:435` then `:456`). In the iTerm path every write is a new `osascript` process: 31 ms before any Apple Event (measured above), then a loop over every window, tab and session that reads `tty of s` one Apple Event at a time. The owner runs many sessions, so the loop adds up. If a permission prompt's hook arrives inside that gap, the Enter lands in the dialog drawn about 70 ms later. Enter on a dialog picks the highlighted choice; S3 run D saw Enter answer two dialogs. Claude Code's own typeahead hold-back (0.6 to 1.6 s while keys arrive) was measured with keys still arriving. Whether it still covers a quiet gap after the paste ends is not measured. Separately, all three S15 scripts started `claude --setting-sources local` with `CLAUDE_CONFIG_DIR` removed, so Ferry's hooks were not in the test sessions and no part of CODE-TTY-3 ran.
Change: (1) Shorten the gap. Keep one channel open, either an in-process `NSAppleScript` compiled once that addresses the session directly, or iTerm's Python API over its websocket. Measure the time from the check to the byte reaching the pty and keep it well under 64 ms. (2) Add F1's box read right before Enter: a drawn dialog replaces the box. (3) Re-run the S3 race through the real iTerm path with Ferry's hooks installed: the guarded sender plus the unguarded control, same trial counts. Until then, write "to be raced" in the risk table, not "already proven".

**F3. P0. The foreground check passes when something other than Claude's prompt holds the keys.** CODE-TTY-2; "if Claude opened an external editor (Ctrl+G) or another program, that is in front".
What goes wrong: the check is `pgid == tpgid` for Claude's pid. A child that Node or Bun spawns without `detached` stays in the parent's process group. So an editor opened with Ctrl+G, sharing the terminal, leaves `tpgid` equal to Claude's pgid, and the check says "Claude in front". `EDITOR` and `VISUAL` are unset in the owner's shell, so Claude Code falls back to its default editor, which runs in the terminal. Which process group that editor gets was not tested in S15. Ferry's paste then goes into the editor, Enter moves the cursor, and when the owner saves, the reply is merged into his prompt. A GUI editor (`code --wait`) has no pty child at all. The same blind spot covers Claude Code's own in-process screens: history search (Ctrl+R), a `/model`, `/config` or `/resume` menu left open at the Mac, the rewind list (Esc Esc), transcript view (Ctrl+O). Pasting into an open `/model` picker and pressing Enter saves the account default (review r1 F15). Enter in Ctrl+R accepts an old prompt. `claude agents` reports `waitingFor: dialog open` for some dialogs; which of these it covers is not measured.
Change: keep the process check as the cheap first gate, since it does catch exit and Ctrl+Z (s15c: `-zsh S+` in front). Add a screen gate before every write: the bottom of the screen must parse as Claude's prompt box (rule, `❯` lines, rule, footer) with nothing drawn over it, otherwise nothing is written. Add Ctrl+G, Ctrl+R, an open `/model` menu, Esc Esc and Ctrl+O to S15, each expecting "nothing written".

## P1

**F4. P1. Keeping the draft through the kill ring loses it or puts the wrong text back.** CODE-TTY-5.
What goes wrong:
- (a) The CODE-TTY-3 retry clears Ferry's own text with Ctrl+U. So do the photo fail-closed path (`CodeRunner.swift:425`) and the multi-line clear (`\u{15}\u{7f}` per line, `:448`). Each Ctrl+U replaces the kill ring. Concrete case: the draft "check the auth tests" is cut, the reply is pasted, a permission prompt opens, Ferry holds Enter, the dialog closes, Ferry clears its own text with Ctrl+U (the kill ring now holds the reply), re-pastes and sends, then Ctrl+Y puts **Ferry's reply** into the owner's box. His draft is gone, and if he presses Enter at the Mac the reply goes twice.
- (b) A false draft. Before and after Ctrl+U are separate reads. If the grey suggestion changes between them, Ferry sees "changed" and later sends Ctrl+Y. That happens when Claude Code draws a new suggestion as a turn ends, which is exactly when a queued reply goes out. The yank then puts back whatever was last cut at the Mac, perhaps hours ago or deleted on purpose.
- (c) Ctrl+Y "after the reply's Enter" can arrive before Claude Code has taken the Enter, so the draft is submitted with the reply.
- (d) A draft that holds `[Image #1]` or `[Pasted text #1 +40 lines]`. S14 shows Ctrl+U removes a picture together with its label; whether Ctrl+Y brings back the picture or only the label text is not measured.
- (e) Ctrl+Y after a reply that is `/exit` (it lands in zsh), `/clear` or `/compact` (input may be hidden while it runs).

Change: never send a second Ctrl+U once a draft is cut. Clear Ferry's own text with counted Backspaces, which do not touch the kill ring, or skip the draft logic on retry paths. Send Ctrl+Y only after the transcript shows the reply and the box reads empty. After the yank, read the box and compare it with the "before" read. If they differ, take the yank back off and tell the phone "Your words at the Mac are one Ctrl+Y away" (the draft is still in Claude Code's kill ring). For drafts with a `[…]` label, drafts longer than one screen row, and replies that are commands, do not cut: wait and tell the phone. To tell a draft from the suggestion, either match the one suggestion form seen (`❯ Try "…"`, failing toward "draft"), or read cell styles with iTerm's Python API (the suggestion is drawn dim).

**F5. P1. An early Interrupt from the phone puts the reply back in the Mac's prompt, while the phone still says it was delivered.** Circle row "Interrupt (Esc)"; section 7 Q4.
What goes wrong: Q4 passed in 1 of 3 runs, and only in s15c, where Esc came 6 s into a streamed answer. In s15 (Esc 1.5 s after `busy` was read) and s15b (2.0 s) Claude Code put the prompt back in the box and wrote no "interrupted" marker. The s15 transcript shows the prompt was already recorded as a user turn, so CODE-TTY-7 had counted it delivered. "In the first second" understates the window. Judging from these runs it is "before Claude's answer starts", which only Haiku measured; with a thinking model at high effort that can be many seconds. Early is also when a phone user interrupts ("wrong words, stop"). Results: the phone shows "delivered" for words Claude never ran; the words sit in the owner's box at the Mac; if he starts typing there, his words join them. Two more traps in the existing `interrupt` (`CodeRunner.swift:552-571`) if it is reused for iTerm. `working` is checked only at the start, so an Esc can land on an idle box after the turn has ended. And it sends a second Esc (`ESC [27u`) when the first shows no stop within 8 s, and two Escs open Claude Code's rewind list. Whether an interrupt also pulls Claude Code's queued messages back into the box is not measured.
Change: check `working` right before the Esc and never send a second Esc to an iTerm session. After an Interrupt, read the box. If it holds exactly Ferry's last reply, clear it then (with Backspaces, per F4), return the words to the phone's composer and mark the reply "interrupted before Claude answered". If it holds anything else, leave it and say "Your prompt is back in Claude's box at the Mac". Add early and late Esc, with a queued message, to S15.

**F6. P1. Mode by Shift+Tab "stepping from the mode the hooks last reported" is blind and can land on Skip.** Circle row "Mode (Shift+Tab)".
What goes wrong: the owner's sessions start with permissions skipped, so the Shift+Tab cycle includes bypass. The origin goes stale whenever he presses Shift+Tab at the Mac, since no hook fires on a mode change by itself. The cycle also depends on which modes the session offers. Ferry steps N times from the wrong origin, and the phone shows the mode it asked for. Worst case: the phone says Plan or Ask first while the session runs with permissions skipped.
Change: do what `CodeControls.cycleMode` already does for background sessions. Read the footer after each Shift+Tab (here through iTerm's text), stop on the target, go at most one full cycle, and report the mode read from the screen, never the one asked for.

**F7. P1. Bring here, now in the menu, and every other write to an iTerm session skip CODE-TTY-4 and 5 and the per-session lane.** CODE-TTY-9; `CodeControls.swift:167`, `:219-238`.
What goes wrong: `writeToITerm` sends `/bg` with `write text` and its default newline, unbracketed, with no draft or typing check. With the draft "fix the" in the box, Claude receives the prompt "fix the/bg" (the same join as F1). Ferry then waits 20 s for `continued-in` and says the session did not move. Replies run one at a time per session (`CodeRunner.say` lanes). Bring here, Interrupt, mode changes and commands run on other queues. So phone B's Bring here can land `/bg` between phone A's paste and Enter, and an Interrupt's Esc can land mid-sequence. S4 also only tried `/bg` on an idle session.
Change: one write path for iTerm (find, typing check, draft, bracketed paste, separate Enter, box check), used by replies, commands, Bring here, Interrupt and mode, all on one serial lane per session. Decide `/bg` while Claude is busy: test it or refuse it.

**F8. P1. The prompt-box reader has no anchor, no failure rule and no version guard.** CODE-TTY-5, 7; the brief's "Claude Code updates".
What goes wrong: the design depends on the two `─` rules, `❯`, the `Try "…"` suggestion, `[Image #n]`, the footer's mode words, and Ctrl+U and Ctrl+Y doing what they do today. Claude's own output contains `─` lines too (Markdown rules, tables, diffs). The slash autocomplete list, queued messages and the task list draw next to the box. Narrow windows wrap the box: s15b shows a one-line prompt wrapped onto a second line indented two spaces. Earlier Claude Code versions drew the input as a rounded border box. Nothing says what Ferry does when the box cannot be found. Also, iTerm's `contents` may return the whole scrollback, so each read can be large and holds terminal text the owner did not choose to share.
Change: anchor on the last rule pair directly above the footer at the bottom of the screen; unwrap continuation lines; if the parse fails, write nothing and say "Ferry can't read Claude's prompt in iTerm (Claude Code may have changed). Bring here or Type at the Mac." Record the Claude Code version the reader was proven on and re-prove it when the version changes. Read only the last 40 or so lines, and never log what was read (the review rest R4 rule).

**F9. P1. Terminal.app through `do script` cannot meet the design's own rules.** Circle column "Terminal.app".
What goes wrong: per Terminal's scripting dictionary, `do script` runs its text as a command, meaning the text plus Return, with no option to leave out the Return (check the dictionary before building on it). So Ctrl+U for a draft would be followed by Return, which submits the owner's draft. Esc and Shift+Tab would each be followed by Return. A paste and its Enter cannot be split, so CODE-TTY-3 cannot sit between them. `do script` with no valid tab opens a **new window** and runs the text in a fresh shell, so a bad tab reference turns a reply into a shell command.
Change: plan Terminal.app as Type at the Mac only, unless a way to write without Return is found. Design its spike to try to falsify this first.

## P2

**F10. P2. The typing guard has gaps, and "Send anyway" breaks its own promise.** CODE-TTY-4.
What goes wrong: (a) "Send anyway" while someone types at the Mac guarantees interleaving, which contradicts "Words never interleave with his keys". (b) It is checked once, before a sequence of about ten osascript calls (F17). A key pressed during the sequence lands between Ctrl+U and the paste, between the paste and Enter (F1), or between Enter and Ctrl+Y. (c) It runs only when iTerm is in front. If the owner switches to Chrome to copy something and comes back during the sequence, nothing stops it. (d) It does not name the signal. Mouse movement should not count. Keys Ferry injects itself (Type at the Mac from another phone) should count, but they are excluded if only hardware events are read. (e) Nothing says what happens to the reply when nobody answers the question on the phone.
Change: read keyboard idle time (`CGEventSourceSecondsSinceLastEventType`, key-down, plus Ferry's own injected keys) before **every** write, and abort the sequence on any key, leaving the box as Ferry found it. "Send anyway" waits for a 2 s gap and still runs F1's check. Never type through active typing. When the box holds a draft and the Mac's keyboard was used in the last 30 s anywhere, ask instead of cutting. Give the ask an expiry, for example the 10-minute queue limit, and say what happens at the end.

**F11. P2. `tell application id "com.googlecode.iterm2"` starts iTerm when it is not running.** CODE-TTY-1; `CodeControls.swift:225`; Q7's "Ferry never opens windows".
What goes wrong: AppleScript launches the target app and brings it forward, and iTerm may reopen its saved windows. The case: iTerm relaunching for an update while its sessions live on in `iTermServer`, with Ferry's cached place still "iTerm". The 60 s osascript timeout maps to "macOS is asking at the Mac whether Ferry Host may control iTerm" (`:246`), which is wrong when iTerm is hung or showing a modal sheet.
Change: check `NSRunningApplication` first, or use `if application id "…" is running`. Shorten the timeout. Map a timeout to "iTerm did not answer".

**F12. P2. States missing from the circle.**
- **Claude busy.** Claude Code queues a typed reply and shows it near the box. Delivery is the "in Claude Code's queue" path. Box reads happen while the screen streams. An interrupt may pull queued replies back (F5).
- **tmux, plain or iTerm's `tmux -CC`.** `place(pid:)` walks up to the tmux server, not iTerm, so these show as "A terminal" even when they look like iTerm windows. The copy should say tmux. Matching by tty fails closed here, which is right.
- **Split panes and Broadcast Input.** Matching by tty and unique id should pick the right pane. Whether `write text` is broadcast to other panes when the tab has Broadcast Input on is not tested. S4 and S15 used single-pane windows.
- **A background session attached in an iTerm window.** Two clients. Does a draft in the iTerm client join Ferry's paste through its own attach? S3 had no second client.
- **Vim mode** (`/vim`; off in the owner's settings but one command away). Esc leaves insert mode instead of interrupting, and a paste in normal mode may be read as commands. Detect `-- INSERT --` or `NORMAL` in the footer and refuse.
- **Suspended with Ctrl+Z.** The check refuses, which is right, but the message "it may have exited" misleads.
- **Two live processes with one session id** (the same conversation resumed in a second window). `live()` takes the first match. Refuse when there are two.
- **The watchdog's reminder (CODE-WATCH-7, not built).** Under "the reply rules of CODE-SAY-1" it would type into the owner's iTerm windows with nobody deciding. Exclude iTerm sessions, or make it a separate opt-in.
- **Mac locked.** The row says "Replies wait until unlocked (existing rule)". The code refuses instead: the phone shows "The Mac is locked. Unlock it to reply." (`CodeSessionView.swift:619-620`), and a queued reply is dropped (review rest R2).

**F13. P2. Section 7 reports more than the runs show.**
- Q8 "Pass": it passed in 1 of 3 runs. s15 wrote `"Q8_pass": false` and s15b `"Q8_process_gone": false`; both failed because of the join (F1).
- Q4 "Pass mid-answer": 1 of 3 (F5).
- The test sessions ran without Ferry's hooks, without the owner's settings or accounts, and in auto mode rather than skip (F2).
- The header says "02:31 to 02:40", but the result files were written 02:27 to 02:29 and the design was saved at 02:30.
- "Not tested" should also list: Ctrl+G and Claude Code's own menus (F3), vim mode, a mid-line cursor and drafts with `[…]` labels (F4), long and Arabic replies (F14), reading the box while Claude streams, split panes and Broadcast Input, iTerm not running, and Ferry Host's own first Automation ask (S4 and S15 ran from inside iTerm, which needs no permission to script itself).

Change: give each run's result in the table, keep the failures, and extend S15.

**F14. P2. Long, Arabic and special replies were not tried.**
- **Long replies** show in the box as `[Pasted text #n +N lines]`. F1's check and CODE-TTY-5's "exactly the reply Ferry sent last" both need to handle that label.
- **Arabic.** If iTerm's bidirectional text option is on, `contents` may return Arabic in display order. The comparison then fails, Ferry treats its own earlier reply as the owner's draft and puts it back after the new one.
- **Control characters.** An `ESC [201~` inside the reply ends the paste, and the rest arrives as keys. Strip ESC and other C0 characters except newline and tab before wrapping.
- **A leading `!`** switches Claude Code to bash mode and runs a shell command with no permission prompt. The background path has the same exposure, but the composer should say so or confirm.
- **A raw `/model` typed in the composer** opens a menu in iTerm. The palette catches menu commands, but the free composer path (CODE-CMD-1, "any `/name` can be sent as typed") does not. The menu then stays open for the next write (F3).

Change: add these to S15 (a 5,000-character reply, an Arabic reply with an emoji, a reply with an ESC) and add a sanitiser and a free-text check for menu commands.

**F15. P2. The phone would confuse the owner in places.** CODE-TTY-8 to 10.
- (a) "Looks and works like a background session's", yet the model chip and "Stop the session" / "Remove from list" (`CodeSessionView.swift:642`, `:647-650`) do not apply to iTerm. Hide them for iTerm sessions.
- (b) "Types into iTerm on the Mac" appears only the first time. Make the placeholder carry it every time ("Reply in iTerm on the Mac") instead of a one-off line.
- (c) "Claude isn't in front … (it may have exited)" covers an open editor, a menu and a suspended job too. Say which when it is known.
- (d) "You left words in Claude's prompt at the Mac" offers no way forward. Offer "Send after your words", "Wait" and "Cancel", and say what happens after a while.
- (e) The first macOS Automation ask appears at the Mac while the owner is away, and the phone waits up to 60 s before saying so. Preflight with `AEDeterminePermissionToAutomateTarget` without asking (Ferry Host already does this for another target, `FerryHost/App/HostController.swift:317`), and ask during setup.
- (f) Say whether the draft at the Mac was kept (F4).
- (g) The bar's keyboard key opens Type at the Mac for any non-background session (`keys()`, `:926-927`). For iTerm sessions it should focus the composer.

**F16. P2. Type at the Mac, the fallback the design keeps, activates iTerm rather than the session.** `CodeSessionView.swift:957-958`.
What goes wrong: `activateApp(bundleID:)` brings the iTerm app forward. The phone's keys then go to iTerm's current window and pane, which may be another session or a shell. CODE-SAY-4 says it "brings that terminal window forward".
Change: now that Ferry Host finds the session's unique id, select its window, tab and pane, confirm it is current, then open the keyboard.

**F17. P2. Too many osascript processes per reply, which widens every race above.**
What goes wrong: one reply with a draft and a photo takes about 8 to 15 osascript processes: find, read, Ctrl+U, read, a paste and polled reads per photo, the words, a check, Enter, Ctrl+Y, a read. Each costs at least 31 ms plus the search over every session. The longer the sequence, the wider the windows in F1, F2 and F10.
Change: the single channel from F2; address the session directly; batch reads.

**F18. P2. Principle 2 is being bent quietly.** CODE-TTY-7's "principle 2 stands".
What goes wrong: principle 2 says Ferry never "reads its screen to guess state". Telling a draft from the suggestion, spotting a restored prompt, and (after this review) checking the box before Enter all read the screen to judge state. That is the right call for safety, but the PRD should say so.
Change: amend principle 2 to say what may be read (the prompt box and footer of the session being written to), what for (protecting the owner's typing and the target of a write), and that it is never logged. Record the change in Appendix A.

## P3

**F19. P3. "S15b" names two things.** It is the Terminal.app spike in the circle, and `s15b.py`, the iTerm recheck, in CODE-TTY-5 and section 7. Call the Terminal.app spike S16.

**F20. P3. CODE-TTY-7 should require a new `[Image #n]`.** That means a number that was not on screen before the paste (the set difference `CodeRunner` already uses), since a draft may hold one. A marker wrapped across two lines fails closed, which is fine, but say so.

**F21. P3. CODE-TTY-1 finds by tty and writes by unique id, which suggests two calls with a gap and no gain.** Find and write in the same script, or cache the unique id and confirm its tty in the same script as the write.

**F22. P3. The risk "Secure Keyboard Entry might block writes" is aimed at the wrong thing.** Secure Keyboard Entry stops other apps from reading keystrokes; it is not known to affect `write text`. What to check is that Ferry's keyboard-idle reading (F10) still works while it is on.

**F23. P3. A queued reply can wait 10 minutes behind a dialog and then type into a window the owner is now using.** For iTerm sessions, use a shorter expiry, or ask again if the Mac's keyboard was used in that window since the reply was queued.

**F24. P3. Clearing a restored Ferry reply with Ctrl+U puts Ferry's text in the owner's kill ring.** His next Ctrl+Y at the Mac yields it. Backspaces avoid this (F4).

**F25. P3. tmux, Later.** Prefer `load-buffer` plus `paste-buffer -p` (bracketed when the pane asked for it) and `send-keys Enter` over `send-keys -l` with literal ESC bytes.

---

## What is well designed

- **Targeting.** By the Claude process's tty, written by the iTerm session's unique id, re-found at every send, never the front window. Q7 shows no focus change.
- **The process gate.** Cheap, and it catches exit and Ctrl+Z, as s15c shows (`-zsh S+` in front, guard false).
- **Bracketed paste with a separate Enter,** so a check can sit between them. CODE-SAY-1 is reused with its held Enter and whole resend, and nothing is ever sent character by character.
- **Delivery only from the transcript,** with photos failing closed on `[Image #n]` (the F2 rule from lane threads carried over).
- **No Ctrl+C anywhere.** Interrupt is Esc, and two Ctrl+C would drop Claude to the shell.
- **Honest scope.** Stop is not offered for a session in someone's window. Menu commands are not driven blind in iTerm. There is no fake Terminal tab. Ghostty, Warp, VS Code, Cursor and Zed keep Type at the Mac. Bring here and Type at the Mac stay as fallbacks.
- **Keeping the owner's draft** is a real need, and comparing the box before and after instead of guessing the suggestion's shape is a sound instinct. It needs F1 and F4 to be safe.
- **"Found on the way"** records the join instead of hiding it. That finding is what led to F1.
