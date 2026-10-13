# Connection 1.1, fresh-eyes review (Claude, no prior context)

Reviewed `docs/design/connection-1.1.md` (draft, 2026-10-13) against the code as it stands: `MacConnection.swift`,
`Discovery.swift`, `AppModel.swift`, `FerryIntents.swift`, `ScreenSession.swift`, `Screen.swift`, `FileSender.swift`,
`Link.swift`, `SecureChannel.swift`, `HostServer.swift`, `HostCore.swift`, `ControlSession.swift`, `CommandRouter.swift`,
`PairingWindow.swift` (the handshake limiter), and PRD sections 4, 6.2, 6.12 and 9. Everything here comes from reading
code and the iOS 26.5 / macOS 26.5 SDK headers. Nothing was run on a device or in the simulator. Confidence on Apple
behaviour is marked on each claim.

**Verdict.** The direction is right: measure first, race routes, act on events, keep the dot honest. Three blockers
must be fixed before building; two are existing bugs that the proposed exit tests would not catch. The main change I'd
ask for in the design: never close a quiet channel on a timer while nothing better is ready, and make a session swap
cheap (Screen, files, held input and keep-awake survive it). On real Wi-Fi, swaps will happen far more often than they
do in the simulator.

**Where each question is answered.** 1, new failures and races: findings 2, 3, 5 to 9, 12. 2, thresholds: 4 (with a
table), 11, 19, 20. 3, what a user would feel most: 1, 10, 11, 13, 18. 4, what to cut: 15. 5, exit tests: 14.

## Blockers

### 1. Siri and the Action button fail after Ferry has been used and backgrounded

**Problem.** `disconnect()` clears the channel but leaves `state` at `.connected` (`MacConnection.swift:85-89`). The
background path calls it (`AppModel.swift:197-201`). `OneShot.run` trusts `state == .connected` and calls `c.run`
(`FerryIntents.swift:12-14`), whose guard needs a channel (`MacConnection.swift:350`), so it throws "Not connected to
the Mac." The one-shot client never runs, and neither would the CONN-19 racer.

**Scenario.** On the couch with a film on the Mac. Hatim uses Ferry, locks the phone and puts it down. A minute later
he presses the Action button to pause and hears "Not connected to the Mac." This repeats every time until the app is
next brought to the front or iOS kills it. The CONN-19 exit test (a stale first address, presumably from a fresh
launch) would pass while this case, the common one, fails. The same root cause briefly shows a green dot over a dead
connection on the first frames after unlock, and in the app switcher snapshot (principle 3).

**Fix.** `disconnect` moves to a non-connected state (a new `.idle`). `OneShot.run` uses the live connection only when
it has a channel and has heard from the Mac within the liveness threshold, and otherwise goes to the racer. Add an exit
test: use the app, background it for 60 s, run an intent from the lock screen, 10 of 10.

### 2. A session swap, or the background grace, leaves Screen stopped until a tap

**Problem.** Screen restarts only from `onAppear` or from a change of `connection.state` to `.connected`
(`Screen.swift:56`, `65-71`). CONN-14's takeover and CONN-18's grace both keep the state at `.connected`, or return to
it before the old video channel has died, so the restart never fires or fires too early.

**Scenario A (CONN-14).** Screen is streaming. Control goes silent; at 1.5 s the phone promotes the replacement and the
welcome arrives. Screen's `onChange` either does not fire (the state never left `.connected`) or fires while
`session.state` is still `.streaming`, because the video channel on the dead route has not closed yet, and hits
`default: break`. The host, on the new hello, ends the old session and closes its video (`HostCore.swift:185-189`,
`ControlSession.swift:478`). When the phone finally sees the video close (a FIN, or keepalive about 5 s later on a dead
route), `ScreenSession` shows "The screen stopped. Tap to try again." (`ScreenSession.swift:86`) and nothing restarts
it. The user sees a frozen picture, then has to tap.

**Scenario B (CONN-18).** In Screen mode, switch to Messages for 5 s and come back. The background path stopped the
screen (`AppModel.swift:198`; `ScreenSession.stop` sets `.idle`). On return the session continues, the state never
changes, and SwiftUI does not call `onAppear` again on foregrounding (high confidence). Screen stays idle. Today this
works only because the reconnect passes through `.connecting`.

