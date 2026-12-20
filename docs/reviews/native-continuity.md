# Keep your place in Ferry

## CHECKPOINT · 2026-12-14 01:07 Riyadh

[Watch the 21-second walkthrough](../design/native-continuity.mp4). Run `make preview` and open Code. Type a draft in Codex, hide the keyboard and tap Pending. Choose Check on Screen and simulate finishing the sample Mac draft. Return to Code. Try the same path again with Cancel reply, then Edit reply.

These results describe the December 14 native preview before the Codex attachment changes. Before shipping, check physical input, connection loss, Mac lock and unlock, Screen permission changes and live video startup on a test pairing.

## What changed

- The original preview lost unsent text on Back. It blocked a jump from the activity sheet while an incoming alert could switch the same conversation. FerryKit CodeComposers and the phone CodeModel now keep each unfinished editor under the full account and session identity. Photo and send completions have an owner. Changing Mac or revoking access clears the corresponding editors. Memory only, no recovery after force quit.
- CodeOutbox now remembers an already completed send even when the first receipt it sees is final. A missing record preserves the highest observed revision. A prior status cannot override that revision. The two failing tests in build/next/native/depth-red.log now pass. These reproductions do not establish which cause affected any particular historical send.
- The session list and CodeActivity show pending reasons and unresolved delivery. An idle chat with a pending reply is no longer under Done. A pull retrieves an updated per-phone snapshot. Cancellation waits for the matching Mac response. Editing a cancelled send leaves the other drafts alone.
- The Screen shortcut requires Screen access and opens the current desktop. It does not focus iTerm or clear the Mac prompt. The simulator uses SampleMac and CodeFixture to illustrate a Mac draft finishing. On a real Mac, only the owner can resolve that draft. Screen observes availability on unlock, clears the last frame and limits waiting for the first picture after startup to 12 seconds. Stream commands are tied to the source connection.

## Verification

Self-review. 433 tests in 43 suites passed. Debug and Release simulator builds passed, as did the diff whitespace check. The optimized executable had no fixture markers. All 951 prior catalog entries were preserved. All 39 additional entries across this branch have Arabic translations.

In the simulator, Back restored the original draft. Verified two drafts after cancelling a Claude reply and restoring it for editing while a Codex draft existed. Finished the sample draft, read the delivery receipt and confirmed one matching message after reopening. Repeated the inspection and return path in Arabic. An unknown outcome surfaced in Check delivery without a direct retry. The walkthrough is captured from an iPhone 17 Pro simulator on iOS 26.5. Build logs, the initial failing screenshots preDraft, preList, preBack, and the new checks are in build/next/native. Live Mac, physical phone, older iOS and real camera uploads were not exercised during this pass.

## Product checks

| When I use my phone | What should happen | Proof |
| --- | --- | --- |
| I start a Codex reply and another chat needs me | Each composer belongs to one Mac, account and session. Back, jumps and alerts preserve unfinished text and selected photos in memory. | Write different drafts in two chats, reopen in reverse, and check a late result. |
| Claude looks idle and my reply waits | The list says what is blocking my reply. I can inspect the Mac or cancel. Failure and unknown delivery remain visible. | Reproduce the idle case, inspect the status and follow the recovery path. |
| A connection drops | Never infer a successful send or retry from a delayed snapshot. | Replay out-of-order receipts and missing IDs, including two copies of the same text. |
| Access changes | Unsaved text never crosses to a different Mac or an account without access. | Remove one grant and clear the Mac. |

## Three self-review passes

- Interaction. The original demo blocked switching from the activity sheet while Back silently erased the same text. Use one composer per thread and show a draft marker on the list, following the familiar Messages pattern.
- Trust. Session activity and message delivery have different evidence. A sleeping chat can have a real input block. Keep the reason tied to the exact send. Preserve protected Mac text. Do not offer a force-send shortcut.
- Recovery. Check overlapping reads, stale UI actions and late send or photo completions. Returning from Screen should preserve the chat. Keep drafts in memory only and clear them when access ends.
