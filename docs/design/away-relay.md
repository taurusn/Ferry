# Ferry: reach the Mac from away through the SEET relay

Started 2026-11-25 on Hatim's ask: "make one of the retries of the connection be over the seet server, tunneled to my phone". Builds a personal v0 of step 2 and 3 in `docs/research/backend/README.md` section 6 (relay on SEET, invite-only), without the API or accounts. Reviewed by Claude alone (his call: "don't do reviews, review it yourself").

## Two-minute read

| Question | Answer |
|---|---|
| What | One more route in Connection 1.1's race: through a small relay on SEET (57.129.119.244, Frankfurt). It starts 1.5 s into a race, so at home the local routes win and the relay is never dialled. |
| How | Ferry Host keeps one outgoing TCP connection to the relay. The phone dials the relay with the Mac's dial ID; the relay asks the Mac for a fresh connection and joins the two. Noise IK runs end to end inside, unchanged, so the relay only ever sees ciphertext. Every channel (control, screen, files, Siri's one-shots) goes the same way. |
| Who may | Only phones with the new per-phone permission **Allow from away** (off by default, Ferry Host Settings, Phones). The Mac refuses a relayed handshake from any other phone, never pairs through the relay, and sends the relay details only to allowed phones. |
| Who can use the relay | Only Macs on the relay's allowlist (one dial ID per line in a file on SEET). A stranger can neither register nor reach anything. |
| What it costs | About 86 to 127 ms each way from Riyadh to Frankfurt (measured 2026-10-11 and 2026-10-13), so 200 to 300 ms round trip phone to Mac. Keys, media, apps, Code, files: fine. Trackpad and Screen: usable, laggy. A Riyadh relay later fixes that with the same code. |
| Back home | When the phone sees the Mac on Bonjour or the network changes while on the relay, it races the local routes and moves the session over when nothing is held. |

## Features

| ID | Feature | Tier |
|---|---|---|
| CONN-28 | **Relay route.** The phone keeps the Mac's relay route (host, port, dial ID) from the welcome and from a `relay` event, and adds it to every race (app, warm, Siri) as `via=relay`, 1.5 s after the race starts, cellular allowed. Screen and file channels follow a relay win through the relay. A host that serves the relay feature and sends no route clears the saved one. | v0 |
| CONN-29 | **The Mac's relay link.** Ferry Host registers with the relay when "Reach this Mac from away" is on in Settings: one outgoing connection, relay pings every 20 s, reconnects on silence (50 s), on a network change and with backoff 1 s to 30 s. Each `OPEN` from the relay dials a new connection that Ferry Host treats as an incoming one, marked away. At most 6 opens a second and 16 waiting at once. | v0 |
| CONN-30 | **Allow from away.** Per-phone permission, off by default, also on the Allow sheet. Inside the handshake a relayed channel needs it; pairing through the relay is always refused. Turning it off ends a relayed session at once and takes the route off the phone. | v0 |
| CONN-31 | **The relay.** `relay/ferry_relay.py` (Python, no packages) on SEET in Docker, TCP port 47900, Cloudflare not involved. Joins two connections by connection ID and copies bytes; allowlist of dial IDs; preamble at most 256 bytes within 5 s; an `OPEN` not answered in 6 s closes the phone's side; at most 32 joined pairs per Mac; logs counts only. | v0 |
| CONN-32 | **Back to local.** On the relay, Bonjour seeing the Mac or a network change starts a warm race without the relay; a local winner takes over as a standby does (when nothing is held). | v0 |
| CONN-33 | **Honest state.** Ferry Host's log and session line say `from=relay`; the phone's log says `via=relay`. | v0 |

## Wire

All preamble lines are ASCII, end in `\n`, and come before any Noise byte.

- Mac control: `FERRY-RELAY/1 HOST <secret>` (secret = 32 random bytes, base64url, kept by Ferry Host in Application Support, mode 600). Relay answers `OK <dial>` or `NO <reason>` and closes. Then the relay sends `OPEN <cid>` and `PING`; the Mac answers `PONG`.
- Phone: `FERRY-RELAY/1 DIAL <dial>` then at once the Noise handshake as initiator.
- Mac data: `FERRY-RELAY/1 ACCEPT <cid>` then the Noise handshake as responder.
- `dial` = base64url of SHA-256(`ferry-relay-dial/1` + secret bytes), first 16 bytes. Phones only ever learn the dial ID, so no phone can register as the Mac.
- A new `HOST` for a dial ID replaces the old one (the Mac came back on a new network).

## Rules kept from the connectivity note

- Pairing stays in person (QR plus Allow); the relay carries only phones already paired with Allow from away on.
- The relay can refuse service; it can never let a device in. A full copy of SEET yields the allowlist (hashes) and nothing that opens a session; the Mac's secret lives only on the Mac.

## Exit test

1. Relay tests (`relay/test_relay.py`) and `make test` pass.
2. A lane host (Debug, loopback, own support folder) with the relay on, and the simulator phone with its local routes off: the control session and a Screen frame come through SEET; the phone logs `secure ... via=relay`, the host logs `from=relay`.
3. The same phone with Allow from away off: refused in the handshake, and no relay route in its welcome.
4. Hatim's iPhone on cellular with Wi-Fi off reaches his Mac through SEET; Wi-Fi back on at home moves the session to the local route.

## Build log

- 2026-11-25 08:3x: design written.
- 08:49: relay built (14 tests) and deployed on SEET (`relay/deploy.sh`, container `ferry-relay`, port 47900). Mac to relay through Zscaler: TCP connect 139 ms, ping 130 ms average.
- 08:57: FerryKit 408/408 (7 relay tests: dial vector shared with the Python relay, preamble first on a real TCP link). Ferry Host installed (rollback `build/rollback/Ferry Host-2026-11-21.app`), relay on, registered in 315 ms; Ferry on Eight.
- 09:02: Hatim turned on Allow from away for Eight; its welcome carried the route (`relay route 57.129.119.244:47900` in the phone log).
- **Exit test 4, cellular (09:03, Eight, Wi-Fi off):** link closed 09:03:30.36; relay tried at 1 ms (no Wi-Fi, so no 1.5 s wait); `secure via=relay after=1134ms path=relay pdp_ip0/cellular`; welcome at 1.86 s; host `session hello from=relay`, the local session superseded in order; Claude Code follow back 2 s later; held 110 s.
- **Back to local (09:05:20, Wi-Fi on):** Bonjour saw the Mac, `local-try reason=bonjour`, `local gen=3 via=bonjour after=393ms`, swapped with no tap.
- **Found in the phone log:** on cellular every network blip started a local try (15 in 110 s), each knocking on dead LAN addresses and waiting 4 to 5 s on Zscaler's 100.64.0.1. Fixed: a local try needs Bonjour to see the Mac or a saved route on the current network; installed on Eight 09:06.
- Not yet checked: Screen and file channels through the relay (built, same preamble path as control); exit tests 2 and 3 on the simulator (the device run covered 2's path); Arabic for the Mac's two goodbye sentences (English, like other Mac messages).
- Also seen: Ferry Host re-registers on every Mac network change (cable in or out, Zscaler); about six times in five minutes while the cable moved. Cheap, and joined pairs are separate connections, so live sessions are not affected.
