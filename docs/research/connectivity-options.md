# Ferry: reaching the Mac from anywhere

Research for Hatim, 2026-10-13. (Three references to Connection 1.1 updated by Claude the same day, after its design review: tunnels start at 1 s, the background grace was cut.) Read-only: no code or settings changed. It builds on the five options proposed on 2026-10-11 (vault: `wiki/projects/Ferry/Ferry connectivity.md`).

**Where the numbers come from.** All measurements in this file were taken on 2026-10-13 between 10:56 and 11:20 (+03) at the HUMAIN office on Wi-Fi, with Zscaler running. Hatim's home (STC 5G CPE) and the iPhone on cellular were not measured. Section 5.6 has a 10-minute test for both.

Confidence labels: **stated** (a primary source says it; raw text checked), **high** (measured here, or read in Ferry's code or Apple's SDK), **medium** (strong inference or a single secondary source), **speculation** (an idea with its reasoning).

---

## 1. Two-minute read

- **The relay's location decides how Ferry feels away from home.** From the office, servers in Riyadh answered in 6 to 8 ms at best, Oracle Jeddah and Riyadh in 18 to 21 ms, Google Dammam in 22 ms. SEET answered in 86 ms at best, and Tailscale's nearest relay (Dubai) swung between 18 and 197 ms depending on which of the office's two internet lines a packet took. A relay inside Saudi Arabia should cost only a few ms over a direct path (estimate from these numbers), so it becomes the main build and hole punching drops to an optional later step.
- **Seamlessness comes from a path layer on the phone.** Race every route at once, re-dial on every network change, go back to local when home, and wait at the relay when the Mac is away. No transport in this list gives that on its own. The committed code has none of it; Connection 1.1, drafted today, builds the local half (section 3).
- **Everything recommended works on the free team.** Paid-only, checked in Apple's capability tables: Multipath TCP, Network Extensions (so any VPN), Push Notifications, iCloud. Wi-Fi Aware is iPhone and iPad only: the macOS 26.5 SDK marks the whole framework unavailable.
- **Recommended stack:** path layer, then a Ferry Relay in Riyadh or Jeddah with "Allow from away", then UDP for trackpad input, then a direct-path upgrade only if the home test shows it can work. Tailscale with a Riyadh peer relay is the no-code stopgap until then.

### Ranking

Seamless = behaviour day to day after setup across the moves in the objective (Wi-Fi to cellular, lock and unlock, background, Mac sleep and wake, router reboot, Mac changing network). Build: S up to a week, M one to two weeks, L three to four weeks, XL more.

