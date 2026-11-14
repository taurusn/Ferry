# Ferry Code: checkpoint

Rewritten at every step. A fresh session resumes from here, then `docs/HANDOFF-code.md` for the wider context.

## North star for this stretch: milestone C1 (started 2026-11-10 12:37)
Hatim, 12:2x: "I won't do any action, so you need to work all by yourself. I want to see this new feature soon as possible", then "You have all permissions to control my laptop, do whatever you want, run the scripts". Read as the go for C1 and as away-mode: no questions, decide, record, continue. Commits and pushes still wait for his explicit go.

| # | Clause (PRD-code section 12, C1, plus his kick-start) | Status | Evidence |
|---|---|---|---|
| 1 | FerryKit: `code` commands and events, Claude Code permission bits, tests pass | **Done** | `Wire/Code.swift`; 252 tests pass |
| 2 | Ferry Host: finds `claude` and the accounts; Connect and Remove write through the settings symlink, backed up, key order kept | **Done on test files**; Connect on his shared file is **his click** (the safety check refused it from a script, 13:28) | `HookInstaller.swift`; Settings, Claude Code, Connect… shows the preview |
| 3 | The signed helper, the owner-only socket, signature checks both ways, fail-open | **Done** | codesign ids and team; `fake_peer.py` refused; fail-open with the host stopped: terminal asked in 4.0 s, no hook error |
| 4 | Watcher and withdraw | **Done** | withdraw 0.25 s and 0.50 s; the transcript's duplicate tool results handled |
| 5 | Policy | **Done**; Claude Code for his iPhone is **his switch** (refused from a script, 13:31) | `CodeService.answer`; Steer and locked rules |
| 6 | Phone list and cards, withdraw shown | **Done, live on the simulator** | `build/code-c1/live/` |
| 7 | Exit-test cases on real Haiku sessions | **Done**: Default 7/7, HUMAIN 7/7, Personal 3/3 headless, plus approval and two-question form by tap | `spikes/code-c1/out/` |
| 8 | 200 races, 0 double answers | **Done**: 200/200, 0 doubles, account matched 200/200 | `out/default-race/result.json` |
| 9 | His real settings: skip mode and two PermissionRequest hooks | **Done** with his settings and hooks loaded and Ferry's added for the session | `out/real/result-skip.json`, `result-failopen.json`, `debug-permissionrequest.txt` |
| 10 | Review, fixes, vault, checkpoint | **Done** (Claude alone): list reads only with a phone, decided-copy watch, second phone wording, HEAD and Home | PRD Appendix C |

**C1 is closed.** Installed 13:32: Ferry Host in /Applications, Ferry on Eight. Two clicks are Hatim's (both by design the owner's at the Mac): Ferry Host, Settings, Claude Code, **Connect…**; and in Phones, his iPhone's **Claude Code: see and answer** (and steer if he wants). Until then his phone's Code tab says which one is missing.

## Decisions taken while he is away (12:30)
- The six section 14 calls stand.
- C1 reviews: Claude alone (speed; his 06:01 rule).
- Nothing committed (no explicit commit go).
- Disk: cleared rebuildable caches (uv prune 3.6 GB, bun 2.9 GB, npx, Granola updater): 2.1 to 4.9 GB free and rising.

## Lanes
- Main (this session): FerryKit, the helper, Ferry Host.
- One forked lane for the phone UI once the FerryKit messages are fixed. One xcodebuild at a time through `scripts/lanes/xb.sh` (mkdir lock).

