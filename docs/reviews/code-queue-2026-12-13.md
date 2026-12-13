# Why an idle chat can leave a reply queued

Self-review of Ferry 0.2.0 on 2026-12-13. That build added Codex and preserved the Claude sender. The follow-up below covers the queue changes.

## 0.2.1 follow-up

Ferry 0.2.1 (3) includes the six fixes. Both the Mac and Eight are on this version. After the phone reconnected at 21:53, the installed version, launch and active control connection were verified.

- A reply has an ID before the first upload. The command acknowledges receipt. The Mac reports each change on the originating phone’s Code connection, with a revision to ignore late updates. The Mac checks the transcript starting just before Enter. A matching prompt typed during a long wait cannot settle the phone’s bubble by text alone.
- A second reply waits for the previous reply. Other sessions run independently. A cancellation before any write is final. During a paste it blocks the next paste and Enter and reports a possible remaining draft. A cancellation after the decision to press Enter is refused. Clean-up may remove only verified Ferry text.
- A foreground pane without a reliable empty-input hint waits as unverified. The owner can switch away from iTerm, including a button to switch the Mac to Finder for phones with Apps permission. That is an explicit focus change. It never happens automatically. The next read can use the existing guarded probe outside the active pane. A verified draft still waits. An unresolved prompt stops after two minutes and keeps the reply on the phone.
- The background sender retries a failed list read twice before a paste. A missing or replaced session ends the attempt. A real question retains its own wait. The sender stops on uncertainty after a paste and never replays it automatically.
- Back and reconnect preserve local text and photos. Failed replies can be edited when the composer is free. State is in memory. After the phone app is killed, it can recover a preview and photo count for active sends, without the original files. After a Mac restart a missing record becomes unknown on the phone. Never retry automatically. The Mac caps active sends at 24 per phone and trims older terminal receipts on admission.

### What was exercised

The full Swift suite passed 425 tests in 42 suites, including 300 concurrent cancellation and Enter attempts, permission checks, lost acknowledgement, identical replies, photos, stale events and focus changes. The same six S15 captures now give three immediately empty prompts and three ambiguous readings in the foreground. The two real drafts and the suggestion all remain untouched until the pane can be checked. The actual input contents of the twelve historic sends remain unknown.

The iPhone 17 Pro simulator exercised the new English and Arabic views with a fixture. Two identically worded replies had independent states. Switching focus in the fixture changed the reason, cancelling the photo reply left the other alone, Back and return preserved the states, and Edit reply restored the cancelled text. The switch used a simulated response. No personal iTerm window was brought forward or written to.

Run `bash spikes/code-queue/verify-host.sh` after `make test` against a matching installed Debug host on Apple silicon. The test loads its actual runner in a separate process, creates isolated synthetic sessions and records the bytes received by pseudo-terminals. The held session and the other session each received exactly one prompt. The send cancelled while waiting behind another and the send cancelled after paste received no Enter. Missing and unreadable session lists reached their own failures. This was a self-review with a local stand-in for Claude. Physical queue UI and a live Claude account send remain untested.

## Findings from the Mac

Ferry Host recorded 14 wait events across **12 distinct sends** between November 26 and December 8. Ten sends hit the draft check. Of those ten, six were cancelled, three expired in 120.4 to 121.1 seconds and one was interrupted. The other two waited on a question and were interrupted. No delayed send in this sample has a delivery confirmation. The logs measure what Ferry believed, and omit the contents of the input box. They cannot identify which drafts were genuine.

I grouped the two retained Ferry Host logs by session and send start, then followed each wait through its outcome. Two sends changed reason. On November 28 a draft became a running turn. On December 7 a running turn became a draft about one second later. Sampling only the first reason misses both transitions.

Two live terminal sessions on December 13 showed background shells and blank prompts. Ferry's current reader passed both as idle without sending any input. The earlier fix for background work is present. This does not reproduce the prior failures.

## What to fix first

