## Verdict

Revise before implementation. The direction is strong, but I see four blockers: pre-hello channels can become active, same-phone replacement is not input-safe, the proposed host timeout breaks long App Intents, and the phone needs an explicit multi-channel state machine before racing can be implemented safely.

No files were modified.

## Blockers

1. **Blocker — a Noise-complete candidate can be promoted before `hello`.**

The design deliberately holds the winning replacement after Noise and before `hello` ([connection-1.1.md:48](/Users/hatim/Desktop/ferry/docs/design/connection-1.1.md:48)). Today, however, the host inserts every Noise-complete control channel into `controls` before receiving `hello` ([HostCore.swift:168](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:168)). If the old session closes during that window, `unregister` promotes `controls.first` without checking `hasHello` or `oneShot` ([HostCore.swift:220](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:220)).

Failure scenario: two race candidates finish Noise; one is the intended standby and one will lose. The old control channel closes. The host promotes the losing pre-hello channel; it may then be cancelled, causing more promotion churn. A pre-hello one-shot can also occupy `activeID` and block normal control.

Fix: keep authenticated-but-pre-hello channels in a separate pending collection. Add them to `controls`, history, UI and active-phone arbitration only after a valid control `hello`. Only full, non-one-shot, hello-complete sessions may be promoted. Also decrement `preHello` immediately and exactly once on hello or close; currently it remains charged for the full three seconds ([HostCore.swift:157](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:157)).

2. **Blocker — same-phone replacement can release input after the new session has re-pressed it.**

`register` queues `old.end`, removes the old session and makes the new session active immediately ([HostCore.swift:184](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:184)). The old session releases its held state later, through its own queue and then the injector queue ([ControlSession.swift:459](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:459)).

Failure scenario: a key is held during a silent-link takeover. The new session sends its full held-state heartbeat and presses the key. The old session’s delayed release then sends key-up. The new `HeldInput` still believes the key is down, so later heartbeats do not re-press it. Control silently stops until the user releases and presses again.

The existing explicit-phone takeover uses an arbitrary 50 ms delay to work around the same ordering issue ([HostCore.swift:199](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:199)); that is not a correctness barrier.

Fix: make replacement a serialized host transaction:

- Mark old and new inactive.
- Invalidate old secondary tokens.
- Drain the old session queue and enqueue its release.
- Cross an injector-queue barrier.
- Activate/welcome the new session.
- Have the phone preserve `heldKeys`/`heldButtons` across an automatic takeover and immediately send a full-state heartbeat.

This is required by CONN-4’s re-press behavior ([PRD.md:128](/Users/hatim/Desktop/ferry/docs/PRD.md:128)).

3. **Blocker — the blanket five-second host timeout breaks long-running one-shots.**

The proposed “control session silent for 5 s ends” is unconditional ([connection-1.1.md:56](/Users/hatim/Desktop/ferry/docs/design/connection-1.1.md:56)). A one-shot client sends hello, one command, then can wait up to 70 seconds for a Shortcut ([FerryIntents.swift:18](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:18), [FerryIntents.swift:53](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:53)). The host explicitly allows 75 seconds ([ControlSession.swift:242](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:242)).

Fix: either have `OneShotClient` ping while a command is in flight, or exempt one-shots/in-flight long commands from the five-second reap and retain the existing 75-second deadline. Update host liveness on every valid control frame, not only input and ping ([ControlSession.swift:104](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:104)).

4. **Blocker — the required racer/takeover state machine is not specified.**

The current phone model has one `channel`, one `endpoint`, one `generation`, and one timer array ([MacConnection.swift:40](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:40)). `teardown` clears timers, input and all pending commands globally ([MacConnection.swift:160](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:160)). That cannot safely represent an active channel plus several attempts plus a Noise-ready standby.

Failure scenarios include:

- A losing candidate’s close callback tears down the active channel.
- A stale 1.5-second timer closes a newer winner.
- A previous background-grace timer disconnects a session established after foregrounding.
- The old channel speaks after the standby is ready. The design only says to cancel the replacement if old traffic arrives *before* it is ready, leaving this case undefined.
- Several events—Bonjour, path, viability and foreground—start overlapping races.

