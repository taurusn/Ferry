Not ready to sign off. I found 4 blockers, 5 majors, and 1 minor. No files were modified.

## Blockers

1. **Blocker — one-shot timeout and cancellation can hang forever.**  
   [FerryIntents.swift:21](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:21), [FerryIntents.swift:67](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:67), [FerryIntents.swift:78](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:78)

   `cancel()` closes the browser, race, and channel but never finishes `job.state`. If the 4-second timeout wins, the task group cancels `client.send()`, then waits for that child to finish; its checked continuation remains suspended permanently. Parent-task cancellation has the same failure. Cancellation that runs before `start()` can also set `done`, after which `start()` installs an unreachable continuation.

   Fix: make cancellation finish and clear the job exactly once, e.g. `job?.state.finish(.failure(CancellationError()))`, and have `start()` immediately fail if `done` or `Task.isCancelled`. Keep `OneShotState` as the final double-resume guard.

2. **Blocker — Stop/revoke/takeover can be undone by an in-flight warm race.**  
   [MacConnection.swift:196](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:196), [MacConnection.swift:413](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:413), [MacConnection.swift:505](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:505)

   Terminal goodbyes set `.stopped`, but leave `wantConnected` true and do not cancel `race` or dispose `standby`. A warm candidate that wins afterward passes `won()`’s generation/wanted guard, sees `channel == nil`, and is adopted. For `.userStopped`, the Mac still trusts the phone, so its welcome changes the phone back to `.connected`. A Stop at the Mac can therefore reconnect itself.

   Fix: on every terminal goodbye, atomically set `wantConnected = false`, cancel/nil the race, close/nil the standby, cancel retries, and reject all later wins while `.stopped`. `won()` should independently guard against `.stopped`.

3. **Blocker — a foreground connection can remain `.asleep` permanently after the Mac wakes.**  
   [MacConnection.swift:256](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:256), [MacConnection.swift:535](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:535), [MacConnection.swift:606](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:606)

   `.goingToSleep` sets `.asleep`, and liveness deliberately takes no action in that state. When the same TCP connection resumes and pongs arrive, neither `.pong` handling nor `.alive` restores `.connected`; a short sleep may not even cause a liveness-stage transition. Touch and app-active recovery also do nothing because `kick()` requires `channel == nil`.

   Fix: treat any valid post-sleep frame as proof of wake and transition back to `.connected`, or add an explicit host wake event. If the link remains hard-silent, a user touch/app-active event must be allowed to close it and start a fresh race.

4. **Blocker — the host barrier activates after the phone has already flushed held input.**  
   [HostCore.swift:241](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:241), [HostCore.swift:248](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:248), [ControlSession.swift:107](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:107), [ControlSession.swift:111](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:111), [MacConnection.swift:484](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:484)

   `register()` correctly waits for old-session release before `setActive(true)`, but returns immediately with `active == false`. `ControlSession` then sends the welcome immediately. The phone handles that welcome and calls `flushHeld()` while the new host session may still be inactive. The host drops the heartbeat, text, click, scroll, and gesture frames. A later periodic heartbeat can restore final key/button state, but cannot restore typed text or a click.

   The measured held-key test is likely passing because the injector queue usually drains before the network round trip.

   Fix: make release completion, activation, and welcome one ordered operation. For a same-phone replacement, defer the welcome until the group completes and the new session is active.

## Majors

5. **Major — a standby can expire silently, then be promoted as a closed channel.**  
   [HostCore.swift:192](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:192), [MacConnection.swift:199](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:199), [MacConnection.swift:245](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:245)

   The host closes pre-hello channels after three seconds. A better-path standby can remain pre-hello indefinitely while a button/key is held. Once `RouteRace` has delivered its win, nothing observes the standby’s close. Releasing the drag after three seconds promotes the already-closed channel, tears down the working old link, and forces a visible reconnect.

   Fix: attach a close observer while a win is parked as standby; clear it and restart the warm race if it closes. Alternatively expire it before the host timeout and retry once held input is released.

