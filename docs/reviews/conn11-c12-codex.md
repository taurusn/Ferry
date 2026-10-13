## Findings

1. **Blocker — a chained handoff can bypass the original release barrier.** [HostCore.swift:234](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:234) assigns `activeID` to the replacement before the predecessor release finishes. If that replacement closes, [unregister(_:):298](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:298) immediately promotes another session; `takeOver` has the same problem at [HostCore.swift:263](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:263).

   Failure scenario: A1 holds a key; A2 replaces A1, but A1’s session queue is backlogged. A2 closes before A1 releases, so standby B is activated and presses its held key. A1’s delayed release then sends key-up, while B’s `HeldInput` still believes the key is down and will not re-press it.

   Fix: retain a core-owned activation fence/pending-owner state until the predecessor’s injector release completes. Every close, replacement, takeover, or promotion during that interval must chain behind the same fence. Do not expose the new session as `activeID` until activation actually commits.

2. **Major — overlapping replacement does not fold the history row and leaves a permanent open entry.** The new session calls `History.begin` before host arbitration at [ControlSession.swift:105](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:105). `begin` only reuses an already-ended row at [TrustStore.swift:114](/Users/hatim/Desktop/ferry/FerryHost/Session/TrustStore.swift:114). During a normal overlap, the old row is still open, so a second row is created; the superseded old session then deliberately skips `history.end` at [ControlSession.swift:517](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:517).

   Failure scenario: a fast reconnect completes hello before the old close callback runs. History shows two entries, with the original one remaining connected indefinitely.

   Fix: select/transfer the history ID inside the core’s replacement transaction after `oneShot` is known. Full same-phone replacements should inherit the predecessor row; one-shots should be separate or excluded. End the row only when the latest owning full session ends.

3. **Major — saved routes cannot follow the host’s supported dynamic-port fallback.** `HostServer` deliberately falls back to an ephemeral port when 47800 is unavailable at [HostServer.swift:37](/Users/hatim/Desktop/ferry/FerryHost/Session/HostServer.swift:37), but `SavedRoute` contains no port at [Routes.swift:14](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Routes.swift:14), and the welcome only refreshes addresses. The phone retains the original global port at [Store.swift:43](/Users/hatim/Desktop/ferry/Ferry/Connection/Store.swift:43).

   Failure scenario: pairing records ephemeral port P1. After host restart it listens on P2. Bonjour can still connect, but the successful welcome never updates P1; later, with Bonjour unavailable, every saved-address candidate goes to the dead port.

   Fix: announce the actual listener port in the welcome and record the effective remote address and port on success. Prefer `(address, port)` in `SavedRoute` and candidate deduplication.

4. **Minor — pair sessions do not release their pre-hello slot on hello or close.** Control and secondary channels retain the returned `PreHelloSlot`, but [startPairSession(_:info:):531](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:531) discards it. Pair sessions therefore consume a slot for the full three-second timer even after their first frame or closure.

   Failure scenario: several parallel pairing handshakes temporarily fill all eight slots and cause a trusted control race to be rejected.

   Fix: pass the slot into `PairSession` and return it on the first frame and close, using the existing one-shot `PreHelloSlot.take()` guard.

5. **Minor — retry waves lose the 150 ms stagger.** Failed keys are removed at [RouteRace.swift:147](/Users/hatim/Desktop/ferry/Ferry/Connection/RouteRace.swift:147). When the 0.5-second retry re-adds all candidates, [RouteRace.swift:89](/Users/hatim/Desktop/ferry/Ferry/Connection/RouteRace.swift:89) computes delay relative to the original race start, so every already-due route launches together.

   Failure scenario: four quickly refused LAN routes relaunch simultaneously while a slow route holds the race open, tripping the host’s six-per-source window. A working lower-ranked route may be rejected until a later wave.

   Fix: start a fresh staggered wave for retries, or maintain a per-route next-attempt deadline instead of reusing the original absolute delay.

6. **Minor — 30-day expiry is not enforced while the Mac remains unreachable.** Pruning only happens during merge/success at [Routes.swift:76](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Routes.swift:76), while candidate planning consumes `routeBook` directly at [RouteRace.swift:48](/Users/hatim/Desktop/ferry/Ferry/Connection/RouteRace.swift:48).

   Failure scenario: after 30 days offline, Ferry continues probing old addresses indefinitely because no successful welcome occurs to trigger pruning.

   Fix: prune automatic routes during store load or before planning, then persist the result; keep manual routes exempt.

