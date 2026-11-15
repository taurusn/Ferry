# Typing into iTerm sessions (CODE-TTY), fresh-eyes code review (Claude, no prior context)

Date 2026-11-15 05:42 +03. Code: uncommitted work on top of 393a25a.

Read: `git diff 393a25a` for FerryHost, FerryKit and the phone; `FerryHost/Code/ITermChannel.swift`, `ITermWriter.swift`, `FerryKit/Sources/FerryKit/Code/TerminalTyping.swift`, `FerryKit/Tests/FerryKitTests/TerminalTypingTests.swift` in full; `CodeRunner.swift` (reply, interrupt, confirm), `CodeControls.swift` (Bring here, controls, `iTerm`), `CodeService.swift` (`place`, `holdsAsk`), `ControlSession.swift` (dispatch, lock and permission checks), `CodeConversation.swift` (prompt entries), `Commands.swift`, `CodeDelivery.swift`, `CodeModel.swift`, `CodeSessionView.swift`, `CodeMacWords.swift`, the catalog's 41 new keys; `docs/design/terminal-typing.md` v2, `docs/lanes/tty/LEAD-NOTES.md`, `LOG.md`, `BRIEF.md`, `mutants.json`; `spikes/code-term/s15full/` (`serve.swift`, `s15full.py`) and `spikes/code-term/out/` (`full/run-s15full.txt`, screen captures, sim screenshots); `docs/reviews/tty-design-review.md`. Nothing built or run; iTerm, the apps and the simulator not touched.

`ITermWriter.swift` and `TerminalTyping.swift` were being changed by the probe lane while I read them (saved 05:26 to 05:28). Line numbers are from the 05:42 state. Gate 3 is reviewed as the design of the probe (lead note 05:21) and the probe code present at 05:42.

**Verdict.** The channel is sound: every value reaches AppleScript as a parameter, every session-touching handler re-checks the tty in the same call, and a stale window or tab fails instead of landing elsewhere. The exact-box check and the command-list check before Enter are well built and well tested. The serious problems are around waiting. Gate 0 moved the wait for the end of a turn into Ferry Host, and the wait now holds the session's lane, so Interrupt cannot run while a reply waits and fires minutes later on the wrong turn (F1). Bring here waits the same way after the phone has given up (F2). The waits share one timer and end on any unreadable screen (F3, F4). The probe can leave its `x` in the owner's words (F5). Several writes skip the gates the Enter has (F6, F10), and several exits leave Ferry's text in the owner's box while the phone is told otherwise (F9).

**Counts:** P0 1, P1 6, P2 16, P3 15.

---

## P0

**F1. P0. Interrupt cannot run while a reply waits for the turn to end, and its Esc later stops the turn Ferry's own reply started.**
Where: `ITermWriter.swift:55-61` (`onLane` runs the whole body with `q.sync`), `:371-373` (`type`, including `waitForGates`, inside the lane), `:482-483` (`interrupt` on the same lane), `:496-500` (`working()` then Esc); `CodeRunner.swift:588-601`; phone `CodeModel.swift:797` (45 s timeout).
Case: Claude is in a long turn. The owner sends a correction from the phone (the reply waits on the lane for gate 0, the phone hears "queued") and presses Interrupt to stop the turn. Interrupt queues behind the reply on the same lane, so the turn is never interrupted, and the phone gives up after 45 s. Minutes later the turn ends by itself, the reply is typed and entered, a new turn starts, `type` returns and frees the lane, and the old Interrupt runs: `working()` is now true for the new turn, so one Esc goes out. Claude Code puts the reply back in the box (S15 runs 1 and 2), Ferry takes it out as `.putBack`, and that result goes to a phone request that already timed out. Meanwhile `confirm` reports the reply "delivered". The owner sees the reply delivered; Claude never acts on it. This is the common flow "send a correction, then interrupt", and with the background path Interrupt works at once because Claude Code itself queues the typed reply. The same lane also blocks Bring here and the mode behind a waiting reply.
Fix: never hold the lane while waiting. Run `waitForGates` outside the lane (or release it between polls) and take the lane only for the write sequence that follows. Let Interrupt go ahead of, or cancel, a reply that is still waiting. Give every write a deadline taken from the phone's request (45 s for Interrupt) and drop it once the phone has given up. Check `allowed()` right before the Esc (the Interrupt `Checks` pass `{ nil }`).

## P1