6. **Major — file queues can remain waiting forever across a swap.**  
   [FileSender.swift:84](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:84), [FileSender.swift:92](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:92), [FileSender.swift:183](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:183)

   If the new welcome calls `sessionStarted()` while the old sender is still `busy`, the notification is discarded. When the old bulk channel subsequently closes, `run()` exits and clears `busy`, but nothing starts the files still in `queue`.

   A related case occurs while `.openBulk` is pending: it is classified as state-changing, so the swap produces “This may have run on the Mac”; `FileSender` catches that and `failAll()` clears even files that never started.

   Fix: latch a restart request while busy and consume it from `run()`’s defer once the old run has ended. Capture the starting `sessionEpoch`; on epoch change, leave not-yet-started items queued. Use a separate “externally visible effect may have happened” classification instead of broad `changesState` for setup commands such as `.openBulk`.

   The current wording is otherwise correct: mid-stream partial files cannot be saved, while a fully sent file without a reply is properly marked “It may have reached the Mac.”

7. **Major — held input is discarded before the new channel has accepted it.**  
   [MacConnection.swift:351](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:351)

   `flushHeld()` clears `heldBack` before its asynchronous `channel.send` calls run. If the new channel receives a welcome and then closes before those send blocks execute, the welcome callback clears the buffer, every send sees a finished channel, and the following session has nothing to replay.

   Fix: retain a generation-tagged flushing batch until a delivery/ack boundary. For exactly-once text and clicks across another immediate failure, add an input acknowledgement and host-side sequence deduplication; merely waiting for bytes to leave the process still permits either loss or duplication.

8. **Major — adopted and one-shot channels have permanent callback retain cycles.**  
   [FerryIntents.swift:145](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:145), [MacConnection.swift:221](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:221), [MacConnection.swift:239](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:239), [Link.swift:43](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:43), [SecureChannel.swift:181](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/SecureChannel.swift:181), [SecureChannel.swift:284](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/SecureChannel.swift:284)

   `SecureChannel` retains `frameSink`, while both the one-shot and main-session frame closures strongly capture that same channel. `end()` does not clear `frameSink`. The path callbacks create another cycle: channel → link → `NWConnection` → path handler → channel. Every successful intent and every replaced control link can remain allocated.

   Fix: clear `frameSink`, buffered frames, and link path handlers on end/finish, and weak-capture the channel in callbacks. Add weak-reference deallocation tests for both a completed one-shot and a torn-down regular session.

9. **Major — `viability == false` does not promote a ready replacement.**  
   [MacConnection.swift:199](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:199), [MacConnection.swift:334](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:334)

   `pathViable(false)` starts a warm race, but its result is merely stored because `won()` only promotes for `.dead` or `betterPath`. If a standby was already present, `startWarmRace()` does nothing at all. The implementation therefore waits for the 1.5-second silence stage instead of switching as soon as a replacement is ready, contrary to CONN-14.

   Fix: retain current viability as state and promote when `!pathIsViable && standby != nil`; include that predicate in `won()`.

## Minor

10. **Minor — `isLive` is based on a cached stage, not the promised receive timestamp.**  
    [MacConnection.swift:161](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:161), [Liveness.swift:78](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Liveness.swift:78)

    For up to one 250 ms tick after crossing the suspect threshold, `isLive` remains true. An intent in that window uses the stalled app channel instead of its independent connector and can fail when the impending swap tears down its command.

    Fix: retain the current `TCPLink` and compare `uptime - lastReceived` directly with the current suspect threshold.

## Where it is right

