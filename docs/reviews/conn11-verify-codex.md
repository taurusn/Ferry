### Fixed-finding verification

| Finding | Status | Current code |
|---|---|---|
| C1/C2-1 release barrier | **Partly** — releases are fenced, but activation has a stale-owner race between the core check and queued `setActive`. | [HostCore.swift:259](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:259), [ControlSession.swift:384](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:384) |
| C1/C2-2 history ownership | **Partly** — overlap transfers rows correctly, but one-shots can reopen recent full-session rows. | [HostCore.swift:228](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:228), [TrustStore.swift:114](/Users/hatim/Desktop/ferry/FerryHost/Session/TrustStore.swift:114) |
| C1/C2-3 fallback port | **Confirmed fixed.** | [ControlSession.swift:163](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:163), [AppModel.swift:153](/Users/hatim/Desktop/ferry/Ferry/App/AppModel.swift:153) |
| C1/C2-4 pair pre-hello slot | **Confirmed fixed.** | [PairSession.swift:33](/Users/hatim/Desktop/ferry/FerryHost/Session/PairSession.swift:33), [PairSession.swift:43](/Users/hatim/Desktop/ferry/FerryHost/Session/PairSession.swift:43) |
| C1/C2-5 retry staggering | **Confirmed fixed.** | [RouteRace.swift:89](/Users/hatim/Desktop/ferry/Ferry/Connection/RouteRace.swift:89) |
| C1/C2-6 route expiry | **Confirmed fixed** for candidate planning. | [RouteRace.swift:48](/Users/hatim/Desktop/ferry/Ferry/Connection/RouteRace.swift:48) |
| C1/C2-7 ping validation/one-shot cap | **Confirmed fixed.** | [ControlSession.swift:107](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:107), [ControlSession.swift:135](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:135) |
| C1/C2-8 interface logging | **Partly** — type correlation is better, but the first interface of that type can still be wrong when several exist. | [Link.swift:79](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:79) |
| C3/C4-1 one-shot cancellation | **Confirmed fixed.** | [FerryIntents.swift:75](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:75), [FerryIntents.swift:87](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:87) |
| C3/C4-2 terminal goodbye | **Partly** — received goodbyes now stop races; the acknowledged dead-route Stop gap remains. | [MacConnection.swift:203](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:203), [MacConnection.swift:550](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:550) |
| C3/C4-3 stuck asleep | **Confirmed fixed** for resumed frames, five-second “never slept,” and hard silence. | [MacConnection.swift:282](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:282), [MacConnection.swift:541](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:541) |
| C3/C4-4 welcome after activation | **Partly** — ordinary replacement is deferred, but activation is not atomically committed and some frames bypass the welcome gate. | [HostCore.swift:267](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:267), [ControlSession.swift:113](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:113) |
| C3/C4-5 standby expiry | **Confirmed fixed.** | [MacConnection.swift:203](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:203), [MacConnection.swift:225](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:225) |
| C3/C4-6 file restart/session swap | **Partly** — restart is latched, but the epoch test misses the normal teardown-before-welcome interval. | [FileSender.swift:43](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:43), [FileSender.swift:87](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:87) |
| C3/C4-8 retain cycles | **Partly** — normal end clears handlers, but late `attach`/`watchPath` can reinstall them after finish. | [SecureChannel.swift:181](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/SecureChannel.swift:181), [Link.swift:43](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:43) |
| C3/C4-9 viability promotion | **Confirmed fixed.** | [MacConnection.swift:219](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:219), [MacConnection.swift:374](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:374) |
| C3/C4-10 `isLive` timestamp | **Confirmed fixed.** | [MacConnection.swift:165](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:165) |

C3/C4-7 was explicitly deferred, not marked fixed.

### New problems

No new blocker found.

- **Major — activation has a TOCTOU race.** After `notify` validates A2, it asynchronously queues `setActive`; A3 can retire A2 before that block runs, yet A2 still sends a stale welcome. Pings, lock and permission events can also precede a deferred welcome, and pings can keep a never-activated session past five seconds. Fix with a core-owned activation generation/lease checked atomically at the session commit, one ordered outbound gate, and a separate deferred-activation deadline. [HostCore.swift:269](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:269), [ControlSession.swift:135](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:135)

- **Major — sleep does not quiesce warm recovery.** A race or standby prepared before `.goingToSleep` can win/promote while `.asleep`; standby expiry can also start further warm races. A new welcome then changes the state back to connected and may wake the Mac. Cancel/park race and standby on sleep, and forbid `won`, `promote`, and warm retries until `macWoke`. [MacConnection.swift:203](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:203), [MacConnection.swift:590](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:590)

- **Major — FileSender still loses queued files during a swap.** `teardown` fails `.openBulk` before the replacement welcome increments `sessionEpoch`, so the catch sees the old epoch as current and calls `failAll`; the ready-failure path is also unconditional. Use a connection generation changed before teardown, and make sending a true single-flight task rather than a `busy`/deferred-task window. [FileSender.swift:56](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:56), [FileSender.swift:87](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:87)

- **Major — late handler installation recreates the retain cycles.** `attach` on an already-finished channel installs `frameSink` and `closed` before reporting closure; `watchPath` can install path handlers after `finish` cleared them. Reject/nil late attachments after delivering buffered frames, and guard `watchPath` with `!closed` on the link queue. [SecureChannel.swift:181](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/SecureChannel.swift:181), [Link.swift:43](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:43)

- **Major — one-shot history is not isolated.** A one-shot following a recently ended full session reopens that row; a later full reconnect can likewise reopen the one-shot row. Add a row kind and reuse only full-session rows, or exclude one-shots from history. [HostCore.swift:226](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:226), [TrustStore.swift:110](/Users/hatim/Desktop/ferry/FerryHost/Session/TrustStore.swift:110)

`git diff --check` passed. No files were modified.