## Stretch 2: milestone C2 (started 2026-11-10 13:52)
Hatim, 13:5x: "why did you stop?" after C1 closed: the stopping test is the feature in his hand, not the milestone. C2 started without waiting.
- Lead (this session, 67% context at 13:52, hand-off at 80%): coordination only. FerryKit C2 contract written and tested: `Wire/CodeSession.swift`, C2 cases in `Commands.swift` (252 tests pass).
- Lane **c2-mac** (fresh agent): brief `docs/lanes/c2-mac/BRIEF.md`, log `docs/lanes/c2-mac/LOG.md`; conversation, follow, reply through attach with the S3 guard, interrupt, stop, new, folders, history, resume, policy, test hooks, exit test `spikes/code-c2/c2.py`, then Ferry Host to /Applications.
- Lane **c2-phone** (fresh agent): brief `docs/lanes/c2-phone/BRIEF.md`, log `docs/lanes/c2-phone/LOG.md`; session view, composer, Type at the Mac, New and Resume sheet, fixtures, shots in `build/code-c2/phone/`.
- Then the lead: live phone check on the simulator against the test host, install on Eight, PRD Appendix C, vault.

| # | C2 clause (PRD section 12) | Status |
|---|---|---|
| 1 | A session started from the phone in a fresh folder writes the expected files | **Done**: lane case (a) and by tap 15:00 |
| 2 | A reply mid-task shows in the transcript once | **Done**: lane case (b), (c) the guard; by tap, one prompt entry |
| 3 | Conversation view, interrupt, stop, resume on the phone | **Done**: view and stop by tap; interrupt and resume in the lane's cases |

**C2 closed 15:01.** Ferry with C2 installed on Eight; Ferry Host C2 in /Applications. Next: C3 (the terminal) or Hatim's call.

## Stretch 3: milestone C3, the terminal (lane c3, 15:02 to 15:42)
One fresh lane, brief `docs/lanes/c3/BRIEF.md`, log `docs/lanes/c3/LOG.md`; Hatim away (decide, record, continue).

| # | C3 clause (PRD section 12, CODE-TERM-1 to 3) | Status | Evidence |
|---|---|---|---|
| 1 | The phone shows the attached session | **Done**: Terminal tab on a real Haiku background session (HUMAIN), 53x34 portrait; its screen equals an independent `claude attach` drawn by pyte except Claude Code's "← for agents" hint, which it hides once something is typed | `spikes/code-c3/out/final/05-portrait.png`, `11-portrait-after.png`, `compare.json` (31/32, 17/18) |
| 2 | Types into it | **Done**: a prompt typed with the iOS keyboard into the phone's terminal and Return from the key row: one prompt entry in the transcript, Claude answered | `out/final/07-typed.png`, `09-sent.png`, `transcript-5ba998b3.jsonl`, `result.json` |
| 3 | Rotates | **Done**: landscape 97x20 with a slim header; keyboard up 53x40; back to 53x34; each a TIOCSWINSZ that attach redrew at | `out/final/12-landscape-upright.png`, `hostlog-term.txt` |
| 4 | Leaves without stopping it | **Done**: leaving the tab detached (attach reaped); `claude agents` shows the session done/idle, same pid | `out/final/result.json`, `hostlog-term.txt` |
| 5 | Emulator good enough for Claude Code, never stops | **Done**: FerryKit `Terminal/` (no packages); captured attach bytes replayed: 706 of 706 lines equal to pyte at 27 checkpoints; 15 new tests (267 pass) | `spikes/code-c3/out/replay-compare.txt`, `FerryKitTests/TerminalTests.swift` |
| 6 | Mac channel: account environment, size from the phone, never stalls, Terminal needs Steer and Answer, never while locked, one per phone, closes on revoke | **Done**; lock and revoke closing are built, not exercised on a run | `FerryHost/Code/CodeTerminal.swift`, `ControlSession.swift`; `spikes/code-c3/out/mac/result.json` |
| 7 | Wire gated for older peers | **Done**: frame 0x70 and three commands only after `codeTerm` in the welcome; the Mac sends terminal frames only to a phone that opened one | `Wire/CodeTerminal.swift`, `MacConnection.run`/`sendTerminal` |