Fix: specify separate identities and epochs for `active`, `standby`, `race attempts`, and `background grace`. Every callback and deadline must capture both its attempt ID and session epoch. Races must be single-flight and coalesced. Any old-channel frame before commit should reset silence and cancel the standby, whether the standby is still connecting or already Noise-ready.

## Major findings

5. **Major — “winner’s resolved endpoint” is correct in intent but not available through the current property.**

`MacConnection.endpoint` stores the endpoint originally passed to `NWConnection` ([MacConnection.swift:95](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:95)). For Bonjour, that remains a `.service` endpoint. Screen and bulk reuse it ([ScreenSession.swift:66](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:66), [FileSender.swift:44](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:44)), so they re-resolve and may select a different interface/address.

Apple distinguishes the initial `NWConnection.endpoint` from the effective endpoints in `currentPath`; `NWPath.remoteEndpoint` and `localEndpoint` are the values in use. See [NWConnection endpoint](https://developer.apple.com/documentation/network/nwconnection/endpoint) and [NWPath](https://developer.apple.com/documentation/network/nwpath).

Fix: have `TCPLink` expose an immutable `RouteSnapshot` once ready: effective remote endpoint, local endpoint, candidate origin, relevant path flags, and a concrete interface when available. Secondary connections should use that remote endpoint and constrain/verify the interface where possible. Do not serialize an interface-scoped peer-to-peer IPv6 address as a permanent “last good address.”

6. **Major — control takeover currently ends screen and file continuity.**

Replacing the control session closes its video and bulk channels ([ControlSession.swift:472](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:472)). On the phone, screen closure becomes “Tap to try again” ([ScreenSession.swift:82](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:82)), and file transfer becomes failed ([FileSender.swift:171](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:171)).

That contradicts the product objective more visibly than a half-second difference in control reconnection.

Fix:

- Automatically reissue a screen token and reopen the screen on the new route when Screen is still visible.
- Do not proactively switch a healthy control channel during a bulk transfer unless the bulk protocol can resume.
- For hard failure, add a transfer/session identifier and acknowledged offset so retry cannot duplicate a file if the host saved it but the final acknowledgment was lost.

7. **Major — use Network.framework’s per-connection signals; treat `NWPathMonitor` only as a retry hint.**

A Bonjour service endpoint already lets Network.framework resolve addresses and generally race possible paths; Apple describes this as Connect by Name plus Happy Eyeballs, and Apple DTS says service connections generally try possible paths and use the fastest. [WWDC25 Network.framework](https://developer.apple.com/videos/play/wwdc2025/250/), [Apple DTS peer-to-peer discussion](https://developer.apple.com/forums/thread/751839).

Therefore:

- Keep one Bonjour service candidate. Do not explode its resolved addresses into another external race.
- Race Bonjour against genuinely separate saved/manual endpoints.
- Install `viabilityUpdateHandler` and `betterPathUpdateHandler` on the actual control connection. A better-path event means “make a new connection and cancel the original after the new one is ready,” not that TCP migrated itself. [betterPathUpdateHandler](https://developer.apple.com/documentation/network/nwconnection/betterpathupdatehandler)
- A general `NWPathMonitor` does not establish reachability to this Mac, cannot distinguish infrastructure Wi‑Fi from Personal Hotspot, and can change for unrelated cellular/VPN events. Use it only to wake a debounced retry while disconnected. [NWPathMonitor](https://developer.apple.com/documentation/network/nwpathmonitor), [Apple networking guidance](https://developer.apple.com/forums/thread/808401)

Also decide deliberately whether `.waiting` is terminal. `TCPLink` currently closes immediately on `.waiting` ([Link.swift:79](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:79)), although Network.framework waiting connections automatically retry on path changes. [NWConnection.restart](https://developer.apple.com/documentation/network/nwconnection/restart())

Multipath TCP is not a substitute: it needs entitlement and server support, and cellular normally cannot reach a LAN-only Mac. [Apple Multipath TCP guidance](https://developer.apple.com/documentation/foundation/improving-network-reliability-using-multipath-tcp)

8. **Major — the 25-second grace is useful but cannot be a guarantee.**

A UIKit background task is a temporary “do not suspend me” assertion. It can be denied or expired early, and every task must be ended or the app can be killed. Once suspended, the app gets no CPU to ping or read the socket; the socket may survive temporarily or later become defunct. [Apple background execution documentation](https://developer.apple.com/documentation/uikit/extending-your-app-s-background-execution-time), [Apple background-task notes](https://developer.apple.com/forums/thread/85066/), [Apple DTS on sockets and suspension](https://developer.apple.com/forums/thread/717396).

Twenty-five seconds is a reasonable best-effort grace inside the commonly observed roughly 30-second allowance, but not a contract.

Fix:

- Acquire the assertion early as the app leaves active state, not at the end of background handling.
- Balance it across every scene-phase transition and guard expiration with a grace generation.
- In the expiration handler, synchronously mark the session unusable, initiate close, end the task promptly, and rely on the host’s silence timeout if goodbye cannot leave.
- On foreground return, probe immediately. Do not show connected until a fresh authenticated frame arrives.
- Word the behavior as “usually preserves short app switches,” not “the same session always continues.”

9. **Major — the address model cannot implement CONN-17 safely.**

`PairedMac` has only `[String]`, with no automatic/manual provenance, type, freshness or last-success route ([Store.swift:37](/Users/hatim/Desktop/ferry/Ferry/Connection/Store.swift:37)). `HostServer.localAddresses()` supplies raw IPv4 strings and treats every `utun` alike ([HostServer.swift:89](/Users/hatim/Desktop/ferry/FerryHost/Session/HostServer.swift:89)). The current `Welcome` has no route field ([Messages.swift:129](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Wire/Messages.swift:129)).

Blindly replacing this list would delete a manual CONN-2 address; blindly advertising `utun` repeats the Zscaler problem.

Fix: introduce a versioned route record containing host, port, source (`manual`, `hostReported`, `successful`), interface class, learned time and last-success time. Preserve manual addresses. Do not label arbitrary `utun` addresses “Tailscale”; rank them as unknown tunnel unless explicitly configured or successfully used. Add backward-compatible decoding for existing `macs.json`.

10. **Major — liveness must not run on the main run loop.**

Current heartbeat and ping timers are main-run-loop `Timer`s ([MacConnection.swift:288](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:288)), and channel frames are forwarded to the main actor before handling ([MacConnection.swift:125](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:125)). A 1.5-second main-thread hitch can therefore look exactly like a dead network.

Fix: timestamp valid inbound frames on the channel/state queue, schedule liveness using a monotonic clock on that queue, and forward only resulting UI state to the main actor.

11. **Major — CONN-20’s proposed activity can override the optional sleep policy.**

A `.userInitiated` activity may suppress idle sleep, while the PRD says keeping the Mac awake is optional and already has a separate power assertion ([HostCore.swift:236](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:236)). Apple also says `latencyCritical` should be rare and limited to work needing highest timer/I/O precision. [ProcessInfo activity guidance](https://developer.apple.com/documentation/foundation/processinfo)

Fix: use `userInitiatedAllowingIdleSystemSleep`, adding `latencyCritical` only for an active full control/screen session. Keep idle-system-sleep prevention solely under INT-5.

## Threshold assessment

| Threshold | Assessment |
|---|---|
| Ping every 0.25 s | Reasonable in the foreground. It is only four small round trips per second, alongside the existing 10 Hz input heartbeat. Verify the PRD’s host CPU and phone energy measures. |
| Suspect after 0.75 s | Reasonable as a reversible UI/warm-race stage on normal Wi‑Fi. Too rigid for peer-to-peer Wi‑Fi, where Apple says latency can reach hundreds of milliseconds and can affect infrastructure traffic too. Use an adaptive floor based on recent RTT variation. |
| Dead after 1.5 s | Too aggressive as an unconditional destructive close. At 1.5 s, mark reconnecting and commit a ready replacement; if no replacement is ready, retain the old channel quarantined until it recovers, fails, or reaches a longer hard cap. Closing the only potentially recoverable channel can lengthen an ordinary radio stall. |
| Host after 5 s | Good for normal full control: it is far beyond the one-second held-input release. Exclude/extend one-shots and long commands. |
| 150 ms staggering | Good for last-good, Bonjour and one or two on-link alternatives, once the host pre-hello bug and rate limits are fixed. |
| 600 ms tunnel delay | Too late for CONN-19’s one-second end-to-end target when the tunnel is the only working route. Start a last-good tunnel at 0; otherwise use a fixed earlier wave around 300–400 ms. |
| 25 s grace | Good product choice as best effort, not a correctness guarantee. Personal Hotspot and lock/suspend need separate device tests. |

The current exit test “new session within 1.6 s” is inconsistent with a 1.5-second dead threshold: it leaves only 100 ms for hello, welcome and UI publication, which is not credible on real peer-to-peer Wi‑Fi.

## Minor findings

- **Minor — route logging does not prove the interface used.** `pathSummary` logs `availableInterfaces.first` ([Link.swift:57](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:57)); that list is interfaces available to the path in preference order, not an explicit selected-interface field. Record effective local/remote endpoints, path description, `usesInterfaceType`, `isExpensive`, and the originating browser result. Otherwise “Wi‑Fi vs Direct link” exit results may be misclassified.

- **Minor — cap and deduplicate candidates.** The host permits only three handshakes per source per second and ten overall ([HostServer.swift:79](/Users/hatim/Desktop/ferry/FerryHost/Session/HostServer.swift:79)). One Bonjour candidate plus a bounded set of distinct explicit routes is safer than “every known address,” especially during repeated suspect events.

- **Minor — one-shot Bonjour must be intent-scoped.** Normal discovery starts from the active scene path ([AppModel.swift:191](/Users/hatim/Desktop/ferry/Ferry/App/AppModel.swift:191)), while App Intents may run with no active scene. CONN-19 needs its own short-lived browser/racer whose cancellation closes every candidate.

## Exit-test changes

The current tests establish useful baselines, but they mostly measure “welcome happened,” not seamless use.

Add these release gates:

- Measure reconnect to the first successfully injected input or completed command, not merely to `welcome`.
- Assert exactly one `hello`, one host-visible session and no remaining pre-hello candidates after every race.
- Deterministically test old traffic arriving while the replacement is connecting, after it is Noise-ready, during commit and immediately after commit.
- Hold a key/button through same-phone replacement and verify the final Mac state.
- Keep Screen open through replacement and require automatic video recovery without a tap.
- Exercise a bulk drop before save, after save but before acknowledgment, and during control replacement; require no corruption or duplicate file.
- Run 30–60 minute false-positive tests on infrastructure Wi‑Fi, peer-to-peer Wi‑Fi and Personal Hotspot with jitter, loss, screen streaming and deliberate main-thread stalls. Ten freeze trials cannot estimate nuisance reconnect frequency.
- For backgrounding, test task denial and forced early expiration. The 30-second test should accept goodbye **or** host reap within five seconds of the last frame; goodbye itself is not guaranteed.
- Retest PRD input latency and longest stall while route racing and App Nap protection are active ([PRD.md:82](/Users/hatim/Desktop/ferry/docs/PRD.md:82)).
- Treat the 0.5-second and 0.15-second numbers as stretch percentiles on real devices. Keep the PRD’s two-second ceiling as the release requirement until device distributions justify tightening it.

## Where I agree

I agree with the core strategy:

- Noise completion, not TCP readiness, is the right route-race winner criterion.
- Keeping candidates pre-hello avoids accidental host takeovers, once the host pending-session bug is fixed.
- Any valid inbound control frame should count as life.
- Remembering successful routes, refreshing host-reported routes, and reacting to Bonjour/foreground/path events directly address the measured recurring friction.
- A reversible suspect phase followed by make-before-break replacement is the right shape.
- Short best-effort background continuity and host-side App Nap protection are both worthwhile.
- Multipath is not needed for this design; disciplined service-endpoint use, route snapshots and explicit session handoff matter more.