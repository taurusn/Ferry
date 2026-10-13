# Connection 1.1: the local link, made seamless

Status: v2 after review round 1 (2026-10-13; Codex and a fresh-eyes reviewer, `docs/reviews/conn11-*.md`). Scope: the connection Ferry has today (same network, Personal Hotspot,
peer-to-peer Wi-Fi, saved addresses). Reaching the Mac from anywhere is a separate track
(`docs/research/connectivity-options.md`).

**Objective (Hatim, 2026-10-13):** seamless use of the connection. A hard first setup is acceptable; a recurring
headache is not. Measured as: the person never taps to reconnect, never waits more than a moment, and never sees a
"connected" dot while nothing works.

## 1. Baseline, measured

Simulator (iPhone 17 Pro, iOS 26.5) against the real Ferry Host (Debug, `make host`) on the MacBook Air M4, at the
office network (10.2.x, Zscaler on). Timings come from two new logs: the phone's `connection.log` and the host's
session lines (section 3, CONN-13). Faults come from `scripts/faultproxy.py`, a relay that freezes, cuts or refuses
the link on command; the phone reaches it through the Debug-only launch argument `-FerryTestEndpoint`.

| Case | Today | Evidence |
|---|---|---|
| Cold launch, a saved address is stale | **4.3 s** to connected, 3 of 3 runs | First attempt always goes to saved `192.168.1.140` (from pairing at another place) and hangs for the 4 s connect timeout, although Bonjour had the Mac 130 to 180 ms after launch |
| Silent dead link (nothing moves, sockets stay open) | **Never noticed** in a 30 s freeze | No phone log line at all; the dot stays green from the last pongs; the host never ended the session |
| Hard drop (reset) | 0.27 to 0.29 s, 5 of 5 | 0.2 s fixed wait before the first retry, then 30 to 70 ms to connect |
| The Mac comes back after an outage of 4 to 10 s | **0.10 to 3.08 s** | Blind retries at 0.2, 0.5, 1, 2, then every 3 s; nothing listens for the Mac coming back |
| App switch away and back (3 to 20 s) | 30 to 90 ms, but a full new session every time | Background sends goodbye and closes; the host pill and history see a new session per switch |
| Siri and the Action button | Uses only the first saved address | `OneShotClient.send` reads `mac.addresses.first`; with today's list that is the stale `192.168.1.140` |
| Saved addresses | Come only from the pairing QR, never refreshed | Simulator's list: `192.168.1.140` (stale) and `100.64.0.1`, which is **Zscaler's tunnel**, not Tailscale (no Tailscale on this Mac) |
| Host log | Wiped on every launch; no session or path lines | `HostLog` created the file fresh each start (fixed in this pass) |
| App Nap | Ferry Host holds no activity assertion | No `beginActivity` anywhere; a menu bar app can be napped, which coalesces its 0.1 s timers |

Not measurable in the simulator, left for the device pass (section 5): input latency and the longest stall on real
Wi-Fi, the effect of peer-to-peer Wi-Fi, unlock, Wi-Fi off and on, a Mac IP change and Mac wake on the iPhone.

## 2. Principles for this change

1. **Many routes, one winner, one connector.** Each Mac has one connector. Every known route is tried (staggered,
   deduplicated by address), and the first to finish the Noise handshake carries the session. Events join the running
   race; they never start a second one. At most one hello is ever in flight. Noise IK with the pinned key makes a wrong
   host fail by itself, so trying more routes is safe.
2. **Notice silence fast, but never close the only link on a timer.** Silence is measured on the link's own queue (bytes
   received, pings sent), so a hang on the phone's main thread cannot look like a dead network. A quiet link is
   replaced only by a link that is already ready, or when it fails, or after a hard cap.
3. **The dot never lies.** "Connected" means bytes from the Mac arrived in the last moment; after 1.5 s of silence the
   label says Reconnecting even while the old link is kept.
4. **A swap is invisible.** When the session moves to a new link, held input, Screen, keep-awake and pending commands
   carry over or restart by themselves. No tap.
5. **Keep what works.** Routes that worked are remembered with where they came from, and tried first next time.

## 3. Changes

Build order: C1 host, C2 connector, C3 liveness and swap, C4 Siri. Each step ends with the bench (`scripts/connbench.py`)
and a Codex code review.