**C3 closed 15:42.** Ferry Host (Debug, no test hooks) in /Applications and open; Ferry installed on Eight (launch refused: the phone was locked). His click: Ferry Host, Settings, Phones, his iPhone's **Claude Code: terminal** (with Answer and Steer). The simulator phone's grant is back to Answer and Steer. Test sessions stopped and removed; `~/Desktop/.ferry-c3` removed. Nothing committed. Arabic for the new phone strings waits for C4 with the rest of Code's strings.
- 15:45, the lead's extra: the New sheet no longer defaults to Home (Claude Code trusts Home one session at a time); each account opens on its newest other folder, and Home shows disabled with the reason. Checked with the fixture on the simulator (`spikes/code-c3/out/home/`); in the build on Eight.

## Stretch 4: milestone C4 and the items before Hatim's own use (lane c4, 16:17 to 17:40)
One fresh lane, brief `docs/lanes/c4/BRIEF.md`, log `docs/lanes/c4/LOG.md`; Hatim at the Mac but asking for autonomy (decide, record, continue).

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | CODE-NOTE-1 banner and CODE-LIST-5 chip | **Done, live**: a real HUMAIN ask while the phone was on Pad showed the banner once and the chip; the chip opened the oldest card; Allow once moved on to the next | `build/code-c4/live/01-banner-pad-en-light.png`, `sheet-a.png` |
| 2 | CODE-HOST-4 History | **Done, live**: answers, reply, start, resume, stop, interrupt and terminal opens, refused ones too, with phone, account, session, tool, input digest, decision, time (`code-history.json`, 30 days); Settings lists them | `build/code-c4/live/21-mac-code-history.png` (drawn offscreen by a Debug hook) |
| 3 | Phone Settings: Claude Code (read only) and Bottom bar (figure 05) | **Done** on the fixture: five slots in the owner's order, drag to reorder, Layouts in More with Pin to bar, the pin asks which mode moves to More | `build/code-c4/shots/22-settings-code-*`, `16-bottom-bar-*`, `sheets/pin.png` |
| 4 | A send during a reconnect | **Done, live**: Ferry Host stopped and restarted around a Send; the phone waited 1.16 s and the reply went once (transcript); found and fixed the composer staying in "sending" after a reconnect | `build/code-c4/reconnect/result.json`, `2-after.png` |
| 5 | Arabic | **Done**: 368 new phone strings and the Mac's Code sentences (MacWords, through the catalog); commands and paths left to right; Claude's prose in its own direction | `docs/lanes/c4/ar-code.json`, `docs/loc/ar-translations.json` (680), sheets `ar-*` |
| 6 | Night | **Done**: every Code screen; Settings rows and the bar page title fixed | sheets `*-dark-*` |
| 7 | Lock-screen alerts (CODE-NOTE-2) | **Waits on Hatim's APNs key (.p8)**; spike S13 not started, no push path built | |
| 8 | Exit test | **Simulator part done**: 21 fixture screens x Paper, Night x English, Arabic (84 shots), live list, session and terminal in all four; measures on the simulator against the real Mac, 8 each: prompt to card 53 to 72 ms (target p95 500), tap to answer 3 to 14 ms (300), withdraw 96 to 242 ms (1,500). **iPhone measures: Hatim's checklist** `docs/lanes/c4/IPHONE-CHECKLIST.md` | `build/code-c4/shots/`, `sheets/`, `live/`, `measure/result-run5.json` |
| 9 | Grant off, install | Simulator phone's Claude Code grant **off** (the test hook dropped an empty list until fixed); Ferry Host (Debug) in /Applications and open; **Ferry on Eight: built, install waiting for Eight to be reachable** (devicectl: unavailable at 17:35) | `build/code-c4/install-eight.txt` |

**C4 closed on the simulator; its iPhone half is Hatim's.** Nothing committed. Test sessions stopped and removed; `~/Desktop/.ferry-c4` removed. The test phone keeps Follow focus off (so no test tap can type into his front app).