| # | Option | Seamless day to day | Trackpad and screen latency away from home | One-time setup | KSA: STC 5G home + mobile | Apple account | Build |
|---|---|---|---|---|---|---|---|
| 1 | **Path layer** (race routes, re-dial on change, slide back to local); local part drafted as Connection 1.1 | Required by every row below. On its own covers Wi-Fi, hotspot and AWDL | Always the fastest live route | None | No internet route on its own | Free | S to M |
| 2 | **Ferry Relay in KSA** (TCP on 443, small VPS in Riyadh or Jeddah) | High, with row 1 | Estimate: adds roughly 5 to 20 ms round trip over a direct path (office to Riyadh VPS: 6 to 8 ms best) | Rent a VPS once; relay address rides in the pairing QR | Works through CGNAT and strict NAT, since both sides dial out | Free | M |
| 3 | **UDP for hot input** (pointer, keys, heartbeat; on Wi-Fi and through the relay) | Same as the path under it | Removes TCP stalls after packet loss on cellular | None | UDP passed both STC and Mobily (office) | Free | M |
| 4 | Direct upgrade by own hole punching, relay as fallback | High where it works | Best, but only saves the relay detour (a few ms in KSA) | None | Failed by design at the office (strict NAT measured); home and mobile unknown | Free | L |
| 5 | iroh (IrohLib, Swift) with an own relay in KSA | High | QUIC over UDP, direct or relayed | Host one iroh relay | Relay always works; direct as row 4 | Free (iroh docs) | M, adds a Rust library |
| 6 | Peer-to-peer Wi-Fi (AWDL) | Automatic near the Mac when there is no shared Wi-Fi | Local, jitter unmeasured | None | Not an internet path | Free | S (one test, one log line) |
| 7 | Tailscale app + a Peer Relay in Riyadh | Medium: the VPN must stay on, takes the phone's VPN slot | Direct is good; through Dubai 18 to 197 ms (office); a Riyadh peer relay brings it in-country | Account, two apps, IP pool moved off 100.64.0.0/16, VPS | Works | Free (no Ferry code) | None |
| 8 | TailscaleKit embedded in both apps | Medium to high: no VPN slot; start time on each launch unknown | Same as row 7 | Account and an auth key per device | Works | Free (medium) | M, adds a Go library |
| 9 | Cloudflare Realtime TURN as the relay | High, with row 1 | In-country anycast (TCP connect 6.5 to 8 ms, office) | Cloudflare account and TURN key | Works | Free | L (TURN client plus UDP transport) |
| 10 | Multipath TCP from phone to relay | Wi-Fi to cellular without reconnecting | Same as the relay | None | Untested | **Paid** | M |
| 11 | IPv6 direct | High where it works | Direct | None | Blocked at home today (Mac IPv6 is off on purpose); 87% of STC mobile users have IPv6 | Free | S to M |
| 12 | Cloudflare Tunnel (cloudflared, WebSocket) | High | Poor: free-plan hostnames were served from Marseille, Milan or London | Domain (has one on Cloudflare), daemon on the Mac | Works | Free | S to M |
| 13 | Port mapping (UPnP, NAT-PMP, PCP) | High if the router has a public address | Direct | Router setting | Useless behind CGNAT; home router untested | Free | S |
| 14 | WebRTC data channels (Google's libwebrtc) | High | Good | TURN service | Works | Free | L, very large library |
| 15 | Wi-Fi Aware | n/a | n/a | n/a | n/a | macOS unavailable | Dead end |
| 16 | QUIC in Network.framework | No connection migration exposed | Good | TLS identities | n/a | Free | Low value |
| 17 | APNs or CloudKit for signalling or wake | Not needed once the Mac holds a relay connection | n/a | n/a | n/a | **Paid** | Not needed |
| 18 | USB cable | Unchanged: later experiment (PRD CONN-12) | | | | | |

Still rejected: Bluetooth (too slow for the screen), iCloud (not real time).

---

## 2. Glossary in plain words

- **Round trip (RTT).** Time for a packet to go and a reply to come back. Input latency is roughly half of it plus processing. Ferry's local target is 12 ms one way.
- **NAT.** The router hands one public address to every device behind it and keeps a table of who sent what, so replies find their way back. Strangers cannot start a conversation in; that is why the phone cannot simply dial the Mac at home.
- **CGNAT (carrier-grade NAT).** The carrier does a second NAT on top of the home router, so even the router has no public address. Port forwarding on the router then does nothing. Common on 5G home internet (not verified for STC).
- **Strict ("symmetric") NAT.** The router picks a new public port for every destination. Hole punching depends on the port staying the same, so it fails here. The office network measured strict.
- **STUN.** A tiny public service that tells a device which public address and port it appears as. Used to discover the NAT type and for hole punching.
- **Hole punching.** Both sides send to each other's public address at the same moment, so each router thinks the other side's packets are replies. Works on easy NATs, fails on strict ones.
- **Relay.** A server both sides dial out to; it passes bytes between them. Always works, adds the detour to the server. **TURN** is the standard relay protocol used by WebRTC; **DERP** is Tailscale's relay.
- **Rendezvous ID.** A random-looking name both devices agree on at pairing, so the relay knows which two connections belong together without learning who they are.
- **TCP and UDP.** TCP delivers every byte in order, so one lost packet holds up everything behind it ("head-of-line blocking"). UDP sends separate packets with no waiting, which suits pointer moves where only the latest matters.
- **QUIC.** A modern protocol on top of UDP with encryption and several independent streams.
- **Multipath TCP (MPTCP).** One TCP connection that runs over Wi-Fi and cellular at once and survives losing one of them. Needs Apple's Multipath entitlement and a server that speaks it.
- **Bonjour.** Apple's way for devices on one network to find each other by name. Ferry Host advertises `_ferry._tcp`.
- **AWDL (peer-to-peer Wi-Fi).** The direct Wi-Fi link AirDrop uses. Needs no router, only being near each other.
- **Anycast and PoP.** One address served from many data centres (points of presence); you reach the nearest. Cloudflare has PoPs in Riyadh (RUH) and Jeddah (JED).
- **VPN slot.** iOS runs one VPN at a time. Tailscale's app takes it.
- **Port mapping (UPnP, NAT-PMP, PCP).** Ways for an app to ask the home router to open a port. They only help when the router itself has a public address.
- **Entitlement.** A permission baked into an app's signature. Some exist only on the paid Apple Developer Program.
- **Noise IK.** Ferry's handshake: both sides prove their pinned keys and encrypt everything, so any network or relay in between only sees ciphertext.

---

## 3. What today's code does on the network

Read in `~/Desktop/ferry` on 2026-10-13 (confidence high for each). Code is cited by symbol because the working tree is changing today: **Connection 1.1** (`docs/design/connection-1.1.md`, draft, being built uncommitted) already measures and fixes most of this section for the local link (CONN-13 to CONN-20), and its baseline found the same Zscaler address independently.

- **No reaction to network changes.** No `NWPathMonitor`, `viabilityUpdateHandler` or `betterPathUpdateHandler` anywhere yet. A connection that enters `.waiting` is treated as closed (`TCPLink.start` in `FerryKit/Sources/FerryKit/Session/Link.swift`). Connection 1.1 adds event-driven reconnect (CONN-16).
- **One route per attempt.** `MacConnection.open()` dials the Bonjour result, otherwise one saved address, `mac.addresses[attempt % count]` (`Ferry/Connection/MacConnection.swift`). Retries back off 0.2, 0.5, 1, 2, 3 s, and each dead address can take the 4 s connect timeout (`TCPLink.parameters`). Nothing is dialled while the app is in the background (`scheduleReconnect`). Siri intents use only `addresses.first` (`OneShotClient.send` in `Ferry/Intents/FerryIntents.swift`). Connection 1.1 adds route racing (CONN-15) and gives Siri the same racer (CONN-19).
- **The pairing QR can carry an address nobody can use.** `HostServer.localAddresses()` takes IPv4 addresses on `en*`, `bridge*` and `utun*` interfaces (`FerryHost/Session/HostServer.swift`). On this Mac `utun6` is Zscaler's tunnel with `100.64.0.1`, so a QR made while Zscaler runs includes it. IPv6 is never included. Connection 1.1 ranks tunnel addresses last and refreshes the list on every welcome (CONN-17).
- **AWDL only works for Bonjour endpoints.** Apple's header for `includePeerToPeer` says it "is applicable when advertising a Bonjour service on a listener, or connecting to a Bonjour service" (iOS 26.5 SDK `Network.framework/Headers/parameters.h:686-694`, stated). Saved addresses never use the peer-to-peer link.
- **Ferry Host is not sandboxed** (`FerryHost/FerryHost.entitlements` holds only Apple Events), so it may open any outbound connection, run STUN, or talk to the router, with no extra entitlement.
- **Screen bitrates** are 3, 8 and 12 Mbit/s for Saver, Balanced and Sharp (the encoder setup in `FerryHost/Screen/ScreenStreamer.swift`). Balanced is about 3.6 GB per hour, which a relay takes in from the Mac and sends out to the phone. On cellular the data use matters as much as latency, so away use should default to Saver (about 1.35 GB per hour).

---

## 4. Every option, with evidence

### 4.1 The five already proposed

- **Tailscale (option 1) is weaker than thought on latency, and has a precise Zscaler clash with a documented fix.**
  - Tailscale's nearest relay to Saudi Arabia is Dubai (region 23, `derp23b.tailscale.com`, in the public DERP map fetched 2026-10-13 [11], stated). From the office it measured 18 to 197 ms per ping session and 161 ms minimum in one 12-ping run, because one of the office's two lines routes it through Europe (high, measured). Frankfurt measured 80 ms minimum. When Tailscale cannot go direct, which is likely on strict NAT, that is the latency Hatim feels.
  - **Peer Relays fix the latency:** any Tailscale device can relay for the others on a UDP port, and Tailscale tries peer relays before DERP [13] (stated, docs validated 2026-02-04). Generally available since 2026-02-18 and "available on all Tailscale plans, including our free Personal plan" [14] (stated). A cheap VPS in Riyadh running Tailscale as a peer relay would bring relayed traffic in-country. It needs one open UDP port on that VPS.
  - **Zscaler clash, measured:** Zscaler's `utun6` holds `100.64.0.1` and routes all of `100.64.0.0/16` plus 202 host routes; a private work host resolves inside that range (high, measured). Tailscale hands out addresses from `100.64.0.0/10` [12], so a Tailscale address inside `100.64.0.0/16` would be unreachable while Zscaler runs. Tailscale's IP pool setting (`ipPool` in a `nodeAttrs` entry of the policy file) moves new devices to another /16, for example `100.81.0.0/16`; it is in beta [12] (stated, docs validated 2026-01-12). Whether the two clients coexist otherwise on macOS 26 is untested.
  - Recurring friction stays: the iOS VPN slot (one VPN at a time) and the Tailscale app needing to be connected. Tailscale's own on-demand settings were not checked in this round.
- **Peer-to-peer Wi-Fi (option 2) is narrower than "already on" suggests.** It only takes effect for Bonjour endpoints (section 3), so it helps in exactly one case: phone and Mac near each other with no router they share or a router that hides devices. The 2026-10-11 office trial connected and dropped after about a minute (vault, medium). AWDL shares the radio between the router's channel and its own; expect some jitter, for the device pass to measure (medium: from the protocol's published description [40], not re-read this session). Needs no entitlement; Ferry already ships it on the free team (high).
- **Smart path switching (option 3) is stronger than thought: it is the product.** Its local half is now drafted as Connection 1.1. It is the only piece that turns "a route exists" into "it just keeps working". The Network framework has what it needs on the free team: `viabilityUpdateHandler` and `betterPathUpdateHandler` on a connection (iOS 26.5 SDK `Network.swiftinterface:2043-2047`, high), `requiredInterfaceType` and `prohibitedInterfaceTypes` to dial over cellular while Wi-Fi is up (`:886-888`, high), and `NWPathMonitor`. A detail that makes racing safe: Ferry Host already acts on nothing in the Noise first message (PRD section 9), so sending that message down three routes at once costs only dropped connections.
- **Ferry Relay (option 4) is stronger than thought, if it lives in Saudi Arabia.** Both sides dial out, so CGNAT and strict NAT stop mattering, and the latency cost is the detour to the relay. From the office, the best round trips were: Alibaba Cloud Riyadh 6.1 ms, Huawei Cloud Riyadh 5.8 ms, Oracle Jeddah 17.6 ms, Oracle Riyadh 19.7 ms, Google Dammam 22 ms (HTTP), AWS UAE 26.5 ms (TCP), against SEET at 86 ms (section 5, high, measured). TouchNow, the strongest competitor, sells exactly this: "peer-to-peer when possible, relayed only when a direct connection is impossible", and "the relay cannot see your screen", as a paid "Remote Access subscription" [29] (stated, store page saved 2026-10-10). It needs no Apple capability, so the free team can use it (high).
- **Hole punching (option 5) is weaker than thought, for two reasons.** First, the office network measured strict NAT on both of its lines (a new public port for every destination, and a different public address per connection), which defeats ordinary hole punching (high, measured). Home and STC mobile were not measured. Second, with an in-country relay the latency it saves is a few ms. iroh's documentation claims "roughly 9 out of 10 network configurations allow a direct connection" and names "some corporate firewalls or cellular networks" as where it fails [17] (stated, vendor claim). Keep it as a later upgrade, decided by the home test.

