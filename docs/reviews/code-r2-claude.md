# Ferry Code v0.6: review round 2, Claude alone

2026-11-10 06:11 +03. Hatim, 06:01: "dont do review audit rounds, just do it by yourself", so this round has no Codex and no review agent. Read: `docs/PRD-code.md` v0.6 end to end, every sketch caption, the sketch shots at 1176 and 390 px (`build/code-sketch-shots/v06/`), and the saved references in `docs/research/code/claude-code/` checked by grep (file and line given per finding). Count: P1 7, P2 10, P3 1.

## P1

**R2-1. Starting a session in Ferry's own terminal would put the trust dialog there.** CODE-NEW-2 runs `claude --bg` "inside a pseudo-terminal Ferry Host owns". From a terminal in an untrusted folder, `claude --bg` shows the workspace trust dialog; only "where no dialog can appear, such as in a script" does it exit with `Workspace not trusted` (docs-agent-view.md:516, :1078). CODE-ASK-7 and sketch 13 assume the second case. With a pseudo-terminal Ferry would hold a dialog it may not read (principle 2). Fix: NEW-2 starts `--bg` with no terminal (pipes); `claude --bg` hands the session to the supervisor, so nothing needs Ferry's terminal; spike S8 checks a trusted start and an untrusted refusal from Ferry Host's process.

**R2-2. Ferry's watching hooks would slow every session.** "By default, hooks block Claude's execution until they complete" (docs-hooks.md:4122). PostToolUse (CODE-LIN-1), TaskCreated and TaskCompleted (PROG-1), Notification, SessionStart (SET-4) and StopFailure (WATCH-5) fire in every session, on every tool call for PostToolUse, whether a phone is near or not. A slow helper start or a busy Ferry Host would delay all of Hatim's sessions. Fix: only PermissionRequest blocks; every other Ferry hook is `"async": true`, which exists for command hooks only (docs-hooks.md:4126), and the helper gives up after 200 ms on those. Spike S2 measures the per-tool-call cost with Ferry Host up, down and removed.

**R2-3. Removing Ferry Host would leave an error notice on every event.** A hook that cannot start is a non-blocking error, and on events such as PreToolUse it leaves a `<hook name> hook error` notice in the transcript (docs-hooks.md:793, :879). The hook points into the app bundle, so moving or deleting Ferry Host.app breaks every hook in every session of both accounts until someone edits `settings.json`. Fix (CODE-SET-7): Connect copies the signed helper to a stable path in `~/Library/Application Support/Ferry Host/`; when Ferry Host is moved, deleted or stopped, that copy finds no socket and exits 0 with no output, so sessions see nothing. Remove in Settings takes the entries and the copy out.

**R2-4. Lock-screen prompts rest on an entitlement Apple may refuse, while the spec already has a better path.** CODE-NOTE-2 delivers at home through Local Push, which needs the `app-push-provider` entitlement (risk 11). Yet CODE-PROG-12 and WATCH-4 already have Ferry Host send ActivityKit pushes to Apple itself with Hatim's push key. The same key sends ordinary alert pushes. If the alert's content is encrypted to that phone (a key agreed over the Noise link) and decrypted on the phone by a notification service extension, Apple carries only ciphertext, at home and away, with no entitlement beyond the paid team's push capability. Only answering from away still needs the relay. Fix: NOTE-2 becomes Mac-sent encrypted alerts (L, gated by spike S13); Local Push moves to Later (useful only when the home line has no internet); S5 is dropped; PROG-12 moves to L because WATCH-4, an L row, depends on it; principle 6, section 3, the non-goals, 6.10's freshness line, the risks and the sketch follow.

**R2-5. Typed replies and options on the lock screen run without unlocking.** NOTE-2 requires unlock only for Allow. NOTE-5 adds Deny and tell Claude, Other and Reply on Done as typed replies, and question options as actions. With permissions skipped, a typed reply is a command (review r1 F2). Fix: every notification action except Deny needs an unlocked phone (Apple's `authenticationRequired` action option; the name comes from Apple's API reference and is not in the saved pages, so spike S13 confirms it). Island and widget buttons need nothing extra: "On a locked device, buttons and toggles are inactive and the system doesn't perform actions unless a person authenticates and unlocks their device" (widgetkit_adding-interactivity-to-widgets-and-live-activities.txt).