## Next step (rewritten 20:25 by lane rest)
Hatim, at the Mac: (1) plug in Eight and run the install command in Stretch 5; (2) Settings, Claude Code, Progress tool, Add… if he wants Claude to report progress; (3) the 15-minute check `docs/lanes/c4/IPHONE-CHECKLIST.md`, now with the palette, the chips, Bring here and the status table; (4) his APNs key (.p8) for lock-screen alerts and the island (spikes S10, S13); (5) commit go for the lane rest work (nothing committed since `456cc34`).

## Next step (17:40, before lane rest)
Hatim, at the Mac, in this order: (1) Ferry Host, Settings, Phones, his iPhone: Claude Code see and answer, steer (terminal if wanted); (2) the 15-minute check `docs/lanes/c4/IPHONE-CHECKLIST.md`; (3) his APNs key (.p8) for lock-screen alerts (spike S13); (4) commit go for the Ferry Code work (C1 to C4, nothing committed). If Ferry is not yet on Eight: plug it in and run `xcrun devicectl device install app --device 00008130-000E719C2E3A001C build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app`. Personal's sign-in ends 11-12 to 11-15 (`claude auth login` under Personal).

## On Hatim's iPhone (2026-11-10 18:04)
Ferry with C1 to C4 installed on Eight at 17:58; his four Claude Code switches on; a real HUMAIN question answered from his phone (Ferry Host log 18:04:54 `answered by iPhone`, transcript `accept, source: hook`, reply "ANSWER Yes"). Still open on the device: the rest of `docs/lanes/c4/IPHONE-CHECKLIST.md`.

## Stretch 5: lane rest, what needed no one's hands (18:08 to 20:25)
One fresh lane, brief `docs/lanes/rest/BRIEF.md`, log `docs/lanes/rest/LOG.md`; the home line dropped 18:40 to 19:19 and about 19:25 to 19:40.

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | Review of C1 to C4, P0 and P1 fixed and proven | **Done**: no P0; R1 (a repeated ask withdrawn at once) and R2 (a queued reply typed after Steer was revoked or the Mac locked) fixed and proven; R3, R4, R5, R6 fixed; R7 to R13 (P3) open | `docs/reviews/code-c4-review.md`; `spikes/code-rest/watch/run.sh`; `c1.py humain` 8 cases incl. `repeat`; `c2.py` revoke, c, b, d, a, f, e; `mac_term.py`; race 31/31 |
| 2 | Bring here, slash command palette, quick controls | **Done, Mac side proven on real sessions; phone checked on the fixture** | `spikes/code-rest/bring.py`, `controls.py`; shots `build/code-rest/shots/01` to `08`, `30`, `33`, `34` |
| 3 | Where the work is and the watchdog, without push | **Done**, the MCP tool proven on a real session; 10-minute paths not exercised | `spikes/code-rest/progress.py`; shots `10` to `13`, `31`, `32`, `20` (Mac Settings) |
| 4 | Anything else marked L | Not reached (see below) | |

**Installed (20:23):** Ferry Host (Debug, no test hooks) in /Applications and open. **Ferry on Eight: built, not installed** (devicectl: no device at 20:24): `xcrun devicectl device install app --device 00008130-000E719C2E3A001C build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app`. Nothing committed.

**His clicks:** (1) Ferry Host, Settings, Claude Code, **Progress tool, Add…** (the MCP server per account and one CLAUDE.md line naming `mcp__ferry__report_progress`); (2) the first **Bring here** makes macOS ask at the Mac whether Ferry Host may control iTerm.

**Left, and why:** pushes through Apple (alerts, Live Activity, island, Lock Screen, CODE-WATCH-4, CODE-PROG-8, 9, 11, 12) need his APNs key; the watchdog's reminder to Claude (CODE-WATCH-7) not built; the Linen loop needs Linen 2.1; widgets, controls and the island need the device; the phone screens of items 2 and 3 were not tapped against the live Mac. Not reached from item 4: CODE-ASK-7's Trust in the terminal from the phone, CODE-NEW-1's effort and worktree on New, CODE-HOST-3's pill check, CODE-SET-4's "Answer this one at the Mac" for policy-blocked sessions.