### 4.2 New options

- **iroh, a ready-made version of options 4 and 5.** Rust library by n0 with Swift bindings (IrohLib) for iOS device, simulator and macOS arm64, shipped as a prebuilt xcframework [16] (stated). It does QUIC with hole punching and falls back to a relay automatically [17] (stated). n0's public relays are "suitable for development and hobby use only" [18] (stated); relays can be self-hosted [18]. iroh-ffi 1.0.0 was released 2026-06-15 and 1.1.0 on 2026-07-16; iroh itself is at 1.3.0 (2026-09-28) [19] (stated, GitHub releases). The docs say a free Apple account is enough to run on a device [16] (stated). Cost: a large third-party library against Ferry's no-dependency rule (`docs/BUILD.md`), and iroh's own TLS identity under Ferry's Noise layer. Worth a spike before writing option 4 and 5 by hand.
- **TailscaleKit (libtailscale), Tailscale without the VPN slot.** "An embedded network interface that can be used to listen for and dial connections to other Tailscale nodes", Swift 6, built for macOS and iOS, App Store-suitable iOS build [15] (stated; repository active, last commit 2026-10-09). Nodes need an auth key or a web login [15] (stated). It still needs a Tailscale account and inherits Tailscale's relay latency (fix: a peer relay, above). Free team: it runs in-process with no Network Extension, so no paid entitlement should be needed (medium: the README lists none). How long `node.up()` takes on each app launch is unknown and decides whether the 2 s reconnect target holds.
- **Cloudflare Realtime TURN as the relay.** Anycast TURN that "automatically connects to the Cloudflare location closest to them", over UDP 3478 or 443, TCP 3478 or 80, TLS 5349 or 443; "$0.05/real-time GB outbound" unless used with Cloudflare's SFU [35] (stated). From the office, `turn.cloudflare.com` connected over TCP in 6.5 to 8 ms (high, measured), so it is in-country. No server to run, but Ferry would need a TURN client and a UDP-style transport, and the Balanced screen would cost about $0.18 per hour.
- **Cloudflare Tunnel is a trap for latency in KSA.** Hatim's domains already use Cloudflare DNS (`seet.cloud`, `hatim-shehri.com`). But the proxied site `loom.seet.cloud` was served from Marseille (MRS, 8 of 11 requests), Milan (MXP, 2) or London (LHR, 1) on both office lines, while `1.1.1.1` came from Riyadh or Jeddah (high, measured with `/cdn-cgi/trace`). A Tunnel on the free plan would likely ride the same European route, and it adds a third-party daemon on the Mac. Not recommended.
- **IPv6 direct is promising on paper and blocked at home today.** Saudi Arabia is 74.26% IPv6-capable; STC mobile (AS39891) 87.17%, STC fixed and 5G (AS25019) 63.02%, Mobily 72.33%, Zain 66.56% (APNIC Labs, 30-day window, fetched 2026-10-13 [33], stated). Without NAT, hole punching through two IPv6 firewalls succeeds far more often (medium). But Hatim's Mac has IPv6 off at home on purpose because the STC CPE's DHCPv6 is broken (memory note of 2026-07-18), and Ferry's QR carries IPv4 only (section 3). Revisit if the CPE firmware is fixed.
- **Port mapping is useless under CGNAT.** Parsec's own guide says to check for "a double NAT or carrier-grade NAT, as those will prevent port forwarding from working" [23] (stated). Whether the STC CPE sits behind CGNAT is the first thing the home test answers (section 5.6). Not run at the office on purpose: probing an employer's gateway is not ours to do.
- **Multipath TCP is the cleanest Wi-Fi to cellular handover, and paid-only.** `.handover` uses other interfaces "only when the primary interface is lost"; `.interactive` also on "loss or delay" [7] (stated). The entitlement is described as letting an app "seamlessly transition between Wi-Fi and cellular networks" [6] (stated) and is not available to the free account [4] (stated). The relay (on Linux) would be the MPTCP server, since macOS as a server is not documented (medium). A release-phase upgrade.
- **WebRTC data channels** are what Jump Desktop builds on [20] (stated); Chrome Remote Desktop's required ports (outbound UDP, STUN on 3478) [26] point the same way (medium). WebRTC gives hole punching and TURN fallback, very mature. Google's libwebrtc is a very large dependency, and Ferry already has its own transport and encryption. Workable, and left out for the dependency cost.
- **Wi-Fi Aware is a dead end for Ferry.** Apple's framework is iOS and iPadOS 26 with device support listed for iPhone 12 and later and iPads only [1] (stated); the entitlement lists iOS and iPadOS only [2] (stated); in the macOS 26.5 SDK every declaration of `WiFiAware` is `@available(macOS, unavailable)` [3] (high, read in the SDK). The Mac cannot be a peer.
- **QUIC in Network.framework adds little.** `NWProtocolQUIC.Options` exposes ALPN, idle timeout, flow-control limits, datagram size and `isDatagram`, and nothing about connection migration [9] (stated); the SDK interface has no migration option (high). It also needs TLS 1.3 identities, which the PRD avoided on purpose. Noise over plain UDP gets the same benefits with less.
- **APNs and CloudKit are not needed and are paid-only.** Push notifications and all iCloud capabilities sit outside the free account on both iOS and macOS [4][5] (stated). With the Mac holding an outbound relay connection, the relay already is the signalling channel.
- **New in iOS 26: `NetworkConnection`** (Swift concurrency API across iOS, macOS and the rest, 26.0 and later) [10] (stated). A nicer API with the same reach; Ferry's iOS 18 deployment target keeps `NWConnection`.