| Priority | Evidence and effect | Change and proof |
|---|---|---|
| High | **An ambiguous prompt looks like a draft.** When iTerm is frontmost and its current pane shows a suggestion without a complete empty-input hint, Ferry treats it as the owner's words. S15 documents a 39-column split. Replaying that pane with a quiet keyboard held the reply and expired it at 120 seconds. A genuine draft behaves identically. | Preserve the owner's text. Distinguish an unverified box from a confirmed draft. Re-read after focus changes and use a reliable signal of an empty prompt. If still uncertain, explain why and retain the text. Prove suggestion, real draft, shell input, selected commands and active typing at narrow and full widths. Never send Enter on a guess. |
| High | **The displayed reason can go stale.** The iTerm writer reports a reason once per kind. The runner replies to the phone once. The phone keeps that first outcome. A busy-to-draft change can leave “finishes this turn” on screen and hide draft cancellation. | Give every send an ID and publish its current state and reason whenever either changes. Test busy → draft → typing → delivered, and a second transition back to draft. |
| High | **A hidden reply may still send.** Leaving the chat clears queued text, photos and reasons on the phone. The Mac keeps the work. A second identical send can be suppressed visually by an earlier prompt from the past minute. A generic failure can clear the first bubble even if another send failed. | Keep the per-phone pending list on the Mac. Reconcile by send ID on return, reconnect and failure. Test two identical messages and a photo within a minute, interrupted Wi-Fi and Back during a hold. Require one final outcome per send. |
| High | **Cancel can miss a later reply.** The serial worker reads its cancellation generation when typing starts. A second reply waiting behind the first can start after cancellation and see the newer generation. The last cancellation check also precedes the final paste and Enter. This is a code path risk, with no evidence of accidental delivery in the sample. | Choose cancellation by send ID. Capture the token at enqueue time and check it before each write and Enter. Acknowledge cancellation only after confirming the write did not occur. Exercise cancellation before dispatch, behind a held reply and during paste. |
| Medium | **A missing background session can look like a question.** After initial discovery the background sender returns the same result for a held question, an unavailable list and a missing row. All three can produce the same ten-minute wait. | Separate waiting for a question, reconnecting and ended. Bound retries before the first paste. After a paste with uncertain delivery, ask the owner to check before retrying. Test a failed list read, removed session and an actual question. |
| Medium | **A second send inherits the first reason.** When the earlier message is still being confirmed and has no reason, the next shows a running turn on newer phones. | Show “Waiting for the previous reply” until this send reaches the front. Keep per-session ordering and let other sessions run. |

## Reproduce the prompt decision locally

From the project root, use the existing private S15 captures. This program prints only decisions and reads no live terminal.

~~~sh
swiftc -swift-version 6 FerryKit/Sources/FerryKit/Code/TerminalTyping.swift spikes/code-queue/main.swift -o build/queue-replay
build/queue-replay
~~~

The six captures gave three empty prompts that passed immediately, two real drafts that waited, and one ambiguous split pane that also waited when current. The same ambiguous pane would be checked further when away from the foreground. See docs/design/terminal-typing.md sections on the split pane and review F5.

## Source map

- FerryKit/Sources/FerryKit/Code/TerminalTyping.swift, read, look, reason and hold. FerryHost/Code/ITermWriter.swift, look, waitForGates, type and writeStep.
- FerryHost/Code/CodeRunner.swift, say, runSay, clear, waitClear and confirm. FerryHost/Code/CodeControls.swift, iTerm cancelReply.
- Ferry/Modes/Code/CodeModel.swift, clearSession, settleQueued and say. Ferry/Modes/Code/CodeSessionView.swift, queuedReply and ttyNotes.

## Codex has a separate path

The simulator listed three actual local sessions alongside Claude and opened one. Removing the Codex grant removed the open conversation and the rows. Re-enabling it restored the list. With an isolated real Codex server and a local test model, sending from the simulator produced one new user item in the intended rollout and the returned assistant message appeared on the phone. No prompt went to a personal thread. Loaded threads use turn/start. A standalone CLI has no address on that server and stays read-only. A server acknowledgement is separate from an assistant completing the turn.

Eight launched 0.2.0 build 2 and connected to the installed host. Screen contents and a live account send on Eight were not independently checked. New session creation, approvals, images and terminal controls remain Claude features. The Codex path does not enter the iTerm wait logic.