### C1. Host correctness (prerequisites for racing)

| ID | Change |
|---|---|
| CONN-13 | **Connection journal** on both sides (built): phone `connection.log`, host log kept across launches with channel paths and session start, end, reason and duration. Paths also record `isExpensive` and the interface type checks. Candidates that never sent hello are logged as `candidate closed`, not as sessions. |
| CONN-22 | **Pending until hello.** A control channel that finished Noise but has not sent hello lives in a separate pending set. It joins `controls`, history, the pill, keep-awake and active-phone arbitration only after a valid hello. Only hello-complete, full (not one-shot) sessions are ever promoted to active. `preHello` is released exactly once, on hello or on close. Closing a pending channel has no side effects. |
| CONN-23 | **Same-phone replacement as one ordered step.** A new session from the same phone ends the old one with a new goodbye reason, `superseded`, which the phone ignores (`takenOver` stays for another phone). The old session's release runs through its queue and the injector queue before the new one becomes active (a barrier, not the 50 ms delay). Keep-awake follows the phone across the swap instead of being cleared. |
| CONN-24 | **Host silence reap.** A full control session silent for 5 s ends (input is still released at 1 s). One-shots keep their 75 s cap. Any valid control frame counts as life, not only input and ping. |
| CONN-25 | **Flood limits that allow racing.** Per-source accepts rise from 3 to 6 per second (overall stays 10). |
| CONN-17 (host) | **Addresses in the welcome and on change.** The welcome carries the Mac's addresses with a kind (`lan`, `bridge` for Personal Hotspot and Internet Sharing, `tunnel` for `utun`), and an `addresses` event goes out when they change. Optional field and new event, so older apps ignore them. |
| CONN-20 | **No App Nap while a phone controls the Mac.** `userInitiatedAllowingIdleSystemSleep` plus `latencyCritical` while a full control session is active; never the sleep-preventing flag (INT-5 keeps owning sleep). |

### C2. One connector per Mac (phone)

| ID | Change |
|---|---|
| CONN-15 | **Route racing.** Candidates in order: last successful route; the Bonjour service if the browser sees this Mac (one candidate, Network.framework races its resolved addresses itself); saved `lan` and `bridge` addresses on one of the phone's current subnets; other saved `lan` and `bridge` addresses after 1 s; `tunnel` addresses after 1 s. Stagger 150 ms. Deduplicated by address and port. LAN and bridge candidates prohibit cellular, so they fail at once when Wi-Fi is down. The first candidate to finish Noise wins; the rest are closed before hello. A Bonjour result arriving mid-race joins it. The winner's effective remote endpoint (from its path) becomes `endpoint`, so Screen and files use the same route. Candidates in `.waiting` count as failed. |
| CONN-16 | **Event-driven reconnect.** While not connected, an attempt starts (or the running race is extended) on: a Bonjour result for this Mac, the app becoming active, any touch on a control, the current connection reporting not viable, and, debounced, an `NWPathMonitor` change (a hint only). A better-path report on a live connection starts a replacement that takes over once ready. Blind retries every 1 s for the first minute in the foreground, then every 3 s. After the Mac announces sleep, automatic retries stop after 10 s and resume on touch, Bonjour or app active. The first retry after a hard drop is immediate. |
| CONN-17 (phone) | **Route records.** Each saved route has address, port, kind, source (`pairing`, `host`, `success`, `manual`) and last-seen and last-success times. `manual` routes (CONN-2; hostnames allowed) never expire and are never replaced by another source. Welcomes and address events merge (never replace); at most 8 routes; routes unseen for 30 days drop out. Existing `macs.json` decodes into `pairing` routes. Interface-scoped link-local addresses are not saved. |
| CONN-26 | **Idle is a state.** Leaving the foreground ends in a new `idle` state (today `disconnect()` leaves `connected`, so Siri and the Action button fail with "Not connected" after the app was used). |

### C3. Liveness and the invisible swap