---

## 5. Measurements

### 5.1 Conditions

| | Value |
|---|---|
| When | 2026-10-13, 10:56 to 11:20 +03 |
| Where | HUMAIN office Wi-Fi, Mac `10.2.30.15/20`, gateway `10.2.23.254`; IPv6 link-local only |
| Zscaler | Running. `utun6` = `100.64.0.1`, route `100.64/16` plus 202 host routes; default route on `en0`, so ordinary internet traffic was not tunnelled; no system proxy (`scutil --proxy` empty) |
| Internet lines | Two: STC (AS25019, `93.112.22.243`) and Mobily (AS35819, `46.240.32.171`), chosen per connection (`whois -h whois.cymru.com`) |
| Wi-Fi quality | Noisy around 11:15: the gateway itself answered pings in 7.8 to 63.7 ms. Minimums below are the path baseline |
| Mac | macOS 26.5.1 (25F80); Wake On Wireless supported; `pmset`: `womp 1`, `tcpkeepalive 1`, `powernap 1`, `networkoversleep 0` |

### 5.2 NAT type (STUN)

Script: Python standard library, STUN Binding Requests only (`scratchpad/ferrynet/stun.py`). Same local socket to several servers; equal mapped ports mean a friendly NAT, different ports mean strict.

```
local:60749 | google 19302 -> 93.112.22.243:43682 | cloudflare 3478 -> 93.112.22.243:43710 | cloudflare 53 -> 46.240.32.171:43719 | twilio 3478 -> 46.240.32.171:43741 | nextcloud 443 -> 93.112.22.243:43764
local:62156 | google -> 93.112.22.243:44650 | cloudflare 3478 -> 93.112.22.243:44709 | cloudflare 53 -> 93.112.22.243:44721 | twilio -> 93.112.22.243:44743 | nextcloud -> 93.112.22.243:44760
local:56128 | google -> 93.112.22.243:45707 | cloudflare 3478 -> 93.112.22.243:45734 | cloudflare 53 -> 46.240.32.171:45748 | twilio -> 46.240.32.171:45758 | nextcloud -> 46.240.32.171:45784
```