- Generation and channel-identity checks correctly reject old frame, close, liveness, path, and race callbacks after a normal promotion.
- Recovery cancels the warm race and drops the standby; scheduled warm ticks are generation/stage guarded, so ordinary recovery does not overlap races.
- `RouteRace` closes losers before the winner is handed to `adopt()`, and only `adopt()` sends hello. Normal races therefore produce one hello.
- Input heartbeats are suppressed while `awaitingWelcome`; timers are invalidated on teardown. Pings after hello are ordered correctly ahead of no transport frames.
- `InputHold.flush` implements the specified pairing, freshness, motion compaction, and text ordering rules correctly for the supplied batch.
- `sessionEpoch` only advances on a welcome, and the Screen observer performs one stop/start per change. I did not find a stale-epoch restart loop.
- `LinkLiveness` itself has a weak timer handler, idempotent start, and is stopped/nilled during teardown; the timer does not form a retain cycle.
- `OneShotState` correctly prevents double continuation resume, and cancellation is marshalled onto the main actor. The missing piece is resuming on cancellation.
- The independent Bonjour browser uses the shared candidate construction and is canceled on win/cancel.
- Keep-awake is resent after welcome, and the test-only AppModel hook is correctly enclosed in `#if DEBUG`.
- Locked state correctly suppresses liveness repair and makes `isLive` false. The unrecoverable `.asleep` state is the exception.
- The host `DispatchGroup` and new activation log do prove old input release precedes `setActive`; the flaw is that welcome currently precedes both.

The current unit tests cover threshold math and pure input compaction, but none exercise the cross-queue/session cases above. The most valuable additions would deliberately block the host injector during replacement, cancel an unreachable one-shot, hold a better-path standby past three seconds, wake over the same TCP link, deliver a new file session while the old sender is busy, and close the replacement immediately after its welcome.
---

## Response (Claude, 2026-10-13)

1. **One-shot cancellation hangs.** Accepted, fixed: `cancel()` finishes the waiting request with a cancellation error, and `start()` fails at once if the client was already cancelled. `OneShotState` still guards against a double resume.
2. **Stop, revoke or take-over undone by a warm race.** Accepted, fixed: a terminal goodbye cancels the race, the retry and the standby and clears `wantConnected`; `won()` refuses any winner while stopped. Known gap, not fixed: a Stop whose goodbye is sent on a route that is already dead never reaches the phone, and the warm race on another route reconnects. Closing it needs the Mac to remember the Stop for that phone without blocking the person's own "Connect again"; left for Hatim to decide.
3. **Stuck in "asleep" after a wake on the same link.** Accepted, fixed: frames resuming after a quiet spell mean the Mac woke; still answering 5 s after announcing sleep means it never slept; a link silent for 8 s while asleep is closed so a touch or the app coming back starts fresh.
4. **Welcome before activation, held input dropped.** Accepted, fixed: when a session must wait for an earlier release, its welcome waits too and goes out with its activation; no event reaches the phone before it. Verified in the host log: "waiting for the earlier release", then "active after the earlier release" 1 ms later, and the swap bench unchanged.
5. **A parked standby expires silently.** Accepted, fixed: a standby is watched while it waits and dropped after 2.5 s (under the Mac's 3 s), and a new one is prepared if still needed.
6. **File queue stuck across a swap; setup commands said "may have run".** Accepted, fixed: a session that starts while a run is finishing latches a restart; a run that fails because the session moved on leaves its files queued; channel setup commands (`openBulk`, screen commands, paste apps) no longer use the "may have run" wording.
7. **Held input dropped if the new link dies right after its welcome.** Agreed, deferred to 1.x: exactly-once delivery across a second failure needs input acknowledgements and host-side de-duplication, a protocol change. The window is one round trip after a swap.
8. **Retain cycles.** Accepted, fixed at the source: a finished channel drops its frame handler (buffered frames stay for a late attach, as the existing test requires), and a finished link clears its path handlers.
9. **Viability false did not promote a ready standby.** Accepted, fixed: the link's viability is kept and a ready standby takes over at once when it goes false.
10. **`isLive` from a cached stage.** Accepted, fixed: it compares the link's received-bytes stamp with the suspect threshold directly.