7. **Minor — silence accounting accepts malformed pings as life.** `lastFrame` is updated before payload validation at [ControlSession.swift:114](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:114), while a bad ping simply returns at [ControlSession.swift:123](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:123). A buggy authenticated client can therefore hold the active session, history, and App Nap indefinitely with invalid pings. Also, the one-shot 75-second deadline starts only after its command, not after hello.

   Fix: update `lastFrame` only after successful decoding/acceptance, close malformed pings as protocol errors, and start the one-shot cap when its hello is accepted.

8. **Minor — the journal may misidentify the interface used.** [Link.swift:81](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:81) logs `availableInterfaces.first`, which is not necessarily the selected interface. That weakens the section 9 AWDL/Wi‑Fi measurements.

   Fix: correlate `usesInterfaceType` with available interfaces and log effective local/remote endpoints and scoped interface names; avoid treating the first available interface as definitive.

## What is right

- The ordinary one-predecessor barrier is sound: `ControlSession.end` reaches the injector queue in order and runs `afterRelease` even if already ended. I found no session/core queue deadlock; session queues sync into `core.queue`, while core-to-session/injector work is asynchronous.
- Pending control candidates are correctly excluded from controls, history, pill, keep-awake, and App Nap. Control and secondary pre-hello slots are returned exactly once.
- App Nap begin/end handling is balanced in normal registration, replacement, revoke, and unregister paths, uses idle-sleep-safe flags, and excludes one-shots.
- The phone race’s main-actor, generation, identity, and `wantConnected` checks correctly reject stale winners after disconnect. Exhaustion clears the race synchronously, and normal retry scheduling is single-flight.
- Route merging preserves old and manual routes, successful routes retain priority, LAN candidates prohibit cellular, and the effective winner endpoint is reused for Screen/files.
- Welcome/address additions are backward compatible. The second-display state remains intact, and the two-second pill hold is correctly canceled by a reconnect.

No files were modified. `git diff --check` passed. I could not execute the Swift tests because the managed read-only environment denied the toolchain’s temporary cache creation. The worktree gained later C3/C4 edits during review; the line references above use the final snapshot and the findings remain limited to C1/C2 invariants.
---

## Response (Claude, 2026-10-13)

1. **Chained handoff bypasses the barrier.** Accepted, fixed. One core-wide fence (`HostCore.releases`, a dispatch group): every session the core ends (replacement, take-over, revoke, Stop, unlock) goes through `retire`, which counts its release in the fence; every activation goes through `activate`, which waits for the fence to empty and then checks that the session is still the chosen one. `register` makes a session active at once only when no release is in flight. A session that closes on its own releases before it unregisters, so its successor is already ordered behind it on the injector queue.
2. **History row not folded on overlap, left open.** Accepted, fixed. History rows now live in the core (`historyRows`), chosen inside `register`: a same-phone replacement takes its predecessor's row; a one-shot gets its own; the core ends a row when its session leaves, never for a superseded one. `History.begin` still reopens a row that ended under a minute ago, for reconnects that do not overlap.
3. **Saved routes cannot follow a fallback port.** Accepted, fixed differently: every route to one Mac shares the Mac's single listening port, so the welcome now carries `port` and the phone updates the Mac's port from it. Per-route ports wait until a route can have its own port (the relay track).
4. **Pair sessions keep their slot for 3 s.** Accepted, fixed: the slot goes back on the first message and on close.
5. **Retry waves lose the stagger.** Accepted, fixed: a key that failed earlier in the race comes back in a fresh wave, 150 ms apart from the moment it is added.
6. **30-day expiry not enforced while the Mac is away.** Accepted, fixed: routes are pruned before every plan.
7. **Malformed pings count as life; one-shot cap starts late.** Accepted, fixed: `lastFrame` moves only after a frame decodes; a bad ping ends the session as a protocol error; the one-shot 75 s cap starts at its hello.
8. **Journal may name the wrong interface.** Accepted, fixed: the logged interface is the available one whose type the path uses.