**F2. P1. Bring here during a turn waits up to 10 minutes in silence, and `/bg` lands after the phone has given up.**
Where: `CodeControls.swift:169-171` (`allowed: { nil }`, no `notify`), `ITermWriter.swift:245` and `TerminalTyping.busyLimit` (600 s); phone `CodeModel.swift:1262` (60 s).
Case: Bring here while Claude works. Gate 0 holds `/bg` until the turn ends. The phone times out after 60 s and shows a failure; minutes later the session moves to the background anyway. During the wait neither Steer nor the lock is re-checked, so a Mac locked or a phone revoked meanwhile still gets its `/bg`. The design (CODE-TTY-13) says `/bg` while Claude works is allowed (docs-agent-view.md line 443).
Fix: either let `/bg` skip gate 0 (Claude Code supports it mid-turn; keep gates 1 to 5 and the box check), or fail at once with "Claude is working. Bring it here when the turn ends." Pass the real `allowed` from ControlSession, as replies and controls do.

**F3. P1. One timer for every kind of wait, so a reply that waited for a long turn fails at once on the first question or draft.**
Where: `ITermWriter.swift:230` (`started`), `:265-269` (`waited` goes into `HoldFacts`), `TerminalTyping.swift:447-456` (`hold` compares the same `waited` with 120 s for asking and draft, 600 s for busy).
Case: a reply sent 3 minutes into a turn. The turn ends with a permission prompt: `waited` is already 180 s, so `hold` returns `.fail(.asking)` on the first look and the phone gets "Claude was still asking something after 2 minutes", which is false. The same happens to a draft (or a probe-found draft) after any busy wait over 2 minutes. The background path gives questions their own 10 minutes.
Fix: one start time per reason (asking, busy, draft, typing), reset when the reason changes; a unit test where `busy` for 300 s is followed by `asking`.

**F4. P1. Any screen that is not the prompt box ends a wait at once, even while Claude is busy or asking.**
Where: `ITermWriter.swift:253-257`.
Case: a reply waits for a turn to end. At one poll the screen reads as an obstacle: the owner opened Ctrl+O to watch the turn, Claude Code drew more than four footer lines while busy, a redraw was caught half-way, or a question drawn in a way the reader names `.menu` or `.unknown`. The reply fails with "The transcript view is open…" or "Ferry can't see Claude's prompt…" instead of waiting. Gate 2 matters only right before a write; CODE-SAY-1 says replies wait behind questions.
Fix: when `busy` or `asking`, treat any obstacle as a reason to wait (notify once); judge obstacles only at rest. Keep failing at once at rest.

**F5. P1. The probe can leave its `x` in the owner's words (design and the 05:42 code).**
Where: `TerminalTyping.swift:240-244` (`look`), `:266-276` (`probe`, `:267` returns `.other` whenever the command list shows), `ITermWriter.swift:274-275` (probes whether or not the session is current), `:335-338` (`.other`: no Backspace, "left as it is"), `:103` (`probeChanged`); `TerminalTypingTests.swift:423-424` asserts the `/bg` to `/bgx` case reads `.other`.
Cases:
- (a) The owner left a slash command in the box ("/comp"). Claude Code's command list shows, so the box is surely his draft, yet `look` says `.probe`. After the `x` the list still shows, `probe` returns `.other`, no Backspace is sent, and his draft is now "/compx". Deterministic, every time. The same reasoning applies to a box starting with `!` and a box holding `[Pasted text #n …]` or `[Image #n]`: Claude Code's suggestions never look like that.
- (b) The session is iTerm's current one in the front app and the owner paused for 5 s while writing a draft. The probe types `x`, reads up to three times (0.12 to 0.87 s) and sends a Backspace. If he resumes typing in that window, the reading is `.other` and the `x` stays inside his text. A changed reading is probed again, up to six times per reply (`probeLimit`), so someone writing with pauses sees `x`s flash into his draft and risks one staying each time.
- (c) On `.other` the phone hears "Claude's prompt changed while Ferry checked it… Check it at the Mac." Nothing tells the owner that an `x` may now be in his prompt.
Fix: `look` returns `.draft` without a probe when the command list shows, the box starts with `!`, or the box holds a label. Never probe a session that is current in the front app: count an unclear box as a draft there and wait. In `probe`, accept "one `x` inserted anywhere" even when the command list shows, then Backspace. Say in the `.other` sentence that Ferry may have left one `x` in Claude's prompt.

