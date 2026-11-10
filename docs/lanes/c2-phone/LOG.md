# Lane c2-phone: Ferry Code C2, the phone side

## CHECKPOINT (2026-11-10 14:53): lane done, c2-mac's contract notes applied
- State: phone side of C2 built (simulator Debug, BUILD SUCCEEDED 14:41, no new warnings in Code files) and checked against the Debug fixture on simulator 0D2AF19A, Paper and Night; driven with idb (send, facts, start, stop, paging, row to card to session, New from the list). Not run against a real Ferry Host (lane c2-mac owns that).
- Files: Ferry/Modes/Code/{CodeSessionView,CodeNewSheet}.swift (new); CodeModel, CodeView, CodeParts, CodeCards, CodeFixture (edited); Ferry/Connection/MacConnection.swift (`.codeEntries`, re-follow on welcome), Ferry/Modes/MainShell.swift (mode bar steps aside while composing). Scripts: docs/lanes/c2-phone/shot.sh. Shots: build/code-c2/phone/.
- Simulator: app terminated, appearance light, build/.sim-lock removed.
- Next (lead): run against the c2-mac host; Codex review; Arabic strings at C4.

## Log
- 13:56 started. Disk 11 GB free.
- 14:13 wrote CodeModel session state (open, read, follow, merge, continuedIn, say, interrupt, stop, started), CodeSessionView, CodeNewSheet, CodeParts additions, fixture replies.
- 14:19 xb.sh gen + simulator build: succeeded. One warning fixed (unused `branch`).
- 14:21 took build/.sim-lock; installed; shots 01 to 11.
- 14:36 fixes from the shots: a short conversation sat at the bottom with empty space above (alignment anchor now top, initial offset bottom); the running call showed twice (tool line and working line), now only the working line; code blocks in replies wrapped and lost indentation, now scroll sideways with a hairline.

## Decisions (Hatim away; each his to change)
- Session view lives inside Code mode, replacing the list (figure 08 keeps the top band and mode bar), not a sheet. Back is "‹ Sessions".
- Follow only while Code is on screen: leaving the mode sends `codeFollow(nil)`; coming back reads again and follows again. A reconnect does the same.
- After `codeFollow` succeeds the phone reads the newest 50 once more and merges, so entries written between the first read and the follow are not lost (the contract does not say where the Mac's follow starts).
- Entries merge by id and sort by time (stable). On `continuedIn`, only entries newer than the last one shown join, so a continued transcript that repeats history under new ids cannot duplicate it.
- A `.queued` reply leaves the field and shows as a pending "You · queued" block with "Waits until Claude's question is answered", until a prompt with the same text arrives in the entries.
- While the session has an open ask the field is replaced by "Waiting: Claude is asking you something" (tap opens the card); no typing into a session that is asking.
- Interrupt and Stop sit in one small menu chip above the field ("Interrupt or stop"), each with its confirmation; the chip hides for a stopped session.
- The mode bar steps aside while the composer has the keyboard (CodeModel.composing, read in MainShell).
- Type at the Mac knows iTerm and Terminal only (the brief's two bundle ids); any other place switches to the Pad with the keyboard and a notice to bring the window forward.
- New sheet: default folder is Home for an account with no trusted folder in its own list (Personal, per S8), else that account's newest folder. The account's own change for a folder is remembered (UserDefaults `codeFolderAccounts`), the last account used too (`codeLastAccount`). Untrusted warning before Start when the account's list marks the folder untrusted, or the account trusts nothing and the folder is not Home.
- The "not trusted" failure is recognised by its sentence ("not trusted"); the trust card shows the Mac's sentence.
- Not in the contract, so not on the sheet: effort, "runs in a worktree", "choose another folder" browsing (a typed `~/…` or `/…` path is offered instead).
- Running sessions in Resume open instead of resuming (`CodeStarted` built from the past session's ref).
- 14:38 to 14:41 fix round 2: the running call hidden wherever it is the latest tool line while working; Facts rows 44 pt; Start stays ink while starting; control notes say "Esc sent" / "Stop sent" (the Mac's `.done` is not proof it stopped; the list shows the state); short first page keeps loading older entries until the screen fills (onScrollGeometryChange alone never fired when the page did not scroll).
- 14:42 idb checks: typed and sent a reply (prompt appended, field cleared, mode bar hidden while typing); Facts sheet; Auto start came up in another mode and the session view said so; Stop menu, confirmation, note; paging with 8-entry pages loaded to the start on scroll; tapping a needs-you row opened the card over its session; back, then New opened with the last account and its newest folder.
- 14:43 reshot 03, 04, 05, 08 on the final build; app terminated; lock removed.
- 14:48 c2-mac's contract notes (relayed by the lead) applied: codeSay, codeInterrupt, codeStop, codeNew, codeResume wait 45 s; the catch-up read after codeFollow removed (the Mac's first codeEntries repeats the newest 20); a queued reply leaves on a `ferry-` error note and its text returns to an empty field; trust refusal recognised by kind `permissionMissing` (sentence kept as fallback); queued replies settle only on entries new to the phone, so a repeated old prompt cannot clear one. Paging already followed hasMore.
- 14:52 rebuilt (succeeded); idb: sent a reply that queued, then Ferry Host's error note arrived in rust, the queued block left and the text came back (shots 42, 43). App terminated, lock removed.