- **Result: strict NAT** (new public port per destination, and a different public address per connection). Hole punching from this office would fail. High.
- **Mapping lifetime: between 120 and 300 s.** The same mapping (`93.112.22.243:52374`) survived 15, 30, 60 and 120 s of silence; after 300 s it was gone (5.5). A UDP link through this kind of NAT needs a keepalive at least every 60 s; Ferry's 100 ms heartbeat covers that while connected, and the Mac's idle relay registration must do the same.
- **UDP works** to STUN on ports 3478, 19302, 53 and 443 through both lines. High.
- The RFC 5780 filtering test could not run: `stun.stunprotocol.org` no longer resolves.

### 5.3 Latency to candidate relay sites (from the office)

ICMP: `ping -c 12 -i 0.25`. TCP: `curl -w %{time_connect}`, 5 samples. Google: HTTP round trip on a kept-alive connection to GCPing's per-region endpoints [38], 7 samples.

| Site | Best | Typical | Method | Note |
|---|---|---|---|---|
| Huawei Cloud `me-east-1` (Riyadh) | 5.8 ms | 7.2 ms | ICMP | |
| Alibaba Cloud `me-central-1` (Riyadh) | 6.1 ms | 7.8 ms | ICMP | |
| Cloudflare `1.1.1.1` | 3.8 ms | 5.8 ms | ICMP | served from JED on the STC line, RUH on Mobily |
| Cloudflare TURN `turn.cloudflare.com:443` | 6.5 ms | 7.7 ms | TCP | |
| Oracle `me-jeddah-1` | 17.6 ms | 19.8 ms | ICMP | |
| Oracle `me-riyadh-1` | 19.7 ms | 21.4 ms | ICMP | |
| Google `me-central2` (Dammam) | 22 ms | 24 ms | HTTP | |
| Google `me-central1` (Doha) | 25 ms | 28 ms | HTTP | |
| AWS `me-central-1` (UAE) | 26.5 ms | 29 ms | TCP | no ICMP |
| `ec2.me-west-1.amazonaws.com` | 10.2 ms | 45 ms | TCP | Amazon address (AS16509); possibly the coming Saudi region, unverified |
| Google `me-west1` (Tel Aviv) | 76 ms | 77 ms | HTTP | |
| Tailscale DERP Frankfurt | 80 ms | 117 ms | ICMP | |
| SEET VPS `57.129.119.244` | 86 ms | 165 ms | ICMP | 127 ms average on 2026-10-11 |
| Google `europe-west1` | 104 ms | 106 ms | HTTP | |
| Tailscale DERP Dubai | 18 ms | 161 to 197 ms | ICMP | per-session averages 18 to 197 ms: one line routes via Europe |
| Cloudflare proxied `loom.seet.cloud` (`104.21.85.116`) | 66.5 ms | 72.8 ms | ICMP | HTTP served from MRS or MXP; the other anycast IP answered ICMP in 10 ms yet HTTP still came from MRS |

The iPhone on STC 5G and the STC 5G CPE at home will differ. Two legs (phone to relay, relay to Mac) add up, so a relay with an 8 ms best case from each side would add roughly 16 ms round trip over whatever the direct path is. Medium until measured at home.

### 5.4 Cloudflare location checks

```
curl https://1.1.1.1/cdn-cgi/trace        -> colo=JED (ip 93.112.22.243), colo=RUH (ip 46.240.32.171)
curl https://loom.seet.cloud/cdn-cgi/trace -> first run: MRS, LHR, MRS; second run (4 per anycast IP): MRS x6, MXP x2; both lines
```

### 5.5 300-second mapping test

```
t=0              mapped 46.240.32.171:16524 (Mobily line)
after idle 300 s mapped 93.112.22.243:15901 (STC line, new port)
```
The mapping expired, and the next packet even left by the other line. High.

### 5.6 The 10-minute test at home (for Hatim)

1. **At home, on the Mac** (read-only: STUN requests, one NAT-PMP "what is my address" query, one UPnP search; creates no port mappings). Save the script at the end of this section as `homeprobe.py` anywhere and run `python3 -I homeprobe.py`. It prints the public address and port seen by three STUN servers (different ports mean strict NAT), and whether NAT-PMP and UPnP answer. It skips the router checks unless the gateway is `192.168.8.1`. Tested at the office on 2026-10-13 (STUN part only, as designed).
2. **CGNAT check:** open the CPE's admin page (192.168.8.1) and read its WAN IPv4 address. If it differs from the STUN address, or starts with `100.64` to `100.127` or `10.`, the home line is behind CGNAT and port mapping is out.
3. **On the iPhone, on STC 5G with Wi-Fi off:** open `https://gcping.com` in Safari and note `me-central2` (Dammam) and `me-central1` (Doha); open `https://1.1.1.1/cdn-cgi/trace` and note `colo`. This gives the phone leg of the relay latency with no install.
4. **AWDL:** with Ferry connected at home, tap Wi-Fi off in Control Center (keeps the radio for AirDrop). Staying connected means peer-to-peer works.

The home probe script:

```python
# Ferry home network probe. Read-only: STUN binding requests, one NAT-PMP
# "external address" query, one SSDP search. Creates no port mappings.
import os, socket, struct, subprocess, time
MAGIC = 0x2112A442
def stun(sock, host, port):
    tid = os.urandom(12)
    sock.sendto(struct.pack("!HHI", 1, 0, MAGIC) + tid, (socket.gethostbyname(host), port))
    sock.settimeout(2)
    try:
        d, _ = sock.recvfrom(2048)
    except socket.timeout:
        return None
    i = 20
    while i + 4 <= len(d):
        t, l = struct.unpack("!HH", d[i:i+4]); v = d[i+4:i+4+l]
        if t == 0x20:
            p = struct.unpack("!H", v[2:4])[0] ^ (MAGIC >> 16)
            ip = socket.inet_ntoa(bytes(a ^ b for a, b in zip(v[4:8], struct.pack("!I", MAGIC))))
            return ip, p
        i += 4 + l + (-l % 4)
gw = subprocess.run(["route", "-n", "get", "default"], capture_output=True, text=True).stdout
gw = next((l.split()[-1] for l in gw.splitlines() if "gateway" in l), "?")
print("gateway", gw)
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(("0.0.0.0", 0))
print("local port", s.getsockname()[1])
for h, p in [("stun.l.google.com", 19302), ("stun.cloudflare.com", 3478), ("global.stun.twilio.com", 3478)]:
    print("mapped via", h, stun(s, h, p))
if gw != "192.168.8.1":
    print("not on the home router, skipping NAT-PMP and UPnP"); raise SystemExit
n = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); n.settimeout(2)
n.sendto(b"\x00\x00", (gw, 5351))
try:
    d, _ = n.recvfrom(64); print("NAT-PMP answered, result", struct.unpack("!H", d[2:4])[0], "external", socket.inet_ntoa(d[8:12]))
except socket.timeout:
    print("NAT-PMP: no answer")
u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); u.settimeout(3)
u.sendto(b"M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\nMX: 2\r\nST: urn:schemas-upnp-org:device:InternetGatewayDevice:1\r\n\r\n", ("239.255.255.250", 1900))
try:
    d, a = u.recvfrom(2048); print("UPnP IGD answered from", a[0]); print(d.decode(errors="ignore")[:300])
except socket.timeout:
    print("UPnP IGD: no answer")
```

---

## 6. How the best products connect away from home

| Product | Away-from-home method | Friction for the user | Source |
|---|---|---|---|
| **TouchNow Remote** | Peer-to-peer when possible, relay otherwise; relay cannot see the screen | Paid Remote Access subscription; "No account" | [29] stated |
| **Jump Desktop (Fluid)** | WebRTC: "our cloud infrastructure to bootstrap a direct connection", else "one of our global relays"; connection stats show Direct, Direct NAT or Relay over UDP or TCP | Jump account | [20][21] stated |
| **Parsec** | UPnP by default, else UDP hole punching ("leverages STUN"); relay server only with the Teams Enterprise licence | Port forwarding when both fail; impossible under CGNAT | [22][23][24] stated |
| **Screens 5 (Edovia)** | Screens Connect account; "attempt to configure your router automatically using a supported port mapping protocol", else manual port forward; also Tailscale | Account, router must cooperate | [25] stated |
| **Chrome Remote Desktop** | Needs "Outbound UDP traffic", "Traffic on TCP port 443", "TCP and UDP on port 3478 (STUN)" | Google account | [26] stated |
| **RustDesk** | ID server tries hole punching; "If hole punching fails, A will communicate with B via the relay server (hbbr)"; both self-hostable | None if using a server | [27] stated |
| **Moonlight / Sunshine** | UPnP or manual port forwarding; on blocked networks, ZeroTier, Tailscale or NordVPN Meshnet; iOS must pair on the same network | Router setup or a VPN | [28] stated |
| **iKontroller** | Lists "Wi-Fi network, Cellular network, USB-C cable or Lightning cable"; how cellular works is not described | Unknown | [30] stated |
| **Apple High Performance Screen Sharing** | UDP 5900 to 5902 between the Macs; 75 Mbit/s for one 4K display; wired recommended | Local or VPN only | [31] stated |
| **Universal Control** | Same Apple Account with two-factor, within 10 m, Bluetooth, Wi-Fi and Handoff on | Nearby only | [32] stated |
| AnyDesk, Remote Mouse | Not checked in this round | | |

What the zero-friction ones share: the host keeps an outbound connection to the vendor's service, the client tries direct and silently falls back to a relay, and the user never types an address. Of the pages read, only TouchNow mentions reaching a sleeping Mac, through Wake-on-LAN [29].

---

## 7. Saudi specifics

- **IPv6:** high on mobile, lower on fixed: STC mobile 87.17%, STC fixed and 5G home 63.02%, Mobily 72.33%, Zain 66.56%, country 74.26% (APNIC, 30 days to 2026-10-13 [33], stated). STC's 5G CPE does receive IPv6 at Hatim's home; its DHCPv6 is what breaks (memory note, 2026-07-18).
- **CGNAT on STC 5G home:** not verified. No STC-specific source found; the home test answers it.
- **UDP, STUN and TURN:** passed on both STC and Mobily lines from the office (measured). Mobile networks not measured.
- **Hosting near Riyadh:** in-country options measured at 6 to 21 ms (Huawei, Alibaba, Oracle); Google Dammam 22 ms. AWS's Saudi region is "on track to launch in December 2026" (Channel Insider, 2026-09-01 [34], stated); not open yet as far as found. Oracle's Always Free resources live in the account's home region, including 10 TB a month of outbound data [36] (stated); whether Always Free machines can actually be created in Jeddah or Riyadh is unverified.
- **Cloudflare:** in-country for its own services (1.1.1.1 in RUH and JED; TURN in-country), but the free plan's proxied sites were served from Marseille, Milan or London (measured). Do not build Ferry's path on a free-plan Cloudflare hostname.

---

## 8. Novel ideas (speculation)

Each one is marked with what would prove it or kill it.