**F6. P1. In the photo loop a held question breaks out of the loop and the words are pasted anyway; no paste re-checks gates 1, 4 and 5.**
Where: `ITermWriter.swift:395-419` (`if c.holds() { break }`, then `channel.write(p, Self.paste(words), …)`).
Case: a reply with photos. While a photo path is pasted and Ferry waits up to 5 s for its `[Image #n]`, a question arrives. The loop breaks, and the next line pastes the words into the session, seconds after the last full gate check, while the dialog is drawing or drawn. Without photos the words paste still runs with gate 1 last checked before the slow `claude agents` call (`:239` then `:240`). Under gate 0 a dialog needs a turn that started at rest without Ferry (a queued command, a background task notice, a scheduled prompt), so this is rare. What a paste does inside Claude Code's dialogs is not measured; a one-key reply such as "1" or "y" pasted into a numbered dialog is the case to test.
Fix: every paste goes through `channel.exclusive { process == foreground, keyboard quiet, !holds, allowed } then writeNow`, like Enter and the probe key. On `holds()` in the photo loop, take back what was pasted and restart the round.

**F7. P1 (unverified). Broadcast Input was never tested; if iTerm's `write text` honours it, the paste and Enter reach every pane in the group, shells included.**
Where: `ITermChannel.swift:92-107` (`writeTo`, `pressEnter`); design section 2 and Appendix A F12 list it for S15-full; `LOG.md` reports split panes only.
Case: the owner has Broadcast Input on for a window with Claude in one pane and a shell in another. Every gate reads only the target session. If the AppleScript write is broadcast, the shell gets the reply text and then Return, which runs it as a command.
Fix: test it on a test window with a shell pane before release. If the write is broadcast, use a write that iTerm does not broadcast, or refuse when broadcast may be on, and record the result in LOG.md either way.

## P2