## Lane phonefix: Hatim's two iPhone bugs (20:27 to 20:58)
Keys inside a Code session now types where the session takes typing (reply, terminal, or Type at the Mac) instead of blind into the Mac; Code fields close the Mac keyboard; the Mac key row echoes what was typed. The switcher shows for every session; a terminal-app session's Terminal side offers Bring here (iTerm) and Type at the Mac. Log `docs/lanes/phonefix/LOG.md`, PRD-code Appendix C "Lane phonefix". Ferry for iPhone built; install on Eight: see that LOG's CHECKPOINT. Nothing committed.

**APNs key (2026-11-11 10:36):** "Ferry code" key ND8QW9Q7QF (team 2U8YZJV343, APNs Sandbox & Production plus DeviceCheck) is at `~/Library/Application Support/Ferry Host/apns/AuthKey_ND8QW9Q7QF.p8` (600). Spike S13 is unblocked. Details are in `docs/lanes/apns/KEY.md`.

## Push key in place (2026-11-11 10:37)
APNs key ND8QW9Q7QF (team 2U8YZJV343, Sandbox and Production, team scoped; Hatim also ticked DeviceCheck) at `~/Library/Application Support/Ferry Host/apns/AuthKey_ND8QW9Q7QF.p8` (600 in a 700 folder; never in git or the vault; `docs/lanes/apns/KEY.md`). Items above that wait on the key are unblocked: **next is the push path** (CODE-NOTE-2 alerts encrypted to the phone with a notification service extension, CODE-PROG-12 Live Activity updates, spike S13), then the Dynamic Island and widgets (S10, with the iPhone in hand). Also open: commit go for the work after `456cc34`; Progress tool Add… in Ferry Host; the on-iPhone checklist `docs/lanes/c4/IPHONE-CHECKLIST.md`.

## Lane push: the push path (2026-11-11, 10:42 to 11:47)
One fresh lane, brief `docs/lanes/push/BRIEF.md`, log `docs/lanes/push/LOG.md`, spike record `docs/spikes/code-s13-push.md`.

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | Alerts sealed to the phone (CODE-NOTE-2) | **Done, live on Eight**: Ferry Host sends to Apple itself (ES256 token from the .p8, HTTP/2, sandbox); X25519 + HKDF + ChaChaPoly per alert, Mac's static key in the agreement so only this Mac can seal; the extension shows "Claude wants to remove files", "<session> · HUMAIN", the command | Ferry Host log 11:01:46, 11:03:39, 11:10:10, 11:31:10 (`push alert ... status=200`); `spikes/code-push/out/sim/01` |
| 2 | Actions Deny, Allow once, Open in Ferry; all but Deny need unlock | **Done**; Deny from the notification **on Eight with Ferry closed** (11:10:50, one-shot, transcript denied); **Allow once from the notification's menu on Eight (Wi-Fi, Ferry closed) at 18:42:09** (phone unlocked; no Face ID prompt, as iOS does for an unlocked device; the locked-phone path with Face ID is not yet seen on the device), transcript accept | `out/sim/02`; `out/session-k1.txt`, `k2.txt` |
| 3 | Out of reach, forged push, removal | **Done on the simulator**: "Not sent: your Mac is out of reach"; a forged box shows one plain line with no actions; answered alerts removed by a background push | `out/sim/03`, `04`; `fakepush.swift` |
| 4 | Live Activity and island (CODE-ISL-1, 2, 4, 6, CODE-PROG-12) | **Built; live on Eight's side of the Mac** (token registered 11:30:07, priority 5 updates `status=200` on change and every 45 s); drawn on the simulator: Lock Screen rows by shape, "as of", compact square and count | `out/sim/05`, `06`; log `push activity update` |
| 5 | Owner's choice per account (CODE-PROG-12) | **Done**: Mac Settings, Claude Code, "Lock screen through Apple": Off / Counts only (default) / Words per account (`push.json`) | `out/mac-settings-push.png` |
| 6 | Island buttons (S10) | **Not built**: CODE-ISL-3 wants the command in the expanded island, which cannot come through Apple (content readable); a decision for review | `docs/spikes/code-s13-push.md` finding 1 |

