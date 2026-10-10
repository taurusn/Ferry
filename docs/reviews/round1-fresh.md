# Round 1, fresh-eyes reviewer (Claude subagent), on PRD v0.1

Verdict: scope and priorities mostly right; nothing in the core architecture needs a paid account. Blocked by (1) offline-breakable pairing and (2) a test plan that cannot catch the likeliest failures. Fix 1 and 2, decide 5, 7 and 9, then build.

1. Blocker, pairing. A 6-digit code as TLS-PSK is brute-forced offline from one captured handshake, yielding the device secret. PSK suites have no forward secrecy; `tls_ciphersuite_t` has no PSK members (legacy `TLS_PSK_WITH_AES_128_GCM_SHA256` only); CryptoKit has no PAKE. Make QR pairing primary with a 256-bit secret and the Host public key; code path as X25519 with commitment and a compared 6-digit check code; sessions over Noise IK or TLS 1.3 with a pinned certificate. PSKs are fixed at listener creation.
2. Blocker, tests. Simulator over loopback skips Local Network and Wi-Fi; idb swipes are one finger, no gyro, `idb text` sends hardware keys and skips autocorrect and dictation. Install on the iPhone from M1; split M6.
3. Major, KEY-1. Autocorrect and dictation revise text; CGEvent.h says apps may ignore the Unicode string (verified). Shadow buffer diffs, commit only unmarked text, ASCII by key code; test into NSTextView, Safari input, Terminal, a password field.
4. Major, Follow focus. Chrome and Electron need undocumented AX switches; Spotlight is its own process; editors keep fields focused. Default to Ask; matrix of apps with hit and false-open rates.
5. Major, games. Synthetic events never reach GCMouse or raw HID; virtual HID needs an entitlement a free team cannot get; no autorepeat; click counts by hand (verified). Reword; host-generated repeat; click state.
6. Major, heartbeat. 500 ms releases held keys during ordinary Wi-Fi stalls. 100 ms heartbeat with full held state, about 1 s release, re-press after stall, release at once on background; list release cases.
7. Major, screen. Newest-frame dropping after encoding breaks P-frames; NWConnection hides send-buffer depth. Ack frames, 1 to 2 in flight, drop before encoding, keyframe on request; interactive video service class; HEVC low-latency rate control (verified). Zoom blurs on a downscaled stream; portrait Mac at 0.27x. Trackpad over screen as the iPhone default.
8. Major, daily flow. App Intents (Siri, Action button) at P0; Control Center and Live Activity P1; phone volume buttons; keep screen awake. Extensions cost App IDs on a free team; check App Groups first.
9. Major, reach. Keyboard and More at the top is the hardest reach. Keyboard in the bottom bar; defer bottom edge gestures; disable three-finger editing; landscape bar; floating exit button to P0; modifiers on the pad; key row pages.
10. Major, indicator. Menu bar cannot be clicked while someone else drives the pointer; hotkey must be P0; pill on by default over full-screen; local input wins.
11. Major, parity wording. iKontroller Desktop is sandboxed with network entitlements only and has no usbmux strings; its cable and cellular modes are likely plain networking (Personal Hotspot). usbmux to a P2 spike.
12. Major, media. HDMI TVs usually have no software volume; brightness keys do nothing on TVs and most third-party monitors. Honest disabled state; brightness scoped.
13. Major, devices. Only macOS 26.5 and two iPhones exist; target 26 or state what is untested; iPad simulator only.
14. Major, contrast. Rust on ink-2 2.20:1, rust on ink 1.68:1, ink on ink-2 1.31:1, tint-1 caps on paper 1.13:1. Paper on rust (5.52:1); inked cap edges; shaped dot states; custom mode bar; iOS 26 glass noted.
15. Major, measures. Round trip is not touch-to-pointer; a phone screenshot has no Mac reference time. Slow-motion validation; synced clock overlay; 10-minute runs with p99 and longest stall; named reconnect triggers; idle split by state.
16. Minor, M3 tests. Read back volume independently (AppleScript); lock state via session dictionary; trigger Automation prompts in first run; hardened runtime needs the apple-events entitlement; test media keys in Music, YouTube, Spotify.
17. Minor, probe. Add a web page logging events with phases, an input-method text view, a GameController reader; check horizontal scroll vs Safari back swipe.
18. Minor, jobs. Couch "scrub" vs MED-6 P2: ship a Video layout; "Mac is asleep" state; Wake on LAN broadcast needs a restricted multicast entitlement on iOS, so unicast or sleep proxy.
19. Minor, clipboard. Programmatic reads prompt every time; use the paste button.
20. Minor, LAY-11. Define position vs character mapping; test with AZERTY and Arabic sources.

Verified by the reviewer: macOS 26.5 SDK headers (PSK API, ciphersuites, CGEvent scroll phases, autorepeat, click state, IOHIDUserDevice entitlement, VideoToolbox low latency, QUIC and service class, ev_keymap, Core Audio), iOS 26.5 SDK (gesture deferral, editing interactions, ControlWidget, glassEffect), the iKontroller bundle via codesign and strings, the `shortcuts` CLI, the usbmuxd socket, devicectl. Not verified: synthetic ⌃⌘Q lock, `pmset sleepnow` without root, synthetic ⌃←/⌃→ Space switching.
