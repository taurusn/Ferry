# Spike S13: pushes from the Mac through Apple (lane push, 2026-11-11)

PRD-code CODE-NOTE-2, CODE-PROG-12, section 12 S13, review r2 R2-4 to R2-7. Lane log: `docs/lanes/push/LOG.md`. Evidence: `spikes/code-push/` (scripts) and `spikes/code-push/out/` (session outputs, simulator shots). The key: `docs/lanes/apns/KEY.md` (its contents never printed, logged or copied).

## Two-minute read

| S13 question | Answer | Evidence |
|---|---|---|
| Can Ferry Host push straight to Apple with the owner's key, no server? | **Yes.** ES256 provider token signed with CryptoKit from the .p8 at run time; `URLSession` HTTP/2 to `api.sandbox.push.apple.com`; every send `status=200` | Ferry Host log `push alert ... status=200` (10:53 onwards); a made-up token gave `400 BadDeviceToken`, not 403, so the token is accepted |
| Alert encrypted on the Mac, decrypted on the phone? | **Yes**, simulator and Eight. Apple sees a fixed line ("A session on your Mac needs you."), the Mac's host ID, a fresh public key and a ChaChaPoly box; the extension shows "Claude wants to remove files", "<session> · HUMAIN", the command | `out/sim/01-alert-decrypted.png`; Eight 11:01:46, 11:03:39, 11:10:10 |
| A fake push | One plain line, **no actions**, even when the fake names an action category in the clear | `fakepush.swift` (real key, wrong sealer); `out/sim/03-forged-plain-no-actions.png` |
| Actions in order, Deny first, all but Deny need unlock | **Deny, Allow once, Open in Ferry**; Deny is not destructive (so a Watch double tap can only deny); Allow once `authenticationRequired`; Open in Ferry foreground | `out/sim/02-actions-deny-first.png` |
| An action reaching the Mac in time | **Yes.** Deny from the notification on Eight with Ferry closed: one-shot hello to answer 20 ms, transcript `denied` (11:10:50). Simulator: Deny and Allow once, both confirmed in the transcript. **Allow once from the notification's menu on Eight, Ferry closed, over Wi-Fi: 18:42:09** (phone unlocked; no Face ID prompt, as iOS does for an unlocked device; the locked-phone path with Face ID is not yet seen on the device), one-shot hello to `answered by iPhone: allowOnce` 16 ms, transcript `permissionDecision accept, source hook`, folder removed, Claude replied "done"; the action also woke a full session for 10.8 s in the background, which closed by itself (earlier: Hatim tapped alerts and answered inside Ferry at 11:02, 11:04, 11:31; alerts at 11:36, 11:48, 12:01 unanswered, let go after 10 minutes and removed by push) | Ferry Host log 11:10:50; `out/session-k1.txt`, `session-k2.txt` |
| "Out of reach" | **Yes**: Mac stopped, Deny tapped: the alert comes back with "Not sent: your Mac is out of reach" on top, actions kept | `out/sim/04-out-of-reach.png` |
| Removal once answered anywhere | **Yes**: a background push (`push gone ... status=200`) after every answer; each alert also carries the open IDs; the app removes stale ones on each snapshot | Simulator: the answered alert was gone from the list before the next one arrived |
| ActivityKit updates from the Mac | **Yes**: simulator drawn (Lock Screen rows, compact island); Eight's activity token registered at 11:30:07 (a refreshed one by one-shot with Ferry in the background at 11:31:12) and every update `status=200` | `out/sim/05-live-activity-lock.png`, `06-island-compact.png`; log `push activity` |
| Can any part of a Live Activity be encrypted? | **No.** The system decodes `content-state` itself; there is no extension in between. So it carries counts unless the owner chooses Words, never a command | Apple, `activitykit_starting-and-updating...txt` ("the system always decodes JSON payloads ... using its default encoding strategies") |
| Priority 5 every minute for two hours without throttling | **Not measured.** The Mac sends at priority 5 on change and every 45 s; APNs answers 200 either way, and throttling shows only in the phone's own logs | |
| At home and on cellular | **Home only** (Eight was on the Mac's cable and Wi-Fi). Apple's push does not care which network, but no cellular run was made | |

## Findings for the PRD

1. **CODE-ISL-3 conflicts with CODE-PROG-12.** The expanded island cannot show the command from a push (content through Apple is readable), and Allow once without the whole command breaks review r1 F8. Island buttons (S10) therefore need the phone's own local update (Ferry running) to carry the command, or the island offers Deny and Open only. Not built; a decision for the next review.
2. **A notification delegate's completion must run on the main thread.** The `async` delegate forms in Swift 6 called it from the cooperative pool and UIKit aborted after each action (the answer had already gone). Fixed with the completion-handler forms (12:00).
3. **`xcrun simctl push` does not run a notification service extension.** Test the extension through Apple's sandbox; the simulator gets a real token on this Mac.
4. **One-shot answers**: `Command.allowedForOneShot` now lets through `codeAnswer` with Allow once or a plain Deny, and `codeActivityRegister`; nothing in the phone's own words.