| ID | Change |
|---|---|
| CONN-14 | **Liveness on the link queue.** FerryKit's channel sends pings every 0.25 s from its own queue and stamps every received byte there. Suspect after max(0.75 s, 4 × recent p95 round trip): start warm replacement attempts (no hello), one fresh attempt every 0.75 s while silent. At 1.5 s the label shows Reconnecting. The old link closes only when a replacement has finished Noise and the old one is still silent, when the old one fails or reports not viable, or after 8 s. If the old link speaks before promotion, replacements are dropped. Not applied while the Mac is locked or asleep. The suspect stage changes nothing on screen. |
| CONN-27 | **Swap carry-over.** On a swap the phone keeps its held keys and buttons and sends a full heartbeat as the first input, so the Mac presses them again (CONN-4). Pending state-changing commands answer "This may have run on the Mac" instead of failing. Every welcome bumps a session epoch; Screen and file sending watch it and restart on the new session with fresh tokens, with no tap. A file in flight during a swap is not resent by itself: the Mac may already have saved it, so the item says "It may have reached the Mac. Check Downloads, or send it again." (round 2). A transfer ID with host-side deduplication, and resume, are 1.x. The keep-awake toggle is sent again after each welcome. |
| CONN-21 | **No replay after a stall.** Past the suspect threshold, input is held on the phone instead of queueing in TCP, and on recovery the full held-state heartbeat goes first, then: relative moves as one summed delta; absolute moves as the latest position only; a click (button down and its up) and a key tap dropped as a pair if older than 0.5 s, never half; scrolls and gestures older than 0.5 s dropped; typed text always sent in order. |

### C4. Siri and the Action button

| ID | Change |
|---|---|
| CONN-19 | One-shots use the live connection only if it has a channel and heard from the Mac within the suspect threshold; otherwise their own short-lived connector with the same candidates, including a Bonjour browser that races like any other candidate within the 4 s budget. Cancelling closes every candidate. |

### Cut after review

- **CONN-18 (25 s background grace)** is cut for 1.1. The baseline return reconnect is 30 to 90 ms, Screen restarts on
  return anyway, and the grace brings its own expiry rules. Instead the host folds sessions from the same phone within
  60 s into one history row and holds the pill steady for 2 s across a reconnect. Revisit if the device pass shows the
  return above 0.5 s.

## 4. What stays the same

Pairing, Noise IK and the keys, the port, Bonjour naming, permissions, one phone in control, held-input release timings
(1 s after the last heartbeat, at once on leaving the foreground), and the wire protocol version (new fields and the new
event and goodbye reason are optional to older apps).

## 5. Tests

**State machine, in the simulator** (relay; the relay gains a second route so one route can freeze while the other
passes): cold launch with a stale route; freeze with and without a working second route; blips of 0.6 s (no swap);
old link speaking while the replacement connects, after it is ready, and right after promotion; a key held through a
swap (Ferry Probe shows it held after, released once at the end); Screen open through a swap (resumes, no tap); host
restart; hard drop; exactly one hello and no pending candidate left after every race; an 8 s Shortcut through a
one-shot; an intent after the app was used and backgrounded for 60 s. FerryKit unit tests for route ranking, merging,
dedupe, liveness thresholds and the race state machine.

**Device pass (release gate, from the two journals):**
1. Unlock or return to the first input injected on the Mac: median and worst of 10. Release requirement 2 s (PRD);
   aim 0.5 s when the route has not changed.
2. Unplanned session swaps per hour of foreground use on home Wi-Fi, office Wi-Fi, peer-to-peer and Personal Hotspot:
   1 or fewer.
3. Manual recoveries in a day of normal use (reconnect taps, "Tap to try again", resends): 0.
4. Walk test: Pad mode with a finger moving from the couch to the kitchen and back; longest input gap and whether the
   session held.
5. Screen back with no tap after a forced swap.
6. Intents from the lock screen after the app was used and backgrounded for 60 s: 10 of 10.
7. Input latency and the longest stall (PRD section 4) with all of this on; Wi-Fi off and on; Mac IP change; Mac wake;
   the office network; Control Center Wi-Fi off (peer-to-peer only).

## 6. Risks

- **Swaps on a slow but alive link.** Handled by promoting only a ready replacement and logging every suspect and
  swap; thresholds get set from a day of journals per network.
- **Peer-to-peer winning the race and staying.** Network.framework picks among the Bonjour service's resolved paths;
  the journal shows which interface won. If the device pass shows peer-to-peer winning while Wi-Fi works, split the
  Bonjour candidate per interface (fresh review 16).
- **Battery.** Pings at 4 per second while the app is open; nothing in the background.