File transfers break the same way: the host's old session closes bulk, and `FileSender` marks every item "The
connection closed." (`FileSender.swift:87`, `130`) for the user to send again.

**Fix.** Give `MacConnection` a session epoch that bumps on every welcome (`welcome.sessionID` already exists). Screen
and FileSender watch the epoch; on a change they close their channels and start again with new tokens, with no tap.
Add both scenarios to the exit tests.

### 3. The host's new 5 s silence rule kills Siri "Run a shortcut"

**Problem.** A one-shot sends hello, one command, then nothing (`FerryIntents.swift:62-70`). The host marks a session
as heard only on hello, ping and input (`ControlSession.swift:94`, `116`, `158`). The proposed host companion ("a
control session silent for 5 s ends") therefore ends a one-shot 5 s after its hello. Shortcuts are allowed up to 70 s
(`ControlSession.swift:243-247`).

**Scenario.** "Run Morning setup on my Mac", a Shortcut that takes 8 s. The Mac runs it, the host closes the one-shot
at 5 s, the reply never arrives, and Siri says "Could not reach the Mac." CONN-9 forbids a resend, so nothing recovers.
A Launch feature (INT-1) regresses.

**Fix.** Exempt one-shot sessions from the silence rule (they keep their 75 s cap), or have `OneShotClient` ping once
a second while it waits. Add an 8 s Shortcut to the exit tests.

## Major

### 4. Closing the old channel at a fixed 1.5 s turns survivable stalls into session restarts

**Problem.** CONN-14 closes the old channel after 1.5 s of silence whether or not a replacement is ready. On real Wi-Fi,
many 1 to 3 s silences end with the same TCP connection still usable, because neither device changed address. Closing
it gives up that recovery, and the replacement is not faster: its first SYN is lost in the same gap, and Darwin's TCP
waits about 1 s before each early SYN retry (medium confidence, from xnu's SYN backoff table; log it on device).

**Scenario.** Walking from the couch to the kitchen on a mesh network. The phone roams between nodes on one SSID: tens
of milliseconds with 802.11r, a few hundred milliseconds to about 2 s without it, and longer on office 802.1X without
fast roaming (medium to high confidence, general Wi-Fi behaviour). NWPathMonitor does not report a roam within one SSID
(medium confidence: the interface and addresses stay the same), so CONN-16 gets no event. At 1.5 s the session dies.
The user pays for a new session (Screen restart, a dropped drag, keep-awake cleared per finding 8, failed in-flight
commands) for a stall the old socket would have ridden out.

What I expect per link (medium confidence; general behaviour, not measured here):

| Link | Causes of silence | Effect of 0.75 s and 1.5 s |
|---|---|---|
| Home Wi-Fi, one access point | background scans at the edge of coverage, Bluetooth coexistence on 2.4 GHz with AirPods, AWDL activity from AirDrop or Continuity | suspect fires now and then; close is rare |
| Mesh or office Wi-Fi | roaming between access points | close fires on every slow roam |
| Peer-to-peer (AWDL) | channel switching, more so when the infrastructure network is on another channel | jitter in the hundreds of milliseconds; suspect fires often |
| Personal Hotspot | the phone is the access point | thresholds probably fine while in the foreground; the weak point is the Mac rejoining after it sleeps, which may need a click on the Mac (low to medium confidence) |

**Fix.** Close the old channel only when (a) a replacement has finished its handshake and the old one is still silent
at the promotion threshold, (b) the old connection fails at the transport level or reports not viable, or (c) a hard
limit of about 8 s passes. While the link is silent, open a fresh replacement every 0.5 s; each fresh connection avoids
the SYN backoff. Show "Reconnecting" at 1.5 s either way, since that is only a label. Derive the suspect threshold from
measured round trips (for example, the larger of 0.75 s and four times the p99 of the last minute). Ship CONN-14 in
shadow mode first: log when it would have fired, for a day each on home Wi-Fi, office Wi-Fi, AWDL and hotspot, and set
the numbers from those logs.

### 5. Liveness is measured on the main thread, so the phone's own hangs count as silence

**Problem.** The ping timer runs on the main run loop (`MacConnection.swift:288-300`), and frames reach `handle`
through `DispatchQueue.main.async` (`135`, `146-153`). The Mac only sends pongs in reply to pings. "Any frame from the
Mac" also only counts once a whole frame has arrived.

**Scenario A.** The main thread hangs for 1.6 s: the keyboard shown for the first time, the Layouts editor, a large
SwiftUI redraw on return from the background, a big JSON decode. During the hang the phone sends no pings, so the Mac
sends no pongs. When the hang ends, the newest frame from the Mac is 1.6 s old, and the check closes a healthy session.
This follows from the code (high confidence); how often it happens needs the journal.

**Scenario B.** Replies can be up to 256 KB and events up to 512 KB (`Frame.swift:30-41`). Now-playing artwork and app
icons travel on the control channel (`Commands.swift:205`). On a degraded AWDL link at 1 to 2 Mbit/s, one artwork reply
takes more than 1.5 s. No frame completes in that time, although bytes arrive throughout, and the phone swaps the
session.

**Fix.** Stamp "last bytes received" in `TCPLink`'s receive loop (`Link.swift:93-101`) on the link's own queue, and
run the check on that queue. Measure silence from the oldest unanswered ping as handed to the link, or have the host
send its own tick every 0.25 s, so a phone-side hang cannot look like a dead link. If the checker itself fires more
than half a period late, re-arm without acting. Later, move artwork and icons to the bulk channel so control frames
stay small.

### 6. A same-phone replacement can strand the phone on "Stopped"

**Problem.** When a phone's new session sends hello, the host ends its older session with `Goodbye(.takenOver,
"Replaced by a new connection from the same phone.")` (`HostCore.swift:185-186`). The phone maps every `.takenOver` to
`.stopped`, which never reconnects by itself (`MacConnection.swift:242`). Section 6 of the design names this replacement
as the safety net ("Two sessions at once"), while the design adds concurrent attempts: the suspect-stage replacement,
CONN-16's event attempts and the blind retry. Today's `open()` also replaces `channel` without closing an attempt
already in flight (`MacConnection.swift:124`).

**Scenario.** The link stalls. At 0.75 s CONN-14 starts replacement R. At 1.0 s the phone's path changes, and CONN-16
starts an attempt E "at once", because the text describes them as separate mechanisms. Both finish their handshakes.
At 1.5 s R is promoted and sends hello, and E's handler also sends hello. The host registers R, then E, and sends
`.takenOver` on R. If R is the phone's current channel at that moment, the phone shows "Replaced by a new connection
from the same phone." in Stopped and stays there until a tap. Each step is rare, but the design multiplies the triggers.

**Fix.** Give self-replacement its own goodbye reason (`.superseded`) that the phone ignores, and keep `.takenOver` for
another phone. State the invariant in the design: one connector per Mac; events join the running race (deduplicated,
debounced 100 to 200 ms) and never start a second race; at most one hello in flight; frames from any channel other
than the current one are dropped.

### 7. Racing runs into the host's flood limits

**Problem.** `HostServer.accept` charges every TCP accept to its source address, 3 per second, before any handshake
(`HostServer.swift:82-90`, `PairingWindow.swift:82-98`). `admitPreHello` counts every finished handshake for a full
3 s, even if the channel closes at once, up to 8 (`HostCore.swift:157-166`). The race candidates are usually one IP:
at home the last good route, the Bonjour resolution and the saved LAN address are all 192.168.1.50.

**Scenario.** Screen mode on a degraded link. That is exactly when the 150 ms stagger lets every candidate start,
because each handshake takes longer than the stagger. Three candidates reach the Mac from 192.168.1.20 within 300 ms.
The winner is promoted, and Screen reopens video within the same second. That fourth accept from the same source is
cancelled silently, and Screen shows "The screen stopped. Tap to try again." After a few flaps `preHello` reaches 8,
and the host closes the winner's own channel right after its handshake.

**Fix.** Deduplicate candidates by resolved address and port, so each IP gets one attempt per race. Decrement
`preHello` when a channel closes. Raise the per-source limit to about 6; the overall cap of 10 per second still bounds a
flood.

### 8. Dropped candidates and replaced sessions turn keep-awake off

**Problem.** `ControlSession.closed()` clears keep-awake under a key made from the phone ID (`ControlSession.swift:480`;
the key comes from `CommandRouter.swift:81`). A race loser that finished its handshake is already a ControlSession
(`HostCore.swift:168-174`; it joins `controls` before hello), and its close runs the same line. So does the old
session on every swap. The phone does not send keep-awake again after a welcome.

**Scenario.** Reading a long document on the Mac from the couch, with keep-awake on from Ferry's More screen and no
video playing to hold the Mac up. A suspect stage starts a replacement, the old link speaks again, and the phone drops
the replacement. The host closes it and releases keep-awake. Twenty minutes later the Mac idles to sleep while the
phone's toggle still reads on.

**Fix.** Track keep-awake per session, or per phone with a count of sessions that sent hello. Skip all cleanup side
effects for sessions that never sent hello. The phone re-applies keep-awake on each welcome when the user turned it on.
Count only sessions that sent hello in `updateStayAwake` and `publishSessions` as well.

### 9. CONN-20's activity keeps the Mac from sleeping, and its exit test requires that

**Problem.** `ProcessInfo.ActivityOptions.userInitiated` includes `idleSystemSleepDisabled`. The macOS 26.5 SDK
defines `NSActivityUserInitiated = (0x00FFFFFFULL | NSActivityIdleSystemSleepDisabled)` (`NSProcessInfo.h:155`; high
confidence, read here). CONN-20 as written keeps the Mac from idle sleep whenever a phone is connected, on battery as
well. That overrides INT-5, which makes staying awake an owner opt-in that applies only on power. The exit test checks
`pmset -g assertions`, where an App Nap activity without sleep prevention does not appear, so the test can only pass
with the sleep-preventing flag.

**Scenario.** A MacBook Air on battery, with Ferry left open in Media on the table: the Mac never idles to sleep.

**Fix.** Use `[.userInitiatedAllowingIdleSystemSleep, .latencyCritical]` (header line 156). Test it with Activity
Monitor's App Nap column (No with a phone connected, Yes after it leaves), and check that `pmset -g assertions` shows no
PreventUserIdleSystemSleep from Ferry Host unless INT-5 is on.

### 10. Replacing the address list on every welcome loses the addresses for other places

**Problem.** CONN-17 replaces the stored automatic list with the Mac's current addresses. A MacBook moves between home
and the office, and each welcome keeps only the place it is in now.

**Scenario.** After a day at the office the list holds 10.2.x plus Zscaler's 100.64.0.1. In the evening at home,
Bonjour is blocked or slow (some mesh and ISP routers filter multicast), and Ferry has no home address left, although
the pairing QR gave it one. The same happens after one welcome over the hotspot.

**Fix.** Merge instead of replacing. Keep a short history of addresses with their kind and last success, capped at
about 8, and drop entries not seen for 30 days. Rank addresses on one of the phone's current subnets first. Try
addresses outside them only after Bonjour and same-subnet candidates have had about 1 s: this also stops the phone from
sending a Ferry handshake to whatever device holds 192.168.1.140 on a hotel network, which would tell that device "a
Ferry phone is here" (against the spirit of PAIR-1). Drop `utun` addresses from 1.1: the baseline shows them as noise
(Zscaler's tunnel), each one costs a hanging 4 s attempt, and remote access has its own track.

### 11. Retries are too slow for Mac wake, and the user's touch is not an event

**Problem.** The blind retry keeps its 3 s cap, and CONN-16's events may never fire when the Mac wakes. With a Bonjour
Sleep Proxy on the network (an Apple TV, possibly a HomePod), the Mac's records stay registered while it sleeps, so the
browser sees no "appeared" on wake (high confidence that the proxy keeps the records; medium that NWBrowser then
reports nothing). Mac wake then costs up to 3 s plus the Mac's Wi-Fi rejoin, against the PRD target of 2 s. The design
also leaves out the strongest event of all: the user touching the pad while the dot says Reconnecting.

**Scenario.** The lid is closed over lunch and opened again with the phone on the desk and Ferry open. The user swipes,
nothing happens for 3 s, and they swipe again.

**Fix.** Retry every 1 s for the first minute in the foreground, then every 3 s. Any touch on the pad or a control
while not connected starts an attempt at once; the touch itself is dropped (finding 18). After the Mac announces sleep,
stop automatic retries after about 10 s and show "Mac is asleep", retrying on touch. With a sleep proxy and "Wake for
network access" on, a SYN to Ferry's port may wake the Mac, so endless retries could keep waking a closed laptop (low
to medium confidence; check once at home).

### 12. A swap drops held input and reports commands as failed when they ran

**Problem.** `teardown` clears `heldKeys` and `heldButtons` and fails every pending command with "The connection
closed." (`MacConnection.swift:160-174`). On a swap, CONN-4's re-press after a stall is lost, and commands that already
ran on the Mac report failure. CONN-9 forbids the resend.

**Scenario.** Dragging a window when a 1.6 s stall hits: the host releases the button at 1 s, the new session never
presses it again, and the rest of the drag only moves the pointer. Or "Quit Xcode" goes out just before the stall:
Xcode quits, and the phone says "The connection closed."

**Fix.** On a swap, keep the held sets and send a heartbeat as the first input on the new session; the host's empty
`HeldInput` then presses them again. Resolve pending state-changing commands with "may have run on the Mac" wording,
or carry the request IDs into the new session so the Mac can answer from its `completed` table (that table is per
session today).

### 13. With two Macs, Ferry waits on the wrong one

**Problem.** `currentMac` is sticky (`AppModel.swift:112`), and the design only races routes to one Mac.

**Scenario.** One Mac at the office and one at home (PAIR-8). Opening Ferry at home, it keeps trying the office Mac
while the home Mac is on Bonjour. Every evening the user opens the Macs list and picks it.

**Fix.** If the current Mac has not answered within about 1.5 s and exactly one other paired Mac is visible on Bonjour
or answers on its last good route, switch to it and say so in one line ("Connected to Home iMac"). Both are paired, so
this is safe. It only matters with two paired Macs; rank it minor if that is not the real setup.

### 14. The exit tests check the state machine on loopback, not what the user feels

**Problem.** The simulator shares the Mac's network stack, so Bonjour, connect times and drops are loopback numbers.
Every test uses `-FerryTestEndpoint`, so all candidates go through the one relay; in the CONN-14 freeze test the
replacement freezes too, and the test only proves that the label says "Reconnecting". "Freeze under 0.7 s: no
reconnect" proves the constant, not the false-positive rate in the field. No test measures the first input after
unlock, Screen resuming without a tap, Siri after the app was backgrounded, or taps per day.

**Fix.** Keep the relay tests as checks of the state machine, and make the exit gate these, read from the two journals
on the device:
1. From unlock or return to the first input injected on the Mac: median and worst of 10, target 0.5 s or less when the
   route has not changed.
2. Unplanned session restarts per hour of foreground use on home Wi-Fi, office Wi-Fi, AWDL and hotspot: target 1 or
   fewer.
3. Manual recoveries in a full day of normal use, counted from the journal (reconnect taps, "Tap to try again", Macs
   list switches, file resends): target 0.
4. A walk test: Pad mode, finger moving, from the couch to the kitchen and back. Record the longest input gap and
   whether the session survived.
5. Screen back with no tap after a forced swap and after a 5 s app switch.
6. Intents from the lock screen after the app was used and then backgrounded for 60 s: 10 of 10.

A relay with two routes (freeze route A while route B keeps passing) makes the swap itself testable in the simulator.

### 15. Cut CONN-18 and the tunnel candidates

CONN-18 buys little. The baseline shows a 30 to 90 ms reconnect on return, and Screen restarts anyway, because
background stops it under CONN-4. The cost: a background task with its own expiry rules, scenario B of finding 2, a
privacy footnote, and an interplay with intents. Cut it, and make the return fast instead (finding 1, last good route
first). On the host, fold sessions from the same phone within 60 s into one history row, and keep the pill steady for
2 s across a reconnect. That fixes what the baseline row actually complains about.

Also cut the tunnel candidates and their 600 ms stagger (finding 10). Keep the two-stage replacement in CONN-14 once
findings 4, 7 and 8 are in: holding a ready replacement until 1.5 s avoids needless swaps during 0.75 to 1.5 s gaps.

## Minor

### 16. AWDL can win the race and stay

Network.framework may resolve a Bonjour service over `awdl0` even when infrastructure Wi-Fi also works (low to medium
confidence on how it chooses). A race won by a few milliseconds over AWDL leaves the session on the more jittery link,
and AWDL use also takes airtime from the infrastructure link. After a router reboot the session falls back to AWDL,
which is good, but it never moves back. A Bonjour win over AWDL or IPv6 link-local also records `fe80::…%awdl0` as the
last good route, which is useless as a direct address later (medium confidence: the AWDL link comes up for a browse or
resolve, not for a bare address).

**Fix.** Build one candidate per service and interface from the browse result's `interfaces` (already logged at
`Discovery.swift:42-45`), using `NWParameters.requiredInterface`: infrastructure first, AWDL 150 ms later. Store the
last good route by kind ("Bonjour on awdl0" means start the Bonjour candidate first). When the session is on AWDL and
an infrastructure result appears, move during an input lull. Compare input p95 per interface in the device pass.

### 17. LAN candidates hang on cellular

When Wi-Fi is down (router reboot, walking outside), a candidate for 192.168.1.50 is routed over cellular and hangs for
the full 4 s timeout. Set `prohibitedInterfaceTypes = [.cellular]` on LAN and hotspot candidates so they fail at once
(present in the iOS 26.5 SDK; high confidence). In the device pass, check whether a VPN on the iPhone, such as Zscaler
on a work phone, captures the LAN route at the office.

### 18. Input during a stall is queued and replayed

While the old channel is silent, the phone keeps writing pointer moves and taps into TCP (`MacConnection.swift:328-329`).
If the link recovers at 1.2 s, the Mac injects 1.2 s of movement in one burst, and by then the user, who saw nothing
happen, has usually swiped again. Once past the suspect threshold, add moves into one delta and send it when the link
speaks, and drop taps older than about 0.5 s.

### 19. The suspect stage should leave the dot alone

Turning the dot to the ring at 0.75 s will flicker on AWDL and on busy Wi-Fi. CONN-6 defines the ring as measured link
quality; reusing it for "might be dead" gives one shape two meanings. Keep the suspect stage invisible and show
"Reconnecting" at promotion. Liveness must also leave `.asleep` and `.locked` alone: no ring, and no racing against a
Mac that has said it is going to sleep.

### 20. CONN-19's 300 ms Bonjour cutoff

mDNS responders deliberately delay answers to shared records by 20 to 120 ms (RFC 6762; high confidence), and a phone
just woken from lock may need longer to bring its radio up. With a 4 s budget there is no reason to cut Bonjour off at
300 ms; let it race like any other candidate until the budget runs out.

### 21. If CONN-18 stays: expiry and the resumed socket

The expiration handler must send goodbye and end the task, or iOS terminates the app (high confidence, UIKit
documentation). The time allowed, about 30 s, can be shorter (medium confidence). If the app was suspended with the
socket open, the socket may be dead or reclaimed on return (TN2277; medium to high confidence). So on `.active`, if
nothing has arrived for longer than the threshold, promote a replacement at once instead of waiting for the timer.

### 22. Small host items

A mid-session address change (docking to Ethernet, then turning Wi-Fi off) reaches the phone only at the next welcome;
send an addresses event when the Mac's addresses change. Losers that never sent hello write "session end" lines in the
host log; label them so the journal reads cleanly.

## What I agree with

- Measuring first. CONN-13's journals on both sides are the most valuable part of the change; every finding above
  needs them to be confirmed or dropped.
- Racing routes with the last good route first, and letting a Bonjour result join mid-race. The 4.3 s cold start with
  a stale address is a real daily cost, and this fixes it.
- The safety argument for racing: with Noise IK and the pinned key, a wrong host fails at the first message.
- Secondary channels going to the winner's resolved address, so control and video share one route.
- Reconnecting on events (Bonjour, path, app active, viability) as well as on the timer.
- "The dot never lies", with liveness on the phone and a silence limit on the host (with the one-shot exemption).
- An App Nap activity on the host, with the flags corrected.
- Leaving pairing, keys, port, the wire version and the release timings unchanged; the optional welcome field keeps
  older hosts working.
- The device pass list, especially the office network and Control Center Wi-Fi off, which leaves peer-to-peer Wi-Fi
  running (high confidence, Apple's documented behaviour).
