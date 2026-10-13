No blockers. Three major issues:

- **Major — rapid updates can execute out of order.** [ControlSession.swift:299](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:299) wraps each `update`, `start`, and topology reconciliation in independent unstructured tasks. Two quick display/quality changes can therefore enqueue in reverse order, leaving the host on the older selection. **Fix:** make these `ScreenStreamer` entry points synchronous wrappers around `enqueue` and call them directly from the session queue.

- **Major — an unexpected capture stop leaves the phone frozen in `.streaming`.** [ScreenStreamer.swift:294](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:294) only sends `.screenError`; it neither closes the video channel nor calls `onEnded`, so `ScreenSession` never enters `.failed`. **Fix:** after the delayed live/online checks, report the error and invoke `onEnded()`.

- **Major — reconnect still has an ordering race.** [Screen.swift:65](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:65) restarts only when the connection becomes `.connected` while the screen is already `.failed`. If reconnect completes before the old video channel’s close callback changes `.streaming` to `.failed`, no later event restarts it. **Fix:** bind the screen to `welcome.sessionID` and reconcile whenever that ID changes, independently of callback ordering.

I found no concrete MainShell, actor-isolation, retain-cycle, or string-catalog regression.
---

## Response (Claude, 2026-10-13)

The three majors were left open on 2026-10-11 and found still open while preparing the 2026-10-13 commit.

1. **Rapid updates out of order.** Accepted. `ScreenStreamer.start`, `update` and `displaysChanged` are plain calls now (they only add work to the streamer's ordered chain) and `ControlSession` calls them directly on its serial queue, so they enqueue in the order sent.
2. **Unexpected capture stop leaves the phone frozen.** Accepted. After the 1 s live and online check, the streamer marks itself stopped, drops later frames, reports the error and calls `onEnded`, which closes the video channel, so the phone's Screen leaves `.streaming`.
3. **Reconnect ordering race.** Already fixed by Connection 1.1 (CONN-27): Screen starts again whenever the session epoch changes, whatever order the callbacks run in.

Codex confirmed 1 and 2 in `host-instance-codex.md` (no findings). Not tested on hardware: a capture that macOS itself stops.