**R2-6. A Watch double tap would press Allow.** "When someone performs a Double Tap gesture while viewing a notification on Apple Watch Series 9 or Apple Watch Ultra 2, the system invokes the first nondestructive action" (usernotifications_declaring-your-actionable-notification-types.txt). Sketch 15 lists Allow first. Fix: Deny is the first action on every approval; Allow follows (and still needs unlock, R2-5).

**R2-7. "Nothing is stored on the phone" is not true of the surfaces, and work names reach the Lock Screen.** Section 10 says nothing is stored beyond the open screen, but widget snapshots, the Live Activity and delivered notifications hold titles, steps and commands where anyone holding the phone can read them, including HUMAIN client work in StandBy at the desk (sketch 25 shows "Intake form review"). Fix: section 10 lists what each surface keeps and for how long; new CODE-ISL-6: commands and diffs never appear on Lock Screen widgets or the Live Activity; a per-account switch "Titles on the Lock Screen", on for Personal and off for HUMAIN, which then reads "HUMAIN · 1 needs you · step 4 of 8"; notifications follow iOS's own Show Previews; Controls redact while locked, as Apple suggests (widgetkit_controls.txt: "redact the text in a control when the device is locked").

## P2

**R2-8. No single list of the hooks Ferry installs.** PermissionRequest, Notification, PostToolUse, PermissionDenied, SessionStart, TaskCreated, TaskCompleted, StopFailure are spread over ten features; the preview the owner approves (SET-2) has nothing to be checked against. Fix: CODE-SET-9, one table: event, matcher, blocking or async, what it feeds.

**R2-9. The socket check runs one way.** SET-7 has the helper check Ferry Host's signature; risk 4 says both ways. Without the second check, any local process can connect and post a fake prompt. Fix: Ferry Host checks the connecting helper's signature from its audit token too.

**R2-10. Polling with nobody looking.** LIST-1 polls `claude agents --json --all` for three folders every 10 s even with no phone connected. Fix: poll only while a phone with the Claude Code grant is connected or a watchdog runs; hook events cover the rest; S9 measures the cost.

**R2-11. Interactive sessions have no Done.** LIST-3 and LIST-4 group by Done, but rows in a terminal app have no `state` and show only Working, Needs you or Idle (LIST-6). Fix: the Done group holds background sessions that finished ("Finished") and terminal sessions back at their prompt after a turn ("Turn finished · at its prompt"), with the same tick.

**R2-12. The step count can go backwards.** Claude adds tasks as it learns; "4 of 8" becomes "4 of 10" and the percentage drops. Fix (PROG-1): the bar grows, a "+2 steps" note shows once, and the ring never animates downward without that note.

**R2-13. Working memory needs the window size.** PROG-5 computes a share of the context window; the window depends on the model (the `[1m]` variants have a million tokens). Fix: the window comes from the model in the transcript; an unknown model shows tokens used, with no percentage.

**R2-14. The non-goals forbid what PROG-6 does.** "Changing Claude Code's settings beyond Ferry's own hook entries" against PROG-6's MCP server entry and CLAUDE.md line. Fix: the non-goal names all three, each added on the owner's click, shown first, removable.

**R2-15. The test plan still tests the HTTP design.** "A token missing or wrong at the listener" (section 13). Fix: a peer that fails the signature check at the socket, either way; the helper with Ferry Host stopped, moved and deleted.

**R2-16. The plain `~/.claude` folder has no name.** CODE-SET-1 lists its sessions but the switch has only Personal and HUMAIN. Fix: it shows as "Default" with its own sign-in type; its sessions can be read and answered; starting there is offered only if Hatim adds it as an account.

**R2-17. A countdown on the island would freeze without updates.** ISL-2 shows "1:42". Fix: the island uses the system's own timer text, which counts on the phone by itself; S10 confirms it in the compact and minimal presentations.

## P3

**R2-18. Numbering.** Section 11 runs 1 to 10, 12 to 15, then 11; section 7's screens run 18, 21, 20, 19. Renumbered.

## Considered and kept

- Words as the default for Apple's push: kept Counts only (section 14, call 5).
- Dropping the Terminal tab because Screen exists: kept. Screen at phone size cannot be typed into comfortably; the terminal has the key row and follows the phone's size.
- Allow on top inside Ferry's own card (CODE-ASK-10) against Deny first in notifications (R2-6): both kept. Inside Ferry the keyboard is closed and taps are delayed 0.4 s; the Watch double tap has no such guard.