1. **Parked dial.** When the Mac is asleep or offline, the phone stays connected to the relay and the relay tells it the moment the Mac registers again, so reconnection after Mac wake, router reboot or a network change happens with no polling and no tap. *Reasoning:* the relay sees the Mac's registration first. *Prove:* reconnect within 2 s of the Mac's registration in 10 trials per case. *Kill:* none expected; it only works while the phone app is in the foreground, which is when it matters.
2. **Race the relay with the local routes.** Connection 1.1 already races local routes (CONN-15, staggered by 150 ms, routes for other places and tunnels 1 s later). The away track adds the relay as one more candidate, started at once when the phone is on cellular and after the local candidates when it is on Wi-Fi. *Reasoning:* Ferry Host acts on nothing in the Noise first message (PRD section 9), so extra handshakes are harmless. *Prove:* leaving home and arriving home both end on the right route within 0.5 s, read from the CONN-13 journal. *Kill:* the handshake limiter (3 per second per source) trips; the relay arrives from one source per phone, so it should not.
3. **The relay as address book.** Connection 1.1 refreshes the Mac's addresses in each welcome (CONN-17), which needs a working connection first. The relay can carry the same list when no local route works: the Mac posts its current addresses (LAN IPv4, IPv6 if any, STUN result) on every path change, encrypted to its paired phones, and the phone reads them before racing. *Prove:* on a network the phone has never seen with the Mac, time to connected equals time at home. *Kill:* the relay holding even encrypted addresses is unwanted; then the welcome-only list stays.
4. **Two radios during handover.** When Wi-Fi weakens, the phone opens a second link over cellular (`requiredInterfaceType = .cellular`, free team) and sends pointer and heartbeat on both; the Mac keeps the first copy of each sequence number. *Reasoning:* gives Multipath-like handover without the paid entitlement; input is tiny (100 heartbeats a second). *Prove:* walk out of Wi-Fi range while dragging; longest stall under 250 ms (PRD measure). *Kill:* needs one Noise session over two links, a real change to the session layer; and iOS might not bring cellular up while Wi-Fi is connected (testable in an afternoon).
5. **Picture in Picture keeps the session alive.** While Screen is open and Hatim leaves the app, Ferry continues the Mac's screen in PiP, so the app keeps running and the connection never drops. *Reasoning:* Background Modes are available on the free team [4]; TouchNow ships PiP and a Live Activity [29]. *Prove:* 10 minutes in PiP, control channel still up. *Kill:* iOS suspends networking for a sample-buffer PiP layer (unlikely, untested).
6. **A free relay in-country.** Oracle Always Free in a Jeddah or Riyadh home region (10 TB outbound a month [36]; Oracle Jeddah measured 17.6 ms). *Kill:* no Always Free capacity in those regions, or the account sign-up fails; then a paid Riyadh VPS (Alibaba or Huawei measured 6 ms).
7. **Wake from away through a home helper.** A sleeping Mac cannot hold a relay connection. A tiny always-on device at home (for example a Raspberry Pi) keeps its own relay connection and, on request, sends a Wake-on-LAN packet; this Mac reports "Wake On Wireless: Supported" and `womp 1` (measured). Apple's Wake on Demand used a Bonjour Sleep Proxy on an Apple TV or AirPort [37] (from an archived 2017 page seen only in a search summary; not verified). *Simpler first step:* keep the Mac awake while on power when "Allow from away" is on (Ferry already has keep-awake). *Kill:* the MacBook Air does not wake for Wi-Fi magic packets with the lid closed; test before building.
8. *Killed on reflection:* **Bluetooth presence to pick a route.** Racing all routes (idea 2) already picks the right one within one round trip, so a Bluetooth hint saves nothing measurable. **An always-ready connection that survives phone lock** is not possible on the free team: iOS suspends the app, and the ways around it are a VPN-type extension (paid, and takes the VPN slot) or VoIP push (paid, policy-bound). Connection 1.1 cut its 25 s background grace (CONN-18) after review, since the measured return is 30 to 90 ms on the same network; beyond that, with an in-country relay the reconnect after unlock is about one app resume plus two short round trips, well inside 2 s (estimate).

---

## 9. Recommended stack, in build order

Each step works on the free team. Per the product build method, steps 2 onward start with a PRD addendum (relay out of the non-goals, new CONN IDs, review rounds).

0. **Measure at home and on cellular (30 minutes, no code).** Section 5.6. Decides whether step 4 is ever worth it, and which Riyadh host to rent.
1. **Path layer (S to M).** For the local link this is Connection 1.1 (CONN-13 to CONN-27: journal, liveness, route racing, event-driven reconnect, fresh addresses, Siri racer, no App Nap, the invisible swap; the background grace was cut). Finish and device-test it first. The away track then adds: the relay as a candidate (idea 2), a return to local via `betterPathUpdateHandler` or a fresh Bonjour result when arriving home, and dropping Zscaler-style `100.64.0.0/16` addresses from the list (Connection 1.1 ranks them last).
2. **Ferry Relay in Saudi Arabia (M).** A small relay on a Riyadh or Jeddah VPS that joins two TCP streams by rendezvous ID and sees only Noise ciphertext; on port 443 for strict networks. Ferry Host keeps one outbound registration, renews it on wake and on path change, and posts its addresses (idea 3). Relay address and rendezvous secret ride in the pairing QR. "Allow from away" permission (off by default), keep-awake on power while it is on, parked dial (idea 1), Saver quality by default away.
3. **UDP for hot input (M).** Noise transport over UDP datagrams for pointer, scroll, keys and heartbeat, on Wi-Fi and through the relay; TCP stays for commands, screen and files. Cuts stalls after packet loss on cellular, where the trackpad suffers most.
4. **Direct upgrade (L), only if step 0 shows the home line and STC mobile allow it and the relay costs more than about 10 ms.** Spike iroh against an own STUN-plus-hole-punch design first.
5. **Release phase, paid account.** Multipath TCP between phone and relay (`.handover`) for Wi-Fi to cellular without a reconnect; two-radio input (idea 4) becomes unnecessary if it works.

**Until step 2 ships:** Tailscale on both devices, with the IP pool moved off `100.64.0.0/16` and, if relayed traffic feels slow, a Tailscale peer relay on the same Riyadh VPS. No Ferry code.

**Outside networking but the same objective:** the largest recurring friction today is the 7-day reinstall on the free team (PRD section 11), which no connection work removes.

---

## 10. What could not be verified

