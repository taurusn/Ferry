# One Ferry Host at a time: Codex code review (2026-10-13)

Fix under review: a second Ferry Host could not listen on port 47800 and retried every 2 s for as long as it ran (2 h 41 min, 4,646 log lines on 2026-10-13). Reviewed together with the two open majors of `display-code-codex.md`.

## Round 1

No blockers.

- **Major — the single-instance lock fails both open and closed incorrectly.** [HostController.swift:294](/Users/hatim/Desktop/ferry/FerryHost/App/HostController.swift:294) allows startup when `open` fails, so an unreadable/corrupt `host.lock` lets two copies run; the second then successfully moves to an arbitrary port while sharing identity and stores. Conversely, any `flock` error—not just `EWOULDBLOCK`—is reported as another instance, so a legitimate copy can exit on filesystem/I/O errors. **Fix:** distinguish acquired, contended, and operational-error outcomes; retry `EINTR`, treat only `EWOULDBLOCK` as another instance, and surface other errors without starting the server.

- **Major — a system-chosen port breaks saved non-Bonjour routes after a restart.** [HostServer.swift:45](/Users/hatim/Desktop/ferry/FerryHost/Session/HostServer.swift:45) chooses a new arbitrary port each launch or listener recreation. A phone away from the LAN using a saved Tailscale/address route still has the previous port and cannot connect to receive the welcome containing the new one. **Fix:** persist and explicitly reuse a stable fallback port across launches/retries, or retain a deterministic fallback; Bonjour cannot bootstrap remote routes.

- **Minor — the dynamic port is stale and data-raced during listener transitions.** [HostServer.swift:21](/Users/hatim/Desktop/ferry/FerryHost/Session/HostServer.swift:21) is written on the server queue and read from other queues without synchronization. It also remains zero or the old value until `.ready`; opening pairing then can create a QR for occupied port 47800 or a stale prior port. **Fix:** protect the port with a mutex/atomic state, mark it unavailable while restarting, and delay or regenerate pairing invitations until the listener is ready.

- **Minor — the Makefile proceeds after its wait expires.** [Makefile:25](/Users/hatim/Desktop/ferry/Makefile:25) launches the new copy even if the old process remains. If shutdown takes long enough, the new copy loses the lock and exits successfully; the target can finish with the old build or eventually no host. **Fix:** after the loop, fail if `pgrep` still matches, or terminate forcefully and verify exit. The loop syntax itself works under make’s `/bin/sh`.

Fix 2: **no findings**. Direct calls from the serial session queue preserve enqueue order, and the streamer’s `queue.sync` calls do not form a queue cycle.

Fix 3: **no findings**. The live-stream failure path now invalidates frames and closes the matching video channel, causing the phone to leave `.streaming`.

The `O_CLOEXEC` lifetime, crash release, current non-sandboxed target, and `exit(0)` during SwiftUI initialization have no additional findings. Fix 1 handles the ordinary observed duplicate-copy case, but is incomplete for the scenarios above; fixes 2 and 3 do what they claim.
## Response (Claude, 2026-10-13)

1. **Lock fails open and closed incorrectly.** Accepted. `SingleInstance.claim` returns acquired, elsewhere or failed. EINTR retries; only EWOULDBLOCK counts as another copy; a folder, `open` or other `flock` error throws inside the startup `do`/`catch`, so nothing starts, the menu shows the reason and the log gets a `start failed` line. Checked with `host.lock` set to mode 000: "start failed: Ferry Host could not lock its folder in Application Support (Permission denied)." and no listener.
2. **A system-chosen port breaks saved routes after a restart.** Accepted. The fallback port is saved (`fallbackPort` in Ferry Host's defaults) and asked for again on the next launch and on any rebuilt listener; only if that one is taken too does the system pick a new one, which is then saved. Checked: with another program on 47800, two launches in a row both listened on 64367. Residual, accepted: when 47800 is free again and Ferry Host relaunches on it, a phone away from Bonjour that only knows the fallback port fails until it next connects through Bonjour and gets a welcome.
3. **Port read across queues, stale during restarts.** Accepted in part. The port is a `Mutex`, reset to 0 at every restart. Not changed: a pairing invite made in the moment the listener is restarting carries 47800; pairing needs Bonjour on the same network anyway.
4. **Makefile goes on after its wait.** Accepted. A copy still running after 5 s is killed with `-9`.

Fixes 2 and 3 (the display majors): no findings.

## Round 2: verification of the fixes (Codex)

### Verdicts

1. **Lock outcomes — fixed.** Operational failures stop startup and surface/log the error; only `EWOULDBLOCK` becomes `.elsewhere`, with `EINTR` retried.

2. **Stable fallback port — fixed.** The `fixed → saved → any` progression works, successful fallback ports persist, and each launch starts with 47800.

3. **Synchronized/reset port — partly fixed.** The stored port is mutex-protected and reset on restart, but callers read it twice, allowing inconsistent values during that reset; see the new issue below.

4. **Makefile shutdown — partly fixed.** [Makefile:26](/Users/hatim/Desktop/ferry/Makefile:26) sends `SIGKILL`, but never verifies termination and suppresses `pkill` failure with `|| true`. If the kill fails or remains pending beyond 0.5 seconds, the replacement can still lose the lock and exit. Poll once more after `SIGKILL` and fail if the process remains.

### New problem

- **Minor — a restart can publish and persist port 0.** [ControlSession.swift:171](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:171) and [HostCore.swift:522](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:522) each read `server.port` separately for the condition and result. If the first read is nonzero and `restart()` resets the port before the second, a welcome contains `.some(0)`—which the phone persists—or a pairing invite encodes port 0, worse than the accepted 47800 fallback. Read the port once into a local variable and derive the optional/default from that snapshot.

No new blockers or majors.
## Response (Claude, 2026-10-13)

- **Port read twice.** Accepted. `HostServer.advertisedPort` reads the port once; the welcome and the pairing invite both use it, so neither can carry port 0.
- **Makefile does not check the kill.** Accepted. After `-9` it polls up to 2 s more and stops with "Ferry Host did not quit" if the copy is still there. Checked under `sh` with a process that ignores SIGTERM: it was killed and the step went on.

## Round 3: confirmation (Codex)

(a) **Fixed.** `advertisedPort` snapshots `port` once; both welcome and pairing invite use it.  
(b) **Fixed.** Both Makefile targets poll after `SIGKILL` and exit 1 if the process remains.  
**New problems:** None found in the scoped changes.