**F8. P2. Take-back can delete the owner's newest characters, retypes when the box was emptied by someone else, and reports failure in auto mode.**
Where: `ITermWriter.swift:351-363`; `TerminalTyping.swift:343-365` (count at `:363`); `type` `:439`, `:467` (`continue` when `takeBack` returns true).
Cases:
- No keyboard or process check sits between the box read and the Backspaces. If the owner types between them (for example right after answering a dialog at the Mac and pausing 5 s), the Backspaces delete his characters first, the next pass sees only Ferry's prefix, removes it and returns "taken back". His keys are gone and the reply is typed again.
- The count is generous on purpose: the screen's scalars (wrap newlines included) plus every whitespace of Ferry's text again, plus every letter of each label. Each extra Backspace lands before Ferry's text. That is harmless only while the box held nothing else, which the race above breaks.
- `takeBack` returns true when it finds the box already empty without sending anything. If the owner pressed Enter on Ferry's text at the Mac, or cleared it, the round `continue`s and the reply is typed and sent a second time.
- In auto and plan mode Claude Code draws its suggestion again once the box is empty (the probe's `probeUndone` relies on this). That suggestion has no hint, so it is not `isEmpty`, it is not a prefix of Ferry's words, and take-back reports "could not take its words back" after it actually did.
Fix: read, check the keyboard and process, and write the Backspaces in one `exclusive` block; count exactly what Ferry pasted (one per label, the sanitised text's scalars), and let the loop's re-read handle the rest. Tell "emptied by Ferry" from "found empty": when found empty, look in the transcript before typing again. Pass the pre-paste box and count "reads as it did before the paste" as empty.

**F9. P2. Several exits after a paste leave Ferry's text in the owner's box, and the phone is told something else.**
Where: `ITermWriter.swift:397` and `:417` (a write fails after photos are in), `:408` and `:464` (take-back result ignored), `:438` (dialog path: the gate failure returns without a take-back), `:470-471` (Enter not sent: process or iTerm error).
Case: a dialog draws after the paste; while it is up the owner presses Cancel on the phone, the Mac locks, or the 2-minute limit passes. The reply fails with "Cancelled. Nothing was typed at the Mac." (or the lock or timeout sentence) while Ferry's words sit in the box under the dialog. When the owner next types at the Mac and presses Enter, Ferry's words go with his.
Fix: on every exit after the first paste, try take-back (best effort), and say in one sentence whether Ferry's words are still in Claude's prompt at the Mac.

**F10. P2. The checks right before Enter are not the freshest reads, and gate 6 is not among them.**
Where: `ITermWriter.swift:420-455` (box read, then `isCurrent` at `:447`, then `claude agents` at `:448`, then the exclusive block, which reuses the earlier `current`); compare `CodeRunner.swift:412` and `:473` (the background path checks `stillAllowed()` between photos and right before Enter).
Case: the box is read, then a `claude agents` process is spawned (hundreds of ms), then Enter. Anything that changes the box without a key-down in that gap goes out with the reply: dictation, a file dropped on the window, a mouse paste, Ferry's own phone keyboard (its injected keys leave the HID counter alone), or the owner's keys after `current` read false and he then switched to iTerm. A lock or a Steer revoke during photos and the final checks does not stop the Enter.
Fix: order the last steps as `claude agents` (gate 0), `isCurrent`, box read, then `exclusive { process, keyboard quiet for a short time whatever `current` says, holds, allowed, Enter }`. That also puts the box read, the second guard against a dialog, close to the Enter.

**F11. P2. The race that turned the feature on did not exercise the product writer or gate 0's remaining window.**
Where: `ITermWriter.swift:25-28`; `spikes/code-term/s15full/serve.swift:108-164` (`guardedReply`, a separate implementation); `spikes/code-term/out/full/run-s15full.txt` (C trials).
Case: all 12 gated trials stopped at gate 0 before any key, so they prove gate 0 saw a busy session, nothing about the paste-to-Enter guard. The guard itself rests on the 12 ungated C0 trials (one Enter sent, 204 ms before the hook). Neither set ran `ITermWriter.type` (its order of checks differs, see F10), and none started a turn at rest the way gate 0's remaining risk does (a queued command, a background task notice, a scheduled prompt). The trial text had no digits, so a one-key reply on a dialog was not covered.
Fix: re-run the race through the Debug host's writer (test hook) with a turn started at rest by a scheduled or queued prompt, plus a one-key reply case; keep the unguarded control.

**F12. P2. Each screen read pulls the whole scrollback, while the spec says the last 40 lines.**
Where: `ITermChannel.swift:85-90` (`contents of s`); spike captures in `spikes/code-term/out/full/screens/` run 721 to 758 lines; design section 6 and the principle 2 amendment.
Case: during a wait Ferry Host reads the session every 1 to 2 s, and each read brings the full scrollback of a real session into the process (unbounded with unlimited scrollback), including anything secret printed there. Nothing is logged, so this is a privacy statement that is not true as written, and a speed risk the gap numbers (taken on a fresh test window) do not show.
Fix: measure the read on a long session with large scrollback. Use a bounded read if iTerm offers one; otherwise amend section 6 to say what is read.

**F13. P2. Cancel belongs to the session, not the reply, and the phone only ever hears the first reason a reply waits.**
Where: `ITermWriter.swift:63-73`, `:374` (`clearCancel` when `type` starts); `CodeRunner.swift:329-333` (`notify` answers the phone only once).
Case: Cancel pressed while the reply is still queued in CodeRunner (behind an earlier one) is erased when its `type` starts, and the reply goes. A Cancel can also stop a Bring here. A reply that first waited for the turn (phone hears `.queued`) and then for a draft never shows the draft notice with Wait, Cancel and Type at the Mac (CODE-TTY-10).
Fix: carry a reply id in `CodeITermAction` and in the cancel set; send later wait reasons to the phone as an event or a note.

**F14. P2. `/exit`, `/quit`, `/logout` and `/bg` from the composer are typed, and the command check runs on the unsanitised text.**
Where: `CodeRunner.swift:320` (`commandKind(text)` before `sanitize`, without `terminalOnly`); `TerminalTyping.swift:60-69`.
Case: `/exit` ends Claude in the owner's window, which the phone otherwise refuses (Stop is hidden: "ending a session in someone's window is the window's job"). `/bg` typed by hand skips Bring here's flow and its delivery check reports "did not show". A reply that starts with a control character (`"\u{07}/model sonnet"`) is classed as words, sanitised to `/model sonnet`, and changes the account's default model (review r1 F15). Commands the session marks terminal-only are never passed in.
Fix: classify the sanitised text; refuse `/exit`, `/quit`, `/logout` for iTerm sessions; send `/bg` and `/background` to Bring here; pass the session's terminal-only list.

**F15. P2. Interrupt reports that the turn stopped when it did not.**
Where: `ITermWriter.swift:503-507`.
Case: after one Esc and 8 s, an empty or unreadable box returns `.stopped` even if `working()` is still true (an Esc read as the start of an escape sequence, for example). The phone shows "Esc sent. The turn stops; the session stays." The background path says "Claude did not stop. Try again".
Fix: after the wait, if `working()` is still true, return that failure (and still never send a second Esc).

**F16. P2. The vim refusal, which the probe now depends on, was proven only through a hook that skips the real check.**
Where: `ITermWriter.swift:171-180` (`testVimAccount` returns before the file is read); `TestHooks.swift:200`; `TerminalTyping.swift` `vim` (footer markers).
Case: in vim NORMAL mode the probe's `x` deletes a character of the owner's draft and the Backspace moves the cursor. The live check set `code-tty-vim`, so the `.claude.json` read never ran; whether NORMAL mode shows any footer marker is not recorded.
Fix: a host test that reads a temporary `.claude.json` with `"editorMode": "vim"`; record the NORMAL-mode footer from a test account; refuse when unsure.

**F17. P2. Type at the Mac now needs Steer.**
Where: `Commands.swift:171` (`.codeITerm` needs `.codeSteer`); `CodeSessionView.swift:115`, `:1044-1053`.
Case: a phone with the Mac keyboard and Apps but without Steer used to Type at the Mac through `activateApp`. On a Mac with the feature it now gets "This phone is not allowed to do that", and the menu still offers the button.
Fix: fall back to `activateApp` without Steer, or give `select` the permission Type at the Mac needed before.

**F18. P2. Shell-mode replies and `/clear` probably report "did not show" after they ran.**
Where: `CodeDelivery.swift:57-90` (`classify`); `CodeRunner.swift:499-528` (`confirm`).
Case: Claude Code likely stores `!cmd` as `<bash-input>cmd</bash-input>` (to verify), which `classify` does not match, so after the command ran the phone gets "The reply did not show… Check the session before sending it again" and the words back in the field; sending again runs the command twice. `/clear` writes a new transcript, so the watch on the old file fails and the session ref goes stale.
Fix: record both on a test session; match `<bash-input>` and the command line; handle `/clear`'s new session id.

**F19. P2. The `<pasted_content>` fix covers delivery only.**
Where: `CodeConversation.swift:108`, `:155`, `:178` (prompt entries keep the wrapper); phone `CodeModel.swift:595-600` (`settleQueued` compares trimmed text).
Case: a long reply shows on the phone with the raw `<pasted_content id="…">` tags, and if it waited (`.queued` or a wait outcome) its bubble never settles, because the transcript entry is not equal to the sent text. Background replies have the same problem.
Fix: unwrap in `CodeConversation` when building prompt entries; compare with `CodeDelivery.squash` on the phone.

**F20. P2. A session that moved ends the reply with "That iTerm window is gone."**
Where: `ITermWriter.swift:378-382` (one `place` per action, reused up to 10 minutes), `ITermChannel.swift:37-38` (the `.moved` doc says "locate it again"; nothing does).
Case: the owner reorders tabs or drags the tab to another window while a reply waits; every call fails as `.moved` and the reply fails with a false sentence.
Fix: on `.moved`, locate again by tty, require the same unique id, and continue.

**F21. P2. A reply that sanitises to nothing presses Enter on an empty box.**
Where: `CodeRunner.swift:311` (checks the unsanitised text), `ITermWriter.swift:376`, `:415-419`, `TerminalTyping.swift:318` (an empty expected text matches a blank or suggestion box as `.exact`).
Case: a reply made only of control characters passes the runner, types nothing, and Enter is pressed on Claude Code's suggestion. Whether Enter submits a suggestion is not measured; if it does, Claude runs its own suggested prompt.
Fix: refuse in `type` when the sanitised text is empty and there are no photos.

**F22. P2. If Claude Code ever shows its empty-input hint with text in the box, take-back fails open.**
Where: `TerminalTyping.swift:111` (`isEmpty` includes `isSuggestion`), `:318`, `:344`; `ITermWriter.swift:354`.
Case: today the hint goes away once the box holds text (S15-full evidence). On a version where it stays, a draft reads empty and gets Ferry's paste; the box check fails; `takeBack` sees `isEmpty` and returns "taken back" without sending a key; Ferry's words stay appended to the draft. The design promises "a changed Claude Code look fails closed" and only records the version.
Fix: after a paste, treat only blank lines as empty; gate the feature on the Claude Code versions it was proven on and fall back to Type at the Mac outside them.

**F23. P2 (to verify). A reply that ends in `@word` may open Claude Code's file list under the box.**
Where: `TerminalTyping.swift:154-197` (`read`), `ITermWriter.swift:442-443`.
Case: "look at @src/main.swift" is a common coding reply. If the paste opens the `@` list, the rows under the box make the reader say unknown, Enter is withheld and Ferry's words stay in the box with "Something else is in Claude's prompt". Other leading characters with a meaning in Claude Code (`#`, and any newer prefixes) are not checked either.
Fix: try it on a test session; if the list opens, end the paste with a space (the box check ignores whitespace) or recognise the list; check leading mode characters beyond `!`.

## P3

**F24. P3. Host sentences the phone cannot translate.** `CodeMacWords.swift` has no entry for `Say.notAllowed` (CODE-TTY-10 lists "Automation not allowed" in both languages), `Say.gone`, "iTerm did not take the text (error n).", "Claude Code does not offer that mode in this session…" and "Claude started asking something, so the mode was left as it was." They show in English on an Arabic phone.

**F25. P3. The Automation prompt's purpose text is out of date.** `FerryHost/Info.plist:20` says Ferry Host controls iTerm "to move a Claude Code session from an iTerm window to the background". It now types replies; macOS shows this text when it asks.

**F26. P3 (to verify). NSAppleScript is used on two threads.** The channel's comment says it is never used from two threads at once (`ITermChannel.swift:13-14`), but `NowPlayingReader` (`Apps.swift:149`) and restart and shut down (`CommandRouter.swift:152`) run NSAppleScript on the main thread at the same time as the channel's queue. Check Apple's rule for NSAppleScript across threads; if one thread is required, move those onto the same queue.

**F27. P3. iTerm can be launched by a race.** `ITermChannel.swift:202` checks `isRunning`, then `tell application id …` launches iTerm if it quit in between.

**F28. P3. Tests that would pass without their rule.** `onlyTheLast40LinesCount` (`TerminalTypingTests.swift:147-150`) passes with `suffix(tailLines)` removed. The take-back tests only bound the count from below (`:196`, `:205`, `:214`), so a count of `Int.max` passes; F8's over-count is untested. `holdDecisions` tests `locked`, which the writer never sets. No test reads a vim NORMAL footer. No mutant covers the host's gates (they have no unit tests; F16).

**F29. P3. Evidence does not match the current phone.** `spikes/code-term/out/sim/06-session-paper-ar.png` shows the Interrupt chip as a menu with a chevron; the code is a plain button "without a chevron". Night is not captured although files are named `05-after-night-en.png` and `07-session-night-ar.png` (LOG says so).

**F30. P3. Sentences that misdescribe.** Four question rounds end with "Claude was still asking something after 2 minutes" (`ITermWriter.swift:473`). History says "held until Claude's question is answered" for a gate-0 wait (`ControlSession.swift:399`). An editor or unknown screen after the paste is "Something else is in Claude's prompt" (`:442-443`). `.failed(n, _)` says "iTerm did not take the text" for reads too (`:119`). `.notFound` (no session with that tty, for example Claude under `script`) is "That iTerm window is gone".

**F31. P3. Dead code.** `enum Typed` (`:367`), `Say.putBack` (`:108`), `screenNow == nil` inside `if case .prompt = screenNow` (`:431`), `HoldFacts.locked` and the "The Mac is locked" branch (`:295`).

**F32. P3. Phone rough edges.** `lastSent` is one value for all sessions and `.putBack` carries no text, so an Interrupt in one session can fill the field with another session's words (`CodeModel.swift:134`, `:750`, `:797-806`). The first-time line returns on every launch (in-memory set, `:135`). `/%@ opens a menu in iTerm…` starts with a left-to-right command in an Arabic sentence; wrap it as `CodeWords.ltr` does elsewhere (`CodeModel.swift:1209`). The menu's Bring here does not set `openTerminalNext`, unlike the old panel. The Wait, Cancel, Type at the Mac row (`CodeSessionView.swift:777`) is three fixed buttons in one row; check it at 390 pt in Arabic and with large text.

**F33. P3. Interrupt while Claude asks presses Esc on the dialog.** `ITermWriter.swift:493` lets a dialog through and `working` counts `waiting`, so Interrupt rejects the permission prompt (as the background path does). Decide it and say so on the phone.

**F34. P3. A missing `claude agents` row counts as busy.** `ITermWriter.swift:245` (`?? true`) makes the reply wait up to 10 minutes and then say "still working". Fail at once with "This session is not running on the Mac."

**F35. P3. "Allow now" does nothing when iTerm is not running.** `HostController.swift:357-362` turns `ask` off silently. Say "Open iTerm first".

**F36. P3. Arabic under iTerm's bidirectional option.** The design's risk table says Ferry's text is taken back, but take-back reads the same reversed line and refuses, so the text stays and the sentence is `leftAlone`.

**F37. P3. One `claude agents` process every 1 to 2 s per waiting reply,** for up to 10 minutes (`ITermWriter.swift:240`). Poll less while busy, or wake on the hooks' Stop event.

**F38. P3. A suggestion redrawn differently after the probe's Backspace reads as `.other`** (`TerminalTyping.swift:280-287`), so the reply fails with `probeChanged` although nothing was left behind.

---

## Checked and found fine

- **AppleScript parameters.** One compiled script; window id, tab index, unique id, tty and text arrive as `psbr` handler parameters; no value is spliced into source; handler names are lower-cased. Every handler that touches a session fetches it by unique id under its window and tab and confirms the tty in the same call; `pressEnter` addresses the session by unique id alone, which iTerm does not reuse. A stale window id or tab index fails as `.moved` (no fallback loop over windows).
- **Running check and timeout.** `isRunning` before every event (apart from F27); every handler sits inside `with timeout of 5 seconds`; -1712, -600, -609, -903, -1743, -1744 map to sentences.
- **Right session.** The tty comes from the Claude process in the kernel, the place from its process tree; tmux and other terminals never reach the writer (their tty is not an iTerm session's, or the tree does not lead to iTerm). Split panes: the reply reached only the Claude pane in S15-full.
- **One global queue.** `sharedQueue` is static, so every iTerm Apple event of the process is serial; Enter, the probe key, Esc and Shift+Tab each run with their last checks inside `exclusive`. No deadlock found: `holdsAsk` inside `exclusive` syncs on CodeService's queue, which never calls the channel.
- **Sanitiser.** ESC, C0 (except newline and tab), DEL and C1 removed; CR and CRLF become newlines; a reply holding ESC was proven live. Photo paths are Ferry's own file names.
- **Exact-box check.** Whitespace-insensitive (wrapping), new image labels in order, one new `[Pasted text …]` label only, and with the command list open the selected row must be the typed command or one of its aliases. Tests for each, and the mutants for these rules are caught.
- **Gate 1 and Ctrl+G.** S15-full showed Claude stays the foreground group with Ctrl+G's editor open; gate 2's editor reading catches it, as the design expects.
- **Mode.** Footer read after each press, at most six presses, stops when back at the start, gate 0 and `holds` before each press, reports the mode read.
- **Lock and permission at dispatch.** ControlSession refuses `codeITerm` while locked (not lockable) and requires Steer; replies and controls pass `codeSteerRefusal` into the writer, checked at every poll.
- **Privacy in logs.** Host log lines carry the session prefix, counts and outcome words; no reply text and no screen text (apart from F12's reads in memory). The probe's log can carry an AppleScript error message about the key `x` only.
- **Older phones and Macs.** The welcome lists `codeTTY` only when the writer is on; the phone shows the composer only with it; `MacConnection` refuses `codeITerm` to a Mac without it and Type at the Mac falls back to `activateApp`. Phones built from 393a25a show no composer, palette or Interrupt for non-background sessions, so they never receive the new outcomes.
- **Strings.** All 41 new catalog keys have Arabic, and the phone's own new sentences are in the catalog.
- **Phone controls.** Session actions in Apple's `Menu`, the shell question in `confirmationDialog`, Stop, Remove, the model chip and the Terminal toggle hidden for iTerm sessions, the placeholder and first-time line as specified, `!` asked first.
- **`<pasted_content>` test.** `longPasteWrapperStillMatches` fails without the unwrap.
- **Automation.** `place()` reads permission without asking before the first event; macOS is asked only from the Set up window's button.

## Not checked

Nothing was run. Unverified points are marked in F7, F18, F21, F23, F26. I did not read the PRD-code build log, the hook installer or `HookServer`, and did not review the spike scripts beyond the race harness.