- The home line: NAT type, CGNAT, UPnP or NAT-PMP on the STC 5G CPE, and the CPE's uplink speed for the screen.
- The iPhone on STC 5G: latency to any relay site, its NAT type, and whether iOS brings up cellular alongside Wi-Fi for idea 4.
- AWDL jitter and stability; the 2026-10-11 office drop is unexplained.
- Whether TailscaleKit starts fast enough on each launch, and whether the Tailscale and Zscaler clients coexist on macOS 26 beyond the address clash.
- Whether `me-west-1` is AWS's coming Saudi region, and whether Oracle Always Free can be created in Jeddah or Riyadh.
- Which cities the region codes are in: Alibaba `me-central-1` and Huawei `me-east-1` (Riyadh), Google `me-central2` (Dammam), `me-central1` (Doha), `me-west1` (Tel Aviv). Named from memory, not re-checked; the measured round trips fit.
- Whether macOS can act as a Multipath TCP server.
- AnyDesk and Remote Mouse remote methods; STC-specific CGNAT reports; Apple's current Wake on Demand page.

---

## 11. Sources

All read on 2026-10-13 unless noted.

1. Apple, Wi-Fi Aware framework: https://developer.apple.com/documentation/wifiaware (JSON at `/tutorials/data/documentation/wifiaware.json`)
2. Apple, Wi-Fi Aware entitlement: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.wifi-aware
3. Xcode, macOS 26.5 SDK, `WiFiAware.framework/.../arm64e-apple-macos.swiftinterface` (local)
4. Apple, Supported capabilities (iOS): https://developer.apple.com/help/account/reference/supported-capabilities-ios
5. Apple, Supported capabilities (macOS): https://developer.apple.com/help/account/reference/supported-capabilities-macos
6. Apple, Multipath entitlement: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.networking.multipath
7. Apple, `NWParameters.MultipathServiceType`: https://developer.apple.com/documentation/network/nwparameters/multipathservicetype-swift.enum
8. Xcode, iOS 26.5 SDK, `Network.framework` headers and `Network.swiftinterface` (local)
9. Apple, `NWProtocolQUIC.Options`: https://developer.apple.com/documentation/network/nwprotocolquic/options
10. Apple, `NetworkConnection`: https://developer.apple.com/documentation/network/networkconnection
11. Tailscale, default DERP map: https://login.tailscale.com/derpmap/default
12. Tailscale, IP pool (beta, validated 2026-01-12): https://tailscale.com/docs/reference/ip-pool
13. Tailscale, Peer Relays (validated 2026-02-04): https://tailscale.com/docs/features/peer-relay
14. Tailscale blog, "Tailscale Peer Relays is now generally available" (2026-02-18): https://tailscale.com/blog/peer-relays-ga
15. Tailscale, libtailscale `swift/README.md` (TailscaleKit): https://github.com/tailscale/libtailscale/tree/main/swift
16. iroh docs, Swift: https://docs.iroh.computer/languages/swift
17. iroh docs, NAT traversal: https://docs.iroh.computer/concepts/nat-traversal
18. iroh docs, Public relays: https://docs.iroh.computer/iroh-services/relays/public
19. GitHub releases: https://github.com/n0-computer/iroh-ffi/releases and https://github.com/n0-computer/iroh/releases
20. Jump Desktop, Administrators Guide for Jump Desktop Connect (updated 2025-11-11): https://support.jumpdesktop.com/hc/en-us/articles/360042490351
21. Jump Desktop, Live Fluid Connection Statistics (updated 2026-07-21): https://support.jumpdesktop.com/hc/en-us/articles/4423458049165
22. Parsec, Components and Connection Sequence: https://support.parsec.app/hc/en-us/articles/32361410290324
23. Parsec, How to port forward Parsec: https://support.parsec.app/hc/en-us/articles/32381279119252
24. Parsec, Configure Parsec Relay Server (Legacy): https://support.parsec.app/hc/en-us/articles/32381397579284
25. Edovia, Connect From Anywhere with Screens Connect: https://help.edovia.com/screens-5/connecting-anywhere/screens-connect
26. Google, Chrome Remote Desktop help: https://support.google.com/chrome/answer/1649523
27. RustDesk, Self-host: https://rustdesk.com/docs/en/self-host/
28. Moonlight, Setup Guide: https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide
29. App Store, TouchNow Remote, saved 2026-10-10: `docs/research/id6790185433.html`
30. App Store, iKontroller, saved 2026-10-10: `docs/research/ik_ios.html`
31. Apple, Use High Performance screen sharing: https://support.apple.com/guide/remote-desktop/apdf8e09f5a9/mac
32. Apple, Universal Control: https://support.apple.com/en-us/102459
33. APNIC Labs, IPv6 in Saudi Arabia by network: https://stats.labs.apnic.net/ipv6/SA
34. Channel Insider, "AWS Targets December Launch for Saudi Cloud Region" (2026-09-01): https://www.channelinsider.com/infrastructure/news-aws-cloud-region-launch-emea-saudi-arabia/
35. Cloudflare, Realtime TURN: https://developers.cloudflare.com/realtime/turn/
36. Oracle, Always Free Resources: https://docs.oracle.com/en-us/iaas/Content/FreeTier/resourceref.htm
37. Apple, About Wake on Demand and Bonjour Sleep Proxy (HT201960, archived 2017, seen in search only): https://nrs.preservation.mirrorweb.com/public/20170610164455mp_/https://support.apple.com/el-gr/HT201960
38. GCPing endpoints: https://gcping.com/api/endpoints
39. Ferry code and docs: `~/Desktop/ferry` (PRD v1.0, `Link.swift`, `MacConnection.swift`, `HostServer.swift`, `ScreenStreamer.swift`, `FerryIntents.swift`)
40. Stute, Kreitschmann, Hollick, "One Billion Apples' Secret Sauce: Recipe for the Apple Wireless Direct Link Ad hoc Protocol", MobiCom 2018, arXiv:1808.03156 (not re-read this session)