**Installed:** Ferry Host (Debug, this build) in /Applications and open (11:26); Ferry on Eight (11:27). Alerts for Allow once at 11:36, 11:48 and 12:01 went unanswered and were let go after 10 minutes, removed by push. **Crash fixed** (12:00): the action handler's completion came off the main thread and UIKit aborted after each action (Hatim saw it on the simulator at 10:54:49); now on the main thread, proven on the simulator, on Eight since 11:48. Test folder removed. Nothing committed.

**Next:** Allow once from the alert's menu on Eight (press and hold, not tap); the S10 decision (island buttons without the command); commit go.

## New lead (2026-11-11, from 18:53; session 14919138, Personal)
Resumed from `docs/HANDOFF-code.md`. The old lead exited at 18:53:36, which killed lane push mid-watch; the tap fix had not been started.

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | Tap fix: an alert's tap or Open in Ferry opens that ask's session with its card on top | **Done**: simulator (ask on hand, and ask arriving 17 s after the tap); **on Eight 19:30** (installed 19:29:48 by cable) | `PushAgent.openAsk(_:host:)`, `CodeModel.openAlert`; `spikes/code-push/out/tap/`; lane log 18:55 to 19:04 |
| 2 | Tap test with Hatim on a fresh real alert | **Passed 19:30:47**: Ferry resumed from the background, reconnected and opened session dc6558d4 with the card 96 ms after the tap; he allowed it from the card (19:30:51) | lane log 19:30; `build/conn/device-connection.log` |
| 3 | Commit go for everything after `6a6b4dd` | To ask after the tap test | |
| 4 | Island buttons (S10) with Hatim holding the phone | After the commit | handoff "Next" 3 |

Test asks t1 and t2 let go 18:56:39 and 19:00:12; the whole test folder removed 19:31; no test sessions running. Nothing committed; next is Hatim's commit go.

### Hatim's three notes at 19:29 (widget, list, removing a session)
| # | Item | Status | Evidence |
|---|---|---|---|
| 5 | Lock Screen activity showed 19:00 data at 19:29 | **Fixed, installed 19:38/19:44**; device proof waits on Hatim opening Ferry once (expect `activity extras ended` on the phone, `push activity replaced` on the Mac, one activity left) | lane log 19:29 to 19:38 |
| 6 | "The page of the session list seems wrong" | **Open**: asked Hatim for a screenshot and what is off; the Mac's list at 19:36 was Default 2 interactive (idle), Personal 1 (busy), HUMAIN 1 background (5df1b1ba) | `claude agents --json` per account |
| 7 | Remove a session | **Built, simulator proven, installed 19:44**; not yet tried on the device | lane log 19:39 to 19:44; `spikes/code-remove/` |
Nothing committed; the commit go asked at 19:33 is still open and now also covers 5 and 7.
| 8 | A failed activity end was forgotten (19:55, no internet) | **Fixed 20:15**: ends retried every tick until Apple answers | lane log 20:12 |
| 9 | Activity rows named only the account | **Built, installed 20:19**: session titles sealed to the phone, opened by the widget; default Titles per account | lane log 20:13; test `sealedTitle` |
| 10 | Remove failed: "background service may be restarting" (20:35) | **Fixed on the Mac 20:40** (attach wakes the service, then rm again); 5df1b1ba removed by hand at 20:38 | lane log 20:35 to 20:40 |
| 11 | The "list seems wrong": a retired background session under Needs you with nothing to answer | **Fixed on the Mac 20:40** (no pid, no status: Done, "Not running · a reply starts it again"); phone build waits for the cable | same |
| 12 | Linen pairing with the iPhone "has a problem" (Hatim 20:35, not specific) | **Not Ferry**; Linen's Mac log shows no phone or pairing activity; needs his screenshot | `~/Library/Logs/Linen.log` |