## 7. Review round 1, decisions

Codex (C) and the fresh reviewer (F), `docs/reviews/conn11-codex.md` and `conn11-fresh.md`.

| Finding | Decision |
|---|---|
| C1, F7, F8: pending channels promoted, `preHello` held 3 s, side effects of losers | Accepted: CONN-22. |
| C2, F6, F12: replacement order, `takenOver` strands the phone on Stopped, held input lost | Accepted: CONN-23, CONN-27. |
| C3, F3: 5 s reap kills long one-shots | Accepted: CONN-24 exempts one-shots, any frame is life. |
| C4, F6: no state machine for many channels | Accepted: principle 1, one connector with attempt IDs; events join the race. |
| C5: `endpoint` is the service, not the route | Accepted: winner's effective remote endpoint. |
| C6, F2: a swap stops Screen and files | Accepted: session epoch, CONN-27. Bulk resume with offsets is 1.x; a swap resends the file from the start. |
| C7: Bonjour already races resolved paths; NWPathMonitor is a hint; better-path means new connection | Accepted. |
| F16: one Bonjour candidate per interface | Disagreed for now: Apple's service endpoint already races paths (C7). The journal checks it; split if AWDL wins while Wi-Fi works. |
| C8, F15, F21: background grace | Cut (F15) over C8's "keep as best effort": the measured return is 30 to 90 ms, so the grace buys little for its complexity. Host smooths the history row and pill instead. |
| C9, F10: address model, merge not replace | Accepted: route records, CONN-17. |
| C9, F10: `utun` addresses | Kept as `tunnel`, tried after 1 s (C), not dropped (F): dropping them would end the only Tailscale path the app has, and a late, raced attempt costs nothing visible. |
| C10, F5: liveness on the main thread, large frames | Accepted: link-queue stamps of bytes received. Moving artwork and icons to the bulk channel is 1.x. |
| C11, F9: App Nap flags prevented sleep | Accepted: CONN-20 flags fixed; test with Activity Monitor and `pmset`. |
| C thresholds, F4: never close the only link on a timer; adaptive suspect | Accepted: CONN-14. |
| F1: idle state after disconnect | Accepted: CONN-26 (existing bug). |
| F11: retry cadence, touch as an event, Mac asleep | Accepted: CONN-16. |
| F13: two Macs | Noted, not in 1.1: Hatim pairs one Mac. |
| F14, C exit tests: device gates, two-route relay | Accepted: section 5. PRD's 2 s stays the release requirement (C). |
| F17: LAN candidates hang on cellular | Accepted: prohibit cellular. |
| F18: replay after a stall | Accepted: CONN-21. |
| F19: suspect stage leaves the dot alone; not while locked or asleep | Accepted. |
| F20: 300 ms Bonjour cutoff for one-shots | Accepted: Bonjour races within the 4 s budget. |
| F22, C minor: address change event, loser labels, path detail, dedupe | Accepted. |

## 8. Review round 2 (Codex, `docs/reviews/conn11-codex-r2.md`)

Every round-1 blocker resolved; both disagreements accepted. Three majors, all accepted: no automatic file resend
after a swap (CONN-27 text), a `manual` route source that never expires (CONN-17), and per-input rules for CONN-21.
Signed off with those changes.

## 9. Build log

- **C1 host** (2026-10-13): pending set, ordered same-phone replacement with `superseded`, 5 s reap with one-shots
  exempt, 6 accepts per source, addresses with kinds in the welcome and on change, App Nap activity without the sleep
  flag, the history row folding reconnects within 60 s, the pill held 2 s. Bench with the old phone app: no
  regressions; a frozen session now ends on the host after 5 s; `pmset` shows no sleep assertion from Ferry Host.
- **C2 connector** (2026-10-13): route race, route book in FerryKit (8 tests), event kicks (Bonjour, network, touch,
  app active), idle state. Found while benching: a race held open by one slow candidate (a stale address timing out
  after 4 s) could not retry its quick routes, so a returning Mac waited for the timeout. Fixed: a failed candidate
  rejoins the running race on the next retry tick. The retry cadence became 0.5 s for the first 10 s (a refused
  connection on a LAN costs nothing), then 1 s, then 3 s. Zscaler's `100.64.0.1` answers with a reset, so tunnel
  candidates fail fast here.
