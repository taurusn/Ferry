Reading additional input from stdin...
OpenAI Codex v0.160.0
--------
workdir: /Users/hatim/Desktop/ferry
model: gpt-5.6-sol
provider: openai
approval: never
sandbox: read-only
reasoning effort: xhigh
reasoning summaries: none
session id: 01a1278d-6bb7-7703-87dd-dce9ee004876
--------
user
Two tasks for Ferry (read docs/PRD.md sections 6.11, 6.4, 9). (A) Code review of milestone M5 Layouts: FerryKit/Sources/FerryKit/Layout/*.swift and Ferry/Modes/Layouts/*.swift. Look for: held keys or buttons never released (backgrounding, exit, orientation change, control deletion mid-press, two touches on one control), multi-touch tracking bugs, joystick/tilt mapping errors, file import accepting hostile input (size, deep nesting, huge control counts), Swift 6 races, and anything that can send input to the Mac unexpectedly. (B) Verify these fixes from your previous review in docs/reviews/m2-m4-codex.md were done correctly, one line each with OK or NOT OK and why: bulk ready handshake (FileSender.swift, ControlSession.attachBulk), bulk closed on lock and revoke, FileReceiver quotas and quarantine-before-visible, one-shot allowlist (Commands.swift allowedForOneShot, ControlSession), secondary token validation order and per-session cap (HostCore.swift), hello deadline without cross-queue sync (ControlSession.hasHello), monotonic request IDs (ControlSession.command), shortcuts keyed by session, keep-awake cleared on close, ScreenStreamer lifecycle serialization and per-frame region and ack timeout, VideoSink offset mutex and exact-session callbacks (ScreenSession.swift), touch-mode drag to scroll release (Screen.swift), display picker, paste apps (setPasteApps), Ask chip and per-app off list (Keyboard.swift, MainShell.swift), intents pinned-only and supportedModes (FerryIntents.swift). Report real problems only, with file:line, severity, failure scenario, fix. Under 1200 words.
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
hook: SessionStart
hook: SessionStart Completed
hook: UserPromptSubmit
hook: UserPromptSubmit Completed
codex
I’ll inspect the specified PRD sections, the M5 layout code, and each prior-review fix at its call sites. I’ll report only reproducible risks or failed verifications, with exact lines and concise fixes.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'pwd && rg --files docs FerryKit/Sources/FerryKit/Layout Ferry/Modes/Layouts | sort' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
/Users/hatim/Desktop/ferry
Ferry/Modes/Layouts/LayoutEditor.swift
Ferry/Modes/Layouts/LayoutInspector.swift
Ferry/Modes/Layouts/LayoutLibrary.swift
Ferry/Modes/Layouts/LayoutPickers.swift
Ferry/Modes/Layouts/LayoutPlayView.swift
Ferry/Modes/Layouts/LayoutStage.swift
Ferry/Modes/Layouts/LayoutTheme.swift
Ferry/Modes/Layouts/LayoutsView.swift
Ferry/Modes/Layouts/PlayEngine.swift
Ferry/Modes/Layouts/PlaySurface.swift
FerryKit/Sources/FerryKit/Layout/Control.swift
FerryKit/Sources/FerryKit/Layout/ControlAction.swift
FerryKit/Sources/FerryKit/Layout/Layout.swift
FerryKit/Sources/FerryKit/Layout/StarterLayouts.swift
FerryKit/Sources/FerryKit/Layout/StickMapping.swift
docs/BUILD.md
docs/PRD.md
docs/design/build_mock.py
docs/design/ferry-screens.html
docs/design/screens.src.html
docs/loc/ar-translations.json
docs/research/id629019487.html
docs/research/id6740011610.html
docs/research/id6790185433.html
docs/research/ik_ios.html
docs/research/noise/cacophony.json
docs/reviews/m1-codex-final.md
docs/reviews/m1-codex.md
docs/reviews/m2-m4-codex.md
docs/reviews/m5-codex.md
docs/reviews/round1-codex.md
docs/reviews/round1-fresh.md
docs/reviews/round2-codex-final.md
docs/reviews/round2-codex.md
docs/reviews/round2-fresh.md
docs/reviews/round3-codex-final.md
docs/reviews/round3-codex.md
docs/spikes/screen.md

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n '"'^#{1,4} +(6'"\\.4|6\\.11|9\\.?)(\\s|"'$)'"' docs/PRD.md && rg -n '"'^#{1,4} '"' docs/PRD.md | sed -n '1,220p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
154:### 6.4 Keyboard
233:### 6.11 Layouts
342:## 9. Architecture
1:# Ferry: product requirements
11:## 0. Two-minute read
22:## 1. Summary
30:## 2. Who it is for and the jobs
38:## 3. Competition
64:## 4. Goals, non-goals and measures
94:## 5. Principles
103:## 6. Features
107:### 6.1 Pairing, trust and permissions
121:### 6.2 Connection and sessions
138:### 6.3 Trackpad
154:### 6.4 Keyboard
168:### 6.5 Screen
182:### 6.6 Media and sound
195:### 6.7 Apps and windows
205:### 6.8 System
217:### 6.9 Mac Shortcuts
224:### 6.10 Clipboard and files
233:### 6.11 Layouts
265:### 6.12 Siri and the system
275:### 6.13 Ferry Host (Mac)
290:### 6.14 Ferry on the phone: settings
294:## 7. Screens
322:## 8. Design: Loom's contract on native
342:## 9. Architecture
393:## 10. Quality bar
401:## 11. Constraints and risks
415:## 12. Milestones
436:## 13. Test plan
451:## 14. Open questions for Hatim
457:## Appendix A. Review log
459:### Round 1 (2026-10-10): Claude, a fresh-eyes reviewer, Codex
501:### Round 2 (2026-10-10): Codex, a second fresh reviewer, Claude
528:### Round 3 (2026-10-10): Codex sign-off, Claude
540:### Build log (changes found while building, 2026-10-10)

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '154,167p' docs/PRD.md; sed -n '233,264p' docs/PRD.md; sed -n '342,392p' docs/PRD.md; nl -ba docs/reviews/m2-m4-codex.md | sed -n '1,280p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
### 6.4 Keyboard

| ID | Requirement | Tier |
|---|---|---|
| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it typed and sends only the difference, so an autocorrection becomes backspaces plus the corrected word. Text still being composed (marked text, dictation still revising) is sent only once committed. **Typing epochs** keep corrections from deleting anything else: an epoch ends on a Mac focus or selection change (where Accessibility reports it), any pointer action, navigation key, Tab or Return from the phone, any local input on the Mac, an app switch, a reconnect, and closing the keyboard. A correction may delete back only through text Ferry typed in the current epoch; in fields that do not report their selection, at most through the current word. When an edit would cross the epoch start, Ferry sends the new text without deleting. | L |
| KEY-2 | **Insertion paths.** Text is NFC-normalised and sent one grapheme cluster at a time, each cluster through one path only. (1) *Key codes:* when the Mac's current input source can produce the cluster with one key plus at most Shift and Option and no dead key, Ferry Host sends that key with exactly those modifiers and no others. The map is built from the input source's key layout and rebuilt when the input source changes. (2) *Unicode event* for everything else (Arabic, emoji, accented text that needs dead keys). (3) *Paste* for apps that ignore Unicode events, turned on per app: Ferry Host saves every pasteboard item, writes the text, sends ⌘V, waits a per-app handoff delay (300 ms default), and restores the saved items only if the pasteboard change count shows nobody else wrote to it meanwhile. Per-app order defaults to 1 then 2; the app matrix in section 13 records what each tested app needs. Sticky modifiers on the key row never apply to typed text. | L |
| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |

### 6.11 Layouts

iKontroller parity, matched to its 2.3 store description and release notes:

| ID | Requirement | iKontroller | Tier |
|---|---|---|---|
| LAY-1 | Touch region, relative or absolute. | Touchpad, relative and absolute | L |
| LAY-2 | Left and right click regions with single, double, triple click and long press; combined region. | Left, right, combined regions | L |
| LAY-3 | Scroll region, vertical or horizontal. | Scroll region | L |
| LAY-4 | Button sends a key while held (key down on touch, key up on release). | Button | L |
| LAY-5 | Joystick to four keys, with dead zone and 4-way or 8-way diagonals. | Joystick | L |
| LAY-6 | Tilt stick (gyroscope) to four keys, with sensitivity, dead zone and recentre. | Gyrostick | L |
| LAY-7 | Editor: snap grid, position, size, width and height per control. | Grid, size (2.2) | L |
| LAY-8 | Layout background from the Ferry palette (Paper, Night, tints). | Background colour (2.0) | L |
| LAY-9 | Floating exit button with size, fade delay and resting opacity. | FAB settings (2.3) | L |
| LAY-10 | Layouts adapt to other iPhone and iPad sizes by relative position. | Adaptation (2.3) | L |
| LAY-11 | Keys map by physical position, so a layout works under any Mac input source; tested with US, Arabic and French AZERTY sources active. | All keyboard layouts (2.3) | L |
| LAY-12 | Share and import layouts as `.ferrylayout` files. | Layout store (2.0) | L |

Beyond iKontroller:

| ID | Requirement | Tier |
|---|---|---|
| LAY-13 | At least five controls held at once (chording), each tracked by its own touch. | L |
| LAY-14 | A button can send a combination, a sequence (with delays), or a Ferry action: media, volume, app, Shortcut, lock, sleep. | L |
| LAY-15 | Key repeat per button; labels and icons per control; lock a layout against edits; undo, redo and duplicate in the editor; orientation per layout. | L |
| LAY-16 | Joystick and tilt stick can drive the pointer instead of keys. | L |
| LAY-17 | Slider control bound to volume, brightness or scroll. | L |
| LAY-18 | Link a layout to Mac apps; it opens by itself when that app comes to the front. | L |
| LAY-19 | Starter layouts: Presentation (Keynote, PowerPoint, Google Slides: next, back, black screen, start from here, a timer), Video (MED-6), Game (WASD). | L |
| LAY-20 | Physical game controller on the phone mapped to keys. | 1.x |

## 9. Architecture

```
iPhone / iPad                                       Mac
┌───────────────────────────┐                       ┌──────────────────────────────┐
│ Ferry (SwiftUI)           │  control: TCP + Noise │ Ferry Host (SwiftUI + AppKit)│
│  Modes, Layouts, Intents  │ ◀───────────────────▶ │  Sessions, Pairing, Policy   │
│  Input engine, text diff  │  video: TCP + Noise   │  Injector (CGEvent)          │
│  Video decoder            │ ◀──────────────────── │  Focus watcher (AX)          │
│                           │  bulk: TCP + Noise    │  Capture + encoder           │
│ FerryKit (shared package) │ ────────────────────▶ │  Media, Apps, System,        │
└───────────────────────────┘                       │  Shortcuts, Clipboard, Files │
                                                    │ FerryKit (shared package)    │
                                                    └──────────────────────────────┘
```

**FerryKit** is one local Swift package used by both apps: wire schema, framing, the Noise handshake and transport, pairing, the layout model, the text diff engine, and an in-memory transport with a fault injector for tests.

**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.

**Security.**
- Each device has a long-term Curve25519 key pair (CryptoKit) in the Keychain, this-device-only, non-synchronising.
- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. Built from CryptoKit's X25519, ChaChaPoly and SHA-256 (Noise's HMAC-based key derivation written out directly), it must pass the published Noise test vectors before anything uses it. Vectors and fuzzing prove conformance and robust parsing; an independent review of the implementation is a release-phase gate.
- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model. Every token (the pairing token, the secondary-channel tokens) travels in the phone's first transport message instead, and is checked and consumed only there. Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
- **CryptoKit details**, each covered by a test: the ChaChaPoly nonce is 4 zero bytes then the 64-bit counter little-endian; messages carry ciphertext plus tag (never CryptoKit's combined form, which prepends the nonce); the protocol name is exactly 32 bytes, so the initial hash is the name itself; CryptoKit's HKDF with the chaining key as salt and empty info reproduces Noise's HKDF, including the empty input of Split; a low-order public key makes CryptoKit throw, which ends the handshake (not covered by the published vectors, so tested separately); the first decryption failure closes the connection; each Noise message on TCP has a 2-byte length prefix; no rekey, since every connection starts a new handshake.
- **Prologue.** Every handshake's prologue is `ferry/1` plus the channel role (pair, control, video, bulk), so a handshake for one role can never be accepted as another.
- **Pairing** uses the same handshake with the Mac key from the QR code; while the pairing window is open, Ferry Host accepts a pair-role handshake from a key it does not know yet. The token arrives in the phone's first transport message, is compared in constant time and consumed there; only then does the Allow sheet appear (PAIR-3).
- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key, and its first transport message must carry the token and the control session ID; the channel is attached only after that message checks out. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
- **Flooding.** Unauthenticated handshakes are limited to 10 per second overall and 3 per second per source address; failed pairing tokens back off exponentially, and the backoff survives a restart of Ferry Host.
- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs, including the commands allowed while locked.
- **Request IDs** are scoped to one control session. A restart of Ferry Host ends every session, and the phone never resends a state-changing command on its own, so an old request cannot run again.

**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.

**Input injection.** CGEvent through a private event source: pointer moves with deltas, buttons with click state, scroll in pixels with phases and momentum, keys by code with host-generated repeat, Unicode text events, media and brightness through system-defined events. Volume and output through Core Audio, after probing what the device exposes.

**Focus watcher.** One Accessibility observer per front app, recreated on every app switch with an immediate query; debounced; calls time out; roles and subroles classified; secure fields excluded. Chrome and Electron apps may need their accessibility switched on; tested in the matrix.

**Screen.** ScreenCaptureKit stream of the chosen display (or a region of it while zoomed), at most two frames in flight with the phone acknowledging each, frames dropped before encoding when the phone falls behind, a keyframe on request or after loss, parameter sets sent with every keyframe. The phone decodes into `AVSampleBufferDisplayLayer`.

**Apps.** `NSWorkspace` for running and installed apps and their icons.

**System.** Lock by the system lock shortcut, confirmed by reading the session state (`CGSessionCopyCurrentDictionary` carries `CGSSessionScreenIsLocked` only while locked; checked on this Mac 2026-10-10); display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.

**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.

**Local input wins.** Ferry Host watches seconds since the last hardware input event (`CGEventSource.secondsSinceLastEventType` on the HID state, which needs no extra permission; read on this Mac 2026-10-10) and pauses phone input for 2 s after local activity. Measured on this Mac: events posted at the HID tap reset the counters; events posted at the session tap that move the pointer reset the "any event" counter but none of the per-type counters (mouse moved, button down, drag, scroll, key down, modifier change). So Ferry Host posts at the session tap and watches only the per-type counters. (A first measurement with a zero-distance move missed the any-event reset; the M1 run caught it on 2026-10-10 when phone input paused itself.)

**On the phone.** Paired Macs and keys in the Keychain; layouts as JSON in Documents; settings in `UserDefaults`.

     1	Reading additional input from stdin...
     2	OpenAI Codex v0.160.0
     3	--------
     4	workdir: /Users/hatim/Desktop/ferry
     5	model: gpt-5.6-sol
     6	provider: openai
     7	approval: never
     8	sandbox: read-only
     9	reasoning effort: xhigh
    10	reasoning summaries: none
    11	session id: 01a12764-849b-7dd2-bdcd-ba5401f48bc4
    12	--------
    13	user
    14	Code review of Ferry milestones M2 to M4 and M3b (read docs/PRD.md sections 6.4 to 6.10, 6.12, 9 for intent; docs/spikes/screen.md for the screen pipeline recipe). Review for correctness bugs, security holes against the PRD (especially the secondary-channel token rules in section 9 and the file rules in FILE-1), Swift 6 data races, deadlocks, leaks, and resource exhaustion: FerryHost/Screen/ScreenStreamer.swift, FerryHost/Files/FileReceiver.swift, FerryHost/Focus/FocusWatcher.swift, FerryHost/Session/HostCore.swift (token issue/claim, startSecondary), FerryHost/Session/ControlSession.swift (attachVideo, attachBulk, command routing), FerryHost/Session/CommandRouter.swift, FerryHost/Apps/Apps.swift, FerryHost/Media/Audio.swift, FerryKit/Sources/FerryKit/Wire/Video.swift, FerryKit/Sources/FerryKit/Wire/Bulk.swift, Ferry/Connection/ScreenSession.swift, Ferry/Connection/FileSender.swift, Ferry/Intents/FerryIntents.swift, Ferry/Modes/Screen.swift, Ferry/Modes/Keyboard.swift. Report only real problems with file:line, severity (blocker/major/minor), a concrete failure scenario, and the fix. Skip style. Under 1200 words.
    15	warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
    16	warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
    17	warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
    18	hook: SessionStart
    19	hook: SessionStart Completed
    20	hook: UserPromptSubmit
    21	hook: UserPromptSubmit Completed
    22	codex
    23	I’ll read the specified PRD/spike sections first, then trace the listed host/client paths against those requirements. I’ll keep the output strictly to actionable findings with exact locations and concrete fixes.
    24	hook: PreToolUse
    25	hook: PreToolUse
    26	hook: PreToolUse
    27	hook: PreToolUse Completed
    28	hook: PreToolUse Completed
    29	hook: PreToolUse Completed
    30	exec
    31	/bin/zsh -lc "nl -ba docs/spikes/screen.md | sed -n '1,260p'" in /Users/hatim/Desktop/ferry
    32	 succeeded in 0ms:
    33	     1	# Spike (a): Mac screen to iPhone pipeline, measured
    34	     2	
    35	     3	Run 2026-10-10 on the MacBook Air M4 (16 GB), macOS 26.5.1 (25F80), Xcode 26.6, Swift 6.3.3 in Swift 6 language mode. Code: `spikes/screen/Spike.swift`, built by `spikes/screen/build.sh`. Raw logs: `spikes/screen/build/logs/` (gitignored, numbers only). No frame, screenshot or bitstream was written to disk; the pointer, keyboard and settings were not touched.
    36	     4	
    37	     5	## Summary (2 minutes)
    38	     6	
    39	     7	| # | Question | Answer | Key number |
    40	     8	|---|---|---|---|
    41	     9	| 1 | Does ScreenCaptureKit give 1920x1080 420v from the 4K display at up to 60 fps with queueDepth 3? | Yes, capped at 30 fps on this display | The TV runs 3840x2160 at **30 Hz**, so delivery peaks at 30.0 fps (605 frames in 20.2 s). 60 fps capture could not be tested here |
    42	    10	| 2 | On a static screen, how many complete vs idle frames? | Complete frames follow on-screen change; idle frames carry no pixels | 20 s runs: 384 complete + 184 idle (18.4 fps), and 605 complete + 0 idle (30 fps) when an overlay was animating. Only `complete` and `idle` statuses were ever seen |
    43	    11	| 3 | Does H.264 low-latency hardware encode work with High profile? | Yes | Encode p50 **6.4 to 6.8 ms**, p95 7.0 to 9.5 ms on 60 fps synthetic frames. High, Main, Constrained High, Constrained Baseline and Baseline all accepted and emitted |
    44	    12	| 4 | Is the hardware encoder used? | Yes (confirmed indirectly) | `UsingHardwareAcceleratedVideoEncoder` returns -12900 (unsupported) in low-latency mode. `RequireHardwareAcceleratedVideoEncoder` succeeds, and a software-only low-latency session fails with -12902 ("Low latency RC mode requires hardware encoder") |
    45	    13	| 5 | Does HEVC low-latency work, and is it better? | Yes, and yes | Text scroll at 720 px/s: P-frame p95 **12.3 kB vs 15.7 kB** (H.264), max 22 vs 60 kB, 3.85 vs 4.84 Mbps, luma PSNR 54.6 vs 50.5 dB. Same latency (p50 6.9 ms) |
    46	    14	| 6 | Can the Mac decode the stream with VTDecompressionSession from AVCC samples? | Yes, hardware decoder | Decode p50 **0.6 to 1.5 ms**, p95 0.7 to 2.3 ms |
    47	    15	| 7 | Can a receiver start from one keyframe plus parameter sets alone? | Yes | Late join at a keyframe: 60/60 frames decoded, 0 errors. P-frames fed without a keyframe return explicit errors (-12909 H.264, -17694 HEVC) and decoding recovers at the next keyframe |
    48	    16	| 8 | Can the zoom region change live with `updateConfiguration`, without stalls, errors or a new encoder session? | Yes | 196 region changes at 2 Hz: 0 errors, 0 stalls, the same encoder and decoder session throughout. First frame showing the new region arrives p50 **71 to 90 ms**, p95 ≤ 103 ms after the call |
    49	    17	| 9 | Can the region follow the pointer (continuous updates)? | Yes | About **29 updates/s** sustained. New region visible p50 51 ms, p95 68 ms after the call; 5 of 1,153 updates were superseded before they rendered |
    50	    18	| 10 | Should a zoom jump force a keyframe? | Yes | Without one, the first frame after a jump is a P-frame of up to **290 kB** (p50 128 kB). With one, it is a keyframe of at most 63 kB (p50 58 kB) |
    51	    19	| 11 | Pipeline latency on the Mac, capture to encoded and to decoded? | Measured | SCStream callback to encoder output p50 **10.2 ms**, p95 10.6 ms; callback to decoder output p50 **10.9 ms**, p95 11.4 ms (pan run). The frame's own timestamp lies about 26 ms after the callback, so decode finishes about 15 ms before the Mac itself shows that frame |
    52	    20	| 12 | Warnings, deprecations or permission prompts on macOS 26.5? | None from our code | 0 compiler warnings in strict Swift 6, even without `@preconcurrency`. No permission prompt (the terminal's grant covered it). Gotcha: `PrioritizeEncodingSpeedOverQuality` is rejected in low-latency mode |
    53	    21	
    54	    22	**Recommendation in one line:** HEVC Main with low-latency rate control, hardware required, 8 Mbps average, keyframes only on request (stream start, phone request, zoom jump), parameter sets sent with every keyframe, one `SCStream` whose `sourceRect` is updated in place for zoom. H.264 High stays as the fallback on the same code path. Details below.
    55	    23	
    56	    24	## Words used here
    57	    25	
    58	    26	- **Keyframe (IDR):** a frame that decodes on its own. **P-frame:** a frame that only stores changes from earlier frames, so it needs them to decode.
    59	    27	- **Parameter sets (SPS, PPS, and VPS for HEVC):** a few dozen bytes describing the stream (size, profile, colour). A decoder needs them before the first keyframe.
    60	    28	- **AVCC:** each NAL unit (compressed chunk) is prefixed by its 4-byte length. This is what VideoToolbox produces and consumes. The alternative, Annex B, uses start codes; it is not needed here.
    61	    29	- **LLRC:** VideoToolbox low-latency rate control (`kVTVideoEncoderSpecification_EnableLowLatencyRateControl`).
    62	    30	- **PSNR:** how close the decoded luma is to the source, in dB; higher is closer. As a rough rule of thumb, differences above about 45 dB are hard to see.
    63	    31	
    64	    32	## Setup as found
    65	    33	
    66	    34	- One active display: "Beyond TV", display ID 3, 1920x1080 points, 3840x2160 pixels, `CGDisplayMode.refreshRate` = **30.0 Hz**. The built-in panel (ID 1) is online but inactive and mirrors the TV at 60 Hz (lid closed). `SCShareableContent` lists one display.
    67	    35	- The screen was near static. A small animated overlay was present (a Hammerspoon window appeared in the window list during one run), and dirty-rect area per frame varied from 0% to 60% of the screen. So the static numbers describe this screen as it was, with a little motion on it.
    68	    36	- Encoders reported by `VTCopyVideoEncoderList`: `ave.avc` and `ave.hevc` (hardware), plus software `h264` and `hevc.vcp`. Low-latency mode selects separate encoders: `com.apple.videotoolbox.videoencoder.h264.rtvc` and `...hevc.rtvc`.
    69	    37	
    70	    38	## Method
    71	    39	
    72	    40	One Swift command-line program, `screenspike <mode>`, compiled with `swiftc -O -swift-version 6`.
    73	    41	
    74	    42	| Mode | What it does | Length |
    75	    43	|---|---|---|
    76	    44	| `info` | Display modes, SCShareableContent, encoder list, supported properties with and without LLRC, macOS 26 presets | instant |
    77	    45	| `profiles` | Every H.264 profile and HEVC Main under LLRC, plus non-LLRC and hardware-required or software-only variants; reads the profile back from the emitted SPS | 60 frames each |
    78	    46	| `params` | Encodes 120 frames with keyframes at 0 and 60, then decodes three ways: late join at keyframe 60, join at P-frame 30 waiting for a keyframe, and join at P-frame 30 decoding anyway. Repeated with session colour tags | 120 frames x 4 |
    79	    47	| `probe` | Capture only, prints every frame's attachments while `sourceRect` changes | 4.5 s |
    80	    48	| `sharp` | First complete frame for full display and a 960x540 pt region under `captureResolution` automatic, best and nominal; computes a luma gradient sharpness value in memory | 6 short streams |
    81	    49	| `static` | Capture + H.264 encode + decode, then capture + HEVC encode + decode | 20 s each |
    82	    50	| `zoom`, `zoom2` | Capture + encode + decode while `updateConfiguration` changes `sourceRect` every 500 ms through 9 positions of a 960x540 pt region, with full screen every 4th step. H.264 and HEVC, with and without a forced keyframe on region change | 25 s each |
    83	    51	| `pan` | Same, but the region moves on a smooth path and the next update is sent as soon as the previous one completes (about 29/s) | 20 s each |
    84	    52	| `synth` | Synthetic 1920x1080 420v IOSurface frames paced at 60 fps: "gradient" (moving gradients plus a window-sized block sliding across) and "scroll" (a text-like page scrolling at 720 px/s with a static toolbar and sidebar). H.264, HEVC, H.264 without LLRC, and both with `PrioritizeEncodingSpeedOverQuality` | 25 s each (1,500 frames) |
    85	    53	| `cadence` | Synthetic scroll paced at 30 fps with ExpectedFrameRate 60 vs 30 | 15 s each |
    86	    54	| `surface` | Pan capture three ways: encode the SCK buffer directly, lock it first, or copy it into an own buffer first | 15 s each |
    87	    55	
    88	    56	How things were measured:
    89	    57	
    90	    58	- All times come from `mach_absolute_time`. Encode latency runs from just before `VTCompressionSessionEncodeFrame` to the start of its output handler. Decode latency runs from just before `VTDecompressionSessionDecodeFrame` (asynchronous flag) to its output handler.
    91	    59	- The receiver is written the way the phone will work. It copies the encoder's output bytes (AVCC) into a fresh block buffer and takes parameter sets from the encoder's format description on each keyframe only. It builds its own format description from those bytes alone with `CMVideoFormatDescriptionCreateFrom{H264,HEVC}ParameterSets` and decodes on its own serial queue. Every decode in every scenario went through that path.
    92	    60	- Pipeline origin for captured frames is `SCStreamFrameInfo.displayTime`, which turned out to equal the sample PTS. The SCStream callback time is reported alongside it, for the reason in Gotcha 2.
    93	    61	- A region change counts as arrived when a complete frame's `SCStreamFrameInfo.screenRect` equals the requested `sourceRect` (within 1.5 pt).
    94	    62	- PSNR was computed against the regenerated synthetic source on every 15th decoded frame, in memory only.
    95	    63	- Permission prompts were watched for by diffing the on-screen window list (owner, layer and size only) before and after each run, and by reading the process's unified log.
    96	    64	
    97	    65	## Raw numbers
    98	    66	
    99	    67	### 1. Capture (ScreenCaptureKit)
   100	    68	
   101	    69	SCStreamConfiguration: 1920x1080, `minimumFrameInterval` 1/60, `420v`, `queueDepth` 3, cursor shown, colour matrix 709. Frames arrive as IOSurface-backed 1920x1080 `420v` buffers tagged BT.709 (primaries, transfer and matrix), plus the TV's ICC colour space.
   102	    70	
   103	    71	| Run | Wall s | Complete | Idle | Complete fps | Callbacks/s | Interval between complete frames p50 / p95 / max ms |
   104	    72	|---|---|---|---|---|---|---|
   105	    73	| static, H.264 encoding | 20.8 | 384 | 184 | 18.4 | 27.3 | 33.6 / 169.5 / 281.1 |
   106	    74	| static, HEVC encoding | 20.2 | 605 | 0 | 30.0 | 30.0 | 33.3 / 35.2 / 43.5 |
   107	    75	| zoom 2 Hz, H.264 | 25.1 | 548 | 204 | 21.9 | 30.0 | 33.3 / 100.7 / 529.2 |
   108	    76	| pan 29 Hz, H.264 | 20.0 | 584 | about 16 | 29.2 | 30.0 | 33.4 / 35.9 / 70.3 |
   109	    77	| pan 29 Hz, HEVC | 20.0 | 588 | about 13 | 29.4 | 30.0 | 33.4 / 36.1 / 70.1 |
   110	    78	
   111	    79	- `startCapture()` returned in 34 to 64 ms and `stopCapture()` in 2 to 13 ms. No `didStopWithError` in any run.
   112	    80	- Idle frames carry no image buffer and no rect attachments. Statuses `blank`, `suspended`, `started` and `stopped` never appeared.
   113	    81	- `displayTime` equals the sample PTS (difference 0.00 ms in every frame). The callback arrives **p50 26 to 27 ms before** that time (range 13 to 30 ms before).
   114	    82	- Frame attachments: full display gives `contentScale` 0.5 and `scaleFactor` 2.0. A 960x540 pt region gives `contentScale` 1.0, which means the region is captured at native 2x pixels, 1:1 into the 1920x1080 output.
   115	    83	- Sharpness (mean absolute luma gradient, first frame):
   116	    84	
   117	    85	| Source | automatic | best | nominal |
   118	    86	|---|---|---|---|
   119	    87	| Full display 1920x1080 pt into 1920x1080 px | 5.03 | 7.80 | 7.79 |
   120	    88	| Region 960x540 pt into 1920x1080 px | 4.34 | 4.34 | 4.34 |
   121	    89	
   122	    90	For zoom regions the setting does not matter (identical pixels). For full screen, `.best` and `.nominal` keep about 55% more high-frequency detail than the default `.automatic`. Whether that reads as crisper text or as aliasing needs a look on the phone.
   123	    91	
   124	    92	### 2. Encoder setup and profiles (H.264 and HEVC, 1920x1080)
   125	    93	
   126	    94	| Configuration | Encoder ID | Profile emitted (parsed from SPS) | Parameter sets | Per-frame latency p50, one frame at a time |
   127	    95	|---|---|---|---|---|
   128	    96	| H.264 LLRC High_AutoLevel | `h264.rtvc` | High (100), level 4.2 | SPS 21 B, PPS 4 B | 6.6 ms |
   129	    97	| H.264 LLRC Main_AutoLevel | `h264.rtvc` | Main (77), level 4.2 | SPS 20 B, PPS 4 B | 7.8 ms |
   130	    98	| H.264 LLRC ConstrainedHigh_AutoLevel | `h264.rtvc` | Constrained High (100, flags 0x0C) | 21 B, 4 B | 7.8 ms |
   131	    99	| H.264 LLRC ConstrainedBaseline_AutoLevel | `h264.rtvc` | Constrained Baseline (66, flags 0xC0) | 20 B, 4 B | 7.7 ms |
   132	   100	| H.264 LLRC Baseline_AutoLevel | `h264.rtvc` | Baseline (66) | 20 B, 4 B | 7.8 ms |
   133	   101	| H.264 non-LLRC High | `ave.avc` | High (100), level 4.2 | SPS 12 B, PPS 4 B | 5.3 ms |
   134	   102	| HEVC LLRC Main_AutoLevel | `hevc.rtvc` | Main, Main tier, level 4.1, 2 sub-layers | VPS 26 B, SPS 48 B, PPS 7 B | 8.2 ms |
   135	   103	| HEVC non-LLRC Main | `ave.hevc` | Main, level 4.1, 1 sub-layer | VPS 24 B, SPS 37 B, PPS 7 B | 5.4 ms |
   136	   104	| H.264 / HEVC LLRC + RequireHardwareAcceleratedVideoEncoder | `rtvc` | as above | as above | 7.8 / 8.2 ms |
   137	   105	| H.264 / HEVC LLRC + EnableHardwareAcceleratedVideoEncoder=false | none | session create fails -12902 | | |
   138	   106	
   139	   107	All encoder property sets returned ok, except `PrioritizeEncodingSpeedOverQuality`, which returned -12900 under LLRC. Readback on the LLRC sessions: RealTime 1, AllowFrameReordering 0, AverageBitRate 8000000, MaxKeyFrameInterval 36000, BaseLayerFrameRateFraction -1 (temporal layering off), `MaxFrameDelayCount` and `UsingHardwareAcceleratedVideoEncoder` unsupported. macOS 26 `SupportedPresetDictionaries` offers only `VideoConferencing`: AverageBitRate 11118750, RealTime 1, EnableLTR 1 for H.264 and 0 for HEVC.
   140	   108	
   141	   109	(One-at-a-time latency includes a `CompleteFrames` call per frame. Use the streaming numbers below for real latency.)
   142	   110	
   143	   111	### 3. Synthetic motion, 1920x1080 at 60 fps, 1,500 frames per row
   144	   112	
   145	   113	Keyframe forced every 300 frames; no other keyframes occurred.
   146	   114	
   147	   115	| Content, codec | Encode p50 / p95 / max ms | Keyframe kB p50 (max) | P-frame kB p50 / p95 / max | Avg Mbps | Decode p50 / p95 ms | Frame ready to decoded p50 / p95 ms | Luma PSNR p50 (min) dB |
   148	   116	|---|---|---|---|---|---|---|---|
   149	   117	| gradient, H.264 LLRC High | 6.41 / 6.96 / 62.7 | 6.1 (6.5) | 14.8 / 20.5 / 24.6 | 7.14 | 1.54 / 1.89 | 8.07 / 8.96 | 61.9 (54.4) |
   150	   118	| gradient, HEVC LLRC Main | 6.98 / 9.12 / 35.6 | 6.5 (6.6) | 11.9 / 17.6 / 24.1 | 6.20 | 1.14 / 1.54 | 8.31 / 10.42 | 56.2 (52.9) |
   151	   119	| scroll, H.264 LLRC High | 6.80 / 9.50 / 29.4 | 270.8 (280.9) | 9.2 / 15.7 / 60.4 | 4.84 | 1.20 / 1.55 | 8.24 / 11.06 | 50.5 (35.8) |
   152	   120	| scroll, HEVC LLRC Main | 6.87 / 7.76 / 40.1 | 278.7 (289.6) | 7.3 / 12.3 / 22.1 | 3.85 | 1.11 / 1.46 | 8.10 / 9.44 | 54.6 (36.6) |
   153	   121	| scroll, H.264 High without LLRC | 9.56 / 11.07 / 25.0 | 683.6 (740.3) | 11.0 / 17.7 / 45.7 | 6.02 | 1.21 / 1.81 | 10.83 / 12.95 | 55.7 (41.3) |
   154	   122	| scroll, either codec + PrioritizeEncodingSpeedOverQuality | identical to the row without it: the property is rejected and the output is byte-identical | | | | | | |
   155	   123	
   156	   124	Cadence check (scroll, paced at 30 fps, 450 frames): H.264 LLRC encode p50 6.35 ms (ExpectedFrameRate 60) vs 6.73 ms (30). HEVC 7.02 vs 7.31 ms. H.264 without LLRC 10.06 ms. ExpectedFrameRate made no material difference. With ExpectedFrameRate 30, keyframes came out about 30% larger (H.264 363 vs 281 kB, HEVC 377 vs 290 kB), since the per-frame budget doubles.
   157	   125	
   158	   126	Encoder output to decoder output (queue hop, sample-buffer build, decode) was p50 1.2 to 1.6 ms, p95 1.6 to 2.0 ms. Process CPU over these runs was 7 to 10% of one core, including the synthetic fill and PSNR. The encoder itself runs out of process (Gotcha 13).
   159	   127	
   160	   128	### 4. Captured screen through encoder and decoder (the full Mac-side pipeline)
   161	   129	
   162	   130	| Run | Codec | Encode p50 / p95 / max ms | Keyframe kB | P-frame kB p50 / p95 / max | Avg Mbps | Decode p50 / p95 ms | Callback to encoded p50 / p95 ms | Callback to decoded p50 / p95 ms | displayTime to decoded p50 / p95 ms |
   163	   131	|---|---|---|---|---|---|---|---|---|---|
   164	   132	| static | H.264 | 9.96 / 10.93 / 35.6 | 78.9 | 1.6 / 9.1 / 112.9 | 0.50 | 0.82 / 1.42 | 9.99 / 11.04 | 10.96 / 12.56 | -16.5 / -4.5 |
   165	   133	| static | HEVC | 10.35 / 11.33 / 23.2 | 53.8 | 1.7 / 23.5 / 77.1 | 1.45 | 0.74 / 1.38 | 10.39 / 11.43 | 11.17 / 12.97 | -16.1 / -13.7 |
   166	   134	| zoom 2 Hz | H.264 | 7.62 / 10.27 / 32.5 | 59.1 | 2.3 / 82.6 / 289.6 | 2.85 | 0.84 / 2.28 | 7.66 / 10.36 | 8.64 / 12.20 | -19.1 / -11.4 |
   167	   135	| zoom 2 Hz, key on change | H.264 | 9.79 / 11.59 / 37.1 | 50 keys, p50 57.9, max 62.8 | 3.3 / 32.9 / 35.8 | 2.10 | 1.13 / 1.81 | 9.86 / 11.67 | 11.17 / 13.14 | -12.4 / -8.5 |
   168	   136	| zoom 2 Hz | HEVC | 10.12 / 11.94 / 27.3 | 61.4 | 1.0 / 53.2 / 149.1 | 1.68 | 0.79 / 1.43 | 10.18 / 12.00 | 11.17 / 13.20 | -12.0 / -8.0 |
   169	   137	| zoom 2 Hz, key on change | HEVC | 8.20 / 11.07 / 25.8 | 50 keys, p50 51.4, max 64.5 | 1.6 / 27.1 / 36.5 | 1.47 | 0.98 / 1.49 | 8.27 / 11.15 | 9.47 / 12.46 | -18.0 / -12.2 |
   170	   138	| pan 29 Hz | H.264 | 10.19 / 10.63 / 35.0 | 53.7 | 2.3 / 12.8 / 21.5 | 0.95 | 0.68 / 0.80 | 10.21 / 10.65 | 10.94 / 11.37 | -14.9 / -12.5 |
   171	   139	| pan 29 Hz | HEVC | 10.55 / 10.93 / 24.6 | 49.5 | 1.1 / 5.6 / 52.3 | 0.46 | 0.63 / 0.71 | 10.57 / 10.96 | 11.24 / 11.67 | -14.5 / -12.1 |
   172	   140	
   173	   141	- Every run: 0 encode errors, 0 dropped frames, 0 decode errors, 0 unrequested keyframes, 0 parameter-set changes, one decoder session, all output 1920x1080. Process CPU 1.8 to 2.8% of one core.
   174	   142	- Captured frames encode in about 10 ms vs 6.5 ms for synthetic ones. The SCK surface is not finished when the callback fires: locking it waited p50 2.3 ms (max 3.6 ms). With the lock or a copy done first, encode took 7.8 to 8.0 ms, but callback to encoded stayed 10.2 to 10.4 ms in all three variants. About 10 ms from callback to encoded is the floor here, and copying buys nothing.
   175	   143	
   176	   144	### 5. Live region change (zoom)
   177	   145	
   178	   146	| Run | Updates | `updateConfiguration` call to completion p50 / p95 / max ms | Call to first frame with new rect p50 / p95 / max ms | Completion to that frame p50 / p95 ms | Old-rect frames after the call | Errors |
   179	   147	|---|---|---|---|---|---|---|
   180	   148	| zoom 2 Hz H.264 | 49 | 57.8 / 67.4 / 68.9 | 71.4 / 103.3 / 106.4 | 27.1 / 38.2 | 0 to 3 per change | 0 |
   181	   149	| zoom 2 Hz H.264, key on change | 49 | 51.0 / 62.6 / 73.0 | 80.5 / 92.7 / 102.0 | 27.8 / 36.5 | 0 to 3 | 0 |
   182	   150	| zoom 2 Hz HEVC | 49 | 61.6 / 65.0 / 66.1 | 90.5 / 99.0 / 99.9 | 31.3 / 35.5 | 0 to 3 | 0 |
   183	   151	| zoom 2 Hz HEVC, key on change | 49 | 57.8 / 63.0 / 63.3 | 86.8 / 91.7 / 101.0 | 27.5 / 37.7 | 0 to 3 | 0 |
   184	   152	| pan H.264 (28.7 updates/s) | 575 | 30.6 / 38.4 / 56.4 | 50.6 / 67.7 / 82.3 | 19.5 / 31.3 | (overlapping) | 0; 3 never rendered |
   185	   153	| pan HEVC (28.9 updates/s) | 578 | 31.3 / 37.4 / 47.8 | 51.0 / 67.5 / 82.8 | 19.6 / 31.2 | (overlapping) | 0; 2 never rendered |
   186	   154	
   187	   155	- Every region change produced a fresh complete frame, even with nothing moving on screen.
   188	   156	- No stall: the longest gap between complete frames during pan was 70 ms, which is two display frames at 30 Hz.
   189	   157	- The encoder session simply continued. The output size stays 1920x1080, the parameter sets never changed, and the decoder accepted every frame.
   190	   158	- Without a forced keyframe, the first frame of a new region was p50 128 kB, p95 237 kB, max 290 kB for H.264, and p50 70 kB, max 149 kB for HEVC. Those are P-frames larger than a keyframe of the same screen (50 to 92 kB).
   191	   159	
   192	   160	### 6. Parameter sets and late join (synthetic scroll, 120 frames, keyframes at 0 and 60)
   193	   161	
   194	   162	| Receiver | H.264 | HEVC |
   195	   163	|---|---|---|
   196	   164	| Format description built from parameter sets alone | ok (status 0), 1920x1080 | ok, 1920x1080 |
   197	   165	| Starts at keyframe 60 with its parameter sets only | 60 decoded, 0 errors | 60 decoded, 0 errors |
   198	   166	| Starts at P-frame 30, drops frames until a keyframe | skipped 30, then 60 decoded | same |
   199	   167	| Starts at P-frame 30 and decodes anyway | 30 errors -12909 (`kVTVideoDecoderBadDataErr`), recovers at keyframe 60 | 30 errors -17694 (`kVTVideoDecoderReferenceMissingErr`), recovers at 60 |
   200	   168	| NAL units inside samples | keyframe: one IDR slice (type 5); P: type 1. No SPS, PPS or SEI in band | keyframe: IDR_N_LP (type 20); P: TRAIL_R (type 1) |
   201	   169	| Colour in the stream without session colour properties | none (pixel-buffer 709 attachments are not carried) | none |
   202	   170	| Colour with session ColorPrimaries, TransferFunction and YCbCrMatrix set to 709 | ITU_R_709_2 for all three, present in the rebuilt format description | same |
   203	   171	
   204	   172	## Settings that worked
   205	   173	
   206	   174	Capture:
   207	   175	
   208	   176	```swift
   209	   177	let c = SCStreamConfiguration()
   210	   178	c.width = 1920; c.height = 1080                       // fixed for the whole session, zoom included
   211	   179	c.minimumFrameInterval = CMTime(value: 1, timescale: 60)
   212	   180	c.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange   // '420v'
   213	   181	c.queueDepth = 3
   214	   182	c.showsCursor = true
   215	   183	c.colorMatrix = kCVImageBufferYCbCrMatrix_ITU_R_709_2
   216	   184	// zoom: c.sourceRect = CGRect(x:, y:, width: 960, height: 540)  (points, display coordinates)
   217	   185	let stream = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: c, delegate: self)
   218	   186	try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
   219	   187	try await stream.startCapture()
   220	   188	try await stream.updateConfiguration(newConfigWithNewSourceRect)   // live zoom, same stream
   221	   189	```
   222	   190	
   223	   191	Encoder (same for both codecs, codec type and profile swapped):
   224	   192	
   225	   193	```swift
   226	   194	let spec: [CFString: Any] = [
   227	   195	    kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
   228	   196	    kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true]   // session creation fails without a hardware encoder
   229	   197	VTCompressionSessionCreate(allocator: nil, width: 1920, height: 1080,
   230	   198	    codecType: kCMVideoCodecType_HEVC,              // or kCMVideoCodecType_H264
   231	   199	    encoderSpecification: spec as CFDictionary,
   232	   200	    imageBufferAttributes: [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
   233	   201	                            kCVPixelBufferWidthKey: 1920, kCVPixelBufferHeightKey: 1080,
   234	   202	                            kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary,
   235	   203	    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
   236	   204	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_RealTime, value: kCFBooleanTrue)
   237	   205	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_AllowFrameReordering, value: kCFBooleanFalse)
   238	   206	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ProfileLevel, value: kVTProfileLevel_HEVC_Main_AutoLevel)
   239	   207	                                                   // H.264: kVTProfileLevel_H264_High_AutoLevel
   240	   208	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_AverageBitRate, value: 8_000_000 as CFNumber)
   241	   209	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ExpectedFrameRate, value: 60 as CFNumber)
   242	   210	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_MaxKeyFrameInterval, value: 36_000 as CFNumber)
   243	   211	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_MaxKeyFrameIntervalDuration, value: 600 as CFNumber)
   244	   212	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_ColorPrimaries, value: kCVImageBufferColorPrimaries_ITU_R_709_2)
   245	   213	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_TransferFunction, value: kCVImageBufferTransferFunction_ITU_R_709_2)
   246	   214	VTSessionSetProperty(s, key: kVTCompressionPropertyKey_YCbCrMatrix, value: kCVImageBufferYCbCrMatrix_ITU_R_709_2)
   247	   215	VTCompressionSessionPrepareToEncodeFrames(s)
   248	   216	// per frame; keyframe on demand:
   249	   217	let props = forceKey ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
   250	   218	VTCompressionSessionEncodeFrame(s, imageBuffer: sckPixelBuffer, presentationTimeStamp: sample.presentationTimeStamp,
   251	   219	                                duration: .invalid, frameProperties: props, infoFlagsOut: nil) { status, flags, sb in ... }
   252	   220	// keyframe = sample attachment kCMSampleAttachmentKey_NotSync absent;
   253	   221	// parameter sets: CMVideoFormatDescriptionGet{H264,HEVC}ParameterSetAtIndex on CMSampleBufferGetFormatDescription(sb)
   254	   222	```
   255	   223	
   256	   224	Receiver (the phone's path, run here on the Mac):
   257	   225	
   258	   226	```swift
   259	   227	// on a keyframe: build the format description from the raw parameter sets
   260	   228	CMVideoFormatDescriptionCreateFromHEVCParameterSets(allocator: kCFAllocatorDefault, parameterSetCount: 3,
   261	   229	    parameterSetPointers: ptrs, parameterSetSizes: sizes, nalUnitHeaderLength: 4, extensions: nil, formatDescriptionOut: &fd)
   262	   230	// (H.264: CMVideoFormatDescriptionCreateFromH264ParameterSets, count 2, nalUnitHeaderLength 4)
   263	   231	// if the session exists and VTDecompressionSessionCanAcceptFormatDescription(session, formatDescription: fd), keep it
   264	   232	VTDecompressionSessionCreate(allocator: nil, formatDescription: fd,
   265	   233	    decoderSpecification: [kVTVideoDecoderSpecification_EnableHardwareAcceleratedVideoDecoder: true] as CFDictionary,  // macOS only
   266	   234	    imageBufferAttributes: [kCVPixelBufferPixelFormatTypeKey: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
   267	   235	                            kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary,
   268	   236	    outputCallback: nil, decompressionSessionOut: &session)
   269	   237	VTSessionSetProperty(session, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
   270	   238	// per frame: CMBlockBuffer holding the received AVCC bytes -> CMSampleBufferCreateReady(... fd, timing with PTS ...)
   271	   239	// set kCMSampleAttachmentKey_NotSync on P-frames; then
   272	   240	VTDecompressionSessionDecodeFrame(session, sampleBuffer: sb, flags: [._EnableAsynchronousDecompression], infoFlagsOut: nil) { status, _, image, _, _ in ... }
   273	   241	```
   274	   242	
   275	   243	## Gotchas
   276	   244	
   277	   245	1. **The display sets the frame rate ceiling.** The TV is in a 3840x2160 at 30 Hz mode, so ScreenCaptureKit never delivered more than 30 fps, whatever `minimumFrameInterval` asked for. The 60 fps path was only verified on the encoder and decoder (synthetic frames).
   278	   246	2. **`displayTime` and PTS are in the future.** Both equal the vsync the frame is scheduled for, about 26 ms after the callback at 30 Hz. "Capture to encoded" measured from them comes out negative (decode finishes about 15 ms before the Mac shows the frame). For end-to-end latency on the phone, send the PTS (host clock) with each frame and compare against the phone's display time through the clock offset. That gives true "Mac glass to phone glass" latency.
   279	   247	3. **`UsingHardwareAcceleratedVideoEncoder` cannot confirm hardware in low-latency mode** (it returns -12900). Use `RequireHardwareAcceleratedVideoEncoder` in the encoder specification: session creation then fails if no hardware encoder is available. Low-latency mode has no software encoder at all: forcing software fails with -12902, and the log says "Low latency RC mode requires hardware encoder".
   280	   248	4. **Low-latency mode is a different encoder (`rtvc`) with a smaller property set.** `PrioritizeEncodingSpeedOverQuality` and `MaxFrameDelayCount` return -12900, even though the SDK header recommends the first for low latency. Setting it changed nothing (byte-identical output). `DataRateLimits`, `MaxAllowedFrameQP`, `ReferenceBufferCount`, `EnableLTR` and `BaseLayerFrameRateFraction` are supported but were not exercised.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'tail -n 220 docs/reviews/m2-m4-codex.md' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:

 succeeded in 0ms:
rg: FerryKit/Sources/FerryKit/Transport: IO error for operation on FerryKit/Sources/FerryKit/Transport: No such file or directory (os error 2)

 succeeded in 0ms:
FerryKit/Sources/FerryKit/Session/Link.swift:25:    public let connection: NWConnection
FerryKit/Sources/FerryKit/Session/Link.swift:30:    public init(connection: NWConnection, label: String = "ferry.link") {
FerryKit/Sources/FerryKit/Session/Link.swift:37:        self.init(connection: NWConnection(to: endpoint, using: TCPLink.parameters(serviceClass: serviceClass)))
FerryKit/Sources/FerryKit/Session/Link.swift:94:            connection.send(content: data, completion: .contentProcessed { [weak self] error in
FerryKit/Sources/FerryKit/Session/Link.swift:103:            connection.send(content: data, completion: .contentProcessed { [weak self] error in

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Session/Link.swift | sed -n '1,135p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	import Network
     3	
     4	/// A reliable, ordered byte pipe: TCP in the apps, memory in tests.
     5	public protocol ByteLink: AnyObject, Sendable {
     6	    /// Starts delivery. Handlers are called on the link's own queue, in order, never concurrently.
     7	    func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void)
     8	    func send(_ data: Data)
     9	    /// Sends, then calls `completion` once the bytes have left this process (or the link failed).
    10	    func send(_ data: Data, completion: @escaping @Sendable () -> Void)
    11	    func close()
    12	    /// A short human description of the far end, for logs.
    13	    var remoteDescription: String { get }
    14	}
    15	
    16	extension ByteLink {
    17	    public func send(_ data: Data, completion: @escaping @Sendable () -> Void) {
    18	        send(data)
    19	        completion()
    20	    }
    21	}
    22	
    23	/// `ByteLink` over a Network.framework TCP connection.
    24	public final class TCPLink: ByteLink, @unchecked Sendable {
    25	    public let connection: NWConnection
    26	    private let queue: DispatchQueue
    27	    private var closed = false
    28	    private var onClose: (@Sendable (Error?) -> Void)?
    29	
    30	    public init(connection: NWConnection, label: String = "ferry.link") {
    31	        self.connection = connection
    32	        self.queue = DispatchQueue(label: label)
    33	    }
    34	
    35	    /// Opens an outgoing TCP connection with no-delay and keepalive.
    36	    public convenience init(endpoint: NWEndpoint, serviceClass: NWParameters.ServiceClass = .interactiveVoice) {
    37	        self.init(connection: NWConnection(to: endpoint, using: TCPLink.parameters(serviceClass: serviceClass)))
    38	    }
    39	
    40	    public static func parameters(serviceClass: NWParameters.ServiceClass = .interactiveVoice) -> NWParameters {
    41	        let tcp = NWProtocolTCP.Options()
    42	        tcp.noDelay = true
    43	        tcp.enableKeepalive = true
    44	        tcp.keepaliveIdle = 2
    45	        tcp.keepaliveInterval = 1
    46	        tcp.keepaliveCount = 3
    47	        tcp.connectionTimeout = 4
    48	        let p = NWParameters(tls: nil, tcp: tcp)
    49	        p.serviceClass = serviceClass
    50	        p.includePeerToPeer = true
    51	        return p
    52	    }
    53	
    54	    public var remoteDescription: String { "\(connection.endpoint)" }
    55	
    56	    public func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void) {
    57	        queue.async { [self] in
    58	            self.onClose = onClose
    59	            connection.stateUpdateHandler = { [weak self] state in
    60	                guard let self else { return }
    61	                switch state {
    62	                case .failed(let e): self.finish(e)
    63	                case .cancelled: self.finish(nil)
    64	                case .waiting(let e): self.finish(e)
    65	                default: break
    66	                }
    67	            }
    68	            receiveLoop(onReceive)
    69	            connection.start(queue: queue)
    70	        }
    71	    }
    72	
    73	    private func receiveLoop(_ onReceive: @escaping @Sendable (Data) -> Void) {
    74	        connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] data, _, isComplete, error in
    75	            guard let self else { return }
    76	            if let data, !data.isEmpty { onReceive(data) }
    77	            if let error { self.finish(error); return }
    78	            if isComplete { self.finish(nil); return }
    79	            if !self.closed { self.receiveLoop(onReceive) }
    80	        }
    81	    }
    82	
    83	    private func finish(_ error: Error?) {
    84	        guard !closed else { return }
    85	        closed = true
    86	        connection.cancel()
    87	        onClose?(error)
    88	        onClose = nil
    89	    }
    90	
    91	    public func send(_ data: Data) {
    92	        queue.async { [self] in
    93	            guard !closed else { return }
    94	            connection.send(content: data, completion: .contentProcessed { [weak self] error in
    95	                if let error { self?.finish(error) }
    96	            })
    97	        }
    98	    }
    99	
   100	    public func send(_ data: Data, completion: @escaping @Sendable () -> Void) {
   101	        queue.async { [self] in
   102	            guard !closed else { completion(); return }
   103	            connection.send(content: data, completion: .contentProcessed { [weak self] error in
   104	                if let error { self?.finish(error) }
   105	                completion()
   106	            })
   107	        }
   108	    }
   109	
   110	    public func close() {
   111	        queue.async { [self] in finish(nil) }
   112	    }
   113	}

codex
The main failure modes are now clear: the bulk path has a handshake/ownership race that can make transfers fail outright, and several lifecycle checks are weaker than the PRD (lock/revocation, one-shot intent sessions, and token consumption). I’m doing a final pass to remove speculative items and keep only reproducible scenarios.
codex
1. **blocker** — [Ferry/Connection/FileSender.swift:52](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:52), [FerryHost/Session/HostCore.swift:284](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:284): sending begins before `SecureChannel.ready`, so the first offer encounters `transport == nil` and closes the channel. Even after waiting for readiness, frames sent immediately after hello are discarded while HostCore asynchronously replaces the frame sink. Add an authenticated `bulkReady` response after token validation; await it before sending offers.

2. **major** — [FerryHost/Session/ControlSession.swift:356](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:356): locking stops video but leaves the bulk channel operational; revoking `.files` also leaves it open. A transfer can continue writing Downloads after lock or permission revocation. Close and clear `bulk` on both transitions and cancel pending receiver work.

3. **major** — [FerryHost/Files/FileReceiver.swift:31](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:31), [FerryHost/Session/ControlSession.swift:340](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:340): offers and queued chunks are unbounded. Distinct offers exhaust descriptors; duplicate IDs orphan partial files; a peer ignoring progress can queue unlimited `Data`. Additionally, `ch → receiver → reply → ch` forms a cycle per bulk channel. Enforce transfer/count/queued-byte quotas, reject duplicate IDs, and weakly capture the channel.

4. **minor** — [FerryHost/Files/FileReceiver.swift:8](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:8), [FerryHost/Files/FileReceiver.swift:113](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:113): the limit is hard-coded rather than configurable, and both quarantine `setxattr` results are ignored after the file becomes visible. Inject the configured cap and treat failure to apply the quarantine marker as a failed transfer.

5. **major** — [FerryHost/Session/HostCore.swift:174](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:174), [FerryHost/Session/ControlSession.swift:135](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:135): `oneShot` is client-asserted but imposes no restrictions. With no controller, unlimited one-shot sessions become active and can inject input, open video/bulk, keep awake, or call `takeOver`. Give one-shot sessions an explicit command allowlist, forbid input/secondary channels/takeover, permit one command, then close.

6. **major** — [FerryHost/Session/HostCore.swift:290](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:290): secondary hello does not check `protocolVersion`, and removes the token before validating role, phone key, expiry, and session. A wrong-key claimant with a copied token consumes it, denying the legitimate phone. Validate every binding first, then atomically remove; include the protocol version check.

7. **major** — [FerryHost/Session/HostCore.swift:265](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:265): repeated `openBulk` commands create unlimited 10-second tokens, with an O(n) full-table filter per issue. A paired client can cause quadratic CPU and memory growth. Retain at most one outstanding token per `(session, role)` and cap tokens globally.

8. **major** — [FerryHost/Session/HostCore.swift:157](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:157), [FerryHost/Session/ControlSession.swift:15](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:15): hello arriving near the three-second deadline can deadlock: the session queue waits in `core.queue.sync(register)`, while the core timer waits in `session.queue.sync(hasHello)`. Store hello state in a mutex/atomic or explicitly notify HostCore without cross-queue synchronous calls.

9. **major** — [FerryHost/Session/ControlSession.swift:278](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:278): completed state-changing IDs are evicted after 256 entries. After IDs 1…257, replaying ID 1 executes it again, violating the PRD’s exactly-once rule. Enforce monotonic IDs with a bounded replay window/bitmap and reject IDs older than the window.

10. **major** — [FerryHost/Session/CommandRouter.swift:11](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:11): running Shortcuts are keyed only by request ID, although IDs are session-scoped. After reconnect—or with concurrent one-shot sessions—another request ID 1 overwrites the first, and cancellation can terminate the wrong Shortcut. Key processes by `(session identity, request ID)`.

11. **major** — [FerryHost/Session/CommandRouter.swift:79](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:79), [FerryHost/Session/ControlSession.swift:392](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:392): keep-awake reasons are never removed when a session ends. If the phone enables it and disconnects, the Mac remains prevented from sleeping until Host quits. Use a session-specific reason and clear it in `closed()`.

12. **major** — [FerryHost/Screen/ScreenStreamer.swift:36](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:36), [FerryHost/Screen/ScreenStreamer.swift:70](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:70): concurrent unstructured start/update tasks mutate `stream` and `request` outside the screen queue. Stopping while `start()` awaits shareable content can subsequently start an untracked capture. Serialize lifecycle operations and coalesce updates behind a generation/cancellation check.

13. **major** — [FerryHost/Screen/ScreenStreamer.swift:89](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:89), [FerryHost/Screen/ScreenStreamer.swift:183](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:183): requested region metadata and `forceKeyframe` are changed before ScreenCaptureKit applies the configuration. The spike shows up to three old-region frames, so they are mislabeled and can make touches hit the wrong location; the keyframe may also be spent on an old frame. Derive each frame’s region from `SCStreamFrameInfo.screenRect` and force the first matching new-region frame.

14. **major** — [FerryHost/Screen/ScreenStreamer.swift:171](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:171): unacknowledged frames expire after one second, defeating the two-frame limit. A stalled phone causes two more frames per second to enter Network.framework’s send queue indefinitely. Never age out in-flight frames; close/restart the video channel after an ACK timeout.

15. **major** — [Ferry/Connection/ScreenSession.swift:212](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:212), [Ferry/Connection/ScreenSession.swift:227](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:227): `VideoSink.offset` is read on the channel queue and written on the main queue without synchronization, hidden by `@unchecked Sendable`. Protect it with a mutex or return the value to the channel queue.

16. **major** — [Ferry/Connection/ScreenSession.swift:76](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:76): channel callbacks mutate `AppModel.shared.screen` rather than the session that created them. After leaving and reopening Screen, an old callback can match the new session’s reused generation number and mark the new stream failed or overwrite its stats. Weakly capture the exact `ScreenSession` and verify channel identity.

17. **major** — [Ferry/Modes/Screen.swift:222](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:222): adding a second finger after beginning a one-finger drag switches to scrolling without releasing the left button; the finish path then sends only scroll-ended. Heartbeats keep the button held indefinitely. Release the button when transitioning modes and during cancellation/touch-mode changes.

18. **major** — [Ferry/Connection/ScreenSession.swift:41](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:41): Screen always chooses the main display and exposes no display-selection operation, so SCR-5 cannot work on multi-display Macs. Add a picker backed by `Welcome.displays` and restart/update with the selected display ID.

19. **major** — [FerryHost/Session/ControlSession.swift:167](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:167): `pasteApp` is permanently false, making the PRD’s per-app paste fallback unreachable. Apps that ignore Unicode CGEvents cannot receive affected text. Resolve the front app’s configured insertion policy and pass it to the injector.

20. **major** — [Ferry/Modes/Keyboard.swift:38](/Users/hatim/Desktop/ferry/Ferry/Modes/Keyboard.swift:38): every follow-focus mode except Automatic simply returns. “Ask” never presents its keyboard chip, and there is no per-app suppression. Implement the Ask state and persist the per-bundle allow/deny policy.

21. **major** — [Ferry/Intents/FerryIntents.swift:13](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:13), [Ferry/Intents/FerryIntents.swift:171](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:171), [Ferry/Intents/FerryIntents.swift:192](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:192): a live-connection Shortcut times out after eight seconds, the intent accepts any shortcut name rather than only pinned IDs, and iOS 26 `supportedModes` is not declared. Use the 70-second budget, validate against pinned IDs, and declare iOS 26 modes while retaining `openAppWhenRun` for iOS 18.
hook: Stop
hook: Stop Completed
tokens used
218,614
1. **blocker** — [Ferry/Connection/FileSender.swift:52](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:52), [FerryHost/Session/HostCore.swift:284](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:284): sending begins before `SecureChannel.ready`, so the first offer encounters `transport == nil` and closes the channel. Even after waiting for readiness, frames sent immediately after hello are discarded while HostCore asynchronously replaces the frame sink. Add an authenticated `bulkReady` response after token validation; await it before sending offers.

2. **major** — [FerryHost/Session/ControlSession.swift:356](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:356): locking stops video but leaves the bulk channel operational; revoking `.files` also leaves it open. A transfer can continue writing Downloads after lock or permission revocation. Close and clear `bulk` on both transitions and cancel pending receiver work.

3. **major** — [FerryHost/Files/FileReceiver.swift:31](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:31), [FerryHost/Session/ControlSession.swift:340](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:340): offers and queued chunks are unbounded. Distinct offers exhaust descriptors; duplicate IDs orphan partial files; a peer ignoring progress can queue unlimited `Data`. Additionally, `ch → receiver → reply → ch` forms a cycle per bulk channel. Enforce transfer/count/queued-byte quotas, reject duplicate IDs, and weakly capture the channel.

4. **minor** — [FerryHost/Files/FileReceiver.swift:8](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:8), [FerryHost/Files/FileReceiver.swift:113](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:113): the limit is hard-coded rather than configurable, and both quarantine `setxattr` results are ignored after the file becomes visible. Inject the configured cap and treat failure to apply the quarantine marker as a failed transfer.

5. **major** — [FerryHost/Session/HostCore.swift:174](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:174), [FerryHost/Session/ControlSession.swift:135](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:135): `oneShot` is client-asserted but imposes no restrictions. With no controller, unlimited one-shot sessions become active and can inject input, open video/bulk, keep awake, or call `takeOver`. Give one-shot sessions an explicit command allowlist, forbid input/secondary channels/takeover, permit one command, then close.

6. **major** — [FerryHost/Session/HostCore.swift:290](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:290): secondary hello does not check `protocolVersion`, and removes the token before validating role, phone key, expiry, and session. A wrong-key claimant with a copied token consumes it, denying the legitimate phone. Validate every binding first, then atomically remove; include the protocol version check.

7. **major** — [FerryHost/Session/HostCore.swift:265](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:265): repeated `openBulk` commands create unlimited 10-second tokens, with an O(n) full-table filter per issue. A paired client can cause quadratic CPU and memory growth. Retain at most one outstanding token per `(session, role)` and cap tokens globally.

8. **major** — [FerryHost/Session/HostCore.swift:157](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:157), [FerryHost/Session/ControlSession.swift:15](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:15): hello arriving near the three-second deadline can deadlock: the session queue waits in `core.queue.sync(register)`, while the core timer waits in `session.queue.sync(hasHello)`. Store hello state in a mutex/atomic or explicitly notify HostCore without cross-queue synchronous calls.

9. **major** — [FerryHost/Session/ControlSession.swift:278](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:278): completed state-changing IDs are evicted after 256 entries. After IDs 1…257, replaying ID 1 executes it again, violating the PRD’s exactly-once rule. Enforce monotonic IDs with a bounded replay window/bitmap and reject IDs older than the window.

10. **major** — [FerryHost/Session/CommandRouter.swift:11](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:11): running Shortcuts are keyed only by request ID, although IDs are session-scoped. After reconnect—or with concurrent one-shot sessions—another request ID 1 overwrites the first, and cancellation can terminate the wrong Shortcut. Key processes by `(session identity, request ID)`.

11. **major** — [FerryHost/Session/CommandRouter.swift:79](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:79), [FerryHost/Session/ControlSession.swift:392](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:392): keep-awake reasons are never removed when a session ends. If the phone enables it and disconnects, the Mac remains prevented from sleeping until Host quits. Use a session-specific reason and clear it in `closed()`.

12. **major** — [FerryHost/Screen/ScreenStreamer.swift:36](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:36), [FerryHost/Screen/ScreenStreamer.swift:70](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:70): concurrent unstructured start/update tasks mutate `stream` and `request` outside the screen queue. Stopping while `start()` awaits shareable content can subsequently start an untracked capture. Serialize lifecycle operations and coalesce updates behind a generation/cancellation check.

13. **major** — [FerryHost/Screen/ScreenStreamer.swift:89](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:89), [FerryHost/Screen/ScreenStreamer.swift:183](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:183): requested region metadata and `forceKeyframe` are changed before ScreenCaptureKit applies the configuration. The spike shows up to three old-region frames, so they are mislabeled and can make touches hit the wrong location; the keyframe may also be spent on an old frame. Derive each frame’s region from `SCStreamFrameInfo.screenRect` and force the first matching new-region frame.

14. **major** — [FerryHost/Screen/ScreenStreamer.swift:171](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:171): unacknowledged frames expire after one second, defeating the two-frame limit. A stalled phone causes two more frames per second to enter Network.framework’s send queue indefinitely. Never age out in-flight frames; close/restart the video channel after an ACK timeout.

15. **major** — [Ferry/Connection/ScreenSession.swift:212](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:212), [Ferry/Connection/ScreenSession.swift:227](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:227): `VideoSink.offset` is read on the channel queue and written on the main queue without synchronization, hidden by `@unchecked Sendable`. Protect it with a mutex or return the value to the channel queue.

16. **major** — [Ferry/Connection/ScreenSession.swift:76](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:76): channel callbacks mutate `AppModel.shared.screen` rather than the session that created them. After leaving and reopening Screen, an old callback can match the new session’s reused generation number and mark the new stream failed or overwrite its stats. Weakly capture the exact `ScreenSession` and verify channel identity.

17. **major** — [Ferry/Modes/Screen.swift:222](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:222): adding a second finger after beginning a one-finger drag switches to scrolling without releasing the left button; the finish path then sends only scroll-ended. Heartbeats keep the button held indefinitely. Release the button when transitioning modes and during cancellation/touch-mode changes.

18. **major** — [Ferry/Connection/ScreenSession.swift:41](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:41): Screen always chooses the main display and exposes no display-selection operation, so SCR-5 cannot work on multi-display Macs. Add a picker backed by `Welcome.displays` and restart/update with the selected display ID.

19. **major** — [FerryHost/Session/ControlSession.swift:167](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:167): `pasteApp` is permanently false, making the PRD’s per-app paste fallback unreachable. Apps that ignore Unicode CGEvents cannot receive affected text. Resolve the front app’s configured insertion policy and pass it to the injector.

20. **major** — [Ferry/Modes/Keyboard.swift:38](/Users/hatim/Desktop/ferry/Ferry/Modes/Keyboard.swift:38): every follow-focus mode except Automatic simply returns. “Ask” never presents its keyboard chip, and there is no per-app suppression. Implement the Ask state and persist the per-bundle allow/deny policy.

21. **major** — [Ferry/Intents/FerryIntents.swift:13](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:13), [Ferry/Intents/FerryIntents.swift:171](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:171), [Ferry/Intents/FerryIntents.swift:192](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:192): a live-connection Shortcut times out after eight seconds, the intent accepts any shortcut name rather than only pinned IDs, and iOS 26 `supportedModes` is not declared. Use the 70-second budget, validate against pinned IDs, and declare iOS 26 modes while retaining `openAppWhenRun` for iOS 18.
exit 0

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'wc -l FerryKit/Sources/FerryKit/Layout/*.swift Ferry/Modes/Layouts/*.swift Ferry/Connection/FileSender.swift FerryHost/Session/ControlSession.swift FerryHost/Files/FileReceiver.swift FerryKit/Sources/FerryKit/Wire/Commands.swift FerryHost/Session/HostCore.swift FerryHost/Session/CommandRouter.swift FerryHost/Screen/ScreenStreamer.swift Ferry/Connection/ScreenSession.swift Ferry/Modes/Screen.swift Ferry/Modes/Keyboard.swift Ferry/MainShell.swift Ferry/Intents/FerryIntents.swift 2>/dev/null' in /Users/hatim/Desktop/ferry
 exited 1 in 0ms:
     492 FerryKit/Sources/FerryKit/Layout/Control.swift
     322 FerryKit/Sources/FerryKit/Layout/ControlAction.swift
     258 FerryKit/Sources/FerryKit/Layout/Layout.swift
      90 FerryKit/Sources/FerryKit/Layout/StarterLayouts.swift
     158 FerryKit/Sources/FerryKit/Layout/StickMapping.swift
     531 Ferry/Modes/Layouts/LayoutEditor.swift
     494 Ferry/Modes/Layouts/LayoutInspector.swift
     225 Ferry/Modes/Layouts/LayoutLibrary.swift
     373 Ferry/Modes/Layouts/LayoutPickers.swift
     218 Ferry/Modes/Layouts/LayoutPlayView.swift
     129 Ferry/Modes/Layouts/LayoutStage.swift
     293 Ferry/Modes/Layouts/LayoutTheme.swift
     167 Ferry/Modes/Layouts/LayoutsView.swift
     634 Ferry/Modes/Layouts/PlayEngine.swift
     203 Ferry/Modes/Layouts/PlaySurface.swift
     182 Ferry/Connection/FileSender.swift
     443 FerryHost/Session/ControlSession.swift
     153 FerryHost/Files/FileReceiver.swift
     330 FerryKit/Sources/FerryKit/Wire/Commands.swift
     490 FerryHost/Session/HostCore.swift
     232 FerryHost/Session/CommandRouter.swift
     306 FerryHost/Screen/ScreenStreamer.swift
     286 Ferry/Connection/ScreenSession.swift
     295 Ferry/Modes/Screen.swift
     253 Ferry/Modes/Keyboard.swift
     234 Ferry/Intents/FerryIntents.swift
    7791 total

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg --files Ferry | rg 'MainShell|\\.swift"'$'"' | head -80; rg -n 'setPasteApps|pasteApps|followFocus|Ask|ask|supportedModes|pinned|bulkReady|hasHello|nextRequest|last.*request|keepAwake|display' Ferry FerryHost FerryKit/Sources/FerryKit | head -400" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Intents/FerryIntents.swift
Ferry/Connection/PairingFlow.swift
Ferry/Connection/Store.swift
Ferry/Connection/FileSender.swift
Ferry/Connection/Discovery.swift
Ferry/Connection/ScreenSession.swift
Ferry/Connection/MacConnection.swift
Ferry/Modes/Keyboard.swift
Ferry/Modes/Apps.swift
Ferry/Modes/Media.swift
Ferry/Modes/Layouts/PlayEngine.swift
Ferry/Modes/Layouts/LayoutEditor.swift
Ferry/Modes/Layouts/LayoutPickers.swift
Ferry/Modes/Layouts/LayoutsView.swift
Ferry/Modes/Layouts/LayoutStage.swift
Ferry/Modes/Layouts/LayoutInspector.swift
Ferry/Modes/Layouts/LayoutPlayView.swift
Ferry/Modes/Layouts/LayoutTheme.swift
Ferry/Modes/Layouts/LayoutLibrary.swift
Ferry/Modes/Layouts/PlaySurface.swift
Ferry/Modes/Onboarding.swift
Ferry/Modes/Screen.swift
Ferry/Modes/More.swift
Ferry/Modes/MainShell.swift
Ferry/Modes/Pad.swift
Ferry/App/FerryApp.swift
Ferry/App/AppModel.swift
Ferry/Design/Components.swift
Ferry/Design/Tokens.swift
FerryHost/Session/PairSession.swift:15:    var hasHello: Bool { gotHello }
FerryHost/Session/HostCore.swift:168:        guard admitPreHello(channel, until: { [weak session] in session?.hasHello ?? true }) else { return }
FerryHost/Session/HostCore.swift:418:        guard admitPreHello(channel, until: { [weak s] in s?.hasHello ?? true }) else { return }
Ferry/Info.plist:39:	<array><string>thmanyahserifdisplay-Light.otf</string><string>thmanyahsans-Regular.otf</string><string>thmanyahsans-Medium.otf</string></array>
Ferry/Intents/FerryIntents.swift:18:        return try await withThrowingTaskGroup(of: ReplyValue.self) { group in
Ferry/Intents/FerryIntents.swift:19:            group.addTask { try await OneShotClient(mac: mac, identity: model.identity).send(command) }
Ferry/Intents/FerryIntents.swift:20:            group.addTask {
Ferry/Intents/FerryIntents.swift:21:                try await Task.sleep(for: .seconds(command.isLongRunning ? 70 : 4))
Ferry/Intents/FerryIntents.swift:108:    static var supportedModes: IntentModes { .background }
Ferry/Intents/FerryIntents.swift:119:    static var supportedModes: IntentModes { .background }
Ferry/Intents/FerryIntents.swift:129:    static var supportedModes: IntentModes { .background }
Ferry/Intents/FerryIntents.swift:139:    static var supportedModes: IntentModes { .background }
Ferry/Intents/FerryIntents.swift:149:    static var supportedModes: IntentModes { .background }
Ferry/Intents/FerryIntents.swift:162:    static var supportedModes: IntentModes { .background }
Ferry/Intents/FerryIntents.swift:172:    static var supportedModes: IntentModes { .background }
Ferry/Intents/FerryIntents.swift:173:    static let title: LocalizedStringResource = "Turn the Mac's display off"
Ferry/Intents/FerryIntents.swift:175:        _ = try await OneShot.run(.power(.displayOff))
Ferry/Intents/FerryIntents.swift:176:        return .result(dialog: "The display is off.")
Ferry/Intents/FerryIntents.swift:182:    static var supportedModes: IntentModes { .background }
Ferry/Intents/FerryIntents.swift:190:        // Only shortcuts pinned in Ferry can run from Siri or the Action button (PRD INT-1).
Ferry/Intents/FerryIntents.swift:191:        let pinned = Set(UserDefaults.standard.stringArray(forKey: "pinnedShortcuts") ?? [])
Ferry/Intents/FerryIntents.swift:193:        let list = all.filter { pinned.contains($0.id) }
Ferry/Intents/FerryIntents.swift:196:            return .result(dialog: "No pinned shortcut called \(name). Pin it in Ferry first.")
Ferry/Intents/FerryIntents.swift:215:    static var supportedModes: IntentModes { .foreground }
Ferry/Intents/FerryIntents.swift:231:        AppShortcut(intent: MacDisplayOffIntent(), phrases: ["Turn off my Mac's screen with \(.applicationName)"], shortTitle: "Display off", systemImageName: "display")
FerryHost/Session/ControlSession.swift:18:    var hasHello: Bool { helloFlag.withLock { $0 } }
FerryHost/Session/ControlSession.swift:22:    private var pasteApps: Set<String> = []
FerryHost/Session/ControlSession.swift:128:            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
FerryHost/Session/ControlSession.swift:175:        let pasteApp = core.lastFrontApp.withLock { $0.map { pasteApps.contains($0.0) } } ?? false
FerryHost/Session/ControlSession.swift:180:            case let .moveTo(display, x, y):
FerryHost/Session/ControlSession.swift:181:                injector.move(toDisplay: display, x: Double(x), y: Double(y))
FerryHost/Session/ControlSession.swift:247:        if case .setPasteApps(let ids) = env.command {
FerryHost/Session/ControlSession.swift:248:            pasteApps = Set(ids.prefix(200))
FerryHost/Session/ControlSession.swift:287:            if let s = screen { Task { await s.update(r) } }
FerryHost/Session/ControlSession.swift:364:            Task { await streamer.start() }
FerryHost/Session/ControlSession.swift:409:            if !p.contains(.sleep) { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
FerryHost/Session/ControlSession.swift:438:        if !oneShot { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
Ferry/Resources/InfoPlist.xcstrings:5:      "comment" : "Bundle display name",
FerryHost/Files/FileReceiver.swift:38:    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
FerryHost/Session/CommandRouter.swift:9:    let keepAwake = KeepAwake()
FerryHost/Session/CommandRouter.swift:43:                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
FerryHost/Session/CommandRouter.swift:80:        case .keepAwake(let on):
FerryHost/Session/CommandRouter.swift:81:            keepAwake.set(on, reason: "phone:\(session.phone.id)")
FerryHost/Session/CommandRouter.swift:103:        case .keyboardClosed, .setPasteApps:
FerryHost/Session/CommandRouter.swift:121:                            keepingAwake: keepAwake.isOn, osVersion: SystemInfo.osVersion, model: SystemInfo.model)
FerryHost/Session/CommandRouter.swift:135:        case .displayOff:
FerryHost/Session/CommandRouter.swift:136:            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
FerryHost/Info.plist:20:	<key>NSAppleEventsUsageDescription</key><string>Ferry Host uses this to restart or shut down the Mac and to show what Music and Spotify are playing, when your phone asks.</string>
FerryHost/Screen/ScreenStreamer.swift:7:/// Captures a display and encodes it for the phone (PRD 6.5), following the screen spike (docs/spikes/screen.md):
FerryHost/Screen/ScreenStreamer.swift:17:    private var displayID: CGDirectDisplayID = 0
FerryHost/Screen/ScreenStreamer.swift:18:    private var displayBounds: CGRect = .zero
FerryHost/Screen/ScreenStreamer.swift:29:    private var chain: Task<Void, Never>?
FerryHost/Screen/ScreenStreamer.swift:45:        chain = Task {
FerryHost/Screen/ScreenStreamer.swift:69:            let rebuild = r.display != old.display || r.maxWidth != old.maxWidth || r.maxHeight != old.maxHeight || r.quality != old.quality
FerryHost/Screen/ScreenStreamer.swift:100:        guard let display = content.displays.first(where: { $0.displayID == r.display }) ?? content.displays.first else {
FerryHost/Screen/ScreenStreamer.swift:101:            throw NSError(domain: "Ferry", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display to capture"])
FerryHost/Screen/ScreenStreamer.swift:103:        let bounds = CGDisplayBounds(display.displayID)
FerryHost/Screen/ScreenStreamer.swift:118:        // The region each frame shows comes from the frame itself; only the display and request change here.
FerryHost/Screen/ScreenStreamer.swift:120:            displayID = display.displayID
FerryHost/Screen/ScreenStreamer.swift:121:            displayBounds = bounds
FerryHost/Screen/ScreenStreamer.swift:129:            let filter = SCContentFilter(display: display, excludingWindows: [])
FerryHost/Screen/ScreenStreamer.swift:228:        let display = displayID, size = outputSize, c = codec
FerryHost/Screen/ScreenStreamer.swift:235:                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
FerryHost/Screen/ScreenStreamer.swift:248:    /// The captured rectangle from the frame's own info, normalised to the display.
FerryHost/Screen/ScreenStreamer.swift:251:              displayBounds.width > 0, displayBounds.height > 0 else { return nil }
FerryHost/Screen/ScreenStreamer.swift:253:        if !displayBounds.contains(CGPoint(x: r.midX, y: r.midY)), r.maxX <= displayBounds.width + 1 { local = r } else {
FerryHost/Screen/ScreenStreamer.swift:254:            local = r.offsetBy(dx: -displayBounds.minX, dy: -displayBounds.minY)
FerryHost/Screen/ScreenStreamer.swift:256:        let x = min(max(local.minX / displayBounds.width, 0), 1), y = min(max(local.minY / displayBounds.height, 0), 1)
FerryHost/Screen/ScreenStreamer.swift:257:        let w = min(max(local.width / displayBounds.width, 0.01), 1 - x), h = min(max(local.height / displayBounds.height, 0.01), 1 - y)
FerryHost/Screen/ScreenStreamer.swift:267:        guard displayBounds.contains(p) else { return (-1, -1) }
FerryHost/Screen/ScreenStreamer.swift:268:        return (Float((p.x - displayBounds.minX) / displayBounds.width), Float((p.y - displayBounds.minY) / displayBounds.height))
FerryHost/Screen/ScreenStreamer.swift:271:    static func frame(from sample: CMSampleBuffer, number: UInt32, codec: VideoFrame.Codec, captureTime: UInt64, display: UInt32,
FerryHost/Screen/ScreenStreamer.swift:285:        return VideoFrame(number: number, isKeyframe: !notSync, codec: codec, captureTime: captureTime, display: display,
FerryKit/Sources/FerryKit/Wire/Video.swift:5:/// Layout: u32 number · u8 flags · u8 codec · u64 captureTime (host monotonic ns, the frame's display time) ·
FerryKit/Sources/FerryKit/Wire/Video.swift:6:/// u32 display · f32 region x, y, w, h (what part of the display this frame shows, 0...1) · u16 width · u16 height ·
FerryKit/Sources/FerryKit/Wire/Video.swift:7:/// f32 cursor x, y (0...1 within the display, negative when off this display) ·
FerryKit/Sources/FerryKit/Wire/Video.swift:16:    public var display: UInt32
FerryKit/Sources/FerryKit/Wire/Video.swift:26:    public init(number: UInt32, isKeyframe: Bool, codec: Codec, captureTime: UInt64, display: UInt32, region: NormalizedRect,
FerryKit/Sources/FerryKit/Wire/Video.swift:29:        self.display = display; self.region = region; self.width = width; self.height = height
FerryKit/Sources/FerryKit/Wire/Video.swift:39:        w.u32(display)
FerryKit/Sources/FerryKit/Wire/Video.swift:61:        display = try r.u32()
FerryKit/Sources/FerryKit/Wire/Video.swift:83:    /// Phone monotonic ns when the frame was handed to the display layer.
FerryKit/Sources/FerryKit/Wire/Commands.swift:8:    case lock, displayOff, sleep, restart, shutDown
FerryKit/Sources/FerryKit/Wire/Commands.swift:35:    case keepAwake(Bool)
FerryKit/Sources/FerryKit/Wire/Commands.swift:49:    case setPasteApps([String])
FerryKit/Sources/FerryKit/Wire/Commands.swift:78:            case .lock, .displayOff: .lockAndDisplay
FerryKit/Sources/FerryKit/Wire/Commands.swift:82:        case .keepAwake: .sleep
FerryKit/Sources/FerryKit/Wire/Commands.swift:83:        case .systemStatus, .cancel, .takeOver, .keyboardClosed, .setPasteApps: []
FerryKit/Sources/FerryKit/Wire/Commands.swift:91:    /// What a one-shot connection (Siri, the Action button) may ask for: one of these, then it closes (PRD INT-1).
FerryKit/Sources/FerryKit/Wire/Commands.swift:97:            a == .lock || a == .displayOff
FerryKit/Sources/FerryKit/Wire/Commands.swift:109:            a == .displayOff || a == .sleep
FerryKit/Sources/FerryKit/Wire/Commands.swift:130:    public var display: UInt32
FerryKit/Sources/FerryKit/Wire/Commands.swift:131:    /// Region of the display to capture, normalised 0...1 (full screen when nil). Used for zoom.
FerryKit/Sources/FerryKit/Wire/Commands.swift:138:    public init(display: UInt32, region: NormalizedRect? = nil, maxWidth: Int, maxHeight: Int, quality: Quality = .automatic) {
FerryKit/Sources/FerryKit/Wire/Commands.swift:139:        self.display = display; self.region = region; self.maxWidth = maxWidth; self.maxHeight = maxHeight; self.quality = quality
FerryKit/Sources/FerryKit/Wire/Commands.swift:300:    case displays([DisplayInfo])
FerryKit/Sources/FerryKit/Wire/Messages.swift:85:/// A Mac display as the phone needs to know it. Bounds are in global points, top-left origin.
FerryKit/Sources/FerryKit/Wire/Messages.swift:134:    public var displays: [DisplayInfo]
FerryKit/Sources/FerryKit/Wire/Messages.swift:142:                displays: [DisplayInfo], channelTokens: [String: Data], hostTime: UInt64) {
FerryKit/Sources/FerryKit/Wire/Messages.swift:146:        self.locked = locked; self.paused = paused; self.displays = displays
FerryKit/Sources/FerryKit/Layout/Control.swift:148:        case .touchRegion: "Moves the pointer, relative for games or absolute across the display."
FerryKit/Sources/FerryKit/Layout/Control.swift:368:    /// The region maps onto the whole Mac display.
FerryKit/Sources/FerryKit/Layout/Control.swift:474:    /// Steps the display brightness up or down as the thumb moves; springs back on release.
FerryHost/Input/KeyboardLayoutMap.swift:43:            (0, []), (UInt32(shiftKey >> 8), .maskShift),
FerryHost/Input/KeyboardLayoutMap.swift:44:            (UInt32(optionKey >> 8), .maskAlternate), (UInt32((shiftKey | optionKey) >> 8), [.maskShift, .maskAlternate]),
FerryHost/System/SystemInfo.swift:45:    static func displays() -> [DisplayInfo] {
FerryHost/System/SystemInfo.swift:83:                                            "Ferry: a phone asked to keep this Mac awake" as CFString, &assertion)
Ferry/Connection/Store.swift:57:        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:14:    public var display: String { ModifierKeys.glyphs(modifiers) + KeyCode.label(for: code) }
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:108:        case .key(let k): k.display
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:110:        case .sequence(let steps): steps.isEmpty ? "Nothing yet" : steps.map(\.key.display).joined(separator: " then ")
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:170:    case displayOff
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:179:        .lock, .displayOff, .sleep,
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:200:        case .displayOff: "Display off"
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:223:        case .displayOff: "display"
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:256:        case .displayOff: .power(.displayOff)
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:271:        case media, volumeUp, volumeDown, toggleMute, brightnessUp, brightnessDown, openApp, shortcut, gesture, lock, displayOff, sleep
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:298:        case .displayOff: self = .displayOff
FerryKit/Sources/FerryKit/Layout/ControlAction.swift:318:        case .displayOff: try c.encode(Name.displayOff, forKey: .action)
Ferry/Resources/Localizable.xcstrings:53:    "%@ is asking you to confirm. It should show the same six digits." : {
Ferry/Resources/Localizable.xcstrings:335:    "Ask" : {
Ferry/Resources/Localizable.xcstrings:405:    "Built-in display" : {
Ferry/Resources/Localizable.xcstrings:1481:    "No pinned shortcut called %@. Pin it in Ferry first." : {
Ferry/Resources/Localizable.xcstrings:1571:    "Open documents may ask to be saved on the Mac first." : {
Ferry/Resources/Localizable.xcstrings:2331:    "Something Ferry does on the Mac. Restart and shut down stay in More, where they ask first." : {
Ferry/Resources/Localizable.xcstrings:2411:    "The display is off." : {
Ferry/Resources/Localizable.xcstrings:2641:    "Turn the Mac's display off" : {
FerryHost/App/HostController.swift:33:            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
FerryHost/App/HostController.swift:191:        let url = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0].appendingPathComponent("Logs/Ferry Host.log")
FerryHost/Input/Injector.swift:70:    /// Moves the pointer to a normalised position on a display.
FerryHost/Input/Injector.swift:205:            Paster.paste(text) { [weak self] in self?.tap(KeyCode.v, flags: .maskCommand) }
FerryHost/Input/Injector.swift:238:            tap(KeyCode.down, flags: .maskControl)
FerryHost/Input/Injector.swift:240:            tap(KeyCode.left, flags: .maskControl)
FerryHost/Input/Injector.swift:242:            tap(KeyCode.right, flags: .maskControl)
FerryHost/Input/Injector.swift:246:            tap(KeyCode.equal, flags: .maskCommand)
FerryHost/Input/Injector.swift:248:            tap(KeyCode.minus, flags: .maskCommand)
FerryHost/Input/Injector.swift:272:    func lockScreen() { tap(KeyCode.q, flags: [.maskControl, .maskCommand]) }
FerryHost/Input/Injector.swift:314:        if m.contains(.shift) { f.insert(.maskShift) }
FerryHost/Input/Injector.swift:315:        if m.contains(.control) { f.insert(.maskControl) }
FerryHost/Input/Injector.swift:316:        if m.contains(.option) { f.insert(.maskAlternate) }
FerryHost/Input/Injector.swift:317:        if m.contains(.command) { f.insert(.maskCommand) }
FerryHost/Input/Injector.swift:318:        if m.contains(.function) { f.insert(.maskSecondaryFn) }
FerryHost/Input/Injector.swift:319:        if m.contains(.capsLock) { f.insert(.maskAlphaShift) }
FerryHost/Input/Injector.swift:326:        if arrows.contains(code) { return [.maskNumericPad, .maskSecondaryFn] }
FerryHost/Input/Injector.swift:328:            return [.maskSecondaryFn]
Ferry/Connection/FileSender.swift:38:        if !busy { Task { await run() } }
FerryKit/Sources/FerryKit/Wire/Input.swift:35:/// One piece of hot input. Pointer motion is in points; absolute positions are 0...1 within a display.
FerryKit/Sources/FerryKit/Wire/Input.swift:39:    /// Absolute pointer position on a display, normalised to 0...1.
FerryKit/Sources/FerryKit/Wire/Input.swift:40:    case moveTo(display: UInt32, x: Float, y: Float)
FerryKit/Sources/FerryKit/Wire/Input.swift:82:        case let .moveTo(display, x, y):
FerryKit/Sources/FerryKit/Wire/Input.swift:83:            header(.moveTo); w.u32(display); w.f32(x); w.f32(y)
FerryKit/Sources/FerryKit/Wire/Input.swift:127:            let display = try r.u32()
FerryKit/Sources/FerryKit/Wire/Input.swift:130:            event = .moveTo(display: display, x: x, y: y)
FerryKit/Sources/FerryKit/Wire/Input.swift:152:            let mask = try r.u8()
FerryKit/Sources/FerryKit/Wire/Input.swift:153:            event = .heartbeat(heldKeys: keys, heldButtons: MouseButton.allCases.filter { mask & (1 << $0.rawValue) != 0 })
Ferry/Modes/Keyboard.swift:40:        guard m.settings.followFocus == .automatic else { return }
Ferry/Modes/Keyboard.swift:42:            guard f.id != suppressedField, !m.settings.followFocusOffApps.contains(f.appBundleID) else { return }
Ferry/Modes/Keyboard.swift:56:    /// Whether Ask mode should offer the keyboard for this field (PRD KEY-4).
Ferry/Modes/Keyboard.swift:59:        return m.settings.followFocus == .ask && field.id != suppressedField && !m.settings.followFocusOffApps.contains(field.appBundleID)
Ferry/Modes/Keyboard.swift:93:        host.view.autoresizingMask = [.flexibleWidth]
Ferry/Modes/Keyboard.swift:160:                        let paste = model.settings.pasteApps.contains(f.appBundleID)
Ferry/Modes/Keyboard.swift:162:                            if paste { model.settings.pasteApps.removeAll { $0 == f.appBundleID } } else { model.settings.pasteApps.append(f.appBundleID) }
Ferry/Modes/Keyboard.swift:165:                            model.settings.followFocusOffApps.append(f.appBundleID)
FerryHost/Focus/FocusWatcher.swift:49:        // Chromium and Electron build their accessibility tree only when asked.
Ferry/Modes/Apps.swift:4:/// Running apps, launch anything, pinned apps (PRD 6.7).
Ferry/Modes/Apps.swift:11:    @State private var pinned: [String] = UserDefaults.standard.stringArray(forKey: "pinnedApps") ?? []
Ferry/Modes/Apps.swift:50:                            Button(pinned.contains(app.bundleID) ? "Unpin" : "Pin") { togglePin(app.bundleID) }
Ferry/Modes/Apps.swift:55:                if !pinned.isEmpty {
Ferry/Modes/Apps.swift:58:                            ForEach(pinned, id: \.self) { id in
Ferry/Modes/Apps.swift:91:        .task(id: c?.state) { await poll() }
Ferry/Modes/Apps.swift:111:        if let i = pinned.firstIndex(of: id) { pinned.remove(at: i) } else { pinned.append(id) }
Ferry/Modes/Apps.swift:112:        UserDefaults.standard.set(pinned, forKey: "pinnedApps")
Ferry/Modes/Apps.swift:116:        Task { try? await Task.sleep(for: .milliseconds(500)); await refresh() }
Ferry/Modes/Apps.swift:121:        while !Task.isCancelled {
Ferry/Modes/Apps.swift:123:            try? await Task.sleep(for: .seconds(3))
Ferry/Modes/Apps.swift:176:        .task(id: bundleID) {
Ferry/Modes/Layouts/PlayEngine.swift:51:        var task: Task<Void, Never>?
Ferry/Modes/Layouts/PlayEngine.swift:88:            Task { [weak self] in
Ferry/Modes/Layouts/PlayEngine.swift:120:            rt.task?.cancel()
Ferry/Modes/Layouts/PlayEngine.swift:121:            rt.task = nil
Ferry/Modes/Layouts/PlayEngine.swift:322:        rt.task?.cancel()
Ferry/Modes/Layouts/PlayEngine.swift:323:        rt.task = Task { [weak self] in
Ferry/Modes/Layouts/PlayEngine.swift:325:                if step.delayMs > 0 { try? await Task.sleep(for: .milliseconds(step.delayMs)) }
Ferry/Modes/Layouts/PlayEngine.swift:326:                guard !Task.isCancelled, let self else { return }
Ferry/Modes/Layouts/PlayEngine.swift:463:    /// Runs on every display frame: pointer motion, scrolling, tilt.
Ferry/Modes/Layouts/PlayEngine.swift:496:            if let display = connection?.welcome?.displays.first(where: \.isMain) ?? connection?.welcome?.displays.first {
Ferry/Modes/Layouts/PlayEngine.swift:497:                connection?.send(.moveTo(display: display.id, x: Float(min(max(a.x, 0), 1)), y: Float(min(max(a.y, 0), 1))))
Ferry/Modes/Media.swift:77:                            RowLabel(icon: "sun.max", title: "Brightness", subtitle: "Built-in display", chevron: false)
Ferry/Modes/Media.swift:87:        .task(id: c?.state) { await poll() }
Ferry/Modes/Media.swift:116:        Task {
Ferry/Modes/Media.swift:117:            try? await Task.sleep(for: .milliseconds(400))
Ferry/Modes/Media.swift:123:        while !Task.isCancelled {
Ferry/Modes/Media.swift:125:            try? await Task.sleep(for: .seconds(3))
Ferry/Modes/More.swift:13:    @State private var pinned: [String] = UserDefaults.standard.stringArray(forKey: "pinnedShortcuts") ?? []
Ferry/Modes/More.swift:39:                            tile("display", "Screen off") { c?.perform(.power(.displayOff)) }
Ferry/Modes/More.swift:42:                                Task {
Ferry/Modes/More.swift:43:                                    if case .systemStatus(let s)? = try? await c?.run(.keepAwake(!(status?.keepingAwake ?? false))) { status = s }
Ferry/Modes/More.swift:53:                            ForEach(shortcuts.filter { pinned.contains($0.id) }) { s in shortcutRow(s) }
Ferry/Modes/More.swift:67:                                Task { await paste(providers) }
Ferry/Modes/More.swift:73:                                Task { await copyFromMac() }
Ferry/Modes/More.swift:122:            .navigationDestination(isPresented: $showAllShortcuts) { AllShortcuts(shortcuts: shortcuts, pinned: $pinned, run: run) }
Ferry/Modes/More.swift:130:            Task {
Ferry/Modes/More.swift:150:        } message: { Text("Open documents may ask to be saved on the Mac first.") }
Ferry/Modes/More.swift:151:        .task {
Ferry/Modes/More.swift:190:        Task {
Ferry/Modes/More.swift:232:    @Binding var pinned: [String]
Ferry/Modes/More.swift:244:                        if let i = pinned.firstIndex(of: s.id) { pinned.remove(at: i) } else { pinned.append(s.id) }
Ferry/Modes/More.swift:245:                        UserDefaults.standard.set(pinned, forKey: "pinnedShortcuts")
Ferry/Modes/More.swift:246:                    } label: { Icon(name: pinned.contains(s.id) ? "pin.fill" : "pin", size: 16).foregroundStyle(palette.head) }
Ferry/Modes/More.swift:247:                        .buttonStyle(.plain).accessibilityLabel(pinned.contains(s.id) ? "Unpin" : "Pin")
Ferry/Modes/More.swift:278:                    Picker("Open the keyboard on Mac text fields", selection: $model.settings.followFocus) {
Ferry/Modes/More.swift:280:                        Text("Ask").tag(InputSettings.FollowFocus.ask)
Ferry/Connection/ScreenSession.swift:20:    /// The display region the newest frame shows, for mapping touches (0...1 of the display).
Ferry/Connection/ScreenSession.swift:33:    var display: UInt32 { request?.display ?? 0 }
Ferry/Connection/ScreenSession.swift:35:    func start(connection: MacConnection, maxPixels: CGSize, quality: ScreenRequest.Quality = .automatic, display chosen: UInt32? = nil) {
Ferry/Connection/ScreenSession.swift:42:        let displayID = chosen.flatMap { id in welcome.displays.first { $0.id == id }?.id }
Ferry/Connection/ScreenSession.swift:43:            ?? (welcome.displays.first(where: \.isMain) ?? welcome.displays.first)?.id ?? 0
Ferry/Connection/ScreenSession.swift:44:        let req = ScreenRequest(display: displayID, region: nil, maxWidth: Int(maxPixels.width), maxHeight: Int(maxPixels.height), quality: quality)
Ferry/Connection/ScreenSession.swift:50:        Task {
Ferry/Connection/ScreenSession.swift:147:    /// Maps a point in the picture (0...1 of the visible video) to the display (0...1).
Ferry/Connection/ScreenSession.swift:148:    func displayPoint(fromPicture u: CGPoint) -> CGPoint {
Ferry/Connection/ScreenSession.swift:169:    private var lastKeyframeAsk = 0.0
Ferry/Connection/ScreenSession.swift:194:            askKeyframe()
Ferry/Connection/ScreenSession.swift:207:    private func askKeyframe() {
Ferry/Connection/ScreenSession.swift:209:        guard now - lastKeyframeAsk > 0.5 else { return }
Ferry/Connection/ScreenSession.swift:210:        lastKeyframeAsk = now
FerryHost/UI/Windows.swift:14:        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .closable, .fullSizeContentView],
FerryHost/UI/Windows.swift:73:        super.init(contentRect: NSRect(x: 0, y: 0, width: 460, height: 44), styleMask: [.borderless, .nonactivatingPanel],
Ferry/App/AppModel.swift:21:        case .screen: "display"
Ferry/App/AppModel.swift:40:    var followFocus: FollowFocus = .automatic
Ferry/App/AppModel.swift:42:    var followFocusOffApps: [String] = []
Ferry/App/AppModel.swift:44:    var pasteApps: [String] = []
Ferry/App/AppModel.swift:48:    enum FollowFocus: String, Codable, CaseIterable { case automatic, ask, off }
Ferry/App/AppModel.swift:64:        followFocus = try c.decodeIfPresent(FollowFocus.self, forKey: .followFocus) ?? d.followFocus
Ferry/App/AppModel.swift:65:        followFocusOffApps = try c.decodeIfPresent([String].self, forKey: .followFocusOffApps) ?? d.followFocusOffApps
Ferry/App/AppModel.swift:66:        pasteApps = try c.decodeIfPresent([String].self, forKey: .pasteApps) ?? d.pasteApps
Ferry/App/AppModel.swift:102:            if settings.pasteApps != oldValue.pasteApps { connection?.perform(.setPasteApps(settings.pasteApps)) }
Ferry/App/AppModel.swift:172:        if !settings.pasteApps.isEmpty { c.perform(.setPasteApps(settings.pasteApps)) }
Ferry/Modes/Pad.swift:202:    // Per-frame accumulation (sent on the display link).
Ferry/Modes/MainShell.swift:37:            // Ask mode: a small chip offers the keyboard when a Mac text field has focus (PRD KEY-4).
Ferry/Modes/MainShell.swift:113:        .task(id: text) {
Ferry/Modes/MainShell.swift:114:            try? await Task.sleep(for: .seconds(6))
Ferry/Connection/MacConnection.swift:236:        case .displays, .capabilities, .pairing: break
Ferry/Connection/MacConnection.swift:340:        Task {
FerryHost/UI/Tokens.swift:22:    static func serif(_ size: CGFloat) -> Font { .custom("thmanyahserifdisplay-Light", fixedSize: size) }
FerryHost/UI/Views.swift:198:        [(.lockAndDisplay, "Lock and display off"), (.shortcuts, "Shortcuts")],
FerryHost/UI/Views.swift:300:        (.lockAndDisplay, "Lock and display off"), (.sleep, "Sleep and keep awake"), (.screen, "Screen"),
Ferry/Modes/Layouts/LayoutStage.swift:40:        vc.mask = StageController.mask(for: orientation)
Ferry/Modes/Layouts/LayoutStage.swift:63:                scene.requestGeometryUpdate(.iOS(interfaceOrientations: back.mask)) { _ in }
Ferry/Modes/Layouts/LayoutStage.swift:70:    var mask: UIInterfaceOrientationMask {
Ferry/Modes/Layouts/LayoutStage.swift:92:    var mask: UIInterfaceOrientationMask = .allButUpsideDown
Ferry/Modes/Layouts/LayoutStage.swift:94:    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { mask }
Ferry/Modes/Layouts/LayoutStage.swift:99:    static func mask(for o: LayoutOrientation) -> UIInterfaceOrientationMask {
Ferry/Modes/Layouts/LayoutStage.swift:108:        mask = Self.mask(for: o)
Ferry/Modes/Layouts/LayoutStage.swift:111:        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
Ferry/Modes/Onboarding.swift:277:                Text("\(flow.invite.hostName) is asking you to confirm. It should show the same six digits.")
Ferry/Design/Tokens.swift:23:        fixed ? .custom("thmanyahserifdisplay-Light", fixedSize: size) : .custom("thmanyahserifdisplay-Light", size: size, relativeTo: .title)
Ferry/Modes/Layouts/LayoutLibrary.swift:184:            Task { @MainActor in
Ferry/Modes/Layouts/LayoutPlayView.swift:103:        .task(id: wakes) {
Ferry/Modes/Layouts/LayoutPlayView.swift:106:            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
Ferry/Modes/Layouts/LayoutPlayView.swift:107:            guard !Task.isCancelled else { return }
Ferry/Modes/Screen.swift:15:    @State private var display: UInt32?
Ferry/Modes/Screen.swift:30:                        if let displays = model.connection?.welcome?.displays, displays.count > 1 {
Ferry/Modes/Screen.swift:31:                            Picker("Display", selection: Binding(get: { display ?? session.display }, set: { display = $0 })) {
Ferry/Modes/Screen.swift:32:                                ForEach(displays) { Text($0.name).tag($0.id) }
Ferry/Modes/Screen.swift:68:        .onChange(of: display) { _, _ in session.stop(); begin() }
Ferry/Modes/Screen.swift:89:        session.start(connection: c, maxPixels: CGSize(width: max(px.width, px.height), height: min(px.width, px.height)), quality: quality, display: display)
Ferry/Modes/Screen.swift:133:/// Hosts the display layer and, in Touch mode, turns touches into absolute pointer input.
Ferry/Modes/Screen.swift:202:    private func displayPoint(_ p: CGPoint) -> CGPoint? {
Ferry/Modes/Screen.swift:207:        return s.displayPoint(fromPicture: u)
Ferry/Modes/Screen.swift:211:        guard let s = session, let d = displayPoint(p) else { return }
Ferry/Modes/Screen.swift:212:        connection?.send(.moveTo(display: s.display, x: Float(d.x), y: Float(d.y)))
Ferry/Modes/Layouts/LayoutPickers.swift:74:            Keycap(text: k.display, large: true)
Ferry/Modes/Layouts/LayoutPickers.swift:112:                    Keycap(text: step.key.display)
Ferry/Modes/Layouts/LayoutPickers.swift:147:        Text("Something Ferry does on the Mac. Restart and shut down stay in More, where they ask first.")
Ferry/Modes/Layouts/LayoutPickers.swift:173:        .task { await loadLists() }
Ferry/Modes/Layouts/LayoutPickers.swift:334:        .task {
Ferry/Modes/Layouts/LayoutInspector.swift:166:            InspectorField("Mode", note: t.mode == .relative ? "Raw deltas for games and 3D apps." : "The region maps onto the whole Mac display.") {
Ferry/Modes/Layouts/LayoutInspector.swift:420:            Keycap(text: k.display)
Ferry/Modes/Layouts/LayoutInspector.swift:432:                    Keycap(text: s.key.display)

codex
The prior M2–M4 items now have corresponding code changes in place; I’m checking their edge behavior rather than treating presence as proof. For M5, the critical paths are `PlayEngine`’s touch ownership/release logic and `LayoutLibrary`’s import decoder/limits.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Layout/Control.swift | sed -n '1,520p'; nl -ba FerryKit/Sources/FerryKit/Layout/StickMapping.swift | sed -n '1,220p'; nl -ba FerryKit/Sources/FerryKit/Layout/Layout.swift | sed -n '1,300p'" in /Users/hatim/Desktop/ferry
 succeeded in 1ms:
     1	import Foundation
     2	
     3	/// A rectangle in normalised canvas units: 0...1 on both axes, origin top left.
     4	public struct NormalizedFrame: Codable, Sendable, Equatable, Hashable {
     5	    /// The smallest side a control may have, as a fraction of the canvas.
     6	    public static let minSide = 0.04
     7	
     8	    public var x: Double
     9	    public var y: Double
    10	    public var width: Double
    11	    public var height: Double
    12	
    13	    public init(x: Double, y: Double, width: Double, height: Double) {
    14	        self.x = x; self.y = y; self.width = width; self.height = height
    15	    }
    16	
    17	    public var midX: Double { x + width / 2 }
    18	    public var midY: Double { y + height / 2 }
    19	    public var maxX: Double { x + width }
    20	    public var maxY: Double { y + height }
    21	
    22	    /// Inside the canvas: each side between `minSide` and 1, then moved (never shrunk) to fit.
    23	    /// Non-finite values fall back to a small centred frame.
    24	    public func clamped() -> NormalizedFrame {
    25	        let w = width.clamped(to: Self.minSide...1, default: 0.2)
    26	        let h = height.clamped(to: Self.minSide...1, default: 0.2)
    27	        let nx = x.clamped(to: 0...(1 - w), default: (1 - w) / 2)
    28	        let ny = y.clamped(to: 0...(1 - h), default: (1 - h) / 2)
    29	        return NormalizedFrame(x: nx, y: ny, width: w, height: h)
    30	    }
    31	
    32	    /// Snapped to a grid whose step is `gridX` by `gridY` canvas units (the editor's 22-point weave grid,
    33	    /// converted for the canvas size). Sides are at least one step, and the result is clamped.
    34	    public func snapped(gridX: Double, gridY: Double) -> NormalizedFrame {
    35	        guard gridX > 0, gridY > 0, gridX.isFinite, gridY.isFinite else { return clamped() }
    36	        func snap(_ v: Double, _ step: Double) -> Double { (v / step).rounded() * step }
    37	        let w = max(snap(width, gridX), gridX), h = max(snap(height, gridY), gridY)
    38	        var f = NormalizedFrame(x: max(0, snap(x, gridX)), y: max(0, snap(y, gridY)), width: min(w, 1), height: min(h, 1))
    39	        // Hanging past the far edge: the last grid line that still fits.
    40	        if f.maxX > 1 + 1e-9 { f.x = max(0, ((1 - f.width) / gridX + 1e-9).rounded(.down) * gridX) }
    41	        if f.maxY > 1 + 1e-9 { f.y = max(0, ((1 - f.height) / gridY + 1e-9).rounded(.down) * gridY) }
    42	        return f.clamped()
    43	    }
    44	
    45	    public func offsetBy(dx: Double, dy: Double) -> NormalizedFrame {
    46	        NormalizedFrame(x: x + dx, y: y + dy, width: width, height: height)
    47	    }
    48	
    49	    public func intersects(_ o: NormalizedFrame) -> Bool {
    50	        x < o.maxX && o.x < maxX && y < o.maxY && o.y < maxY
    51	    }
    52	}
    53	
    54	/// One control on a layout.
    55	public struct Control: Sendable, Equatable, Identifiable {
    56	    public static let maxLabelLength = 40
    57	
    58	    public var id: UUID
    59	    public var kind: ControlKind
    60	    public var frame: NormalizedFrame
    61	    public var label: String
    62	    /// An SF Symbol name shown with the label, optional.
    63	    public var icon: String?
    64	
    65	    public init(id: UUID = UUID(), kind: ControlKind, frame: NormalizedFrame, label: String, icon: String? = nil) {
    66	        self.id = id
    67	        self.kind = kind
    68	        self.frame = frame
    69	        self.label = label
    70	        self.icon = icon
    71	    }
    72	
    73	    public func clamped() -> Control {
    74	        var c = self
    75	        c.frame = frame.clamped()
    76	        c.label = String(label.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Control.maxLabelLength))
    77	        if c.label.isEmpty { c.label = kind.type.name }
    78	        if let i = icon?.trimmingCharacters(in: .whitespaces), !i.isEmpty, i.count <= 64 { c.icon = i } else { c.icon = nil }
    79	        c.kind = kind.clamped()
    80	        return c
    81	    }
    82	
    83	    /// What the control sends, in a few words: "→", "⌥⌘P", "W A S D", "Pointer".
    84	    public var summary: String { kind.summary }
    85	}
    86	
    87	extension Control: Codable {
    88	    enum CodingKeys: String, CodingKey { case id, type, frame, label, icon, config }
    89	
    90	    public init(from decoder: Decoder) throws {
    91	        let c = try decoder.container(keyedBy: CodingKeys.self)
    92	        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
    93	        frame = try c.decode(NormalizedFrame.self, forKey: .frame)
    94	        label = (try? c.decode(String.self, forKey: .label)) ?? ""
    95	        icon = try? c.decode(String.self, forKey: .icon)
    96	        let type = try c.decode(ControlType.self, forKey: .type)
    97	        switch type {
    98	        case .button: kind = .button(try c.decode(ButtonConfig.self, forKey: .config))
    99	        case .joystick: kind = .joystick(try c.decode(StickConfig.self, forKey: .config))
   100	        case .tiltStick: kind = .tiltStick(try c.decode(StickConfig.self, forKey: .config))
   101	        case .touchRegion: kind = .touchRegion(try c.decode(TouchRegionConfig.self, forKey: .config))
   102	        case .clickRegion: kind = .clickRegion(try c.decode(ClickRegionConfig.self, forKey: .config))
   103	        case .scrollRegion: kind = .scrollRegion(try c.decode(ScrollRegionConfig.self, forKey: .config))
   104	        case .slider: kind = .slider(try c.decode(SliderConfig.self, forKey: .config))
   105	        }
   106	        self = clamped()
   107	    }
   108	
   109	    public func encode(to encoder: Encoder) throws {
   110	        var c = encoder.container(keyedBy: CodingKeys.self)
   111	        try c.encode(id, forKey: .id)
   112	        try c.encode(kind.type, forKey: .type)
   113	        try c.encode(frame, forKey: .frame)
   114	        try c.encode(label, forKey: .label)
   115	        try c.encodeIfPresent(icon, forKey: .icon)
   116	        switch kind {
   117	        case .button(let v): try c.encode(v, forKey: .config)
   118	        case .joystick(let v), .tiltStick(let v): try c.encode(v, forKey: .config)
   119	        case .touchRegion(let v): try c.encode(v, forKey: .config)
   120	        case .clickRegion(let v): try c.encode(v, forKey: .config)
   121	        case .scrollRegion(let v): try c.encode(v, forKey: .config)
   122	        case .slider(let v): try c.encode(v, forKey: .config)
   123	        }
   124	    }
   125	}
   126	
   127	/// The kinds of control, for the editor's Add sheet and the file's `type` field.
   128	public enum ControlType: String, Codable, Sendable, CaseIterable {
   129	    case button, joystick, tiltStick, touchRegion, clickRegion, scrollRegion, slider
   130	
   131	    public var name: String {
   132	        switch self {
   133	        case .button: "Button"
   134	        case .joystick: "Joystick"
   135	        case .tiltStick: "Tilt stick"
   136	        case .touchRegion: "Touch region"
   137	        case .clickRegion: "Click region"
   138	        case .scrollRegion: "Scroll region"
   139	        case .slider: "Slider"
   140	        }
   141	    }
   142	
   143	    public var blurb: String {
   144	        switch self {
   145	        case .button: "Sends a key, a combination, a sequence or a Ferry action."
   146	        case .joystick: "Drives four keys or the pointer with your thumb."
   147	        case .tiltStick: "Drives four keys or the pointer as you tilt the phone."
   148	        case .touchRegion: "Moves the pointer, relative for games or absolute across the display."
   149	        case .clickRegion: "Left, right or both, with double, triple and long press."
   150	        case .scrollRegion: "Scrolls up and down, or sideways."
   151	        case .slider: "Sets the volume, steps the brightness or scrolls."
   152	        }
   153	    }
   154	
   155	    public var symbol: String {
   156	        switch self {
   157	        case .button: "circle.circle"
   158	        case .joystick: "l.joystick"
   159	        case .tiltStick: "gyroscope"
   160	        case .touchRegion: "hand.point.up.left"
   161	        case .clickRegion: "cursorarrow.click"
   162	        case .scrollRegion: "arrow.up.and.down"
   163	        case .slider: "slider.horizontal.3"
   164	        }
   165	    }
   166	
   167	    /// A fresh control of this type with sensible settings.
   168	    public var defaultKind: ControlKind {
   169	        switch self {
   170	        case .button: .button(ButtonConfig(action: .key(KeyPress(KeyCode.space))))
   171	        case .joystick: .joystick(StickConfig())
   172	        case .tiltStick: .tiltStick(StickConfig(keys: .arrows))
   173	        case .touchRegion: .touchRegion(TouchRegionConfig())
   174	        case .clickRegion: .clickRegion(ClickRegionConfig())
   175	        case .scrollRegion: .scrollRegion(ScrollRegionConfig())
   176	        case .slider: .slider(SliderConfig())
   177	        }
   178	    }
   179	
   180	    /// Default size in points, before the editor converts it for the canvas.
   181	    public var defaultSize: (width: Double, height: Double) {
   182	        switch self {
   183	        case .button: (88, 88)
   184	        case .joystick, .tiltStick: (176, 176)
   185	        case .touchRegion: (220, 176)
   186	        case .clickRegion: (132, 88)
   187	        case .scrollRegion: (66, 220)
   188	        case .slider: (66, 220)
   189	        }
   190	    }
   191	
   192	    /// The label a new control starts with.
   193	    public var defaultLabel: String {
   194	        switch self {
   195	        case .button: "Space"
   196	        case .joystick: "Move"
   197	        case .tiltStick: "Tilt"
   198	        case .touchRegion: "Look"
   199	        case .clickRegion: "Click"
   200	        case .scrollRegion: "Scroll"
   201	        case .slider: "Volume"
   202	        }
   203	    }
   204	}
   205	
   206	public enum ControlKind: Sendable, Equatable {
   207	    case button(ButtonConfig)
   208	    case joystick(StickConfig)
   209	    case tiltStick(StickConfig)
   210	    case touchRegion(TouchRegionConfig)
   211	    case clickRegion(ClickRegionConfig)
   212	    case scrollRegion(ScrollRegionConfig)
   213	    case slider(SliderConfig)
   214	
   215	    public var type: ControlType {
   216	        switch self {
   217	        case .button: .button
   218	        case .joystick: .joystick
   219	        case .tiltStick: .tiltStick
   220	        case .touchRegion: .touchRegion
   221	        case .clickRegion: .clickRegion
   222	        case .scrollRegion: .scrollRegion
   223	        case .slider: .slider
   224	        }
   225	    }
   226	
   227	    public func clamped() -> ControlKind {
   228	        switch self {
   229	        case .button(let b): .button(b.clamped())
   230	        case .joystick(let s): .joystick(s.clamped())
   231	        case .tiltStick(let s): .tiltStick(s.clamped())
   232	        case .touchRegion(let t): .touchRegion(t.clamped())
   233	        case .clickRegion: self
   234	        case .scrollRegion(let s): .scrollRegion(s.clamped())
   235	        case .slider: self
   236	        }
   237	    }
   238	
   239	    /// Every key code this control can press.
   240	    public var keyCodes: [UInt16] {
   241	        switch self {
   242	        case .button(let b): b.action.keyCodes
   243	        case .joystick(let s), .tiltStick(let s): s.drives == .keys ? s.keys.all : []
   244	        default: []
   245	        }
   246	    }
   247	
   248	    public var summary: String {
   249	        switch self {
   250	        case .button(let b): b.action.summary
   251	        case .joystick(let s), .tiltStick(let s):
   252	            s.drives == .pointer ? "Pointer" : s.keys.all.map { KeyCode.label(for: $0) }.joined(separator: " ")
   253	        case .touchRegion(let t): t.mode == .relative ? "Relative pointer" : "Absolute pointer"
   254	        case .clickRegion(let c): c.summary
   255	        case .scrollRegion(let s): s.axis == .vertical ? "Scrolls up and down" : "Scrolls sideways"
   256	        case .slider(let s): s.binding.name
   257	        }
   258	    }
   259	}
   260	
   261	// MARK: - Configurations
   262	
   263	public struct ButtonConfig: Codable, Sendable, Equatable {
   264	    public var action: ControlAction
   265	    /// On: a key goes down on touch and up on release, like a real key, and the Mac repeats it while held.
   266	    /// Off: one press per touch, sent the moment the finger lands. Modifier keys are always held while touched.
   267	    public var repeatWhileHeld: Bool
   268	
   269	    public init(action: ControlAction, repeatWhileHeld: Bool = true) {
   270	        self.action = action
   271	        self.repeatWhileHeld = repeatWhileHeld
   272	    }
   273	
   274	    func clamped() -> ButtonConfig { ButtonConfig(action: action.clamped(), repeatWhileHeld: repeatWhileHeld) }
   275	}
   276	
   277	/// What a stick drives.
   278	public enum StickDrive: String, Codable, Sendable, CaseIterable {
   279	    case keys, pointer
   280	    public var name: String { self == .keys ? "Keys" : "Pointer" }
   281	}
   282	
   283	public enum StickDirections: String, Codable, Sendable, CaseIterable {
   284	    /// One key at a time: the nearest of up, left, down, right.
   285	    case four
   286	    /// Diagonals press two keys at once.
   287	    case eight
   288	    public var name: String { self == .four ? "4-way" : "8-way" }
   289	}
   290	
   291	public struct StickKeys: Codable, Sendable, Equatable {
   292	    public var up: UInt16
   293	    public var left: UInt16
   294	    public var down: UInt16
   295	    public var right: UInt16
   296	
   297	    public init(up: UInt16, left: UInt16, down: UInt16, right: UInt16) {
   298	        self.up = up; self.left = left; self.down = down; self.right = right
   299	    }
   300	
   301	    public static let wasd = StickKeys(up: KeyCode.w, left: KeyCode.a, down: KeyCode.s, right: KeyCode.d)
   302	    public static let arrows = StickKeys(up: KeyCode.up, left: KeyCode.left, down: KeyCode.down, right: KeyCode.right)
   303	
   304	    /// Up, left, down, right.
   305	    public var all: [UInt16] { [up, left, down, right] }
   306	
   307	    public func code(_ d: StickDirection) -> UInt16 {
   308	        switch d {
   309	        case .up: up
   310	        case .left: left
   311	        case .down: down
   312	        case .right: right
   313	        }
   314	    }
   315	}
   316	
   317	/// A joystick or a tilt stick (LAY-5, LAY-6, LAY-16).
   318	public struct StickConfig: Codable, Sendable, Equatable {
   319	    public static let deadZoneRange: ClosedRange<Double> = 0...0.8
   320	    public static let speedRange: ClosedRange<Double> = 0.1...5
   321	    public static let sensitivityRange: ClosedRange<Double> = 0...1
   322	
   323	    public var drives: StickDrive
   324	    /// Kept while driving the pointer, so switching back restores them.
   325	    public var keys: StickKeys
   326	    /// Fraction of the stick's travel that does nothing.
   327	    public var deadZone: Double
   328	    public var directions: StickDirections
   329	    /// Pointer speed multiplier when driving the pointer.
   330	    public var pointerSpeed: Double
   331	    /// Tilt sticks only: 0 needs a 45 degree tilt for full travel, 1 needs 10 degrees.
   332	    public var sensitivity: Double
   333	
   334	    public init(drives: StickDrive = .keys, keys: StickKeys = .wasd, deadZone: Double = 0.2, directions: StickDirections = .eight,
   335	                pointerSpeed: Double = 1, sensitivity: Double = 0.5) {
   336	        self.drives = drives
   337	        self.keys = keys
   338	        self.deadZone = deadZone
   339	        self.directions = directions
   340	        self.pointerSpeed = pointerSpeed
   341	        self.sensitivity = sensitivity
   342	    }
   343	
   344	    /// Degrees of tilt for full travel.
   345	    public var fullTiltDegrees: Double { 45 - 35 * sensitivity }
   346	
   347	    func clamped() -> StickConfig {
   348	        StickConfig(drives: drives, keys: keys, deadZone: deadZone.clamped(to: Self.deadZoneRange, default: 0.2),
   349	                    directions: directions, pointerSpeed: pointerSpeed.clamped(to: Self.speedRange, default: 1),
   350	                    sensitivity: sensitivity.clamped(to: Self.sensitivityRange, default: 0.5))
   351	    }
   352	
   353	    public init(from decoder: Decoder) throws {
   354	        let c = try decoder.container(keyedBy: CodingKeys.self)
   355	        self.init(drives: try c.decode(StickDrive.self, forKey: .drives),
   356	                  keys: try c.decodeIfPresent(StickKeys.self, forKey: .keys) ?? .wasd,
   357	                  deadZone: try c.decodeIfPresent(Double.self, forKey: .deadZone) ?? 0.2,
   358	                  directions: try c.decodeIfPresent(StickDirections.self, forKey: .directions) ?? .eight,
   359	                  pointerSpeed: try c.decodeIfPresent(Double.self, forKey: .pointerSpeed) ?? 1,
   360	                  sensitivity: try c.decodeIfPresent(Double.self, forKey: .sensitivity) ?? 0.5)
   361	        self = clamped()
   362	    }
   363	}
   364	
   365	public enum PointerMode: String, Codable, Sendable, CaseIterable {
   366	    /// Deltas without a cursor limit, sent raw for games and 3D apps (PAD-9).
   367	    case relative
   368	    /// The region maps onto the whole Mac display.
   369	    case absolute
   370	    public var name: String { self == .relative ? "Relative" : "Absolute" }
   371	}
   372	
   373	/// LAY-1.
   374	public struct TouchRegionConfig: Codable, Sendable, Equatable {
   375	    public static let speedRange: ClosedRange<Double> = 0.1...6
   376	
   377	    public var mode: PointerMode
   378	    /// Relative mode: points on the Mac per point on the phone.
   379	    public var speed: Double
   380	    /// A quick tap clicks. Off for camera regions in games, where a click would fire.
   381	    public var tapClicks: Bool
   382	
   383	    public init(mode: PointerMode = .relative, speed: Double = 1.5, tapClicks: Bool = false) {
   384	        self.mode = mode
   385	        self.speed = speed
   386	        self.tapClicks = tapClicks
   387	    }
   388	
   389	    func clamped() -> TouchRegionConfig {
   390	        TouchRegionConfig(mode: mode, speed: speed.clamped(to: Self.speedRange, default: 1.5), tapClicks: tapClicks)
   391	    }
   392	}
   393	
   394	public enum ClickButton: String, Codable, Sendable, CaseIterable {
   395	    case left, right
   396	    /// Tap for the left button's press, hold half a second for a right click.
   397	    case combined
   398	    public var name: String {
   399	        switch self {
   400	        case .left: "Left"
   401	        case .right: "Right"
   402	        case .combined: "Combined"
   403	        }
   404	    }
   405	}
   406	
   407	public enum ClickPress: String, Codable, Sendable, CaseIterable {
   408	    /// Button down on touch and up on release, so a held region drags or keeps firing.
   409	    case single
   410	    case double
   411	    case triple
   412	    /// Clicks only after the finger has stayed half a second.
   413	    case long
   414	    public var name: String {
   415	        switch self {
   416	        case .single: "Single"
   417	        case .double: "Double"
   418	        case .triple: "Triple"
   419	        case .long: "Long press"
   420	        }
   421	    }
   422	    public var count: Int {
   423	        switch self {
   424	        case .single, .long: 1
   425	        case .double: 2
   426	        case .triple: 3
   427	        }
   428	    }
   429	}
   430	
   431	/// LAY-2.
   432	public struct ClickRegionConfig: Codable, Sendable, Equatable {
   433	    public static let longPressSeconds = 0.5
   434	
   435	    public var button: ClickButton
   436	    public var press: ClickPress
   437	
   438	    public init(button: ClickButton = .left, press: ClickPress = .single) {
   439	        self.button = button
   440	        self.press = press
   441	    }
   442	
   443	    public var summary: String {
   444	        switch button {
   445	        case .combined: "Tap left, hold right"
   446	        case .left, .right: press == .single ? "\(button.name) click" : "\(button.name), \(press.name.lowercased())"
   447	        }
   448	    }
   449	}
   450	
   451	public enum ScrollAxis: String, Codable, Sendable, CaseIterable {
   452	    case vertical, horizontal
   453	    public var name: String { self == .vertical ? "Up and down" : "Sideways" }
   454	}
   455	
   456	/// LAY-3.
   457	public struct ScrollRegionConfig: Codable, Sendable, Equatable {
   458	    public static let speedRange: ClosedRange<Double> = 0.2...5
   459	
   460	    public var axis: ScrollAxis
   461	    public var speed: Double
   462	
   463	    public init(axis: ScrollAxis = .vertical, speed: Double = 1.4) {
   464	        self.axis = axis
   465	        self.speed = speed
   466	    }
   467	
   468	    func clamped() -> ScrollRegionConfig { ScrollRegionConfig(axis: axis, speed: speed.clamped(to: Self.speedRange, default: 1.4)) }
   469	}
   470	
   471	public enum SliderBinding: String, Codable, Sendable, CaseIterable {
   472	    /// Sets the Mac's output volume to the slider's position.
   473	    case volume
   474	    /// Steps the display brightness up or down as the thumb moves; springs back on release.
   475	    case brightness
   476	    /// Scrolls while pushed away from the centre, faster the further it goes; springs back on release.
   477	    case scroll
   478	
   479	    public var name: String {
   480	        switch self {
   481	        case .volume: "Volume"
   482	        case .brightness: "Brightness"
   483	        case .scroll: "Scroll"
   484	        }
   485	    }
   486	}
   487	
   488	/// LAY-17. The slider runs along the frame's longer side.
   489	public struct SliderConfig: Codable, Sendable, Equatable {
   490	    public var binding: SliderBinding
   491	    public init(binding: SliderBinding = .volume) { self.binding = binding }
   492	}
     1	import Foundation
     2	
     3	public enum StickDirection: String, Sendable, CaseIterable, Hashable, Identifiable {
     4	    case up, left, down, right
     5	    public var id: String { rawValue }
     6	}
     7	
     8	/// A stick's deflection: x to the right, y up, each -1...1, magnitude at most 1.
     9	public struct StickVector: Sendable, Equatable {
    10	    public var x: Double
    11	    public var y: Double
    12	
    13	    public init(x: Double, y: Double) {
    14	        self.x = x.isFinite ? x : 0
    15	        self.y = y.isFinite ? y : 0
    16	    }
    17	
    18	    public static let zero = StickVector(x: 0, y: 0)
    19	
    20	    public var magnitude: Double { (x * x + y * y).squareRoot() }
    21	
    22	    /// Clamped to the unit circle.
    23	    public var limited: StickVector {
    24	        let m = magnitude
    25	        return m > 1 ? StickVector(x: x / m, y: y / m) : self
    26	    }
    27	}
    28	
    29	/// Turns a stick's deflection into keys or pointer motion (LAY-5, LAY-6, LAY-16). Pure, so it is tested here.
    30	public enum StickMapper {
    31	    /// Degrees a direction keeps its hold past its sector's edge, so a thumb resting on a boundary does not
    32	    /// flicker between keys.
    33	    public static let hysteresisDegrees = 6.0
    34	
    35	    /// 0 inside the dead zone, rising to 1 at full travel.
    36	    public static func strength(_ v: StickVector, deadZone: Double) -> Double {
    37	        let m = min(v.magnitude, 1)
    38	        let dz = min(max(deadZone, 0), 0.95)
    39	        guard m > dz else { return 0 }
    40	        return (m - dz) / (1 - dz)
    41	    }
    42	
    43	    /// The directions held for this deflection. With 8-way, diagonals hold two. `previous` is what was held a
    44	    /// moment ago, for hysteresis.
    45	    public static func directions(_ v: StickVector, deadZone: Double, mode: StickDirections,
    46	                                  previous: Set<StickDirection> = []) -> Set<StickDirection> {
    47	        guard strength(v, deadZone: deadZone) > 0 else { return [] }
    48	        var angle = atan2(v.y, v.x) * 180 / .pi
    49	        if angle < 0 { angle += 360 }
    50	        let sectors = mode == .eight ? 8 : 4
    51	        let width = 360.0 / Double(sectors)
    52	        let table = mode == .eight ? eightWay : fourWay
    53	        if let prev = table.firstIndex(of: previous), !previous.isEmpty {
    54	            let centre = Double(prev) * width
    55	            if angularDistance(angle, centre) <= width / 2 + hysteresisDegrees { return previous }
    56	        }
    57	        let index = Int(((angle + width / 2) / width).rounded(.down)) % sectors
    58	        return table[index]
    59	    }
    60	
    61	    /// Key codes held for this deflection.
    62	    public static func keys(_ v: StickVector, config: StickConfig, previous: Set<StickDirection> = []) -> (Set<StickDirection>, Set<UInt16>) {
    63	        let dirs = directions(v, deadZone: config.deadZone, mode: config.directions, previous: previous)
    64	        return (dirs, Set(dirs.map { config.keys.code($0) }))
    65	    }
    66	
    67	    /// Pointer velocity in Mac points per second, y down as on screen. The curve is squared past the dead
    68	    /// zone, so small deflections are precise and full travel is fast.
    69	    public static func pointerVelocity(_ v: StickVector, deadZone: Double, speed: Double) -> (dx: Double, dy: Double) {
    70	        let s = strength(v, deadZone: deadZone)
    71	        guard s > 0 else { return (0, 0) }
    72	        let m = v.limited.magnitude
    73	        let ux = v.x / m, uy = v.y / m
    74	        let pps = 1400 * speed * s * s
    75	        return (ux * pps, -uy * pps)
    76	    }
    77	
    78	    // Sector tables: index 0 is to the right, counting anticlockwise.
    79	    static let eightWay: [Set<StickDirection>] = [[.right], [.up, .right], [.up], [.up, .left], [.left], [.down, .left], [.down], [.down, .right]]
    80	    static let fourWay: [Set<StickDirection>] = [[.right], [.up], [.left], [.down]]
    81	
    82	    static func angularDistance(_ a: Double, _ b: Double) -> Double {
    83	        let d = abs(a - b).truncatingRemainder(dividingBy: 360)
    84	        return d > 180 ? 360 - d : d
    85	    }
    86	}
    87	
    88	/// Gravity in screen axes: x to the right of the screen as the person sees it, y to its top, z out of the glass.
    89	public struct ScreenGravity: Sendable, Equatable {
    90	    public var x: Double
    91	    public var y: Double
    92	    public var z: Double
    93	    public init(x: Double, y: Double, z: Double) { self.x = x; self.y = y; self.z = z }
    94	}
    95	
    96	/// Tilt to deflection for the tilt stick (LAY-6), measured against the attitude when play started or the
    97	/// stick was last recentred. Works with the phone held flat or upright like a steering wheel.
    98	public enum TiltMapper {
    99	    /// Tilt right (right edge down, or the wheel turned clockwise) gives +x; the top edge tipped away gives +y.
   100	    public static func vector(_ g: ScreenGravity, reference r: ScreenGravity, fullTiltDegrees: Double) -> StickVector {
   101	        let full = max(fullTiltDegrees, 1) * .pi / 180
   102	        func roll(_ v: ScreenGravity) -> Double { asin(min(max(v.x, -1), 1)) }
   103	        func pitch(_ v: ScreenGravity) -> Double { atan2(v.y, -v.z) }
   104	        var dp = pitch(g) - pitch(r)
   105	        if dp > .pi { dp -= 2 * .pi }
   106	        if dp < -.pi { dp += 2 * .pi }
   107	        let dr = roll(g) - roll(r)
   108	        return StickVector(x: dr / full, y: dp / full).limited
   109	    }
   110	}
   111	
   112	extension KeyCode {
   113	    /// A key code this build knows by name.
   114	    public static func isKnown(_ code: UInt16) -> Bool { labels[code] != nil }
   115	
   116	    /// Keys in groups for the layout editor's key picker.
   117	    public static let pickerGroups: [(name: String, codes: [UInt16])] = [
   118	        ("Letters", [a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v, w, x, y, z]),
   119	        ("Numbers", [one, two, three, four, five, six, seven, eight, nine, zero]),
   120	        ("Keys", [space, returnKey, tab, escape, delete, forwardDelete, capsLock]),
   121	        ("Arrows and pages", [up, down, left, right, home, end, pageUp, pageDown]),
   122	        ("Modifiers", [shift, control, option, command, rightShift, rightControl, rightOption, rightCommand, function]),
   123	        ("Function keys", functionKeys),
   124	        ("Symbols", [minus, equal, leftBracket, rightBracket, backslash, semicolon, quote, comma, period, slash, grave]),
   125	    ]
   126	
   127	    /// A label that tells the right-hand modifiers from the left, for the key picker.
   128	    public static func pickerLabel(for code: UInt16) -> String {
   129	        switch code {
   130	        case rightShift, rightControl, rightOption, rightCommand: "right " + label(for: code)
   131	        default: label(for: code)
   132	        }
   133	    }
   134	
   135	    /// A spoken name for VoiceOver, where the short label is a symbol.
   136	    public static func spokenName(for code: UInt16) -> String {
   137	        switch code {
   138	        case left: "Left arrow"
   139	        case right: "Right arrow"
   140	        case up: "Up arrow"
   141	        case down: "Down arrow"
   142	        case command: "Command"
   143	        case shift: "Shift"
   144	        case option: "Option"
   145	        case control: "Control"
   146	        case rightCommand: "Right Command"
   147	        case rightShift: "Right Shift"
   148	        case rightOption: "Right Option"
   149	        case rightControl: "Right Control"
   150	        case forwardDelete: "Forward delete"
   151	        case escape: "Escape"
   152	        case returnKey: "Return"
   153	        case pageUp: "Page up"
   154	        case pageDown: "Page down"
   155	        default: label(for: code)
   156	        }
   157	    }
   158	}
     1	import Foundation
     2	
     3	/// A controller layout (PRD 6.11): controls placed on a canvas in normalised units, saved as a `.ferrylayout` file.
     4	///
     5	/// Frames are fractions of the play canvas (0...1 on both axes), so one layout fits every iPhone and iPad (LAY-10).
     6	/// Keys are Mac virtual key codes, which name physical key positions, so a layout works under any Mac input
     7	/// source (LAY-11).
     8	public struct Layout: Sendable, Equatable, Identifiable {
     9	    /// The file format version this build writes. Files with a higher version are refused with a clear message.
    10	    public static let currentVersion = 1
    11	    public static let fileExtension = "ferrylayout"
    12	    /// Marks a JSON file as a Ferry layout, so stray JSON is refused before anything else is read.
    13	    public static let formatMarker = "ferry.layout"
    14	    public static let maxControls = 64
    15	    public static let maxFileBytes = 512 * 1024
    16	    public static let maxNameLength = 60
    17	    public static let maxLinkedApps = 16
    18	
    19	    public var version: Int
    20	    public var id: UUID
    21	    public var name: String
    22	    public var background: LayoutBackground
    23	    public var orientation: LayoutOrientation
    24	    public var controls: [Control]
    25	    /// Mac app bundle IDs; the layout opens by itself when one of them comes to the front (LAY-18).
    26	    public var linkedApps: [String]
    27	    /// A locked layout cannot be edited until it is unlocked (LAY-15).
    28	    public var locked: Bool
    29	    public var exitButton: ExitButtonSettings
    30	    /// Shows a running timer in the play view (the Presentation starter uses it).
    31	    public var showsTimer: Bool
    32	
    33	    public init(id: UUID = UUID(), name: String, background: LayoutBackground = .paper, orientation: LayoutOrientation = .portrait,
    34	                controls: [Control] = [], linkedApps: [String] = [], locked: Bool = false,
    35	                exitButton: ExitButtonSettings = ExitButtonSettings(), showsTimer: Bool = false) {
    36	        self.version = Layout.currentVersion
    37	        self.id = id
    38	        self.name = name
    39	        self.background = background
    40	        self.orientation = orientation
    41	        self.controls = controls
    42	        self.linkedApps = linkedApps
    43	        self.locked = locked
    44	        self.exitButton = exitButton
    45	        self.showsTimer = showsTimer
    46	    }
    47	
    48	    /// Every frame and setting brought into range, the name trimmed, linked apps deduplicated.
    49	    public func clamped() -> Layout {
    50	        var l = self
    51	        l.name = Layout.cleanName(name)
    52	        l.controls = Array(controls.prefix(Layout.maxControls)).map { $0.clamped() }
    53	        var seen = Set<String>()
    54	        l.linkedApps = linkedApps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    55	            .filter { !$0.isEmpty && seen.insert($0).inserted }
    56	        l.linkedApps = Array(l.linkedApps.prefix(Layout.maxLinkedApps))
    57	        l.exitButton = exitButton.clamped()
    58	        return l
    59	    }
    60	
    61	    static func cleanName(_ s: String) -> String {
    62	        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    63	        return t.isEmpty ? "Layout" : String(t.prefix(Layout.maxNameLength))
    64	    }
    65	
    66	    /// A copy with a fresh ID and fresh control IDs, unlocked, named as a copy.
    67	    public func duplicated(name newName: String? = nil) -> Layout {
    68	        var l = self
    69	        l.id = UUID()
    70	        l.name = Layout.cleanName(newName ?? "\(name) copy")
    71	        l.locked = false
    72	        l.controls = controls.map { var c = $0; c.id = UUID(); return c }
    73	        return l
    74	    }
    75	
    76	    public func control(_ id: UUID) -> Control? { controls.first { $0.id == id } }
    77	
    78	    /// Problems that would make the layout misbehave. Empty for a sound layout.
    79	    public func validationIssues() -> [String] {
    80	        var issues: [String] = []
    81	        if version != Layout.currentVersion { issues.append("version \(version)") }
    82	        if name.trimmingCharacters(in: .whitespaces).isEmpty { issues.append("no name") }
    83	        if controls.count > Layout.maxControls { issues.append("too many controls") }
    84	        if Set(controls.map(\.id)).count != controls.count { issues.append("duplicate control IDs") }
    85	        for c in controls {
    86	            if c.frame != c.frame.clamped() { issues.append("\(c.label): frame out of range") }
    87	            if c.label.trimmingCharacters(in: .whitespaces).isEmpty { issues.append("a \(c.kind.type.name) has no label") }
    88	            for code in c.kind.keyCodes where !KeyCode.isKnown(code) { issues.append("\(c.label): unknown key \(code)") }
    89	            if case .button(let b) = c.kind, !b.action.isComplete { issues.append("\(c.label): sends nothing") }
    90	        }
    91	        return issues
    92	    }
    93	}
    94	
    95	public enum LayoutBackground: String, Codable, Sendable, CaseIterable {
    96	    case paper, night, tint1, tint2, ink
    97	
    98	    public var name: String {
    99	        switch self {
   100	        case .paper: "Paper"
   101	        case .night: "Night"
   102	        case .tint1: "Tint 1"
   103	        case .tint2: "Tint 2"
   104	        case .ink: "Ink"
   105	        }
   106	    }
   107	
   108	    /// Dark grounds draw controls in paper; light grounds draw them in ink.
   109	    public var isDark: Bool { self == .night || self == .ink }
   110	}
   111	
   112	public enum LayoutOrientation: String, Codable, Sendable, CaseIterable {
   113	    case portrait, landscape, any
   114	
   115	    public var name: String {
   116	        switch self {
   117	        case .portrait: "Portrait"
   118	        case .landscape: "Landscape"
   119	        case .any: "Either"
   120	        }
   121	    }
   122	}
   123	
   124	/// The floating exit button (LAY-9).
   125	public struct ExitButtonSettings: Codable, Sendable, Equatable {
   126	    public static let sizeRange: ClosedRange<Double> = 32...72
   127	    public static let fadeDelayRange: ClosedRange<Double> = 0...30
   128	    public static let restingOpacityRange: ClosedRange<Double> = 0.15...1
   129	
   130	    /// Side of the square button in points.
   131	    public var size: Double
   132	    /// Seconds at full opacity before it fades.
   133	    public var fadeDelay: Double
   134	    /// Opacity once faded.
   135	    public var restingOpacity: Double
   136	
   137	    public init(size: Double = 44, fadeDelay: Double = 3, restingOpacity: Double = 0.4) {
   138	        self.size = size
   139	        self.fadeDelay = fadeDelay
   140	        self.restingOpacity = restingOpacity
   141	    }
   142	
   143	    public func clamped() -> ExitButtonSettings {
   144	        ExitButtonSettings(size: size.clamped(to: Self.sizeRange, default: 44),
   145	                           fadeDelay: fadeDelay.clamped(to: Self.fadeDelayRange, default: 3),
   146	                           restingOpacity: restingOpacity.clamped(to: Self.restingOpacityRange, default: 0.4))
   147	    }
   148	
   149	    public init(from decoder: Decoder) throws {
   150	        let c = try decoder.container(keyedBy: CodingKeys.self)
   151	        self.init(size: (try? c.decode(Double.self, forKey: .size)) ?? 44,
   152	                  fadeDelay: (try? c.decode(Double.self, forKey: .fadeDelay)) ?? 3,
   153	                  restingOpacity: (try? c.decode(Double.self, forKey: .restingOpacity)) ?? 0.4)
   154	        self = clamped()
   155	    }
   156	}
   157	
   158	// MARK: - File format
   159	
   160	/// Why a layout file could not be opened, in words the phone can show.
   161	public enum LayoutFileError: Error, Sendable, Equatable {
   162	    case notALayout
   163	    case newerVersion(Int)
   164	    case unsupportedVersion(Int)
   165	    case damaged
   166	    case tooLarge
   167	
   168	    public var message: String {
   169	        switch self {
   170	        case .notALayout: "That file is not a Ferry layout."
   171	        case .newerVersion: "This layout was made with a newer Ferry. Update Ferry to open it."
   172	        case .unsupportedVersion: "This layout uses a format Ferry cannot read."
   173	        case .damaged: "This layout file is damaged."
   174	        case .tooLarge: "That file is too large to be a layout."
   175	        }
   176	    }
   177	}
   178	
   179	extension Layout: Codable {
   180	    enum CodingKeys: String, CodingKey {
   181	        case format, version, id, name, background, orientation, controls, linkedApps, locked, exitButton, showsTimer
   182	    }
   183	
   184	    public init(from decoder: Decoder) throws {
   185	        let c = try decoder.container(keyedBy: CodingKeys.self)
   186	        guard (try? c.decode(String.self, forKey: .format)) == Layout.formatMarker,
   187	              let v = try? c.decode(Int.self, forKey: .version) else { throw LayoutFileError.notALayout }
   188	        guard v >= 1 else { throw LayoutFileError.unsupportedVersion(v) }
   189	        guard v <= Layout.currentVersion else { throw LayoutFileError.newerVersion(v) }
   190	        version = v
   191	        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
   192	        name = (try? c.decode(String.self, forKey: .name)) ?? "Layout"
   193	        // An unknown colour or orientation from a hand-edited file falls back rather than refusing the file.
   194	        background = (try? c.decode(LayoutBackground.self, forKey: .background)) ?? .paper
   195	        orientation = (try? c.decode(LayoutOrientation.self, forKey: .orientation)) ?? .any
   196	        let list = try c.decodeIfPresent([Control].self, forKey: .controls) ?? []
   197	        guard list.count <= Layout.maxControls else { throw LayoutFileError.damaged }
   198	        controls = list
   199	        linkedApps = (try? c.decode([String].self, forKey: .linkedApps)) ?? []
   200	        locked = (try? c.decode(Bool.self, forKey: .locked)) ?? false
   201	        exitButton = (try? c.decode(ExitButtonSettings.self, forKey: .exitButton)) ?? ExitButtonSettings()
   202	        showsTimer = (try? c.decode(Bool.self, forKey: .showsTimer)) ?? false
   203	        self = clamped()
   204	        // Two controls with one ID would share touch state; give the later one its own.
   205	        var ids = Set<UUID>()
   206	        for i in controls.indices where !ids.insert(controls[i].id).inserted { controls[i].id = UUID() }
   207	    }
   208	
   209	    public func encode(to encoder: Encoder) throws {
   210	        var c = encoder.container(keyedBy: CodingKeys.self)
   211	        try c.encode(Layout.formatMarker, forKey: .format)
   212	        try c.encode(version, forKey: .version)
   213	        try c.encode(id, forKey: .id)
   214	        try c.encode(name, forKey: .name)
   215	        try c.encode(background, forKey: .background)
   216	        try c.encode(orientation, forKey: .orientation)
   217	        try c.encode(controls, forKey: .controls)
   218	        try c.encode(linkedApps, forKey: .linkedApps)
   219	        try c.encode(locked, forKey: .locked)
   220	        try c.encode(exitButton, forKey: .exitButton)
   221	        try c.encode(showsTimer, forKey: .showsTimer)
   222	    }
   223	
   224	    /// Reads a `.ferrylayout` file's bytes. Throws only `LayoutFileError`.
   225	    public static func decode(_ data: Data) throws(LayoutFileError) -> Layout {
   226	        guard data.count <= maxFileBytes else { throw .tooLarge }
   227	        guard (try? JSONSerialization.jsonObject(with: data)) is [String: Any] else { throw .notALayout }
   228	        do {
   229	            return try JSONDecoder().decode(Layout.self, from: data)
   230	        } catch let e as LayoutFileError {
   231	            throw e
   232	        } catch {
   233	            throw .damaged
   234	        }
   235	    }
   236	
   237	    /// The `.ferrylayout` file bytes: pretty-printed JSON with sorted keys, so files diff cleanly.
   238	    public func fileData() throws -> Data {
   239	        let e = JSONEncoder()
   240	        e.outputFormatting = [.prettyPrinted, .sortedKeys]
   241	        return try e.encode(self)
   242	    }
   243	
   244	    /// A file name for sharing, built from the layout's name.
   245	    public var fileName: String {
   246	        let bad = CharacterSet(charactersIn: "/\\:?%*|\"<>").union(.newlines).union(.controlCharacters)
   247	        let base = name.components(separatedBy: bad).joined(separator: " ").trimmingCharacters(in: .whitespaces)
   248	        return "\(base.isEmpty ? "Layout" : base).\(Layout.fileExtension)"
   249	    }
   250	}
   251	
   252	extension Double {
   253	    /// Brings a value into range; NaN and infinities become `default`.
   254	    func clamped(to range: ClosedRange<Double>, default d: Double) -> Double {
   255	        guard isFinite else { return d }
   256	        return Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
   257	    }
   258	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Layout/Control.swift | sed -n '260,510p'; nl -ba FerryKit/Sources/FerryKit/Layout/StickMapping.swift | sed -n '1,180p'; nl -ba FerryKit/Sources/FerryKit/Layout/ControlAction.swift | sed -n '1,360p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   260	
   261	// MARK: - Configurations
   262	
   263	public struct ButtonConfig: Codable, Sendable, Equatable {
   264	    public var action: ControlAction
   265	    /// On: a key goes down on touch and up on release, like a real key, and the Mac repeats it while held.
   266	    /// Off: one press per touch, sent the moment the finger lands. Modifier keys are always held while touched.
   267	    public var repeatWhileHeld: Bool
   268	
   269	    public init(action: ControlAction, repeatWhileHeld: Bool = true) {
   270	        self.action = action
   271	        self.repeatWhileHeld = repeatWhileHeld
   272	    }
   273	
   274	    func clamped() -> ButtonConfig { ButtonConfig(action: action.clamped(), repeatWhileHeld: repeatWhileHeld) }
   275	}
   276	
   277	/// What a stick drives.
   278	public enum StickDrive: String, Codable, Sendable, CaseIterable {
   279	    case keys, pointer
   280	    public var name: String { self == .keys ? "Keys" : "Pointer" }
   281	}
   282	
   283	public enum StickDirections: String, Codable, Sendable, CaseIterable {
   284	    /// One key at a time: the nearest of up, left, down, right.
   285	    case four
   286	    /// Diagonals press two keys at once.
   287	    case eight
   288	    public var name: String { self == .four ? "4-way" : "8-way" }
   289	}
   290	
   291	public struct StickKeys: Codable, Sendable, Equatable {
   292	    public var up: UInt16
   293	    public var left: UInt16
   294	    public var down: UInt16
   295	    public var right: UInt16
   296	
   297	    public init(up: UInt16, left: UInt16, down: UInt16, right: UInt16) {
   298	        self.up = up; self.left = left; self.down = down; self.right = right
   299	    }
   300	
   301	    public static let wasd = StickKeys(up: KeyCode.w, left: KeyCode.a, down: KeyCode.s, right: KeyCode.d)
   302	    public static let arrows = StickKeys(up: KeyCode.up, left: KeyCode.left, down: KeyCode.down, right: KeyCode.right)
   303	
   304	    /// Up, left, down, right.
   305	    public var all: [UInt16] { [up, left, down, right] }
   306	
   307	    public func code(_ d: StickDirection) -> UInt16 {
   308	        switch d {
   309	        case .up: up
   310	        case .left: left
   311	        case .down: down
   312	        case .right: right
   313	        }
   314	    }
   315	}
   316	
   317	/// A joystick or a tilt stick (LAY-5, LAY-6, LAY-16).
   318	public struct StickConfig: Codable, Sendable, Equatable {
   319	    public static let deadZoneRange: ClosedRange<Double> = 0...0.8
   320	    public static let speedRange: ClosedRange<Double> = 0.1...5
   321	    public static let sensitivityRange: ClosedRange<Double> = 0...1
   322	
   323	    public var drives: StickDrive
   324	    /// Kept while driving the pointer, so switching back restores them.
   325	    public var keys: StickKeys
   326	    /// Fraction of the stick's travel that does nothing.
   327	    public var deadZone: Double
   328	    public var directions: StickDirections
   329	    /// Pointer speed multiplier when driving the pointer.
   330	    public var pointerSpeed: Double
   331	    /// Tilt sticks only: 0 needs a 45 degree tilt for full travel, 1 needs 10 degrees.
   332	    public var sensitivity: Double
   333	
   334	    public init(drives: StickDrive = .keys, keys: StickKeys = .wasd, deadZone: Double = 0.2, directions: StickDirections = .eight,
   335	                pointerSpeed: Double = 1, sensitivity: Double = 0.5) {
   336	        self.drives = drives
   337	        self.keys = keys
   338	        self.deadZone = deadZone
   339	        self.directions = directions
   340	        self.pointerSpeed = pointerSpeed
   341	        self.sensitivity = sensitivity
   342	    }
   343	
   344	    /// Degrees of tilt for full travel.
   345	    public var fullTiltDegrees: Double { 45 - 35 * sensitivity }
   346	
   347	    func clamped() -> StickConfig {
   348	        StickConfig(drives: drives, keys: keys, deadZone: deadZone.clamped(to: Self.deadZoneRange, default: 0.2),
   349	                    directions: directions, pointerSpeed: pointerSpeed.clamped(to: Self.speedRange, default: 1),
   350	                    sensitivity: sensitivity.clamped(to: Self.sensitivityRange, default: 0.5))
   351	    }
   352	
   353	    public init(from decoder: Decoder) throws {
   354	        let c = try decoder.container(keyedBy: CodingKeys.self)
   355	        self.init(drives: try c.decode(StickDrive.self, forKey: .drives),
   356	                  keys: try c.decodeIfPresent(StickKeys.self, forKey: .keys) ?? .wasd,
   357	                  deadZone: try c.decodeIfPresent(Double.self, forKey: .deadZone) ?? 0.2,
   358	                  directions: try c.decodeIfPresent(StickDirections.self, forKey: .directions) ?? .eight,
   359	                  pointerSpeed: try c.decodeIfPresent(Double.self, forKey: .pointerSpeed) ?? 1,
   360	                  sensitivity: try c.decodeIfPresent(Double.self, forKey: .sensitivity) ?? 0.5)
   361	        self = clamped()
   362	    }
   363	}
   364	
   365	public enum PointerMode: String, Codable, Sendable, CaseIterable {
   366	    /// Deltas without a cursor limit, sent raw for games and 3D apps (PAD-9).
   367	    case relative
   368	    /// The region maps onto the whole Mac display.
   369	    case absolute
   370	    public var name: String { self == .relative ? "Relative" : "Absolute" }
   371	}
   372	
   373	/// LAY-1.
   374	public struct TouchRegionConfig: Codable, Sendable, Equatable {
   375	    public static let speedRange: ClosedRange<Double> = 0.1...6
   376	
   377	    public var mode: PointerMode
   378	    /// Relative mode: points on the Mac per point on the phone.
   379	    public var speed: Double
   380	    /// A quick tap clicks. Off for camera regions in games, where a click would fire.
   381	    public var tapClicks: Bool
   382	
   383	    public init(mode: PointerMode = .relative, speed: Double = 1.5, tapClicks: Bool = false) {
   384	        self.mode = mode
   385	        self.speed = speed
   386	        self.tapClicks = tapClicks
   387	    }
   388	
   389	    func clamped() -> TouchRegionConfig {
   390	        TouchRegionConfig(mode: mode, speed: speed.clamped(to: Self.speedRange, default: 1.5), tapClicks: tapClicks)
   391	    }
   392	}
   393	
   394	public enum ClickButton: String, Codable, Sendable, CaseIterable {
   395	    case left, right
   396	    /// Tap for the left button's press, hold half a second for a right click.
   397	    case combined
   398	    public var name: String {
   399	        switch self {
   400	        case .left: "Left"
   401	        case .right: "Right"
   402	        case .combined: "Combined"
   403	        }
   404	    }
   405	}
   406	
   407	public enum ClickPress: String, Codable, Sendable, CaseIterable {
   408	    /// Button down on touch and up on release, so a held region drags or keeps firing.
   409	    case single
   410	    case double
   411	    case triple
   412	    /// Clicks only after the finger has stayed half a second.
   413	    case long
   414	    public var name: String {
   415	        switch self {
   416	        case .single: "Single"
   417	        case .double: "Double"
   418	        case .triple: "Triple"
   419	        case .long: "Long press"
   420	        }
   421	    }
   422	    public var count: Int {
   423	        switch self {
   424	        case .single, .long: 1
   425	        case .double: 2
   426	        case .triple: 3
   427	        }
   428	    }
   429	}
   430	
   431	/// LAY-2.
   432	public struct ClickRegionConfig: Codable, Sendable, Equatable {
   433	    public static let longPressSeconds = 0.5
   434	
   435	    public var button: ClickButton
   436	    public var press: ClickPress
   437	
   438	    public init(button: ClickButton = .left, press: ClickPress = .single) {
   439	        self.button = button
   440	        self.press = press
   441	    }
   442	
   443	    public var summary: String {
   444	        switch button {
   445	        case .combined: "Tap left, hold right"
   446	        case .left, .right: press == .single ? "\(button.name) click" : "\(button.name), \(press.name.lowercased())"
   447	        }
   448	    }
   449	}
   450	
   451	public enum ScrollAxis: String, Codable, Sendable, CaseIterable {
   452	    case vertical, horizontal
   453	    public var name: String { self == .vertical ? "Up and down" : "Sideways" }
   454	}
   455	
   456	/// LAY-3.
   457	public struct ScrollRegionConfig: Codable, Sendable, Equatable {
   458	    public static let speedRange: ClosedRange<Double> = 0.2...5
   459	
   460	    public var axis: ScrollAxis
   461	    public var speed: Double
   462	
   463	    public init(axis: ScrollAxis = .vertical, speed: Double = 1.4) {
   464	        self.axis = axis
   465	        self.speed = speed
   466	    }
   467	
   468	    func clamped() -> ScrollRegionConfig { ScrollRegionConfig(axis: axis, speed: speed.clamped(to: Self.speedRange, default: 1.4)) }
   469	}
   470	
   471	public enum SliderBinding: String, Codable, Sendable, CaseIterable {
   472	    /// Sets the Mac's output volume to the slider's position.
   473	    case volume
   474	    /// Steps the display brightness up or down as the thumb moves; springs back on release.
   475	    case brightness
   476	    /// Scrolls while pushed away from the centre, faster the further it goes; springs back on release.
   477	    case scroll
   478	
   479	    public var name: String {
   480	        switch self {
   481	        case .volume: "Volume"
   482	        case .brightness: "Brightness"
   483	        case .scroll: "Scroll"
   484	        }
   485	    }
   486	}
   487	
   488	/// LAY-17. The slider runs along the frame's longer side.
   489	public struct SliderConfig: Codable, Sendable, Equatable {
   490	    public var binding: SliderBinding
   491	    public init(binding: SliderBinding = .volume) { self.binding = binding }
   492	}
     1	import Foundation
     2	
     3	public enum StickDirection: String, Sendable, CaseIterable, Hashable, Identifiable {
     4	    case up, left, down, right
     5	    public var id: String { rawValue }
     6	}
     7	
     8	/// A stick's deflection: x to the right, y up, each -1...1, magnitude at most 1.
     9	public struct StickVector: Sendable, Equatable {
    10	    public var x: Double
    11	    public var y: Double
    12	
    13	    public init(x: Double, y: Double) {
    14	        self.x = x.isFinite ? x : 0
    15	        self.y = y.isFinite ? y : 0
    16	    }
    17	
    18	    public static let zero = StickVector(x: 0, y: 0)
    19	
    20	    public var magnitude: Double { (x * x + y * y).squareRoot() }
    21	
    22	    /// Clamped to the unit circle.
    23	    public var limited: StickVector {
    24	        let m = magnitude
    25	        return m > 1 ? StickVector(x: x / m, y: y / m) : self
    26	    }
    27	}
    28	
    29	/// Turns a stick's deflection into keys or pointer motion (LAY-5, LAY-6, LAY-16). Pure, so it is tested here.
    30	public enum StickMapper {
    31	    /// Degrees a direction keeps its hold past its sector's edge, so a thumb resting on a boundary does not
    32	    /// flicker between keys.
    33	    public static let hysteresisDegrees = 6.0
    34	
    35	    /// 0 inside the dead zone, rising to 1 at full travel.
    36	    public static func strength(_ v: StickVector, deadZone: Double) -> Double {
    37	        let m = min(v.magnitude, 1)
    38	        let dz = min(max(deadZone, 0), 0.95)
    39	        guard m > dz else { return 0 }
    40	        return (m - dz) / (1 - dz)
    41	    }
    42	
    43	    /// The directions held for this deflection. With 8-way, diagonals hold two. `previous` is what was held a
    44	    /// moment ago, for hysteresis.
    45	    public static func directions(_ v: StickVector, deadZone: Double, mode: StickDirections,
    46	                                  previous: Set<StickDirection> = []) -> Set<StickDirection> {
    47	        guard strength(v, deadZone: deadZone) > 0 else { return [] }
    48	        var angle = atan2(v.y, v.x) * 180 / .pi
    49	        if angle < 0 { angle += 360 }
    50	        let sectors = mode == .eight ? 8 : 4
    51	        let width = 360.0 / Double(sectors)
    52	        let table = mode == .eight ? eightWay : fourWay
    53	        if let prev = table.firstIndex(of: previous), !previous.isEmpty {
    54	            let centre = Double(prev) * width
    55	            if angularDistance(angle, centre) <= width / 2 + hysteresisDegrees { return previous }
    56	        }
    57	        let index = Int(((angle + width / 2) / width).rounded(.down)) % sectors
    58	        return table[index]
    59	    }
    60	
    61	    /// Key codes held for this deflection.
    62	    public static func keys(_ v: StickVector, config: StickConfig, previous: Set<StickDirection> = []) -> (Set<StickDirection>, Set<UInt16>) {
    63	        let dirs = directions(v, deadZone: config.deadZone, mode: config.directions, previous: previous)
    64	        return (dirs, Set(dirs.map { config.keys.code($0) }))
    65	    }
    66	
    67	    /// Pointer velocity in Mac points per second, y down as on screen. The curve is squared past the dead
    68	    /// zone, so small deflections are precise and full travel is fast.
    69	    public static func pointerVelocity(_ v: StickVector, deadZone: Double, speed: Double) -> (dx: Double, dy: Double) {
    70	        let s = strength(v, deadZone: deadZone)
    71	        guard s > 0 else { return (0, 0) }
    72	        let m = v.limited.magnitude
    73	        let ux = v.x / m, uy = v.y / m
    74	        let pps = 1400 * speed * s * s
    75	        return (ux * pps, -uy * pps)
    76	    }
    77	
    78	    // Sector tables: index 0 is to the right, counting anticlockwise.
    79	    static let eightWay: [Set<StickDirection>] = [[.right], [.up, .right], [.up], [.up, .left], [.left], [.down, .left], [.down], [.down, .right]]
    80	    static let fourWay: [Set<StickDirection>] = [[.right], [.up], [.left], [.down]]
    81	
    82	    static func angularDistance(_ a: Double, _ b: Double) -> Double {
    83	        let d = abs(a - b).truncatingRemainder(dividingBy: 360)
    84	        return d > 180 ? 360 - d : d
    85	    }
    86	}
    87	
    88	/// Gravity in screen axes: x to the right of the screen as the person sees it, y to its top, z out of the glass.
    89	public struct ScreenGravity: Sendable, Equatable {
    90	    public var x: Double
    91	    public var y: Double
    92	    public var z: Double
    93	    public init(x: Double, y: Double, z: Double) { self.x = x; self.y = y; self.z = z }
    94	}
    95	
    96	/// Tilt to deflection for the tilt stick (LAY-6), measured against the attitude when play started or the
    97	/// stick was last recentred. Works with the phone held flat or upright like a steering wheel.
    98	public enum TiltMapper {
    99	    /// Tilt right (right edge down, or the wheel turned clockwise) gives +x; the top edge tipped away gives +y.
   100	    public static func vector(_ g: ScreenGravity, reference r: ScreenGravity, fullTiltDegrees: Double) -> StickVector {
   101	        let full = max(fullTiltDegrees, 1) * .pi / 180
   102	        func roll(_ v: ScreenGravity) -> Double { asin(min(max(v.x, -1), 1)) }
   103	        func pitch(_ v: ScreenGravity) -> Double { atan2(v.y, -v.z) }
   104	        var dp = pitch(g) - pitch(r)
   105	        if dp > .pi { dp -= 2 * .pi }
   106	        if dp < -.pi { dp += 2 * .pi }
   107	        let dr = roll(g) - roll(r)
   108	        return StickVector(x: dr / full, y: dp / full).limited
   109	    }
   110	}
   111	
   112	extension KeyCode {
   113	    /// A key code this build knows by name.
   114	    public static func isKnown(_ code: UInt16) -> Bool { labels[code] != nil }
   115	
   116	    /// Keys in groups for the layout editor's key picker.
   117	    public static let pickerGroups: [(name: String, codes: [UInt16])] = [
   118	        ("Letters", [a, b, c, d, e, f, g, h, i, j, k, l, m, n, o, p, q, r, s, t, u, v, w, x, y, z]),
   119	        ("Numbers", [one, two, three, four, five, six, seven, eight, nine, zero]),
   120	        ("Keys", [space, returnKey, tab, escape, delete, forwardDelete, capsLock]),
   121	        ("Arrows and pages", [up, down, left, right, home, end, pageUp, pageDown]),
   122	        ("Modifiers", [shift, control, option, command, rightShift, rightControl, rightOption, rightCommand, function]),
   123	        ("Function keys", functionKeys),
   124	        ("Symbols", [minus, equal, leftBracket, rightBracket, backslash, semicolon, quote, comma, period, slash, grave]),
   125	    ]
   126	
   127	    /// A label that tells the right-hand modifiers from the left, for the key picker.
   128	    public static func pickerLabel(for code: UInt16) -> String {
   129	        switch code {
   130	        case rightShift, rightControl, rightOption, rightCommand: "right " + label(for: code)
   131	        default: label(for: code)
   132	        }
   133	    }
   134	
   135	    /// A spoken name for VoiceOver, where the short label is a symbol.
   136	    public static func spokenName(for code: UInt16) -> String {
   137	        switch code {
   138	        case left: "Left arrow"
   139	        case right: "Right arrow"
   140	        case up: "Up arrow"
   141	        case down: "Down arrow"
   142	        case command: "Command"
   143	        case shift: "Shift"
   144	        case option: "Option"
   145	        case control: "Control"
   146	        case rightCommand: "Right Command"
   147	        case rightShift: "Right Shift"
   148	        case rightOption: "Right Option"
   149	        case rightControl: "Right Control"
   150	        case forwardDelete: "Forward delete"
   151	        case escape: "Escape"
   152	        case returnKey: "Return"
   153	        case pageUp: "Page up"
   154	        case pageDown: "Page down"
   155	        default: label(for: code)
   156	        }
   157	    }
   158	}
     1	import Foundation
     2	
     3	/// One key with the modifiers held for it, by physical key code (LAY-11).
     4	public struct KeyPress: Sendable, Equatable, Hashable {
     5	    public var code: UInt16
     6	    public var modifiers: ModifierKeys
     7	
     8	    public init(_ code: UInt16, modifiers: ModifierKeys = []) {
     9	        self.code = code
    10	        self.modifiers = modifiers
    11	    }
    12	
    13	    /// The Mac way of writing it: modifiers in the order ⌃ ⌥ ⇧ ⌘, then the key, as in "⌥⌘P".
    14	    public var display: String { ModifierKeys.glyphs(modifiers) + KeyCode.label(for: code) }
    15	}
    16	
    17	extension KeyPress: Codable {
    18	    enum CodingKeys: String, CodingKey { case code, modifiers }
    19	
    20	    public init(from decoder: Decoder) throws {
    21	        let c = try decoder.container(keyedBy: CodingKeys.self)
    22	        code = try c.decode(UInt16.self, forKey: .code)
    23	        let names = try c.decodeIfPresent([String].self, forKey: .modifiers) ?? []
    24	        modifiers = ModifierKeys(names: names)
    25	    }
    26	
    27	    public func encode(to encoder: Encoder) throws {
    28	        var c = encoder.container(keyedBy: CodingKeys.self)
    29	        try c.encode(code, forKey: .code)
    30	        if !modifiers.isEmpty { try c.encode(modifiers.names, forKey: .modifiers) }
    31	    }
    32	}
    33	
    34	extension ModifierKeys {
    35	    static let named: [(ModifierKeys, String)] = [
    36	        (.control, "control"), (.option, "option"), (.shift, "shift"), (.command, "command"), (.function, "function"), (.capsLock, "capsLock"),
    37	    ]
    38	
    39	    /// Names in the file format, so a layout reads plainly: `["option", "command"]`.
    40	    public var names: [String] { ModifierKeys.named.filter { contains($0.0) }.map(\.1) }
    41	
    42	    public init(names: [String]) {
    43	        var m: ModifierKeys = []
    44	        for (flag, name) in ModifierKeys.named where names.contains(name) { m.insert(flag) }
    45	        self = m
    46	    }
    47	
    48	    /// ⌃ ⌥ ⇧ ⌘ in Apple's order.
    49	    public static func glyphs(_ m: ModifierKeys) -> String {
    50	        var s = ""
    51	        if m.contains(.function) { s += "fn " }
    52	        if m.contains(.control) { s += "⌃" }
    53	        if m.contains(.option) { s += "⌥" }
    54	        if m.contains(.shift) { s += "⇧" }
    55	        if m.contains(.command) { s += "⌘" }
    56	        return s
    57	    }
    58	}
    59	
    60	/// One step of a sequence: wait `delayMs`, then press and release the key.
    61	public struct SequenceStep: Codable, Sendable, Equatable {
    62	    public static let maxDelayMs = 10_000
    63	
    64	    public var key: KeyPress
    65	    public var delayMs: Int
    66	
    67	    public init(_ key: KeyPress, delayMs: Int = 0) {
    68	        self.key = key
    69	        self.delayMs = delayMs
    70	    }
    71	}
    72	
    73	/// What a button sends (LAY-4, LAY-14).
    74	public enum ControlAction: Sendable, Equatable {
    75	    /// One key with modifiers.
    76	    case key(KeyPress)
    77	    /// Several keys pressed together, in order, and released in reverse. Modifier keys may be among them.
    78	    case combo([UInt16])
    79	    /// Keys pressed one after another, each after its delay.
    80	    case sequence([SequenceStep])
    81	    /// Something Ferry does on the Mac.
    82	    case ferry(FerryAction)
    83	
    84	    public static let maxComboKeys = 6
    85	    public static let maxSequenceSteps = 32
    86	
    87	    public var keyCodes: [UInt16] {
    88	        switch self {
    89	        case .key(let k): [k.code]
    90	        case .combo(let codes): codes
    91	        case .sequence(let steps): steps.map(\.key.code)
    92	        case .ferry: []
    93	        }
    94	    }
    95	
    96	    /// Sends something when pressed.
    97	    public var isComplete: Bool {
    98	        switch self {
    99	        case .key: true
   100	        case .combo(let c): !c.isEmpty
   101	        case .sequence(let s): !s.isEmpty
   102	        case .ferry(let f): f.isComplete
   103	        }
   104	    }
   105	
   106	    public var summary: String {
   107	        switch self {
   108	        case .key(let k): k.display
   109	        case .combo(let codes): codes.isEmpty ? "Nothing yet" : codes.map { KeyCode.label(for: $0) }.joined(separator: " + ")
   110	        case .sequence(let steps): steps.isEmpty ? "Nothing yet" : steps.map(\.key.display).joined(separator: " then ")
   111	        case .ferry(let f): f.title
   112	        }
   113	    }
   114	
   115	    func clamped() -> ControlAction {
   116	        switch self {
   117	        case .key, .ferry:
   118	            return self
   119	        case .combo(let codes):
   120	            var seen = Set<UInt16>()
   121	            return .combo(Array(codes.filter { seen.insert($0).inserted }.prefix(Self.maxComboKeys)))
   122	        case .sequence(let steps):
   123	            return .sequence(steps.prefix(Self.maxSequenceSteps).map {
   124	                SequenceStep($0.key, delayMs: min(max($0.delayMs, 0), SequenceStep.maxDelayMs))
   125	            })
   126	        }
   127	    }
   128	}
   129	
   130	extension ControlAction: Codable {
   131	    enum CodingKeys: String, CodingKey { case type, key, codes, steps, ferry }
   132	    enum Kind: String, Codable { case key, combo, sequence, ferry }
   133	
   134	    public init(from decoder: Decoder) throws {
   135	        let c = try decoder.container(keyedBy: CodingKeys.self)
   136	        switch try c.decode(Kind.self, forKey: .type) {
   137	        case .key: self = .key(try c.decode(KeyPress.self, forKey: .key))
   138	        case .combo: self = .combo(try c.decode([UInt16].self, forKey: .codes))
   139	        case .sequence: self = .sequence(try c.decode([SequenceStep].self, forKey: .steps))
   140	        case .ferry: self = .ferry(try c.decode(FerryAction.self, forKey: .ferry))
   141	        }
   142	        self = clamped()
   143	    }
   144	
   145	    public func encode(to encoder: Encoder) throws {
   146	        var c = encoder.container(keyedBy: CodingKeys.self)
   147	        switch self {
   148	        case .key(let k): try c.encode(Kind.key, forKey: .type); try c.encode(k, forKey: .key)
   149	        case .combo(let codes): try c.encode(Kind.combo, forKey: .type); try c.encode(codes, forKey: .codes)
   150	        case .sequence(let s): try c.encode(Kind.sequence, forKey: .type); try c.encode(s, forKey: .steps)
   151	        case .ferry(let f): try c.encode(Kind.ferry, forKey: .type); try c.encode(f, forKey: .ferry)
   152	        }
   153	    }
   154	}
   155	
   156	/// A Ferry action a button can fire (LAY-14).
   157	///
   158	/// Its own small vocabulary rather than the wire `Command`: a layout file must keep its meaning as the wire
   159	/// protocol grows, and destructive commands (restart, shut down, force quit), which the phone confirms
   160	/// first (SYS-3), are deliberately not available on a button.
   161	public enum FerryAction: Sendable, Equatable, Hashable {
   162	    case media(MediaAction)
   163	    case volume(up: Bool)
   164	    case toggleMute
   165	    case brightness(up: Bool)
   166	    case openApp(bundleID: String, name: String)
   167	    case shortcut(id: String, name: String)
   168	    case gesture(GestureShortcut)
   169	    case lock
   170	    case displayOff
   171	    case sleep
   172	
   173	    /// Every action with fixed arguments, for the editor's list. Apps and Shortcuts are picked separately.
   174	    public static let fixed: [FerryAction] = [
   175	        .media(.playPause), .media(.next), .media(.previous),
   176	        .volume(up: true), .volume(up: false), .toggleMute,
   177	        .brightness(up: true), .brightness(up: false),
   178	        .gesture(.missionControl), .gesture(.appExpose), .gesture(.showDesktop), .gesture(.spaceLeft), .gesture(.spaceRight),
   179	        .lock, .displayOff, .sleep,
   180	    ]
   181	
   182	    public var title: String {
   183	        switch self {
   184	        case .media(.playPause): "Play or pause"
   185	        case .media(.next): "Next track"
   186	        case .media(.previous): "Previous track"
   187	        case .volume(let up): up ? "Volume up" : "Volume down"
   188	        case .toggleMute: "Mute or unmute"
   189	        case .brightness(let up): up ? "Brighter" : "Dimmer"
   190	        case .openApp(_, let name): "Open \(name)"
   191	        case .shortcut(_, let name): "Run \(name)"
   192	        case .gesture(.missionControl): "Mission Control"
   193	        case .gesture(.appExpose): "App Exposé"
   194	        case .gesture(.showDesktop): "Show Desktop"
   195	        case .gesture(.spaceLeft): "Space to the left"
   196	        case .gesture(.spaceRight): "Space to the right"
   197	        case .gesture(.zoomIn): "Zoom in"
   198	        case .gesture(.zoomOut): "Zoom out"
   199	        case .lock: "Lock the Mac"
   200	        case .displayOff: "Display off"
   201	        case .sleep: "Sleep the Mac"
   202	        }
   203	    }
   204	
   205	    public var symbol: String {
   206	        switch self {
   207	        case .media(.playPause): "playpause"
   208	        case .media(.next): "forward.end"
   209	        case .media(.previous): "backward.end"
   210	        case .volume(let up): up ? "speaker.plus" : "speaker.minus"
   211	        case .toggleMute: "speaker.slash"
   212	        case .brightness(let up): up ? "sun.max" : "sun.min"
   213	        case .openApp: "app"
   214	        case .shortcut: "square.stack.3d.up"
   215	        case .gesture(.missionControl): "rectangle.3.group"
   216	        case .gesture(.appExpose): "rectangle.stack"
   217	        case .gesture(.showDesktop): "menubar.dock.rectangle"
   218	        case .gesture(.spaceLeft): "arrow.left.square"
   219	        case .gesture(.spaceRight): "arrow.right.square"
   220	        case .gesture(.zoomIn): "plus.magnifyingglass"
   221	        case .gesture(.zoomOut): "minus.magnifyingglass"
   222	        case .lock: "lock"
   223	        case .displayOff: "display"
   224	        case .sleep: "moon"
   225	        }
   226	    }
   227	
   228	    /// Steps that make sense to repeat while a button is held.
   229	    public var repeats: Bool {
   230	        switch self {
   231	        case .volume, .brightness: true
   232	        default: false
   233	        }
   234	    }
   235	
   236	    var isComplete: Bool {
   237	        switch self {
   238	        case .openApp(let id, _): !id.isEmpty
   239	        case .shortcut(let id, _): !id.isEmpty
   240	        default: true
   241	        }
   242	    }
   243	
   244	    /// The wire command for this action, or nil when it travels as input (gestures).
   245	    /// `muted` is the Mac's current mute state, for the toggle.
   246	    public func command(muted: Bool?) -> Command? {
   247	        switch self {
   248	        case .media(let m): .media(m)
   249	        case .volume(let up): .stepVolume(up: up)
   250	        case .toggleMute: .setMuted(!(muted ?? false))
   251	        case .brightness(let up): .stepBrightness(up: up)
   252	        case .openApp(let id, _): .launchApp(bundleID: id)
   253	        case .shortcut(let id, _): .runShortcut(id: id, input: nil)
   254	        case .gesture: nil
   255	        case .lock: .power(.lock)
   256	        case .displayOff: .power(.displayOff)
   257	        case .sleep: .power(.sleep)
   258	        }
   259	    }
   260	
   261	    /// The input event for actions that travel as input.
   262	    public var inputEvent: InputEvent? {
   263	        if case .gesture(let g) = self { return .gesture(g) }
   264	        return nil
   265	    }
   266	}
   267	
   268	extension FerryAction: Codable {
   269	    enum CodingKeys: String, CodingKey { case action = "do", media, bundleID, name, id, gesture }
   270	    enum Name: String, Codable {
   271	        case media, volumeUp, volumeDown, toggleMute, brightnessUp, brightnessDown, openApp, shortcut, gesture, lock, displayOff, sleep
   272	    }
   273	    static let gestureNames: [(GestureShortcut, String)] = [
   274	        (.missionControl, "missionControl"), (.appExpose, "appExpose"), (.showDesktop, "showDesktop"),
   275	        (.spaceLeft, "spaceLeft"), (.spaceRight, "spaceRight"), (.zoomIn, "zoomIn"), (.zoomOut, "zoomOut"),
   276	    ]
   277	
   278	    public init(from decoder: Decoder) throws {
   279	        let c = try decoder.container(keyedBy: CodingKeys.self)
   280	        switch try c.decode(Name.self, forKey: .action) {
   281	        case .media: self = .media(try c.decode(MediaAction.self, forKey: .media))
   282	        case .volumeUp: self = .volume(up: true)
   283	        case .volumeDown: self = .volume(up: false)
   284	        case .toggleMute: self = .toggleMute
   285	        case .brightnessUp: self = .brightness(up: true)
   286	        case .brightnessDown: self = .brightness(up: false)
   287	        case .openApp:
   288	            self = .openApp(bundleID: try c.decode(String.self, forKey: .bundleID), name: (try? c.decode(String.self, forKey: .name)) ?? "app")
   289	        case .shortcut:
   290	            self = .shortcut(id: try c.decode(String.self, forKey: .id), name: (try? c.decode(String.self, forKey: .name)) ?? "Shortcut")
   291	        case .gesture:
   292	            let n = try c.decode(String.self, forKey: .gesture)
   293	            guard let g = FerryAction.gestureNames.first(where: { $0.1 == n })?.0 else {
   294	                throw DecodingError.dataCorruptedError(forKey: .gesture, in: c, debugDescription: "unknown gesture \(n)")
   295	            }
   296	            self = .gesture(g)
   297	        case .lock: self = .lock
   298	        case .displayOff: self = .displayOff
   299	        case .sleep: self = .sleep
   300	        }
   301	    }
   302	
   303	    public func encode(to encoder: Encoder) throws {
   304	        var c = encoder.container(keyedBy: CodingKeys.self)
   305	        switch self {
   306	        case .media(let m): try c.encode(Name.media, forKey: .action); try c.encode(m, forKey: .media)
   307	        case .volume(let up): try c.encode(up ? Name.volumeUp : .volumeDown, forKey: .action)
   308	        case .toggleMute: try c.encode(Name.toggleMute, forKey: .action)
   309	        case .brightness(let up): try c.encode(up ? Name.brightnessUp : .brightnessDown, forKey: .action)
   310	        case .openApp(let id, let name):
   311	            try c.encode(Name.openApp, forKey: .action); try c.encode(id, forKey: .bundleID); try c.encode(name, forKey: .name)
   312	        case .shortcut(let id, let name):
   313	            try c.encode(Name.shortcut, forKey: .action); try c.encode(id, forKey: .id); try c.encode(name, forKey: .name)
   314	        case .gesture(let g):
   315	            try c.encode(Name.gesture, forKey: .action)
   316	            try c.encode(FerryAction.gestureNames.first { $0.0 == g }?.1 ?? "missionControl", forKey: .gesture)
   317	        case .lock: try c.encode(Name.lock, forKey: .action)
   318	        case .displayOff: try c.encode(Name.displayOff, forKey: .action)
   319	        case .sleep: try c.encode(Name.sleep, forKey: .action)
   320	        }
   321	    }
   322	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/PlayEngine.swift | sed -n '1,680p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import SwiftUI
     2	import UIKit
     3	import CoreMotion
     4	import FerryKit
     5	
     6	/// Runs a layout while it plays: each control's touch, what it sends, and what it holds.
     7	///
     8	/// Keys are counted per code, so two controls holding the same key send one key down and one key up.
     9	/// `releaseAll()` lets go of everything this layout holds; it runs when play ends and when the app leaves
    10	/// the foreground (PRD CONN-4).
    11	@MainActor
    12	final class PlayEngine {
    13	    let layout: FerryLayout
    14	    let live: [UUID: ControlLive]
    15	    private var runtimes: [UUID: Runtime] = [:]
    16	    private var keyCounts: [UInt16: (count: Int, modifiers: ModifierKeys)] = [:]
    17	    private var motion: CMMotionManager?
    18	    private var tiltReference: ScreenGravity?
    19	    private var fetchedVolume: VolumeState?
    20	    private var noteClock: Double = 1
    21	    /// The screen's orientation, which turns device gravity into screen axes for tilt.
    22	    var interfaceOrientation: UIInterfaceOrientation = .portrait
    23	    /// Each control's rectangle on screen, kept current by the touch surface.
    24	    var rects: [UUID: CGRect] = [:]
    25	
    26	    private let light = UIImpactFeedbackGenerator(style: .light)
    27	    private let medium = UIImpactFeedbackGenerator(style: .medium)
    28	    private let tick = UISelectionFeedbackGenerator()
    29	
    30	    static let longPress = ClickRegionConfig.longPressSeconds
    31	    static let tapTime = 0.25
    32	    static let tapTravel: CGFloat = 10
    33	
    34	    private final class Runtime {
    35	        var touching = false
    36	        var start = CGPoint.zero
    37	        var last = CGPoint.zero
    38	        var startTime: TimeInterval = 0
    39	        var travel: CGFloat = 0
    40	        /// Keys this control holds, in the order pressed.
    41	        var held: [(code: UInt16, modifiers: ModifierKeys)] = []
    42	        var button: MouseButton?
    43	        var directions: Set<StickDirection> = []
    44	        var vector = StickVector.zero
    45	        var pendingMove = CGVector.zero
    46	        var pendingAbsolute: CGPoint?
    47	        var pendingScroll = CGVector.zero
    48	        var scrolling = false
    49	        var fired = false
    50	        var timer: Timer?
    51	        var task: Task<Void, Never>?
    52	        var anchor: Double = 0
    53	        var lastSend: TimeInterval = 0
    54	    }
    55	
    56	    init(layout: FerryLayout) {
    57	        self.layout = layout
    58	        var live: [UUID: ControlLive] = [:]
    59	        for c in layout.controls {
    60	            live[c.id] = ControlLive()
    61	            runtimes[c.id] = Runtime()
    62	        }
    63	        self.live = live
    64	    }
    65	
    66	    private var connection: MacConnection? { AppModel.shared.connection }
    67	    private var haptics: Bool { AppModel.shared.settings.haptics }
    68	    private func control(_ id: UUID) -> Control? { layout.control(id) }
    69	
    70	    var hasTilt: Bool { layout.controls.contains { if case .tiltStick = $0.kind { true } else { false } } }
    71	
    72	    // MARK: Lifecycle
    73	
    74	    func start() {
    75	        light.prepare()
    76	        tick.prepare()
    77	        if hasTilt {
    78	            let m = CMMotionManager()
    79	            if m.isDeviceMotionAvailable {
    80	                m.deviceMotionUpdateInterval = 1.0 / 60
    81	                m.startDeviceMotionUpdates()
    82	                motion = m
    83	            } else {
    84	                for c in layout.controls { if case .tiltStick = c.kind { live[c.id]?.note = "Tilt needs a real iPhone" } }
    85	            }
    86	        }
    87	        if layout.controls.contains(where: { if case .slider(let s) = $0.kind { s.binding == .volume } else { false } }) {
    88	            Task { [weak self] in
    89	                guard let c = AppModel.shared.connection, case .volume(let v)? = try? await c.run(.getVolume) else { return }
    90	                self?.fetchedVolume = v
    91	            }
    92	        }
    93	        refreshNotes()
    94	    }
    95	
    96	    func stop() {
    97	        releaseAll()
    98	        motion?.stopDeviceMotionUpdates()
    99	        motion = nil
   100	    }
   101	
   102	    /// While the app is not active nothing is sent, so a tilted phone does not press keys again.
   103	    private(set) var suspended = false
   104	
   105	    func suspend() {
   106	        suspended = true
   107	        releaseAll()
   108	    }
   109	
   110	    func resume() {
   111	        suspended = false
   112	        tiltReference = nil
   113	    }
   114	
   115	    /// Lets go of every key and button this layout holds and forgets every touch.
   116	    func releaseAll() {
   117	        for (id, rt) in runtimes {
   118	            rt.timer?.invalidate()
   119	            rt.timer = nil
   120	            rt.task?.cancel()
   121	            rt.task = nil
   122	            for k in rt.held.reversed() { release(k.code, k.modifiers) }
   123	            rt.held = []
   124	            if let b = rt.button { connection?.send(.button(b, down: false, modifiers: [])) }
   125	            rt.button = nil
   126	            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
   127	            rt.scrolling = false
   128	            rt.touching = false
   129	            rt.directions = []
   130	            rt.vector = .zero
   131	            rt.pendingMove = .zero
   132	            rt.pendingScroll = .zero
   133	            rt.pendingAbsolute = nil
   134	            if let l = live[id] {
   135	                l.pressed = false
   136	                l.knob = .zero
   137	                l.point = nil
   138	            }
   139	        }
   140	        // Anything still counted (a key two controls shared) goes up too.
   141	        for (code, entry) in keyCounts { connection?.send(.key(code: code, down: false, modifiers: entry.modifiers)) }
   142	        keyCounts = [:]
   143	        tiltReference = nil
   144	    }
   145	
   146	    func isTouched(_ id: UUID) -> Bool { runtimes[id]?.touching ?? false }
   147	
   148	    // MARK: Keys, counted per code
   149	
   150	    private func press(_ code: UInt16, _ mods: ModifierKeys) {
   151	        if let e = keyCounts[code] {
   152	            keyCounts[code] = (e.count + 1, e.modifiers)
   153	        } else {
   154	            keyCounts[code] = (1, mods)
   155	            connection?.send(.key(code: code, down: true, modifiers: mods))
   156	        }
   157	    }
   158	
   159	    private func release(_ code: UInt16, _ mods: ModifierKeys) {
   160	        guard let e = keyCounts[code] else { return }
   161	        if e.count <= 1 {
   162	            keyCounts[code] = nil
   163	            connection?.send(.key(code: code, down: false, modifiers: e.modifiers))
   164	        } else {
   165	            keyCounts[code] = (e.count - 1, e.modifiers)
   166	        }
   167	    }
   168	
   169	    /// One press. A key another control holds gets a repeat press instead of a release under its owner.
   170	    private func tapKey(_ code: UInt16, _ mods: ModifierKeys) {
   171	        if keyCounts[code] != nil {
   172	            connection?.send(.key(code: code, down: true, modifiers: mods))
   173	        } else {
   174	            connection?.tap(code, modifiers: mods)
   175	        }
   176	    }
   177	
   178	    private func hold(_ rt: Runtime, _ code: UInt16, _ mods: ModifierKeys) {
   179	        press(code, mods)
   180	        rt.held.append((code, mods))
   181	    }
   182	
   183	    private func letGo(_ rt: Runtime) {
   184	        for k in rt.held.reversed() { release(k.code, k.modifiers) }
   185	        rt.held = []
   186	    }
   187	
   188	    // MARK: Touches
   189	
   190	    func began(_ id: UUID, at p: CGPoint, in rect: CGRect, time: TimeInterval) {
   191	        guard !suspended, let c = control(id), let rt = runtimes[id], let l = live[id], !rt.touching else { return }
   192	        rt.touching = true
   193	        rt.start = p
   194	        rt.last = p
   195	        rt.startTime = time
   196	        rt.travel = 0
   197	        rt.fired = false
   198	        switch c.kind {
   199	        case .button(let b):
   200	            l.pressed = true
   201	            feel(light)
   202	            pressButton(b, id: id, rt: rt)
   203	        case .joystick(let s):
   204	            stick(id, s, vector: stickVector(p, rect))
   205	        case .tiltStick:
   206	            // Touching a tilt stick recentres it on the phone's attitude now.
   207	            tiltReference = nil
   208	            l.pressed = true
   209	            feel(medium)
   210	        case .touchRegion(let t):
   211	            l.point = local(p, rect)
   212	            if t.mode == .absolute { rt.pendingAbsolute = local(p, rect) }
   213	        case .clickRegion(let cr):
   214	            l.pressed = true
   215	            feel(light)
   216	            clickBegan(cr, id: id, rt: rt)
   217	        case .scrollRegion:
   218	            l.point = local(p, rect)
   219	        case .slider(let s):
   220	            l.pressed = true
   221	            sliderMoved(s, id: id, rt: rt, position: position(p, rect), first: true)
   222	        }
   223	    }
   224	
   225	    func moved(_ id: UUID, to p: CGPoint, in rect: CGRect) {
   226	        guard let c = control(id), let rt = runtimes[id], let l = live[id], rt.touching else { return }
   227	        let d = CGVector(dx: p.x - rt.last.x, dy: p.y - rt.last.y)
   228	        rt.last = p
   229	        rt.travel = max(rt.travel, hypot(p.x - rt.start.x, p.y - rt.start.y))
   230	        switch c.kind {
   231	        case .joystick(let s):
   232	            stick(id, s, vector: stickVector(p, rect))
   233	        case .touchRegion(let t):
   234	            l.point = local(p, rect, clamp: true)
   235	            if t.mode == .relative {
   236	                rt.pendingMove.dx += d.dx * t.speed
   237	                rt.pendingMove.dy += d.dy * t.speed
   238	            } else {
   239	                rt.pendingAbsolute = local(p, rect, clamp: true)
   240	            }
   241	        case .scrollRegion(let s):
   242	            l.point = local(p, rect, clamp: true)
   243	            if s.axis == .vertical { rt.pendingScroll.dy += d.dy * s.speed } else { rt.pendingScroll.dx += d.dx * s.speed }
   244	        case .slider(let s):
   245	            sliderMoved(s, id: id, rt: rt, position: position(p, rect), first: false)
   246	        case .button, .tiltStick, .clickRegion:
   247	            break
   248	        }
   249	    }
   250	
   251	    func ended(_ id: UUID, at p: CGPoint, time: TimeInterval, cancelled: Bool) {
   252	        guard let c = control(id), let rt = runtimes[id], let l = live[id], rt.touching else { return }
   253	        let isTap = !cancelled && time - rt.startTime < Self.tapTime && rt.travel < Self.tapTravel
   254	        rt.timer?.invalidate()
   255	        rt.timer = nil
   256	        switch c.kind {
   257	        case .button:
   258	            letGo(rt)
   259	            l.pressed = false
   260	        case .joystick(let s):
   261	            withAnimation(.spring(duration: 0.18)) { stick(id, s, vector: .zero) }
   262	        case .tiltStick:
   263	            l.pressed = false
   264	        case .touchRegion(let t):
   265	            flush(id, rt)
   266	            l.point = nil
   267	            if t.tapClicks, isTap { click(.left, count: 1) }
   268	        case .clickRegion(let cr):
   269	            l.pressed = false
   270	            clickEnded(cr, rt: rt, cancelled: cancelled)
   271	        case .scrollRegion:
   272	            flush(id, rt)
   273	            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: cancelled ? .cancelled : .ended, momentum: .none)) }
   274	            rt.scrolling = false
   275	            l.point = nil
   276	        case .slider(let s):
   277	            l.pressed = false
   278	            sliderEnded(s, id: id, rt: rt)
   279	        }
   280	        rt.touching = false
   281	    }
   282	
   283	    // MARK: Buttons (LAY-4, LAY-14, LAY-15)
   284	
   285	    private func pressButton(_ b: ButtonConfig, id: UUID, rt: Runtime) {
   286	        switch b.action {
   287	        case .key(let k):
   288	            if b.repeatWhileHeld || KeyCode.modifiers[k.code] != nil {
   289	                hold(rt, k.code, k.modifiers)
   290	            } else {
   291	                tapKey(k.code, k.modifiers)
   292	            }
   293	        case .combo(let codes):
   294	            // Held together while touched; with repeat off, pressed together once and released in reverse.
   295	            for code in codes { hold(rt, code, []) }
   296	            if !b.repeatWhileHeld { letGo(rt) }
   297	        case .sequence(let steps):
   298	            runSequence(steps, rt: rt)
   299	        case .ferry(let f):
   300	            fire(f)
   301	            if b.repeatWhileHeld, f.repeats {
   302	                rt.timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
   303	                    MainActor.assumeIsolated { self?.startRepeating(f, id: id) }
   304	                }
   305	            }
   306	        }
   307	    }
   308	
   309	    private func startRepeating(_ f: FerryAction, id: UUID) {
   310	        guard let rt = runtimes[id], rt.touching else { return }
   311	        fire(f)
   312	        // Lifting the finger invalidates this timer (ended, releaseAll).
   313	        rt.timer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
   314	            MainActor.assumeIsolated {
   315	                guard let self, let rt = self.runtimes[id], rt.touching else { return }
   316	                self.fire(f)
   317	            }
   318	        }
   319	    }
   320	
   321	    private func runSequence(_ steps: [SequenceStep], rt: Runtime) {
   322	        rt.task?.cancel()
   323	        rt.task = Task { [weak self] in
   324	            for step in steps {
   325	                if step.delayMs > 0 { try? await Task.sleep(for: .milliseconds(step.delayMs)) }
   326	                guard !Task.isCancelled, let self else { return }
   327	                self.tapKey(step.key.code, step.key.modifiers)
   328	            }
   329	        }
   330	    }
   331	
   332	    private func fire(_ f: FerryAction) {
   333	        guard let c = connection else { return }
   334	        if let e = f.inputEvent {
   335	            c.send(e)
   336	        } else if let cmd = f.command(muted: (c.volume ?? fetchedVolume)?.muted) {
   337	            c.perform(cmd)
   338	        }
   339	    }
   340	
   341	    // MARK: Sticks (LAY-5, LAY-6, LAY-16)
   342	
   343	    /// Deflection of a touch from the stick's centre; full travel puts the knob against the ring.
   344	    private func stickVector(_ p: CGPoint, _ rect: CGRect) -> StickVector {
   345	        let d = min(rect.width, rect.height)
   346	        let travel = max((d - d * 0.39) / 2, 1)
   347	        return StickVector(x: (p.x - rect.midX) / travel, y: -(p.y - rect.midY) / travel).limited
   348	    }
   349	
   350	    private func stick(_ id: UUID, _ s: StickConfig, vector: StickVector) {
   351	        guard let rt = runtimes[id] else { return }
   352	        rt.vector = vector
   353	        if let l = live[id] {
   354	            let k = CGPoint(x: vector.x, y: -vector.y)
   355	            if l.knob != k { l.knob = k }
   356	        }
   357	        guard s.drives == .keys else { return }
   358	        let (dirs, keys) = StickMapper.keys(vector, config: s, previous: rt.directions)
   359	        guard dirs != rt.directions else { return }
   360	        let before = Set(rt.held.map(\.code))
   361	        for code in before.subtracting(keys) {
   362	            release(code, [])
   363	            rt.held.removeAll { $0.code == code }
   364	        }
   365	        for code in keys.subtracting(before) { hold(rt, code, []) }
   366	        rt.directions = dirs
   367	        if !dirs.isEmpty, haptics { tick.selectionChanged() }
   368	    }
   369	
   370	    // MARK: Click regions (LAY-2)
   371	
   372	    private func clickBegan(_ cr: ClickRegionConfig, id: UUID, rt: Runtime) {
   373	        switch cr.button {
   374	        case .left, .right:
   375	            let b: MouseButton = cr.button == .left ? .left : .right
   376	            switch cr.press {
   377	            case .single:
   378	                connection?.send(.button(b, down: true, modifiers: []))
   379	                rt.button = b
   380	            case .double, .triple:
   381	                click(b, count: cr.press.count)
   382	            case .long:
   383	                scheduleLongPress(id: id, button: b)
   384	            }
   385	        case .combined:
   386	            scheduleLongPress(id: id, button: .right)
   387	        }
   388	    }
   389	
   390	    /// Clicks once the finger has stayed put for the long-press time.
   391	    private func scheduleLongPress(id: UUID, button b: MouseButton) {
   392	        runtimes[id]?.timer = Timer.scheduledTimer(withTimeInterval: Self.longPress, repeats: false) { [weak self] _ in
   393	            MainActor.assumeIsolated {
   394	                guard let self, let rt = self.runtimes[id], rt.touching, rt.travel < 14 else { return }
   395	                rt.fired = true
   396	                self.feel(self.medium)
   397	                self.click(b, count: 1)
   398	            }
   399	        }
   400	    }
   401	
   402	    private func clickEnded(_ cr: ClickRegionConfig, rt: Runtime, cancelled: Bool) {
   403	        if let b = rt.button {
   404	            connection?.send(.button(b, down: false, modifiers: []))
   405	            rt.button = nil
   406	        }
   407	        if cr.button == .combined, !rt.fired, !cancelled {
   408	            click(.left, count: cr.press == .long ? 1 : cr.press.count)
   409	        }
   410	    }
   411	
   412	    /// Clicks in quick succession; Ferry Host counts them into double and triple clicks itself.
   413	    private func click(_ b: MouseButton, count: Int) {
   414	        guard let c = connection else { return }
   415	        let t = monotonicNanos()
   416	        for _ in 0..<max(count, 1) {
   417	            c.send(.button(b, down: true, modifiers: []), touchTime: t)
   418	            c.send(.button(b, down: false, modifiers: []), touchTime: t)
   419	        }
   420	    }
   421	
   422	    // MARK: Sliders (LAY-17)
   423	
   424	    private func sliderMoved(_ s: SliderConfig, id: UUID, rt: Runtime, position v: Double, first: Bool) {
   425	        guard let l = live[id], l.note == nil else { return }
   426	        l.value = v
   427	        switch s.binding {
   428	        case .volume:
   429	            let now = CACurrentMediaTime()
   430	            if first || now - rt.lastSend > 0.08 {
   431	                rt.lastSend = now
   432	                connection?.perform(.setVolume(Float(v)))
   433	            }
   434	        case .brightness:
   435	            if first { rt.anchor = v; return }
   436	            let step = 0.1
   437	            let n = Int((v - rt.anchor) / step)
   438	            guard n != 0 else { return }
   439	            for _ in 0..<abs(n) { connection?.perform(.stepBrightness(up: n > 0)) }
   440	            rt.anchor += Double(n) * step
   441	            feel(light)
   442	        case .scroll:
   443	            break
   444	        }
   445	    }
   446	
   447	    private func sliderEnded(_ s: SliderConfig, id: UUID, rt: Runtime) {
   448	        guard let l = live[id] else { return }
   449	        switch s.binding {
   450	        case .volume:
   451	            if let v = l.value, l.note == nil { connection?.perform(.setVolume(Float(v))) }
   452	        case .brightness:
   453	            withAnimation(.spring(duration: 0.2)) { l.value = 0.5 }
   454	        case .scroll:
   455	            if rt.scrolling { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
   456	            rt.scrolling = false
   457	            withAnimation(.spring(duration: 0.2)) { l.value = 0.5 }
   458	        }
   459	    }
   460	
   461	    // MARK: Frames
   462	
   463	    /// Runs on every display frame: pointer motion, scrolling, tilt.
   464	    func frame(dt: Double) {
   465	        guard !suspended else { return }
   466	        let dt = min(max(dt, 1.0 / 240), 1.0 / 20)
   467	        for c in layout.controls {
   468	            guard let rt = runtimes[c.id] else { continue }
   469	            switch c.kind {
   470	            case .joystick(let s) where s.drives == .pointer && rt.touching:
   471	                movePointer(StickMapper.pointerVelocity(rt.vector, deadZone: s.deadZone, speed: s.pointerSpeed), dt: dt)
   472	            case .touchRegion, .scrollRegion:
   473	                flush(c.id, rt)
   474	            case .slider(let s) where s.binding == .scroll && rt.touching:
   475	                scrollSlider(c, rt: rt, dt: dt)
   476	            default:
   477	                break
   478	            }
   479	        }
   480	        tiltFrame(dt: dt)
   481	        noteClock += dt
   482	        if noteClock > 1 { noteClock = 0; refreshNotes() }
   483	    }
   484	
   485	    private func movePointer(_ v: (dx: Double, dy: Double), dt: Double) {
   486	        guard v.dx != 0 || v.dy != 0 else { return }
   487	        connection?.send(.move(dx: Float(v.dx * dt), dy: Float(v.dy * dt), raw: true))
   488	    }
   489	
   490	    private func flush(_ id: UUID, _ rt: Runtime) {
   491	        if rt.pendingMove != .zero {
   492	            connection?.send(.move(dx: Float(rt.pendingMove.dx), dy: Float(rt.pendingMove.dy), raw: true))
   493	            rt.pendingMove = .zero
   494	        }
   495	        if let a = rt.pendingAbsolute {
   496	            if let display = connection?.welcome?.displays.first(where: \.isMain) ?? connection?.welcome?.displays.first {
   497	                connection?.send(.moveTo(display: display.id, x: Float(min(max(a.x, 0), 1)), y: Float(min(max(a.y, 0), 1))))
   498	            }
   499	            rt.pendingAbsolute = nil
   500	        }
   501	        if rt.pendingScroll != .zero {
   502	            connection?.send(.scroll(dx: Float(rt.pendingScroll.dx), dy: Float(rt.pendingScroll.dy),
   503	                                     phase: rt.scrolling ? .changed : .began, momentum: .none))
   504	            rt.scrolling = true
   505	            rt.pendingScroll = .zero
   506	        }
   507	    }
   508	
   509	    private func scrollSlider(_ c: Control, rt: Runtime, dt: Double) {
   510	        guard let v = live[c.id]?.value else { return }
   511	        let d = (v - 0.5) * 2
   512	        guard abs(d) > 0.08 else { return }
   513	        let amount = d * abs(d) * 1600 * dt
   514	        let vertical = isVertical(c.id)
   515	        // Thumb up reads the page above, as a finger dragging down would.
   516	        let dx = vertical ? 0 : -amount, dy = vertical ? amount : 0
   517	        connection?.send(.scroll(dx: Float(dx), dy: Float(dy), phase: rt.scrolling ? .changed : .began, momentum: .none))
   518	        rt.scrolling = true
   519	    }
   520	
   521	    private func tiltFrame(dt: Double) {
   522	        guard let dm = motion?.deviceMotion else { return }
   523	        let g = screenGravity(dm.gravity)
   524	        if tiltReference == nil { tiltReference = g }
   525	        guard let ref = tiltReference else { return }
   526	        for c in layout.controls {
   527	            guard case .tiltStick(let s) = c.kind else { continue }
   528	            let v = TiltMapper.vector(g, reference: ref, fullTiltDegrees: s.fullTiltDegrees)
   529	            stick(c.id, s, vector: v)
   530	            if s.drives == .pointer { movePointer(StickMapper.pointerVelocity(v, deadZone: s.deadZone, speed: s.pointerSpeed), dt: dt) }
   531	        }
   532	    }
   533	
   534	    /// Device gravity (x to the right edge in portrait, y to the top edge, z out of the glass) in screen axes.
   535	    private func screenGravity(_ g: CMAcceleration) -> ScreenGravity {
   536	        switch interfaceOrientation {
   537	        case .landscapeRight: ScreenGravity(x: -g.y, y: g.x, z: g.z)
   538	        case .landscapeLeft: ScreenGravity(x: g.y, y: -g.x, z: g.z)
   539	        case .portraitUpsideDown: ScreenGravity(x: -g.x, y: -g.y, z: g.z)
   540	        default: ScreenGravity(x: g.x, y: g.y, z: g.z)
   541	        }
   542	    }
   543	
   544	    /// Honest states for sliders whose target is missing on this Mac.
   545	    private func refreshNotes() {
   546	        let volume = connection?.volume ?? fetchedVolume
   547	        let brightness = connection?.welcome?.capabilities.brightnessAvailable
   548	        for c in layout.controls {
   549	            guard case .slider(let s) = c.kind, let l = live[c.id] else { continue }
   550	            var note: String?
   551	            switch s.binding {
   552	            case .volume:
   553	                if let v = volume, v.level == nil { note = "No volume on this output" }
   554	                if !l.pressed, let level = volume?.level, l.value != Double(level) { l.value = Double(level) }
   555	            case .brightness:
   556	                if brightness == false { note = "Not available here" }
   557	            case .scroll:
   558	                break
   559	            }
   560	            if l.note != note { l.note = note }
   561	        }
   562	    }
   563	
   564	    // MARK: VoiceOver
   565	
   566	    /// A double tap on a control with VoiceOver: one press of what it sends.
   567	    func activate(_ id: UUID) -> Bool {
   568	        guard let c = control(id) else { return false }
   569	        switch c.kind {
   570	        case .button(let b):
   571	            switch b.action {
   572	            case .key(let k): tapKey(k.code, k.modifiers)
   573	            case .combo(let codes):
   574	                for code in codes { press(code, []) }
   575	                for code in codes.reversed() { release(code, []) }
   576	            case .sequence(let steps): if let rt = runtimes[id] { runSequence(steps, rt: rt) }
   577	            case .ferry(let f): fire(f)
   578	            }
   579	            return true
   580	        case .clickRegion(let cr):
   581	            click(cr.button == .right ? .right : .left, count: cr.press.count)
   582	            return true
   583	        case .tiltStick:
   584	            tiltReference = nil
   585	            return true
   586	        default:
   587	            return false
   588	        }
   589	    }
   590	
   591	    /// Swipe up or down with VoiceOver on a slider.
   592	    func adjust(_ id: UUID, up: Bool) {
   593	        guard let c = control(id), case .slider(let s) = c.kind, let l = live[c.id], l.note == nil else { return }
   594	        switch s.binding {
   595	        case .volume:
   596	            let v = min(max((l.value ?? 0.5) + (up ? 0.0625 : -0.0625), 0), 1)
   597	            l.value = v
   598	            connection?.perform(.setVolume(Float(v)))
   599	        case .brightness:
   600	            connection?.perform(.stepBrightness(up: up))
   601	        case .scroll:
   602	            let vertical = isVertical(c.id)
   603	            connection?.send(.scroll(dx: vertical ? 0 : Float(up ? -80 : 80), dy: vertical ? Float(up ? 80 : -80) : 0, phase: .none, momentum: .none))
   604	        }
   605	    }
   606	
   607	    // MARK: Helpers
   608	
   609	    private func isVertical(_ id: UUID) -> Bool {
   610	        guard let r = rects[id] else { return true }
   611	        return r.height > r.width
   612	    }
   613	
   614	    private func feel(_ g: UIImpactFeedbackGenerator) {
   615	        guard haptics else { return }
   616	        g.impactOccurred()
   617	    }
   618	
   619	    private func local(_ p: CGPoint, _ rect: CGRect, clamp: Bool = false) -> CGPoint {
   620	        var x = (p.x - rect.minX) / max(rect.width, 1)
   621	        var y = (p.y - rect.minY) / max(rect.height, 1)
   622	        if clamp { x = min(max(x, 0), 1); y = min(max(y, 0), 1) }
   623	        return CGPoint(x: x, y: y)
   624	    }
   625	
   626	    /// Position along a slider's longer side, 0 at the bottom or left.
   627	    private func position(_ p: CGPoint, _ rect: CGRect) -> Double {
   628	        let inset: CGFloat = 22
   629	        if rect.height > rect.width {
   630	            return Double(min(max(1 - (p.y - rect.minY - inset) / max(rect.height - 2 * inset, 1), 0), 1))
   631	        }
   632	        return Double(min(max((p.x - rect.minX - inset) / max(rect.width - 2 * inset, 1), 0), 1))
   633	    }
   634	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/PlaySurface.swift | sed -n '1,260p'; nl -ba Ferry/Modes/Layouts/LayoutPlayView.swift | sed -n '1,280p'; nl -ba Ferry/Modes/Layouts/LayoutStage.swift | sed -n '1,180p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import SwiftUI
     2	import UIKit
     3	import FerryKit
     4	
     5	struct PlaySurfaceView: UIViewRepresentable {
     6	    let engine: PlayEngine
     7	    /// Areas where SwiftUI controls float over the surface (the exit button, the chips).
     8	    var reserved: [CGRect] = []
     9	
    10	    func makeUIView(context: Context) -> PlaySurface { PlaySurface(engine: engine) }
    11	    func updateUIView(_ uiView: PlaySurface, context: Context) { uiView.reserved = reserved }
    12	
    13	    static func dismantleUIView(_ uiView: PlaySurface, coordinator: ()) { uiView.shutDown() }
    14	}
    15	
    16	/// The touch surface over a playing layout. Every finger belongs to the control it landed on and stays with
    17	/// it until it lifts, so five or more controls can be held at once (LAY-13).
    18	final class PlaySurface: UIView {
    19	    private let engine: PlayEngine
    20	    private var owners: [UITouch: UUID] = [:]
    21	    private var link: CADisplayLink?
    22	    private var lastFrame: CFTimeInterval = 0
    23	    private var elements: [ControlElement] = []
    24	    private var observers: [NSObjectProtocol] = []
    25	    /// Points here belong to the SwiftUI controls floating above, so the surface lets them through.
    26	    var reserved: [CGRect] = []
    27	
    28	    init(engine: PlayEngine) {
    29	        self.engine = engine
    30	        super.init(frame: .zero)
    31	        isMultipleTouchEnabled = true
    32	        isExclusiveTouch = false
    33	        backgroundColor = .clear
    34	        isAccessibilityElement = false
    35	        let nc = NotificationCenter.default
    36	        observers.append(nc.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
    37	            MainActor.assumeIsolated { self?.letGoOfEverything() }
    38	        })
    39	        observers.append(nc.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
    40	            MainActor.assumeIsolated { self?.engine.resume() }
    41	        })
    42	    }
    43	
    44	    required init?(coder: NSCoder) { fatalError() }
    45	
    46	    /// System editing gestures (three-finger undo) must not take a chord.
    47	    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }
    48	
    49	    override func didMoveToWindow() {
    50	        super.didMoveToWindow()
    51	        link?.invalidate()
    52	        link = nil
    53	        guard window != nil else { return }
    54	        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
    55	        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
    56	        l.add(to: .main, forMode: .common)
    57	        link = l
    58	    }
    59	
    60	    func shutDown() {
    61	        link?.invalidate()
    62	        link = nil
    63	        observers.forEach { NotificationCenter.default.removeObserver($0) }
    64	        observers = []
    65	        owners = [:]
    66	    }
    67	
    68	    private func letGoOfEverything() {
    69	        owners = [:]
    70	        engine.suspend()
    71	    }
    72	
    73	    override func layoutSubviews() {
    74	        super.layoutSubviews()
    75	        var rects: [UUID: CGRect] = [:]
    76	        for c in engine.layout.controls { rects[c.id] = rect(for: c) }
    77	        engine.rects = rects
    78	        rebuildAccessibility()
    79	    }
    80	
    81	    private func rect(for c: Control) -> CGRect {
    82	        CGRect(x: c.frame.x * bounds.width, y: c.frame.y * bounds.height, width: c.frame.width * bounds.width, height: c.frame.height * bounds.height)
    83	    }
    84	
    85	    /// Only points on a control are the surface's; the rest fall through to SwiftUI, so the exit button and
    86	    /// the chips above it get their taps.
    87	    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    88	        guard bounds.contains(point), !reserved.contains(where: { $0.contains(point) }) else { return false }
    89	        return engine.layout.controls.contains { rect(for: $0).contains(point) }
    90	    }
    91	
    92	    /// The topmost control under a point that is free to take a finger.
    93	    private func control(at p: CGPoint) -> Control? {
    94	        engine.layout.controls.reversed().first { rect(for: $0).contains(p) && !engine.isTouched($0.id) }
    95	    }
    96	
    97	    // MARK: Touches
    98	
    99	    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
   100	        for t in touches {
   101	            let p = t.location(in: self)
   102	            guard let c = control(at: p) else { continue }
   103	            owners[t] = c.id
   104	            engine.began(c.id, at: p, in: rect(for: c), time: t.timestamp)
   105	        }
   106	    }
   107	
   108	    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
   109	        for t in touches {
   110	            guard let id = owners[t], let c = engine.layout.control(id) else { continue }
   111	            engine.moved(id, to: t.preciseLocation(in: self), in: rect(for: c))
   112	        }
   113	    }
   114	
   115	    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
   116	    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }
   117	
   118	    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
   119	        for t in touches {
   120	            guard let id = owners.removeValue(forKey: t) else { continue }
   121	            engine.ended(id, at: t.location(in: self), time: t.timestamp, cancelled: cancelled)
   122	        }
   123	    }
   124	
   125	    @objc private func step(_ l: CADisplayLink) {
   126	        let dt = lastFrame == 0 ? l.duration : l.timestamp - lastFrame
   127	        lastFrame = l.timestamp
   128	        if let o = window?.windowScene?.effectiveGeometry.interfaceOrientation { engine.interfaceOrientation = o }
   129	        engine.frame(dt: dt)
   130	    }
   131	
   132	    // MARK: VoiceOver
   133	
   134	    /// One element per control, each labelled and open to direct touch, so a VoiceOver user can hold and
   135	    /// drag controls as anyone else does, or double tap a button for one press.
   136	    private func rebuildAccessibility() {
   137	        elements = engine.layout.controls.map { c in
   138	            let e = ControlElement(accessibilityContainer: self)
   139	            e.accessibilityLabel = c.label
   140	            e.accessibilityFrameInContainerSpace = rect(for: c)
   141	            let id = c.id
   142	            switch c.kind {
   143	            case .button(let b):
   144	                e.accessibilityValue = b.action.summaryForSpeech
   145	                e.accessibilityTraits = [.button, .allowsDirectInteraction]
   146	            case .clickRegion(let cr):
   147	                e.accessibilityValue = cr.summary
   148	                e.accessibilityTraits = [.button, .allowsDirectInteraction]
   149	            case .slider(let s):
   150	                e.accessibilityValue = s.binding.name
   151	                e.accessibilityTraits = [.adjustable, .allowsDirectInteraction]
   152	                e.onAdjust = { [weak self] up in self?.engine.adjust(id, up: up) }
   153	            case .tiltStick:
   154	                e.accessibilityHint = "Tilt the phone to steer. Double tap to recentre."
   155	                e.accessibilityTraits = [.allowsDirectInteraction]
   156	            case .joystick(let s):
   157	                e.accessibilityValue = c.summary
   158	                e.accessibilityHint = s.drives == .keys ? "Drag to press the keys." : "Drag to move the pointer."
   159	                e.accessibilityTraits = [.allowsDirectInteraction]
   160	            case .touchRegion, .scrollRegion:
   161	                e.accessibilityValue = c.summary
   162	                e.accessibilityTraits = [.allowsDirectInteraction]
   163	            }
   164	            e.onActivate = { [weak self] in self?.engine.activate(id) ?? false }
   165	            return e
   166	        }
   167	    }
   168	
   169	    override var accessibilityElements: [Any]? {
   170	        get { elements }
   171	        set {}
   172	    }
   173	}
   174	
   175	final class ControlElement: UIAccessibilityElement {
   176	    var onActivate: (() -> Bool)?
   177	    var onAdjust: ((Bool) -> Void)?
   178	
   179	    override func accessibilityActivate() -> Bool { onActivate?() ?? false }
   180	    override func accessibilityIncrement() { onAdjust?(true) }
   181	    override func accessibilityDecrement() { onAdjust?(false) }
   182	}
   183	
   184	extension ControlAction {
   185	    /// What VoiceOver says a button sends: "Option Command P".
   186	    var summaryForSpeech: String {
   187	        func say(_ k: FerryKit.KeyPress) -> String {
   188	            var parts: [String] = []
   189	            if k.modifiers.contains(.control) { parts.append("Control") }
   190	            if k.modifiers.contains(.option) { parts.append("Option") }
   191	            if k.modifiers.contains(.shift) { parts.append("Shift") }
   192	            if k.modifiers.contains(.command) { parts.append("Command") }
   193	            parts.append(KeyCode.spokenName(for: k.code))
   194	            return parts.joined(separator: " ")
   195	        }
   196	        switch self {
   197	        case .key(let k): return say(k)
   198	        case .combo(let codes): return codes.map { KeyCode.spokenName(for: $0) }.joined(separator: " plus ")
   199	        case .sequence(let steps): return steps.map { say($0.key) }.joined(separator: ", then ")
   200	        case .ferry(let f): return f.title
   201	        }
   202	    }
   203	}
     1	import SwiftUI
     2	import UIKit
     3	import FerryKit
     4	
     5	/// A layout playing full screen (PRD screen 10): the layout's ground, its controls, the floating exit
     6	/// button top left, and the connection and timer chips top right.
     7	struct LayoutPlayView: View {
     8	    let layout: FerryLayout
     9	    @State private var engine: PlayEngine
    10	    @State private var chipsRect: CGRect = .zero
    11	    @State private var noteRect: CGRect = .zero
    12	    @Environment(AppModel.self) private var model
    13	    @Environment(\.scenePhase) private var phase
    14	
    15	    init(layout: FerryLayout) {
    16	        self.layout = layout
    17	        _engine = State(initialValue: PlayEngine(layout: layout))
    18	    }
    19	
    20	    private var theme: LayoutTheme { LayoutTheme(background: layout.background) }
    21	
    22	    /// Where the floating SwiftUI controls sit, with a margin, so the touch surface leaves them alone.
    23	    private var reserved: [CGRect] {
    24	        let s = CGFloat(layout.exitButton.size)
    25	        var r = [CGRect(x: 0, y: 0, width: s + 18, height: s + 14), chipsRect.insetBy(dx: -6, dy: -6)]
    26	        if noteRect != .zero, model.connection?.controlledBy != nil { r.append(noteRect) }
    27	        return r
    28	    }
    29	
    30	    var body: some View {
    31	        GeometryReader { geo in
    32	            let size = geo.size
    33	            ZStack(alignment: .topLeading) {
    34	                ForEach(layout.controls) { c in
    35	                    let r = CGRect(x: c.frame.x * size.width, y: c.frame.y * size.height,
    36	                                   width: c.frame.width * size.width, height: c.frame.height * size.height)
    37	                    ControlFace(control: c, theme: theme, size: r.size, live: engine.live[c.id])
    38	                        .position(x: r.midX, y: r.midY)
    39	                }
    40	                // The surface's own accessibility elements label each control and allow direct touch.
    41	                PlaySurfaceView(engine: engine, reserved: reserved)
    42	                    .frame(width: size.width, height: size.height)
    43	                ExitButton(settings: layout.exitButton, theme: theme) { LayoutStage.dismiss() }
    44	                    .padding(.leading, 6).padding(.top, 4)
    45	                PlayChips(layout: layout, theme: theme)
    46	                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("play")) } action: { chipsRect = $0 }
    47	                    .frame(maxWidth: .infinity, alignment: .trailing)
    48	                    .padding(.trailing, 6).padding(.top, 4)
    49	                if let c = model.connection, c.state == .connected, !c.canSendInput {
    50	                    PlayBlockedNote(connection: c, theme: theme)
    51	                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("play")) } action: { noteRect = $0 }
    52	                        .onDisappear { noteRect = .zero }
    53	                        .frame(maxWidth: .infinity, maxHeight: .infinity)
    54	                }
    55	            }
    56	            .coordinateSpace(.named("play"))
    57	        }
    58	        .background { WeaveBackground().ignoresSafeArea() }
    59	        .environment(\.palette, theme.palette)
    60	        .preferredColorScheme(theme.dark ? .dark : .light)
    61	        .persistentSystemOverlays(.hidden)
    62	        .onAppear {
    63	            UIApplication.shared.isIdleTimerDisabled = true
    64	            engine.start()
    65	        }
    66	        .onDisappear {
    67	            engine.stop()
    68	            UIApplication.shared.isIdleTimerDisabled = false
    69	        }
    70	        .onChange(of: phase) { _, p in
    71	            if p == .active { engine.resume() } else { engine.suspend() }
    72	        }
    73	    }
    74	}
    75	
    76	/// The way out (LAY-9): the Ferry mark in a square, faded to its resting opacity after a delay. When faded,
    77	/// the first tap wakes it and the second exits, so a stray thumb in a game does not end play.
    78	struct ExitButton: View {
    79	    let settings: ExitButtonSettings
    80	    let theme: LayoutTheme
    81	    let exit: () -> Void
    82	    @State private var awake = true
    83	    @State private var wakes = 0
    84	    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    85	
    86	    var body: some View {
    87	        let s = CGFloat(settings.size)
    88	        Button {
    89	            if awake { exit() } else { wake() }
    90	        } label: {
    91	            FerryMark()
    92	                .stroke(theme.ink, style: StrokeStyle(lineWidth: max(1.4, s * 0.036), lineCap: .round))
    93	                .frame(width: s * 0.68, height: s * 0.68 / FerryMark.aspect)
    94	                .frame(width: s, height: s)
    95	                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(theme.capFill.opacity(0.6)))
    96	                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(theme.regionEdge, lineWidth: 1))
    97	                .contentShape(Rectangle())
    98	        }
    99	        .buttonStyle(.plain)
   100	        .opacity(awake ? 1 : settings.restingOpacity)
   101	        .accessibilityLabel("Exit layout")
   102	        .accessibilityAction { exit() }
   103	        .task(id: wakes) {
   104	            // After a wake it stays up long enough for the second tap.
   105	            let delay = wakes == 0 ? settings.fadeDelay : max(settings.fadeDelay, 2)
   106	            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
   107	            guard !Task.isCancelled else { return }
   108	            withAnimation(reduceMotion || delay == 0 ? nil : .easeOut(duration: 0.6)) { awake = false }
   109	        }
   110	    }
   111	
   112	    private func wake() {
   113	        withAnimation(reduceMotion ? nil : Tok.feedback) { awake = true }
   114	        wakes += 1
   115	    }
   116	}
   117	
   118	/// Connection, and the presentation timer when the layout shows one. Connection state lives here while
   119	/// the top band is hidden.
   120	struct PlayChips: View {
   121	    let layout: FerryLayout
   122	    let theme: LayoutTheme
   123	    @Environment(AppModel.self) private var model
   124	
   125	    var body: some View {
   126	        HStack(spacing: 8) {
   127	            if layout.showsTimer { PlayTimer(theme: theme) }
   128	            if let c = model.connection {
   129	                HStack(spacing: 6) {
   130	                    StatusDot(state: c.dotState)
   131	                    Text(c.statusWord ?? c.welcome?.hostName ?? c.mac.name)
   132	                        .font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(theme.ink).lineLimit(1)
   133	                }
   134	                .padding(.horizontal, 10).frame(height: 32)
   135	                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(theme.regionEdge, lineWidth: 1))
   136	                .accessibilityElement(children: .combine)
   137	                .accessibilityLabel("Mac: \(c.welcome?.hostName ?? c.mac.name), \(c.statusWord ?? "connected")")
   138	            }
   139	        }
   140	    }
   141	}
   142	
   143	/// Elapsed time for a talk. Tap to pause or resume; touch and hold to start again from zero.
   144	struct PlayTimer: View {
   145	    let theme: LayoutTheme
   146	    @State private var started = Date()
   147	    @State private var pausedAt: Date?
   148	
   149	    var body: some View {
   150	        TimelineView(.periodic(from: .now, by: 1)) { ctx in
   151	            let elapsed = (pausedAt ?? ctx.date).timeIntervalSince(started)
   152	            HStack(spacing: 6) {
   153	                Image(systemName: pausedAt == nil ? "timer" : "pause").font(.system(size: 11, weight: .medium))
   154	                Text(Self.format(elapsed)).font(Tok.sans(12.5, medium: true, fixed: true)).monospacedDigit()
   155	            }
   156	            .foregroundStyle(theme.ink)
   157	            .padding(.horizontal, 10).frame(height: 32)
   158	            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(theme.regionEdge, lineWidth: 1))
   159	            .contentShape(Rectangle())
   160	            .accessibilityElement()
   161	            .accessibilityLabel("Timer")
   162	            .accessibilityValue(Self.spoken(elapsed) + (pausedAt == nil ? "" : ", paused"))
   163	            .accessibilityHint("Double tap to pause or resume.")
   164	        }
   165	        .onTapGesture { toggle() }
   166	        .onLongPressGesture(minimumDuration: 0.6) {
   167	            started = Date()
   168	            pausedAt = nil
   169	            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
   170	        }
   171	        .accessibilityAction { toggle() }
   172	    }
   173	
   174	    private func toggle() {
   175	        if let p = pausedAt {
   176	            started = started.addingTimeInterval(Date().timeIntervalSince(p))
   177	            pausedAt = nil
   178	        } else {
   179	            pausedAt = Date()
   180	        }
   181	    }
   182	
   183	    static func format(_ t: TimeInterval) -> String {
   184	        let s = max(Int(t), 0)
   185	        return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
   186	    }
   187	
   188	    static func spoken(_ t: TimeInterval) -> String {
   189	        let s = max(Int(t), 0)
   190	        return "\(s / 60) minutes \(s % 60) seconds"
   191	    }
   192	}
   193	
   194	/// Why nothing reaches the Mac right now, over the layout.
   195	struct PlayBlockedNote: View {
   196	    let connection: MacConnection
   197	    let theme: LayoutTheme
   198	
   199	    var body: some View {
   200	        VStack(spacing: 10) {
   201	            if let other = connection.controlledBy {
   202	                Text("\(other) is in control").font(Tok.serif(22, fixed: true))
   203	                Button("Take over") { connection.perform(.takeOver) }.buttonStyle(LoomButtonStyle(height: 40)).frame(width: 160)
   204	            } else if connection.paused {
   205	                Text("Paused at the Mac").font(Tok.serif(22, fixed: true))
   206	                Text("Press ⌃⌥⌘P on the Mac to resume.").font(Tok.sans(13, fixed: true))
   207	            } else {
   208	                Text("This phone is a remote only").font(Tok.serif(22, fixed: true))
   209	                Text("Keys and pointer are off for it in Ferry Host's settings.").font(Tok.sans(13, fixed: true)).multilineTextAlignment(.center)
   210	            }
   211	        }
   212	        .foregroundStyle(theme.palette.head)
   213	        .padding(20)
   214	        .glass()
   215	        .frame(maxWidth: 360)
   216	        .allowsHitTesting(connection.controlledBy != nil)
   217	    }
   218	}
     1	import SwiftUI
     2	import UIKit
     3	import FerryKit
     4	
     5	/// Presents a playing layout or the editor full screen, over the bottom bar and the top band, turned to the
     6	/// layout's orientation (LAY-15).
     7	///
     8	/// It is a UIKit presentation rather than a SwiftUI cover so the presented screen can own the orientation,
     9	/// hide the home indicator, and defer the system's edge gestures while a game is held.
    10	@MainActor
    11	enum LayoutStage {
    12	    enum Kind: Equatable {
    13	        case play(UUID)
    14	        case edit(UUID)
    15	    }
    16	
    17	    private static weak var current: StageController?
    18	    /// The orientation the app had before the stage turned it, to turn back to afterwards.
    19	    private static var before: UIInterfaceOrientation?
    20	
    21	    static var kind: Kind? { current?.kind }
    22	
    23	    static func show(_ kind: Kind, orientation: LayoutOrientation, @ViewBuilder content: () -> some View) {
    24	        if let c = current {
    25	            // Already on stage: swap what it shows.
    26	            c.kind = kind
    27	            c.rootView = AnyView(StageRoot(playing: kind.isPlay) { content() })
    28	            c.orient(orientation)
    29	            return
    30	        }
    31	        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
    32	                .first(where: { $0.activationState == .foregroundActive }) ?? UIApplication.shared.connectedScenes.first as? UIWindowScene,
    33	              let window = scene.windows.first(where: \.isKeyWindow) ?? scene.windows.first,
    34	              var top = window.rootViewController else { return }
    35	        while let p = top.presentedViewController, !p.isBeingDismissed { top = p }
    36	        // Only a layout that turns the screen turns it back; "Either" follows the phone throughout.
    37	        before = orientation == .any ? nil : scene.effectiveGeometry.interfaceOrientation
    38	        let vc = StageController(rootView: AnyView(StageRoot(playing: kind.isPlay) { content() }))
    39	        vc.kind = kind
    40	        vc.mask = StageController.mask(for: orientation)
    41	        vc.modalPresentationStyle = .fullScreen
    42	        vc.modalTransitionStyle = .crossDissolve
    43	        current = vc
    44	        top.present(vc, animated: true) { vc.orient(orientation) }
    45	    }
    46	
    47	    /// Turns the stage to a new orientation while editing.
    48	    static func orient(_ o: LayoutOrientation) {
    49	        current?.orient(o)
    50	    }
    51	
    52	    static func dismiss() {
    53	        guard let c = current else { return }
    54	        current = nil
    55	        let presenter = c.presentingViewController
    56	        let scene = c.view.window?.windowScene
    57	        let back = before
    58	        before = nil
    59	        c.dismiss(animated: true) {
    60	            presenter?.setNeedsUpdateOfSupportedInterfaceOrientations()
    61	            // A one-time request, not a lock: turning the phone afterwards rotates the app as usual.
    62	            if let scene, let back, back != .unknown, scene.effectiveGeometry.interfaceOrientation != back {
    63	                scene.requestGeometryUpdate(.iOS(interfaceOrientations: back.mask)) { _ in }
    64	            }
    65	        }
    66	    }
    67	}
    68	
    69	extension UIInterfaceOrientation {
    70	    var mask: UIInterfaceOrientationMask {
    71	        switch self {
    72	        case .landscapeLeft: .landscapeLeft
    73	        case .landscapeRight: .landscapeRight
    74	        case .portraitUpsideDown: .portraitUpsideDown
    75	        default: .portrait
    76	        }
    77	    }
    78	}
    79	
    80	extension LayoutStage.Kind {
    81	    var isPlay: Bool { if case .play = self { true } else { false } }
    82	}
    83	
    84	final class StageController: UIHostingController<AnyView> {
    85	    var kind: LayoutStage.Kind = .play(UUID()) {
    86	        didSet {
    87	            setNeedsUpdateOfHomeIndicatorAutoHidden()
    88	            setNeedsUpdateOfScreenEdgesDeferringSystemGestures()
    89	            setNeedsStatusBarAppearanceUpdate()
    90	        }
    91	    }
    92	    var mask: UIInterfaceOrientationMask = .allButUpsideDown
    93	
    94	    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { mask }
    95	    override var prefersHomeIndicatorAutoHidden: Bool { kind.isPlay }
    96	    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { kind.isPlay ? .all : [] }
    97	    override var prefersStatusBarHidden: Bool { kind.isPlay }
    98	
    99	    static func mask(for o: LayoutOrientation) -> UIInterfaceOrientationMask {
   100	        switch o {
   101	        case .portrait: .portrait
   102	        case .landscape: .landscape
   103	        case .any: UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
   104	        }
   105	    }
   106	
   107	    func orient(_ o: LayoutOrientation) {
   108	        mask = Self.mask(for: o)
   109	        setNeedsUpdateOfSupportedInterfaceOrientations()
   110	        guard o != .any, let scene = view.window?.windowScene else { return }
   111	        scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
   112	    }
   113	}
   114	
   115	/// The app's environment on stage: the model, and the palette the person chose.
   116	struct StageRoot<Content: View>: View {
   117	    var playing: Bool
   118	    @ViewBuilder var content: Content
   119	    @Environment(\.colorScheme) private var scheme
   120	
   121	    var body: some View {
   122	        let palette = AppModel.shared.settings.appearance.palette(for: scheme)
   123	        content
   124	            .environment(AppModel.shared)
   125	            .environment(\.palette, palette)
   126	            .tint(palette.head)
   127	            .preferredColorScheme(playing ? nil : (palette.isNight ? .dark : .light))
   128	    }
   129	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'typealias FerryLayout|struct FerryLayout|FerryLayout' FerryKit Ferry | head -80; nl -ba Ferry/Modes/Layouts/LayoutLibrary.swift | sed -n '1,280p'; nl -ba Ferry/Modes/Layouts/LayoutsView.swift | sed -n '1,220p'" in /Users/hatim/Desktop/ferry
 succeeded in 1ms:
Ferry/Modes/Layouts/PlayEngine.swift:13:    let layout: FerryLayout
Ferry/Modes/Layouts/PlayEngine.swift:56:    init(layout: FerryLayout) {
Ferry/Modes/Layouts/LayoutPlayView.swift:8:    let layout: FerryLayout
Ferry/Modes/Layouts/LayoutPlayView.swift:15:    init(layout: FerryLayout) {
Ferry/Modes/Layouts/LayoutPlayView.swift:121:    let layout: FerryLayout
Ferry/Modes/Layouts/LayoutEditor.swift:7:    var layout: FerryLayout
Ferry/Modes/Layouts/LayoutEditor.swift:13:    private(set) var undoStack: [FerryLayout] = []
Ferry/Modes/Layouts/LayoutEditor.swift:14:    private(set) var redoStack: [FerryLayout] = []
Ferry/Modes/Layouts/LayoutEditor.swift:21:    init(layout: FerryLayout) {
Ferry/Modes/Layouts/LayoutEditor.swift:40:    func edit(_ key: String? = nil, _ change: (inout FerryLayout) -> Void) {
Ferry/Modes/Layouts/LayoutEditor.swift:55:    func live(_ change: (inout FerryLayout) -> Void) {
Ferry/Modes/Layouts/LayoutEditor.swift:59:    func commit(from snapshot: FerryLayout) {
Ferry/Modes/Layouts/LayoutEditor.swift:66:    private func push(_ l: FerryLayout) {
Ferry/Modes/Layouts/LayoutEditor.swift:120:    func setting<T>(_ kp: WritableKeyPath<FerryLayout, T>, key: String?) -> Binding<T> {
Ferry/Modes/Layouts/LayoutEditor.swift:226:    init(layout: FerryLayout) {
Ferry/Modes/Layouts/LayoutEditor.swift:386:    @State private var snapshot: FerryLayout?
Ferry/Modes/Layouts/LayoutTheme.swift:261:    let layout: FerryLayout
Ferry/Modes/Layouts/LayoutTheme.swift:293:typealias FerryLayout = FerryKit.Layout
Ferry/Modes/Layouts/LayoutPickers.swift:355:            if linkedNow { linked.removeAll { $0 == id } } else if linked.count < FerryLayout.maxLinkedApps { linked.append(id) }
Ferry/Modes/Layouts/LayoutLibrary.swift:7:    static let ferryLayout = UTType(filenameExtension: FerryLayout.fileExtension, conformingTo: .json) ?? .json
Ferry/Modes/Layouts/LayoutLibrary.swift:16:    private(set) var layouts: [FerryLayout] = []
Ferry/Modes/Layouts/LayoutLibrary.swift:53:            for l in FerryLayout.starters { write(l) }
Ferry/Modes/Layouts/LayoutLibrary.swift:57:        var list: [FerryLayout] = []
Ferry/Modes/Layouts/LayoutLibrary.swift:58:        for f in files where f.pathExtension == FerryLayout.fileExtension {
Ferry/Modes/Layouts/LayoutLibrary.swift:59:            guard let data = try? Data(contentsOf: f), let l = try? FerryLayout.decode(data) else { continue }
Ferry/Modes/Layouts/LayoutLibrary.swift:67:    private func sorted(_ list: [FerryLayout]) -> [FerryLayout] {
Ferry/Modes/Layouts/LayoutLibrary.swift:68:        let starterOrder = FerryLayout.starters.map(\.id)
Ferry/Modes/Layouts/LayoutLibrary.swift:81:    private func write(_ l: FerryLayout) -> Bool {
Ferry/Modes/Layouts/LayoutLibrary.swift:92:    func save(_ layout: FerryLayout) {
Ferry/Modes/Layouts/LayoutLibrary.swift:105:    func duplicate(_ l: FerryLayout) -> FerryLayout {
Ferry/Modes/Layouts/LayoutLibrary.swift:111:    func layout(_ id: UUID) -> FerryLayout? { layouts.first { $0.id == id } }
Ferry/Modes/Layouts/LayoutLibrary.swift:113:    var missingStarters: [FerryLayout] { FerryLayout.starters.filter { s in !layouts.contains { $0.id == s.id } } }
Ferry/Modes/Layouts/LayoutLibrary.swift:121:    func importFile(at url: URL) -> FerryLayout? {
Ferry/Modes/Layouts/LayoutLibrary.swift:125:            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > FerryLayout.maxFileBytes {
Ferry/Modes/Layouts/LayoutLibrary.swift:128:            var l = try FerryLayout.decode(try Data(contentsOf: url))
Ferry/Modes/Layouts/LayoutLibrary.swift:158:    func play(_ l: FerryLayout) {
Ferry/Modes/Layouts/LayoutLibrary.swift:164:    func edit(_ l: FerryLayout) {
Ferry/Modes/Layouts/LayoutLibrary.swift:206:    func linked(to bundleID: String) -> FerryLayout? {
Ferry/Modes/Layouts/LayoutLibrary.swift:208:        return candidates.first { !FerryLayout.isStarter($0.id) } ?? candidates.first
Ferry/Modes/Layouts/LayoutLibrary.swift:214:    let layout: FerryLayout
Ferry/Modes/Layouts/LayoutsView.swift:11:    @State private var confirmDelete: FerryLayout?
Ferry/Modes/Layouts/LayoutsView.swift:83:            Text(confirmDelete.map { FerryLayout.isStarter($0.id) ? "You can add the starter back from this list." : "This cannot be undone." } ?? "")
Ferry/Modes/Layouts/LayoutsView.swift:87:    private func isLinkedToFront(_ l: FerryLayout) -> Bool {
Ferry/Modes/Layouts/LayoutsView.swift:94:        let l = FerryLayout(name: n == 0 ? "My layout" : "My layout \(n + 1)", background: .paper, orientation: .portrait)
Ferry/Modes/Layouts/LayoutsView.swift:101:    let layout: FerryLayout
     1	import SwiftUI
     2	import UniformTypeIdentifiers
     3	import FerryKit
     4	
     5	extension UTType {
     6	    /// `.ferrylayout`: JSON underneath (LAY-12).
     7	    static let ferryLayout = UTType(filenameExtension: FerryLayout.fileExtension, conformingTo: .json) ?? .json
     8	}
     9	
    10	/// The phone's layouts: JSON files in Documents/Layouts, one per layout (PRD section 9), the starters among
    11	/// them, and the watcher that opens a linked layout when its app comes to the front on the Mac (LAY-18).
    12	@MainActor @Observable
    13	final class LayoutLibrary {
    14	    static let shared = LayoutLibrary()
    15	
    16	    private(set) var layouts: [FerryLayout] = []
    17	    /// Open linked layouts whenever their app comes to the front, not only while Layouts is open. On by default.
    18	    var autoOpen: Bool = UserDefaults.standard.object(forKey: "layoutsAutoOpen") as? Bool ?? true {
    19	        didSet { UserDefaults.standard.set(autoOpen, forKey: "layoutsAutoOpen") }
    20	    }
    21	    /// Names of Mac apps by bundle ID, learned from the Mac, for "Opens with".
    22	    private(set) var appNames: [String: String] = [:]
    23	
    24	    @ObservationIgnored private var created: [UUID: Date] = [:]
    25	    @ObservationIgnored private var lastFrontApp: String?
    26	    @ObservationIgnored private var watching = false
    27	
    28	    static let knownApps: [String: String] = [
    29	        "com.apple.iWork.Keynote": "Keynote", "com.microsoft.Powerpoint": "PowerPoint",
    30	        "com.apple.QuickTimePlayerX": "QuickTime Player", "org.videolan.vlc": "VLC", "com.colliderli.iina": "IINA",
    31	        "com.apple.Safari": "Safari", "com.google.Chrome": "Chrome", "com.apple.Music": "Music", "com.spotify.client": "Spotify",
    32	    ]
    33	
    34	    private init() {
    35	        if let d = UserDefaults.standard.dictionary(forKey: "layoutAppNames") as? [String: String] { appNames = d }
    36	        load()
    37	    }
    38	
    39	    var directory: URL {
    40	        URL.documentsDirectory.appending(path: "Layouts", directoryHint: .isDirectory)
    41	    }
    42	
    43	    private func url(for id: UUID) -> URL {
    44	        directory.appending(path: "\(id.uuidString).\(Layout.fileExtension)")
    45	    }
    46	
    47	    // MARK: Files
    48	
    49	    func load() {
    50	        let fm = FileManager.default
    51	        try? fm.createDirectory(at: directory, withIntermediateDirectories: true)
    52	        if !UserDefaults.standard.bool(forKey: "layoutsSeeded") {
    53	            for l in FerryLayout.starters { write(l) }
    54	            UserDefaults.standard.set(true, forKey: "layoutsSeeded")
    55	        }
    56	        let files = (try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.creationDateKey])) ?? []
    57	        var list: [FerryLayout] = []
    58	        for f in files where f.pathExtension == FerryLayout.fileExtension {
    59	            guard let data = try? Data(contentsOf: f), let l = try? FerryLayout.decode(data) else { continue }
    60	            list.append(l)
    61	            created[l.id] = (try? f.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
    62	        }
    63	        layouts = sorted(list)
    64	    }
    65	
    66	    /// Starters first in their own order, then yours in the order you made them.
    67	    private func sorted(_ list: [FerryLayout]) -> [FerryLayout] {
    68	        let starterOrder = FerryLayout.starters.map(\.id)
    69	        return list.sorted { a, b in
    70	            let ia = starterOrder.firstIndex(of: a.id), ib = starterOrder.firstIndex(of: b.id)
    71	            switch (ia, ib) {
    72	            case let (x?, y?): return x < y
    73	            case (_?, nil): return true
    74	            case (nil, _?): return false
    75	            case (nil, nil): return (created[a.id] ?? .distantPast, a.name) < (created[b.id] ?? .distantPast, b.name)
    76	            }
    77	        }
    78	    }
    79	
    80	    @discardableResult
    81	    private func write(_ l: FerryLayout) -> Bool {
    82	        do {
    83	            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    84	            try l.fileData().write(to: url(for: l.id), options: .atomic)
    85	            return true
    86	        } catch {
    87	            AppModel.shared.notice = "Ferry could not save \(l.name)."
    88	            return false
    89	        }
    90	    }
    91	
    92	    func save(_ layout: FerryLayout) {
    93	        let l = layout.clamped()
    94	        guard write(l) else { return }
    95	        if created[l.id] == nil { created[l.id] = Date() }
    96	        if let i = layouts.firstIndex(where: { $0.id == l.id }) { layouts[i] = l } else { layouts = sorted(layouts + [l]) }
    97	    }
    98	
    99	    func delete(_ id: UUID) {
   100	        try? FileManager.default.removeItem(at: url(for: id))
   101	        layouts.removeAll { $0.id == id }
   102	    }
   103	
   104	    @discardableResult
   105	    func duplicate(_ l: FerryLayout) -> FerryLayout {
   106	        let copy = l.duplicated()
   107	        save(copy)
   108	        return copy
   109	    }
   110	
   111	    func layout(_ id: UUID) -> FerryLayout? { layouts.first { $0.id == id } }
   112	
   113	    var missingStarters: [FerryLayout] { FerryLayout.starters.filter { s in !layouts.contains { $0.id == s.id } } }
   114	
   115	    func restoreStarters() {
   116	        for s in missingStarters { save(s) }
   117	    }
   118	
   119	    /// Reads a `.ferrylayout` from Files or another app. A layout whose ID is already here arrives as a new one.
   120	    @discardableResult
   121	    func importFile(at url: URL) -> FerryLayout? {
   122	        let scoped = url.startAccessingSecurityScopedResource()
   123	        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
   124	        do {
   125	            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > FerryLayout.maxFileBytes {
   126	                throw LayoutFileError.tooLarge
   127	            }
   128	            var l = try FerryLayout.decode(try Data(contentsOf: url))
   129	            if layouts.contains(where: { $0.id == l.id }) { l.id = UUID() }
   130	            save(l)
   131	            AppModel.shared.notice = "Added \(l.name)."
   132	            return l
   133	        } catch let e as LayoutFileError {
   134	            AppModel.shared.notice = e.message
   135	        } catch {
   136	            AppModel.shared.notice = "Ferry could not read that file."
   137	        }
   138	        return nil
   139	    }
   140	
   141	    // MARK: App names
   142	
   143	    func appName(_ bundleID: String) -> String {
   144	        appNames[bundleID] ?? Self.knownApps[bundleID] ?? bundleID.components(separatedBy: ".").last ?? bundleID
   145	    }
   146	
   147	    func learn(_ apps: [(String, String)]) {
   148	        var changed = false
   149	        for (id, name) in apps where appNames[id] != name {
   150	            appNames[id] = name
   151	            changed = true
   152	        }
   153	        if changed { UserDefaults.standard.set(appNames, forKey: "layoutAppNames") }
   154	    }
   155	
   156	    // MARK: Play and edit
   157	
   158	    func play(_ l: FerryLayout) {
   159	        LayoutStage.show(.play(l.id), orientation: l.orientation) {
   160	            LayoutPlayView(layout: l).id(l.id)
   161	        }
   162	    }
   163	
   164	    func edit(_ l: FerryLayout) {
   165	        LayoutStage.show(.edit(l.id), orientation: l.orientation) {
   166	            LayoutEditorView(layout: l)
   167	        }
   168	    }
   169	
   170	    // MARK: Linked apps (LAY-18)
   171	
   172	    /// Starts watching the Mac's front app. Safe to call more than once.
   173	    func startWatching() {
   174	        guard !watching else { return }
   175	        watching = true
   176	        lastFrontApp = AppModel.shared.connection?.frontApp?.bundleID
   177	        observe()
   178	    }
   179	
   180	    private func observe() {
   181	        withObservationTracking {
   182	            _ = AppModel.shared.connection?.frontApp?.bundleID
   183	        } onChange: {
   184	            Task { @MainActor in
   185	                LayoutLibrary.shared.frontAppChanged()
   186	                LayoutLibrary.shared.observe()
   187	            }
   188	        }
   189	    }
   190	
   191	    private func frontAppChanged() {
   192	        guard let front = AppModel.shared.connection?.frontApp else { lastFrontApp = nil; return }
   193	        guard front.bundleID != lastFrontApp else { return }
   194	        lastFrontApp = front.bundleID
   195	        learn([(front.bundleID, front.name)])
   196	        guard autoOpen || AppModel.shared.mode == .layouts, AppModel.shared.hasMac else { return }
   197	        // Never pull the editor out from under someone.
   198	        if case .edit? = LayoutStage.kind { return }
   199	        guard let match = linked(to: front.bundleID) else { return }
   200	        if case .play(let playing)? = LayoutStage.kind, playing == match.id { return }
   201	        if AppModel.shared.mode != .layouts { AppModel.shared.mode = .layouts }
   202	        play(match)
   203	    }
   204	
   205	    /// The layout linked to an app: your own layouts before the starters.
   206	    func linked(to bundleID: String) -> FerryLayout? {
   207	        let candidates = layouts.filter { $0.linkedApps.contains(bundleID) }
   208	        return candidates.first { !FerryLayout.isStarter($0.id) } ?? candidates.first
   209	    }
   210	}
   211	
   212	/// A layout as a file to share (LAY-12).
   213	struct LayoutFile: Transferable {
   214	    let layout: FerryLayout
   215	
   216	    static var transferRepresentation: some TransferRepresentation {
   217	        FileRepresentation(exportedContentType: .ferryLayout) { file in
   218	            let dir = FileManager.default.temporaryDirectory.appending(path: "Share/\(UUID().uuidString)", directoryHint: .isDirectory)
   219	            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
   220	            let url = dir.appending(path: file.layout.fileName)
   221	            try file.layout.fileData().write(to: url, options: .atomic)
   222	            return SentTransferredFile(url)
   223	        }
   224	    }
   225	}
     1	import SwiftUI
     2	import UniformTypeIdentifiers
     3	import FerryKit
     4	
     5	/// The Layouts mode (PRD 6.11, screen 9): your layouts and the starters, to play, edit, duplicate, share,
     6	/// import and delete.
     7	struct LayoutsView: View {
     8	    @Environment(AppModel.self) private var model
     9	    @Environment(\.palette) private var palette
    10	    @State private var importing = false
    11	    @State private var confirmDelete: FerryLayout?
    12	
    13	    private var library: LayoutLibrary { .shared }
    14	
    15	    var body: some View {
    16	        @Bindable var library = library
    17	        ScrollView {
    18	            VStack(alignment: .leading, spacing: 0) {
    19	                Eyebrow(text: "Layouts")
    20	                Text("Buttons, sticks and regions for games, talks and films. A layout can open by itself with its app.")
    21	                    .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 8)
    22	                HStack(spacing: 10) {
    23	                    Button { newLayout() } label: { Label("New layout", systemImage: "plus") }
    24	                        .buttonStyle(LoomButtonStyle(height: 44))
    25	                    Button { importing = true } label: { Label("Import", systemImage: "square.and.arrow.down") }
    26	                        .buttonStyle(LoomButtonStyle(kind: .line, height: 44))
    27	                }
    28	                .padding(.top, 16)
    29	
    30	                VStack(spacing: 0) {
    31	                    ForEach(library.layouts) { l in
    32	                        LayoutRow(layout: l, linkedToFront: isLinkedToFront(l),
    33	                                  play: { library.play(l) },
    34	                                  edit: { library.edit(l) },
    35	                                  duplicate: { library.duplicate(l) },
    36	                                  delete: { confirmDelete = l })
    37	                    }
    38	                }
    39	                .padding(.top, 14)
    40	                .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1).padding(.top, 14) }
    41	
    42	                if library.layouts.isEmpty {
    43	                    Text("No layouts here yet. Make one, import a file, or add back the starters.")
    44	                        .font(Tok.sans(14)).foregroundStyle(palette.text).padding(.top, 4)
    45	                }
    46	
    47	                if !library.missingStarters.isEmpty {
    48	                    Button { library.restoreStarters() } label: {
    49	                        Text(library.missingStarters.count == 1 ? "Add back the \(library.missingStarters[0].name) starter" : "Add back the starter layouts")
    50	                            .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head)
    51	                    }
    52	                    .buttonStyle(.plain)
    53	                    .padding(.top, 14)
    54	                }
    55	
    56	                VStack(alignment: .leading, spacing: 4) {
    57	                    Toggle(isOn: $library.autoOpen) {
    58	                        Text("Open linked layouts automatically").font(Tok.sans(15, medium: true)).foregroundStyle(palette.head)
    59	                    }
    60	                    .tint(palette.accent)
    61	                    Text(library.autoOpen
    62	                         ? "When a linked app comes to the front on the Mac, its layout opens, whatever mode Ferry is in."
    63	                         : "Linked layouts open by themselves only while Layouts is open.")
    64	                        .font(Tok.sans(12.5)).foregroundStyle(palette.text.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
    65	                }
    66	                .padding(.top, 26)
    67	            }
    68	            .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 20)
    69	        }
    70	        .scrollIndicators(.hidden)
    71	        .onAppear { library.startWatching() }
    72	        .fileImporter(isPresented: $importing, allowedContentTypes: [.ferryLayout, .json, .data], allowsMultipleSelection: true) { result in
    73	            guard case .success(let urls) = result else { return }
    74	            for u in urls { library.importFile(at: u) }
    75	        }
    76	        .confirmationDialog("Delete \(confirmDelete?.name ?? "")?", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }),
    77	                            titleVisibility: .visible) {
    78	            Button("Delete", role: .destructive) {
    79	                if let l = confirmDelete { library.delete(l.id) }
    80	                confirmDelete = nil
    81	            }
    82	        } message: {
    83	            Text(confirmDelete.map { FerryLayout.isStarter($0.id) ? "You can add the starter back from this list." : "This cannot be undone." } ?? "")
    84	        }
    85	    }
    86	
    87	    private func isLinkedToFront(_ l: FerryLayout) -> Bool {
    88	        guard let front = model.connection?.frontApp?.bundleID else { return false }
    89	        return l.linkedApps.contains(front)
    90	    }
    91	
    92	    private func newLayout() {
    93	        let n = library.layouts.filter { $0.name.hasPrefix("My layout") }.count
    94	        let l = FerryLayout(name: n == 0 ? "My layout" : "My layout \(n + 1)", background: .paper, orientation: .portrait)
    95	        library.save(l)
    96	        library.edit(l)
    97	    }
    98	}
    99	
   100	struct LayoutRow: View {
   101	    let layout: FerryLayout
   102	    let linkedToFront: Bool
   103	    let play: () -> Void
   104	    let edit: () -> Void
   105	    let duplicate: () -> Void
   106	    let delete: () -> Void
   107	    @Environment(\.palette) private var palette
   108	
   109	    private var subtitle: String {
   110	        if !layout.linkedApps.isEmpty {
   111	            return "Opens with " + layout.linkedApps.prefix(3).map { LayoutLibrary.shared.appName($0) }.joined(separator: ", ")
   112	        }
   113	        let n = layout.controls.count
   114	        return "\(n == 1 ? "1 control" : "\(n) controls") · \(layout.orientation.name)"
   115	    }
   116	
   117	    var body: some View {
   118	        HStack(spacing: 12) {
   119	            Button(action: play) {
   120	                HStack(spacing: 12) {
   121	                    LayoutThumbnail(layout: layout)
   122	                    VStack(alignment: .leading, spacing: 2) {
   123	                        HStack(spacing: 6) {
   124	                            Text(layout.name).font(Tok.sans(15, medium: true)).foregroundStyle(palette.head).lineLimit(1)
   125	                            if layout.locked { Icon(name: "lock", size: 12).foregroundStyle(palette.quiet).accessibilityLabel("Locked") }
   126	                        }
   127	                        Text(subtitle).font(Tok.sans(12.5)).foregroundStyle(palette.quiet).lineLimit(1)
   128	                    }
   129	                    Spacer(minLength: 4)
   130	                    if linkedToFront {
   131	                        Text("IN FRONT").font(Tok.sans(10, medium: true, fixed: true)).tracking(1.2).foregroundStyle(palette.head)
   132	                            .padding(.horizontal, 7).padding(.vertical, 4)
   133	                            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line))
   134	                            .accessibilityLabel("Its app is in front on the Mac")
   135	                    }
   136	                }
   137	                .contentShape(Rectangle())
   138	            }
   139	            .buttonStyle(.plain)
   140	            .accessibilityLabel("Play \(layout.name)")
   141	            .accessibilityHint(subtitle)
   142	
   143	            Menu {
   144	                Button(action: play) { Label("Play", systemImage: "play") }
   145	                Button(action: edit) { Label(layout.locked ? "Open in the editor" : "Edit", systemImage: "slider.horizontal.3") }
   146	                Button(action: duplicate) { Label("Duplicate", systemImage: "plus.square.on.square") }
   147	                ShareLink(item: LayoutFile(layout: layout), preview: SharePreview(layout.name, image: Image(systemName: "gamecontroller"))) {
   148	                    Label("Share", systemImage: "square.and.arrow.up")
   149	                }
   150	                Divider()
   151	                Button(role: .destructive, action: delete) { Label("Delete", systemImage: "trash") }
   152	            } label: {
   153	                Icon(name: "ellipsis", size: 18).foregroundStyle(palette.head).frame(width: 40, height: 40).glass()
   154	            }
   155	            .accessibilityLabel("More for \(layout.name)")
   156	        }
   157	        .padding(.vertical, 8)
   158	        .frame(minHeight: 72)
   159	        .overlay(alignment: .bottom) { Rectangle().fill(palette.line).frame(height: 1) }
   160	        .contextMenu {
   161	            Button(action: play) { Label("Play", systemImage: "play") }
   162	            Button(action: edit) { Label("Edit", systemImage: "slider.horizontal.3") }
   163	            Button(action: duplicate) { Label("Duplicate", systemImage: "plus.square.on.square") }
   164	            Button(role: .destructive, action: delete) { Label("Delete", systemImage: "trash") }
   165	        }
   166	    }
   167	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Input/Injector.swift | sed -n '1,360p'; nl -ba FerryKit/Sources/FerryKit/Wire/Input.swift | sed -n '1,200p'; rg -n 'heldKeys|heartbeat|button\\(|key\\(' Ferry/Connection/MacConnection.swift FerryHost/Session/ControlSession.swift FerryHost/Input/Injector.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import CoreGraphics
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Turns phone input into CGEvents on this Mac.
     7	///
     8	/// Events are posted at the session tap from a private event source, so they never reset the hardware idle
     9	/// counter that "local input wins" watches (measured on this Mac, PRD section 9). All work runs on one serial
    10	/// queue, in the order the phone sent it.
    11	final class Injector: @unchecked Sendable {
    12	    let queue = DispatchQueue(label: "ferry.host.injector", qos: .userInteractive)
    13	    private let source: CGEventSource?
    14	    let layout = KeyboardLayoutMap()
    15	
    16	    // Pointer state (queue-confined).
    17	    private var position: CGPoint
    18	    private var buttonsDown: Set<MouseButton> = []
    19	    private var lastClick: (button: MouseButton, time: TimeInterval, point: CGPoint, count: Int)?
    20	    // Keyboard state (queue-confined).
    21	    private var modifiersFromKeys: CGEventFlags = []
    22	    private var keysDown: Set<UInt16> = []
    23	    private var repeatTimer: DispatchSourceTimer?
    24	    private var repeatingKey: UInt16?
    25	
    26	    /// Time of the last event posted at the HID tap (media keys), so local-input detection can ignore it.
    27	    let lastHIDPost = Mutex<TimeInterval>(0)
    28	    /// Time of the last event Ferry posted anywhere.
    29	    let lastPost = Mutex<TimeInterval>(0)
    30	    /// Time Ferry last typed text, so its own caret moves do not end a typing epoch.
    31	    let lastText = Mutex<TimeInterval>(0)
    32	
    33	    init() {
    34	        source = CGEventSource(stateID: .privateState)
    35	        position = CGEvent(source: nil)?.location ?? .zero
    36	    }
    37	
    38	    // MARK: Pointer
    39	
    40	    /// Moves the pointer by a delta in points; with `raw`, the deltas also travel unclamped for games.
    41	    func move(dx: Double, dy: Double, raw: Bool, modifiers: CGEventFlags) {
    42	        let bounds = Injector.desktopBounds()
    43	        var p = currentPosition()
    44	        p.x = min(max(p.x + dx, bounds.minX), bounds.maxX - 1)
    45	        p.y = min(max(p.y + dy, bounds.minY), bounds.maxY - 1)
    46	        position = p
    47	        let type: CGEventType
    48	        let button: CGMouseButton
    49	        if buttonsDown.contains(.left) { type = .leftMouseDragged; button = .left }
    50	        else if buttonsDown.contains(.right) { type = .rightMouseDragged; button = .right }
    51	        else if buttonsDown.contains(.middle) { type = .otherMouseDragged; button = .center }
    52	        else { type = .mouseMoved; button = .left }
    53	        guard let e = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: button) else { return }
    54	        e.setIntegerValueField(.mouseEventDeltaX, value: Int64(dx.rounded()))
    55	        e.setIntegerValueField(.mouseEventDeltaY, value: Int64(dy.rounded()))
    56	        e.setDoubleValueField(.mouseEventDeltaX, value: dx)
    57	        e.setDoubleValueField(.mouseEventDeltaY, value: dy)
    58	        e.flags = modifiers.union(modifiersFromKeys)
    59	        post(e)
    60	        // Relative mode for games (PRD PAD-9): keep the cursor off the edges so deltas never stop.
    61	        if raw, buttonsDown.isEmpty, p.x <= bounds.minX + 40 || p.x >= bounds.maxX - 41 || p.y <= bounds.minY + 40 || p.y >= bounds.maxY - 41 {
    62	            let main = CGDisplayBounds(CGMainDisplayID())
    63	            let c = CGPoint(x: main.midX, y: main.midY)
    64	            CGWarpMouseCursorPosition(c)
    65	            CGAssociateMouseAndMouseCursorPosition(1)
    66	            position = c
    67	        }
    68	    }
    69	
    70	    /// Moves the pointer to a normalised position on a display.
    71	    func move(toDisplay id: CGDirectDisplayID, x: Double, y: Double) {
    72	        let b = CGDisplayBounds(id)
    73	        guard !b.isEmpty else { return }
    74	        let target = CGPoint(x: b.minX + x * (b.width - 1), y: b.minY + y * (b.height - 1))
    75	        let cur = currentPosition()
    76	        move(dx: target.x - cur.x, dy: target.y - cur.y, raw: false, modifiers: [])
    77	    }
    78	
    79	    func button(_ b: MouseButton, down: Bool, modifiers: CGEventFlags) {
    80	        let p = currentPosition()
    81	        let now = ProcessInfo.processInfo.systemUptime
    82	        if down {
    83	            var count = 1
    84	            if let last = lastClick, last.button == b, now - last.time <= NSEvent.doubleClickInterval,
    85	               hypot(p.x - last.point.x, p.y - last.point.y) <= 5 {
    86	                count = min(last.count + 1, 3)
    87	            }
    88	            lastClick = (b, now, p, count)
    89	            buttonsDown.insert(b)
    90	        } else {
    91	            buttonsDown.remove(b)
    92	        }
    93	        let (type, cg): (CGEventType, CGMouseButton) = switch (b, down) {
    94	        case (.left, true): (.leftMouseDown, .left)
    95	        case (.left, false): (.leftMouseUp, .left)
    96	        case (.right, true): (.rightMouseDown, .right)
    97	        case (.right, false): (.rightMouseUp, .right)
    98	        case (.middle, true): (.otherMouseDown, .center)
    99	        case (.middle, false): (.otherMouseUp, .center)
   100	        }
   101	        guard let e = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: cg) else { return }
   102	        e.setIntegerValueField(.mouseEventClickState, value: Int64(lastClick?.count ?? 1))
   103	        e.flags = modifiers.union(modifiersFromKeys)
   104	        post(e)
   105	    }
   106	
   107	    /// Scrolls by a finger movement in points; natural scrolling follows the Mac's own setting.
   108	    func scroll(fingerDX: Double, fingerDY: Double, phase: ScrollPhase, momentum: MomentumPhase) {
   109	        let natural = Injector.naturalScrolling()
   110	        let sign: Double = natural ? 1 : -1
   111	        let wheelY = fingerDY * sign, wheelX = fingerDX * sign
   112	        guard let e = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
   113	                              wheel1: Int32(wheelY.rounded()), wheel2: Int32(wheelX.rounded()), wheel3: 0) else { return }
   114	        e.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
   115	        e.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: wheelY)
   116	        e.setDoubleValueField(.scrollWheelEventPointDeltaAxis2, value: wheelX)
   117	        e.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: wheelY)
   118	        e.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: wheelX)
   119	        e.setIntegerValueField(.scrollWheelEventScrollPhase, value: Injector.phaseValue(phase))
   120	        e.setIntegerValueField(.scrollWheelEventMomentumPhase, value: Int64(momentum.rawValue))
   121	        e.location = currentPosition()
   122	        e.flags = modifiersFromKeys
   123	        post(e)
   124	    }
   125	
   126	    // MARK: Keys
   127	
   128	    func key(_ code: UInt16, down: Bool, modifiers: CGEventFlags) {
   129	        if let mod = KeyCode.modifiers[code] {
   130	            let flag = Injector.flags(for: mod)
   131	            if down { modifiersFromKeys.insert(flag) } else { modifiersFromKeys.remove(flag) }
   132	            guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
   133	            e.type = .flagsChanged
   134	            e.flags = modifiersFromKeys.union(modifiers)
   135	            post(e)
   136	            return
   137	        }
   138	        if down { keysDown.insert(code) } else { keysDown.remove(code) }
   139	        postKey(code, down: down, flags: modifiers.union(modifiersFromKeys).union(Injector.extraFlags(for: code)))
   140	        if down { startRepeat(code, flags: modifiers) } else if repeatingKey == code { stopRepeat() }
   141	    }
   142	
   143	    /// Presses and releases a key with exactly these modifiers, independent of anything held.
   144	    func tap(_ code: UInt16, flags: CGEventFlags) {
   145	        let f = flags.union(Injector.extraFlags(for: code))
   146	        postKey(code, down: true, flags: f)
   147	        postKey(code, down: false, flags: f)
   148	    }
   149	
   150	    private func postKey(_ code: UInt16, down: Bool, flags: CGEventFlags, autorepeat: Bool = false) {
   151	        guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
   152	        e.flags = flags
   153	        if autorepeat { e.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
   154	        post(e)
   155	    }
   156	
   157	    private func startRepeat(_ code: UInt16, flags: CGEventFlags) {
   158	        stopRepeat()
   159	        repeatingKey = code
   160	        let t = DispatchSource.makeTimerSource(queue: queue)
   161	        let delay = max(0.15, NSEvent.keyRepeatDelay), interval = max(0.015, NSEvent.keyRepeatInterval)
   162	        t.schedule(deadline: .now() + delay, repeating: interval)
   163	        t.setEventHandler { [weak self] in
   164	            guard let self, self.keysDown.contains(code) else { self?.stopRepeat(); return }
   165	            self.postKey(code, down: true, flags: flags.union(self.modifiersFromKeys).union(Injector.extraFlags(for: code)), autorepeat: true)
   166	        }
   167	        repeatTimer = t
   168	        t.resume()
   169	    }
   170	
   171	    private func stopRepeat() {
   172	        repeatTimer?.cancel()
   173	        repeatTimer = nil
   174	        repeatingKey = nil
   175	    }
   176	
   177	    /// Releases every key, modifier and button this injector holds.
   178	    func releaseEverything() {
   179	        stopRepeat()
   180	        for code in keysDown { postKey(code, down: false, flags: []) }
   181	        keysDown = []
   182	        if !modifiersFromKeys.isEmpty {
   183	            modifiersFromKeys = []
   184	            if let e = CGEvent(keyboardEventSource: source, virtualKey: KeyCode.command, keyDown: false) {
   185	                e.type = .flagsChanged
   186	                e.flags = []
   187	                post(e)
   188	            }
   189	        }
   190	        for b in buttonsDown { button(b, down: false, modifiers: []) }
   191	        buttonsDown = []
   192	    }
   193	
   194	    // MARK: Text (PRD KEY-2)
   195	
   196	    enum TextPath: String, Sendable { case keys, unicode, paste }
   197	
   198	    /// Types text one grapheme cluster at a time, each through one path.
   199	    func type(_ text: String, deleting: Int, pasteApp: Bool) {
   200	        lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime }
   201	        defer { lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime } }
   202	        for _ in 0..<deleting { tap(KeyCode.delete, flags: []) }
   203	        guard !text.isEmpty else { return }
   204	        if pasteApp, text.contains(where: { layout.lookup($0) == nil && !$0.isNewline }) {
   205	            Paster.paste(text) { [weak self] in self?.tap(KeyCode.v, flags: .maskCommand) }
   206	            return
   207	        }
   208	        for ch in text.precomposedStringWithCanonicalMapping {
   209	            if ch == "\n" || ch == "\r\n" || ch == "\r" { tap(KeyCode.returnKey, flags: []); continue }
   210	            if ch == "\t" { tap(KeyCode.tab, flags: []); continue }
   211	            if let (code, flags) = layout.lookup(ch) {
   212	                tap(code, flags: flags)
   213	            } else {
   214	                typeUnicode(String(ch))
   215	            }
   216	        }
   217	    }
   218	
   219	    private func typeUnicode(_ s: String) {
   220	        let units = Array(s.utf16)
   221	        for chunk in stride(from: 0, to: units.count, by: 20).map({ Array(units[$0..<min($0 + 20, units.count)]) }) {
   222	            for down in [true, false] {
   223	                guard let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
   224	                e.flags = []
   225	                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
   226	                post(e)
   227	            }
   228	        }
   229	    }
   230	
   231	    // MARK: Gestures, media, system keys
   232	
   233	    func gesture(_ g: GestureShortcut) {
   234	        switch g {
   235	        case .missionControl:
   236	            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Mission Control.app"))
   237	        case .appExpose:
   238	            tap(KeyCode.down, flags: .maskControl)
   239	        case .spaceLeft:
   240	            tap(KeyCode.left, flags: .maskControl)
   241	        case .spaceRight:
   242	            tap(KeyCode.right, flags: .maskControl)
   243	        case .showDesktop:
   244	            tap(KeyCode.f11, flags: [])
   245	        case .zoomIn:
   246	            tap(KeyCode.equal, flags: .maskCommand)
   247	        case .zoomOut:
   248	            tap(KeyCode.minus, flags: .maskCommand)
   249	        }
   250	    }
   251	
   252	    enum SystemKey: Int32 {
   253	        case soundUp = 0, soundDown = 1, brightnessUp = 2, brightnessDown = 3, mute = 7
   254	        case play = 16, next = 17, previous = 18
   255	    }
   256	
   257	    /// Media and brightness keys go through the HID tap, where the system's media key handler listens.
   258	    func systemKey(_ key: SystemKey) {
   259	        for down in [true, false] {
   260	            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
   261	            let data1 = Int((key.rawValue << 16) | ((down ? 0xA : 0xB) << 8))
   262	            guard let ev = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags,
   263	                                              timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
   264	                                              data1: data1, data2: -1),
   265	                  let cg = ev.cgEvent else { continue }
   266	            lastHIDPost.withLock { $0 = ProcessInfo.processInfo.systemUptime }
   267	            cg.post(tap: .cghidEventTap)
   268	        }
   269	    }
   270	
   271	    /// Locks the screen with the system shortcut ⌃⌘Q.
   272	    func lockScreen() { tap(KeyCode.q, flags: [.maskControl, .maskCommand]) }
   273	
   274	    // MARK: Helpers
   275	
   276	    private func post(_ e: CGEvent) {
   277	        lastPost.withLock { $0 = ProcessInfo.processInfo.systemUptime }
   278	        e.post(tap: .cgSessionEventTap)
   279	    }
   280	
   281	    /// The real pointer position when nothing of ours is in flight, else our tracked one.
   282	    private func currentPosition() -> CGPoint {
   283	        let real = CGEvent(source: nil)?.location ?? position
   284	        if hypot(real.x - position.x, real.y - position.y) > 2, buttonsDown.isEmpty { position = real }
   285	        return position
   286	    }
   287	
   288	    static func desktopBounds() -> CGRect {
   289	        var count: UInt32 = 0
   290	        CGGetActiveDisplayList(0, nil, &count)
   291	        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
   292	        CGGetActiveDisplayList(count, &ids, &count)
   293	        return ids.map { CGDisplayBounds($0) }.reduce(CGRect.null) { $0.union($1) }
   294	    }
   295	
   296	    static func naturalScrolling() -> Bool {
   297	        let v = UserDefaults(suiteName: ".GlobalPreferences")?.object(forKey: "com.apple.swipescrolldirection") as? Bool
   298	        return v ?? true
   299	    }
   300	
   301	    static func phaseValue(_ p: ScrollPhase) -> Int64 {
   302	        switch p {
   303	        case .none: 0
   304	        case .began: 1
   305	        case .changed: 4
   306	        case .ended: 8
   307	        case .cancelled: 16
   308	        case .mayBegin: 128
   309	        }
   310	    }
   311	
   312	    static func flags(for m: ModifierKeys) -> CGEventFlags {
   313	        var f: CGEventFlags = []
   314	        if m.contains(.shift) { f.insert(.maskShift) }
   315	        if m.contains(.control) { f.insert(.maskControl) }
   316	        if m.contains(.option) { f.insert(.maskAlternate) }
   317	        if m.contains(.command) { f.insert(.maskCommand) }
   318	        if m.contains(.function) { f.insert(.maskSecondaryFn) }
   319	        if m.contains(.capsLock) { f.insert(.maskAlphaShift) }
   320	        return f
   321	    }
   322	
   323	    /// Arrow and function keys carry these flags on a real keyboard; some shortcuts only match with them.
   324	    static func extraFlags(for code: UInt16) -> CGEventFlags {
   325	        let arrows: Set<UInt16> = [KeyCode.left, KeyCode.right, KeyCode.up, KeyCode.down]
   326	        if arrows.contains(code) { return [.maskNumericPad, .maskSecondaryFn] }
   327	        if KeyCode.functionKeys.contains(code) || [KeyCode.home, KeyCode.end, KeyCode.pageUp, KeyCode.pageDown, KeyCode.forwardDelete].contains(code) {
   328	            return [.maskSecondaryFn]
   329	        }
   330	        return []
   331	    }
   332	}
     1	import Foundation
     2	
     3	public enum MouseButton: UInt8, Sendable, Codable, CaseIterable {
     4	    case left = 0, right = 1, middle = 2
     5	}
     6	
     7	/// Scroll gesture phase, mirroring NSEvent's phases.
     8	public enum ScrollPhase: UInt8, Sendable, Codable {
     9	    case none = 0, mayBegin, began, changed, ended, cancelled
    10	}
    11	
    12	/// Momentum phase after the fingers lift.
    13	public enum MomentumPhase: UInt8, Sendable, Codable {
    14	    case none = 0, began, changed, ended
    15	}
    16	
    17	/// Trackpad gestures that macOS has no public way to synthesise, sent as their shortcut equivalents.
    18	public enum GestureShortcut: UInt8, Sendable, Codable, CaseIterable {
    19	    case missionControl = 0, appExpose, showDesktop, spaceLeft, spaceRight, zoomIn, zoomOut
    20	}
    21	
    22	/// Modifier keys held with an input, independent of any platform type.
    23	public struct ModifierKeys: OptionSet, Sendable, Codable, Hashable {
    24	    public let rawValue: UInt8
    25	    public init(rawValue: UInt8) { self.rawValue = rawValue }
    26	
    27	    public static let shift = ModifierKeys(rawValue: 1 << 0)
    28	    public static let control = ModifierKeys(rawValue: 1 << 1)
    29	    public static let option = ModifierKeys(rawValue: 1 << 2)
    30	    public static let command = ModifierKeys(rawValue: 1 << 3)
    31	    public static let function = ModifierKeys(rawValue: 1 << 4)
    32	    public static let capsLock = ModifierKeys(rawValue: 1 << 5)
    33	}
    34	
    35	/// One piece of hot input. Pointer motion is in points; absolute positions are 0...1 within a display.
    36	public enum InputEvent: Sendable, Equatable {
    37	    /// Relative pointer motion. `raw` means relative mode for games: deltas without cursor clamping.
    38	    case move(dx: Float, dy: Float, raw: Bool)
    39	    /// Absolute pointer position on a display, normalised to 0...1.
    40	    case moveTo(display: UInt32, x: Float, y: Float)
    41	    case button(MouseButton, down: Bool, modifiers: ModifierKeys)
    42	    case scroll(dx: Float, dy: Float, phase: ScrollPhase, momentum: MomentumPhase)
    43	    /// A physical key by its Mac virtual key code.
    44	    case key(code: UInt16, down: Bool, modifiers: ModifierKeys)
    45	    /// A typing edit: delete `delete` characters Ferry typed earlier in `epoch`, then insert `insert`.
    46	    case text(epoch: UInt32, delete: UInt16, insert: String)
    47	    /// Everything the phone holds right now; the host re-presses or releases to match.
    48	    case heartbeat(heldKeys: [UInt16], heldButtons: [MouseButton])
    49	    case gesture(GestureShortcut)
    50	}
    51	
    52	/// A hot input frame: sequence number and the phone's monotonic send time travel with every event.
    53	public struct InputMessage: Sendable, Equatable {
    54	    public var seq: UInt32
    55	    /// Phone monotonic clock in nanoseconds at the moment of the touch that produced this event.
    56	    public var touchTime: UInt64
    57	    public var event: InputEvent
    58	
    59	    public init(seq: UInt32, touchTime: UInt64, event: InputEvent) {
    60	        self.seq = seq
    61	        self.touchTime = touchTime
    62	        self.event = event
    63	    }
    64	
    65	    private enum Subtype: UInt8 {
    66	        case move = 1, moveTo, button, scroll, key, text, heartbeat, gesture
    67	    }
    68	
    69	    /// Longest text a single edit may carry, in UTF-8 bytes.
    70	    public static let maxTextBytes = 4096
    71	
    72	    public func encoded() -> Data {
    73	        var w = ByteWriter(capacity: 32)
    74	        func header(_ s: Subtype) {
    75	            w.u8(s.rawValue)
    76	            w.u32(seq)
    77	            w.u64(touchTime)
    78	        }
    79	        switch event {
    80	        case let .move(dx, dy, raw):
    81	            header(.move); w.f32(dx); w.f32(dy); w.u8(raw ? 1 : 0)
    82	        case let .moveTo(display, x, y):
    83	            header(.moveTo); w.u32(display); w.f32(x); w.f32(y)
    84	        case let .button(b, down, mods):
    85	            header(.button); w.u8(b.rawValue); w.u8(down ? 1 : 0); w.u8(mods.rawValue)
    86	        case let .scroll(dx, dy, phase, momentum):
    87	            header(.scroll); w.f32(dx); w.f32(dy); w.u8(phase.rawValue); w.u8(momentum.rawValue)
    88	        case let .key(code, down, mods):
    89	            header(.key); w.u16(code); w.u8(down ? 1 : 0); w.u8(mods.rawValue)
    90	        case let .text(epoch, delete, insert):
    91	            header(.text); w.u32(epoch); w.u16(delete)
    92	            var utf8 = Data(insert.utf8)
    93	            if utf8.count > InputMessage.maxTextBytes {
    94	                // Cut on a scalar boundary: a cut inside a multi-byte sequence is invalid UTF-8 the decoder rejects.
    95	                var cut = InputMessage.maxTextBytes
    96	                while cut > 0, utf8[cut] & 0xC0 == 0x80 { cut -= 1 }
    97	                utf8 = utf8.prefix(cut)
    98	            }
    99	            w.u16(UInt16(utf8.count)); w.bytes(utf8)
   100	        case let .heartbeat(keys, buttons):
   101	            header(.heartbeat)
   102	            let ks = keys.prefix(32)
   103	            w.u8(UInt8(ks.count)); ks.forEach { w.u16($0) }
   104	            w.u8(buttons.reduce(0) { $0 | (1 << $1.rawValue) })
   105	        case let .gesture(g):
   106	            header(.gesture); w.u8(g.rawValue)
   107	        }
   108	        return w.data
   109	    }
   110	
   111	    public init(decoding data: Data) throws {
   112	        var r = ByteReader(data)
   113	        let raw = try r.u8()
   114	        guard let subtype = Subtype(rawValue: raw) else { throw WireError.unknownSubtype(raw) }
   115	        seq = try r.u32()
   116	        touchTime = try r.u64()
   117	        func flag() throws -> Bool { try r.u8() != 0 }
   118	        func button() throws -> MouseButton {
   119	            let v = try r.u8()
   120	            guard let b = MouseButton(rawValue: v) else { throw WireError.invalidValue("button \(v)") }
   121	            return b
   122	        }
   123	        switch subtype {
   124	        case .move:
   125	            event = .move(dx: try r.f32(), dy: try r.f32(), raw: try flag())
   126	        case .moveTo:
   127	            let display = try r.u32()
   128	            let x = try r.f32(), y = try r.f32()
   129	            guard (0...1).contains(x), (0...1).contains(y) else { throw WireError.invalidValue("position") }
   130	            event = .moveTo(display: display, x: x, y: y)
   131	        case .button:
   132	            event = .button(try button(), down: try flag(), modifiers: ModifierKeys(rawValue: try r.u8()))
   133	        case .scroll:
   134	            let dx = try r.f32(), dy = try r.f32()
   135	            guard let phase = ScrollPhase(rawValue: try r.u8()),
   136	                  let momentum = MomentumPhase(rawValue: try r.u8()) else { throw WireError.invalidValue("scroll phase") }
   137	            event = .scroll(dx: dx, dy: dy, phase: phase, momentum: momentum)
   138	        case .key:
   139	            event = .key(code: try r.u16(), down: try flag(), modifiers: ModifierKeys(rawValue: try r.u8()))
   140	        case .text:
   141	            let epoch = try r.u32()
   142	            let delete = try r.u16()
   143	            let n = Int(try r.u16())
   144	            guard n <= InputMessage.maxTextBytes else { throw WireError.invalidValue("text too long") }
   145	            guard let s = String(data: try r.bytes(n), encoding: .utf8) else { throw WireError.invalidUTF8 }
   146	            event = .text(epoch: epoch, delete: delete, insert: s)
   147	        case .heartbeat:
   148	            let count = Int(try r.u8())
   149	            guard count <= 32 else { throw WireError.invalidValue("too many held keys") }
   150	            var keys: [UInt16] = []
   151	            for _ in 0..<count { keys.append(try r.u16()) }
   152	            let mask = try r.u8()
   153	            event = .heartbeat(heldKeys: keys, heldButtons: MouseButton.allCases.filter { mask & (1 << $0.rawValue) != 0 })
   154	        case .gesture:
   155	            let v = try r.u8()
   156	            guard let g = GestureShortcut(rawValue: v) else { throw WireError.invalidValue("gesture \(v)") }
   157	            event = .gesture(g)
   158	        }
   159	        guard r.isAtEnd else { throw WireError.invalidValue("trailing bytes") }
   160	    }
   161	}
FerryHost/Input/Injector.swift:79:    func button(_ b: MouseButton, down: Bool, modifiers: CGEventFlags) {
FerryHost/Input/Injector.swift:128:    func key(_ code: UInt16, down: Bool, modifiers: CGEventFlags) {
FerryHost/Input/Injector.swift:190:        for b in buttonsDown { button(b, down: false, modifiers: []) }
Ferry/Connection/MacConnection.swift:55:    /// Keys and buttons this phone holds right now; the heartbeat carries them (PRD CONN-4).
Ferry/Connection/MacConnection.swift:56:    private(set) var heldKeys: Set<UInt16> = []
Ferry/Connection/MacConnection.swift:143:            ch.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: monotonicNanos(), event: .heartbeat(heldKeys: [], heldButtons: [])).encoded()))
Ferry/Connection/MacConnection.swift:149:        heldKeys = []
Ferry/Connection/MacConnection.swift:240:            heldKeys = []
Ferry/Connection/MacConnection.swift:261:            MainActor.assumeIsolated { self?.heartbeat() }
Ferry/Connection/MacConnection.swift:272:    private func heartbeat() {
Ferry/Connection/MacConnection.swift:274:        send(.heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons)))
Ferry/Connection/MacConnection.swift:292:        case let .key(code, down, _):
Ferry/Connection/MacConnection.swift:293:            if down { heldKeys.insert(code) } else { heldKeys.remove(code) }
Ferry/Connection/MacConnection.swift:294:        case let .button(b, down, _):
Ferry/Connection/MacConnection.swift:304:        send(.key(code: code, down: true, modifiers: modifiers))
Ferry/Connection/MacConnection.swift:305:        send(.key(code: code, down: false, modifiers: modifiers))
Ferry/Connection/MacConnection.swift:310:        for k in heldKeys { send(.key(code: k, down: false, modifiers: [])) }
Ferry/Connection/MacConnection.swift:311:        for b in heldButtons { send(.button(b, down: false, modifiers: [])) }
Ferry/Connection/MacConnection.swift:312:        heldKeys = []
Ferry/Connection/MacConnection.swift:314:        send(.heartbeat(heldKeys: [], heldButtons: []))
FerryHost/Session/ControlSession.swift:5:/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
FerryHost/Session/ControlSession.swift:150:        if case let .heartbeat(keys, buttons) = msg.event {
FerryHost/Session/ControlSession.swift:152:            let changes = held.reconcile(heldKeys: keys, heldButtons: buttons)
FerryHost/Session/ControlSession.swift:163:        case let .key(code, down, mods): heldMods["k\(code)"] = down ? mods : nil
FerryHost/Session/ControlSession.swift:164:        case let .button(b, down, mods): heldMods["b\(b.rawValue)"] = down ? mods : nil
FerryHost/Session/ControlSession.swift:169:        case .button(_, true, _), .scroll(_, _, .began, _): epochEnds = true
FerryHost/Session/ControlSession.swift:170:        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
FerryHost/Session/ControlSession.swift:182:            case let .button(b, down, mods):
FerryHost/Session/ControlSession.swift:183:                injector.button(b, down: down, modifiers: Injector.flags(for: mods))
FerryHost/Session/ControlSession.swift:186:            case let .key(code, down, mods):
FerryHost/Session/ControlSession.swift:187:                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
FerryHost/Session/ControlSession.swift:193:            case .heartbeat:
FerryHost/Session/ControlSession.swift:210:            case .pressKey(let k): injector.key(k, down: true, modifiers: Injector.flags(for: mods["k\(k)"] ?? []))
FerryHost/Session/ControlSession.swift:211:            case .releaseKey(let k): injector.key(k, down: false, modifiers: [])
FerryHost/Session/ControlSession.swift:212:            case .pressButton(let b): injector.button(b, down: true, modifiers: Injector.flags(for: mods["b\(b.rawValue)"] ?? []))
FerryHost/Session/ControlSession.swift:213:            case .releaseButton(let b): injector.button(b, down: false, modifiers: [])

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'intersect|overlap|remove|delete|controls.remove|orientation|onChange' Ferry/Modes/Layouts/LayoutEditor.swift Ferry/Modes/Layouts/LayoutInspector.swift | sed -n '1,240p'; nl -ba Ferry/Modes/Layouts/LayoutEditor.swift | sed -n '1,180p'; nl -ba Ferry/Modes/Layouts/LayoutEditor.swift | sed -n '330,480p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Modes/Layouts/LayoutInspector.swift:96:                    Button(role: .destructive) { model.deleteSelected() } label: { Label("Delete", systemImage: "trash") }
Ferry/Modes/Layouts/LayoutInspector.swift:289:                             selection: Binding(get: { model.layout.orientation }, set: { o in
Ferry/Modes/Layouts/LayoutInspector.swift:290:                                 model.edit { $0.orientation = o }
Ferry/Modes/Layouts/LayoutEditor.swift:11:    /// The play canvas in points on this device, in the layout's orientation. Sets the 22-point grid.
Ferry/Modes/Layouts/LayoutEditor.swift:68:        if undoStack.count > Self.maxUndo { undoStack.removeFirst(undoStack.count - Self.maxUndo) }
Ferry/Modes/Layouts/LayoutEditor.swift:147:                if !layout.controls.contains(where: { $0.frame.intersects(f) }) { return f }
Ferry/Modes/Layouts/LayoutEditor.swift:164:    func deleteSelected() {
Ferry/Modes/Layouts/LayoutEditor.swift:166:        edit { $0.controls.removeAll { $0.id == id } }
Ferry/Modes/Layouts/LayoutEditor.swift:256:            .onChange(of: outer.size) { _, s in model.playSize = s }
Ferry/Modes/Layouts/LayoutEditor.swift:423:            .onChanged { v in
Ferry/Modes/Layouts/LayoutEditor.swift:449:                    .onChanged { v in
     1	import SwiftUI
     2	import FerryKit
     3	
     4	/// The editor's state: the layout being edited, the selection, and undo and redo as snapshots (LAY-15).
     5	@MainActor @Observable
     6	final class LayoutEditorModel {
     7	    var layout: FerryLayout
     8	    var selection: UUID?
     9	    var showLayoutSettings = false
    10	    var inspectorCollapsed = false
    11	    /// The play canvas in points on this device, in the layout's orientation. Sets the 22-point grid.
    12	    var playSize = CGSize(width: 390, height: 760)
    13	    private(set) var undoStack: [FerryLayout] = []
    14	    private(set) var redoStack: [FerryLayout] = []
    15	    @ObservationIgnored private var coalesceKey: String?
    16	    @ObservationIgnored private var coalesceTime = Date.distantPast
    17	
    18	    static let gridPoints: Double = 22
    19	    static let maxUndo = 200
    20	
    21	    init(layout: FerryLayout) {
    22	        self.layout = layout
    23	    }
    24	
    25	    var canUndo: Bool { !undoStack.isEmpty }
    26	    var canRedo: Bool { !redoStack.isEmpty }
    27	    var locked: Bool { layout.locked }
    28	
    29	    var selected: Control? { selection.flatMap { layout.control($0) } }
    30	
    31	    /// The grid step in canvas units.
    32	    var grid: (x: Double, y: Double) {
    33	        (Self.gridPoints / max(Double(playSize.width), 44), Self.gridPoints / max(Double(playSize.height), 44))
    34	    }
    35	
    36	    // MARK: Changes
    37	
    38	    /// One undoable change. Changes with the same `key` within a moment (typing a label, dragging a
    39	    /// slider) fold into one step.
    40	    func edit(_ key: String? = nil, _ change: (inout FerryLayout) -> Void) {
    41	        var after = layout
    42	        change(&after)
    43	        guard after != layout else { return }
    44	        let now = Date()
    45	        if !(key != nil && key == coalesceKey && now.timeIntervalSince(coalesceTime) < 1.5) {
    46	            push(layout)
    47	        }
    48	        coalesceKey = key
    49	        coalesceTime = now
    50	        redoStack = []
    51	        layout = after
    52	    }
    53	
    54	    /// A change while a finger is down: shown at once, recorded by `commit(from:)` when the finger lifts.
    55	    func live(_ change: (inout FerryLayout) -> Void) {
    56	        change(&layout)
    57	    }
    58	
    59	    func commit(from snapshot: FerryLayout) {
    60	        guard snapshot != layout else { return }
    61	        push(snapshot)
    62	        coalesceKey = nil
    63	        redoStack = []
    64	    }
    65	
    66	    private func push(_ l: FerryLayout) {
    67	        undoStack.append(l)
    68	        if undoStack.count > Self.maxUndo { undoStack.removeFirst(undoStack.count - Self.maxUndo) }
    69	    }
    70	
    71	    func undo() {
    72	        guard let prev = undoStack.popLast() else { return }
    73	        redoStack.append(layout)
    74	        layout = prev
    75	        coalesceKey = nil
    76	        dropMissingSelection()
    77	    }
    78	
    79	    func redo() {
    80	        guard let next = redoStack.popLast() else { return }
    81	        undoStack.append(layout)
    82	        layout = next
    83	        coalesceKey = nil
    84	        dropMissingSelection()
    85	    }
    86	
    87	    private func dropMissingSelection() {
    88	        if let s = selection, layout.control(s) == nil { selection = nil }
    89	    }
    90	
    91	    func updateSelected(_ key: String?, _ change: (inout Control) -> Void) {
    92	        guard let id = selection else { return }
    93	        edit(key.map { "\(id):\($0)" }) { l in
    94	            guard let i = l.controls.firstIndex(where: { $0.id == id }) else { return }
    95	            change(&l.controls[i])
    96	            l.controls[i] = l.controls[i].clamped()
    97	        }
    98	    }
    99	
   100	    /// A binding to one field of the selected control, each change undoable.
   101	    func field<T>(_ kp: WritableKeyPath<Control, T>, key: String?, default d: T) -> Binding<T> {
   102	        Binding(get: { self.selected?[keyPath: kp] ?? d },
   103	                set: { v in self.updateSelected(key) { $0[keyPath: kp] = v } })
   104	    }
   105	
   106	    /// A binding into the selected control's configuration, for the kind it has.
   107	    func config<C, T>(_ path: WritableKeyPath<Control, C?>, _ kp: WritableKeyPath<C, T>, key: String?, default d: T) -> Binding<T> {
   108	        Binding(get: { self.selected?[keyPath: path]?[keyPath: kp] ?? d },
   109	                set: { v in self.updateSelected(key) { $0[keyPath: path]?[keyPath: kp] = v } })
   110	    }
   111	
   112	    func button<T>(_ kp: WritableKeyPath<ButtonConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.buttonConfig, kp, key: key, default: d) }
   113	    func stick<T>(_ kp: WritableKeyPath<StickConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.stickConfig, kp, key: key, default: d) }
   114	    func touch<T>(_ kp: WritableKeyPath<TouchRegionConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.touchConfig, kp, key: key, default: d) }
   115	    func click<T>(_ kp: WritableKeyPath<ClickRegionConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.clickConfig, kp, key: key, default: d) }
   116	    func scroll<T>(_ kp: WritableKeyPath<ScrollRegionConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.scrollConfig, kp, key: key, default: d) }
   117	    func slider<T>(_ kp: WritableKeyPath<SliderConfig, T>, key: String?, default d: T) -> Binding<T> { config(\.sliderConfig, kp, key: key, default: d) }
   118	
   119	    /// A binding to a layout setting.
   120	    func setting<T>(_ kp: WritableKeyPath<FerryLayout, T>, key: String?) -> Binding<T> {
   121	        Binding(get: { self.layout[keyPath: kp] }, set: { v in self.edit(key) { $0[keyPath: kp] = v } })
   122	    }
   123	
   124	    // MARK: Controls
   125	
   126	    func add(_ type: ControlType) {
   127	        let size = type.defaultSize
   128	        let g = grid
   129	        let w = (size.width / Double(playSize.width) / g.x).rounded() * g.x
   130	        let h = (size.height / Double(playSize.height) / g.y).rounded() * g.y
   131	        let spot = freeSpot(width: w, height: h) ?? NormalizedFrame(x: (1 - w) / 2, y: (1 - h) / 2, width: w, height: h)
   132	        let c = Control(kind: type.defaultKind, frame: spot.snapped(gridX: g.x, gridY: g.y), label: type.defaultLabel)
   133	        edit { $0.controls.append(c) }
   134	        selection = c.id
   135	        showLayoutSettings = false
   136	        inspectorCollapsed = false
   137	    }
   138	
   139	    /// The first place on the grid, top to bottom, where a frame of this size touches nothing.
   140	    private func freeSpot(width w: Double, height h: Double) -> NormalizedFrame? {
   141	        let g = grid
   142	        var y = g.y * 3
   143	        while y + h <= 1 - g.y + 1e-9 {
   144	            var x = g.x
   145	            while x + w <= 1 - g.x + 1e-9 {
   146	                let f = NormalizedFrame(x: x, y: y, width: w, height: h)
   147	                if !layout.controls.contains(where: { $0.frame.intersects(f) }) { return f }
   148	                x += g.x
   149	            }
   150	            y += g.y
   151	        }
   152	        return nil
   153	    }
   154	
   155	    func duplicateSelected() {
   156	        guard var c = selected else { return }
   157	        let g = grid
   158	        c.id = UUID()
   159	        c.frame = c.frame.offsetBy(dx: g.x, dy: g.y).clamped()
   160	        edit { $0.controls.append(c) }
   161	        selection = c.id
   162	    }
   163	
   164	    func deleteSelected() {
   165	        guard let id = selection else { return }
   166	        edit { $0.controls.removeAll { $0.id == id } }
   167	        selection = nil
   168	    }
   169	
   170	    func save() { LayoutLibrary.shared.save(layout) }
   171	}
   172	
   173	extension Control {
   174	    var buttonConfig: ButtonConfig? {
   175	        get { if case .button(let b) = kind { b } else { nil } }
   176	        set { if let v = newValue, case .button = kind { kind = .button(v) } }
   177	    }
   178	
   179	    var stickConfig: StickConfig? {
   180	        get {
   330	                .onTapGesture {
   331	                    model.selection = nil
   332	                    model.showLayoutSettings = false
   333	                }
   334	                .accessibilityLabel("Canvas")
   335	                .accessibilityHint("Double tap to clear the selection.")
   336	            GridDots(step: CGFloat(LayoutEditorModel.gridPoints) * scale, color: theme.ink.opacity(theme.dark ? 0.22 : 0.28))
   337	            ForEach(model.layout.controls) { c in
   338	                EditorControl(model: model, control: c, canvas: size, scale: scale, theme: theme)
   339	            }
   340	            if model.layout.controls.isEmpty {
   341	                VStack(spacing: 6) {
   342	                    Text("An empty layout").font(Tok.serif(22, fixed: true)).foregroundStyle(theme.ink)
   343	                    Text("Add a control with the plus button.").font(Tok.sans(13, fixed: true)).foregroundStyle(theme.hint)
   344	                }
   345	                .frame(width: size.width, height: size.height)
   346	                .allowsHitTesting(false)
   347	            }
   348	        }
   349	        .frame(width: size.width, height: size.height)
   350	        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line, lineWidth: 1).allowsHitTesting(false))
   351	        .coordinateSpace(.named("canvas"))
   352	    }
   353	}
   354	
   355	struct GridDots: View {
   356	    let step: CGFloat
   357	    let color: Color
   358	
   359	    var body: some View {
   360	        Canvas { ctx, size in
   361	            guard step > 4 else { return }
   362	            var p = Path()
   363	            var y = step
   364	            while y < size.height {
   365	                var x = step
   366	                while x < size.width {
   367	                    p.addEllipse(in: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2))
   368	                    x += step
   369	                }
   370	                y += step
   371	            }
   372	            ctx.fill(p, with: .color(color))
   373	        }
   374	        .allowsHitTesting(false)
   375	        .accessibilityHidden(true)
   376	    }
   377	}
   378	
   379	/// One control on the canvas: tap to select, drag to move, corner handles to resize. Everything snaps.
   380	struct EditorControl: View {
   381	    @Bindable var model: LayoutEditorModel
   382	    let control: Control
   383	    let canvas: CGSize
   384	    let scale: CGFloat
   385	    let theme: LayoutTheme
   386	    @State private var snapshot: FerryLayout?
   387	    @State private var startFrame: NormalizedFrame?
   388	    @Environment(\.palette) private var palette
   389	
   390	    private var selected: Bool { model.selection == control.id }
   391	
   392	    var body: some View {
   393	        let f = control.frame
   394	        let r = CGRect(x: f.x * canvas.width, y: f.y * canvas.height, width: f.width * canvas.width, height: f.height * canvas.height)
   395	        let basis = CGSize(width: f.width * model.playSize.width, height: f.height * model.playSize.height)
   396	        ControlFace(control: control, theme: theme, size: r.size, editing: true, shapeBasis: basis)
   397	            .overlay {
   398	                if selected {
   399	                    Rectangle().stroke(theme.ink, lineWidth: 2)
   400	                }
   401	            }
   402	            .overlay(alignment: .topLeading) { if selected && !model.locked { handle(.topLeading) } }
   403	            .overlay(alignment: .bottomTrailing) { if selected && !model.locked { handle(.bottomTrailing) } }
   404	            .contentShape(Rectangle())
   405	            .onTapGesture { select() }
   406	            .gesture(move, including: model.locked ? .none : .all)
   407	            .position(x: r.midX, y: r.midY)
   408	            .accessibilityElement()
   409	            .accessibilityLabel("\(control.kind.type.name), \(control.label)")
   410	            .accessibilityValue(control.summary)
   411	            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
   412	            .accessibilityAction { select() }
   413	    }
   414	
   415	    private func select() {
   416	        model.selection = control.id
   417	        model.showLayoutSettings = false
   418	        model.inspectorCollapsed = false
   419	    }
   420	
   421	    private var move: some Gesture {
   422	        DragGesture(minimumDistance: 4, coordinateSpace: .named("canvas"))
   423	            .onChanged { v in
   424	                if startFrame == nil {
   425	                    startFrame = control.frame
   426	                    snapshot = model.layout
   427	                    select()
   428	                }
   429	                guard let s = startFrame else { return }
   430	                let g = model.grid
   431	                let moved = s.offsetBy(dx: v.translation.width / canvas.width, dy: v.translation.height / canvas.height)
   432	                    .snapped(gridX: g.x, gridY: g.y)
   433	                // Moving keeps the size; snapping only places the corner.
   434	                let placed = NormalizedFrame(x: moved.x, y: moved.y, width: s.width, height: s.height).clamped()
   435	                setFrame(placed)
   436	            }
   437	            .onEnded { _ in finish() }
   438	    }
   439	
   440	    private func handle(_ corner: Alignment) -> some View {
   441	        Rectangle().fill(palette.raised)
   442	            .overlay(Rectangle().stroke(theme.ink, lineWidth: 2))
   443	            .frame(width: 11, height: 11)
   444	            .frame(width: 34, height: 34)
   445	            .contentShape(Rectangle())
   446	            .offset(x: corner == .topLeading ? -17 : 17, y: corner == .topLeading ? -17 : 17)
   447	            .gesture(
   448	                DragGesture(minimumDistance: 1, coordinateSpace: .named("canvas"))
   449	                    .onChanged { v in
   450	                        if startFrame == nil {
   451	                            startFrame = control.frame
   452	                            snapshot = model.layout
   453	                        }
   454	                        guard let s = startFrame else { return }
   455	                        resize(from: s, corner: corner, dx: v.translation.width / canvas.width, dy: v.translation.height / canvas.height)
   456	                    }
   457	                    .onEnded { _ in finish() }
   458	            )
   459	            .accessibilityHidden(true)
   460	    }
   461	
   462	    private func resize(from s: NormalizedFrame, corner: Alignment, dx: Double, dy: Double) {
   463	        let g = model.grid
   464	        func snap(_ v: Double, _ step: Double) -> Double { (v / step).rounded() * step }
   465	        var f = s
   466	        if corner == .bottomTrailing {
   467	            f.width = max(snap(s.width + dx, g.x), g.x)
   468	            f.height = max(snap(s.height + dy, g.y), g.y)
   469	            f.width = min(f.width, 1 - f.x)
   470	            f.height = min(f.height, 1 - f.y)
   471	        } else {
   472	            // The far corner stays put.
   473	            let minX = min(max(snap(s.x + dx, g.x), 0), s.maxX - g.x)
   474	            let minY = min(max(snap(s.y + dy, g.y), 0), s.maxY - g.y)
   475	            f = NormalizedFrame(x: minX, y: minY, width: s.maxX - minX, height: s.maxY - minY)
   476	        }
   477	        setFrame(f.clamped())
   478	    }
   479	
   480	    private func setFrame(_ f: NormalizedFrame) {

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Pad.swift | sed -n '140,280p'; rg -n 'TiltMapper|StickMapper|PlayEngine|Layout\\.decode|importFile|PlaySurface' FerryKit/Tests FerryTests FerryUITests 2>/dev/null | head -300; rg --files | rg '(Tests|Test)/.*(Layout|Stick|Play)'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   140	            button(.left, "Click")
   141	            Rectangle().fill(palette.line).frame(width: 1)
   142	            button(.right, "Right click")
   143	        }
   144	        .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
   145	    }
   146	
   147	    private func button(_ b: MouseButton, _ label: LocalizedStringKey) -> some View {
   148	        Text(label).textCase(.uppercase).font(Tok.sans(11, medium: true, fixed: true)).tracking(1.5)
   149	            .foregroundStyle(palette.text)
   150	            .frame(maxWidth: .infinity, maxHeight: .infinity)
   151	            .background(down == b ? palette.line : .clear)
   152	            .contentShape(Rectangle())
   153	            .gesture(DragGesture(minimumDistance: 0)
   154	                .onChanged { _ in
   155	                    guard down == nil else { return }
   156	                    down = b
   157	                    if model.settings.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
   158	                    model.connection?.send(.button(b, down: true, modifiers: StickyModifiers.shared.consume()))
   159	                }
   160	                .onEnded { _ in
   161	                    model.connection?.send(.button(b, down: false, modifiers: []))
   162	                    down = nil
   163	                })
   164	            .accessibilityElement()
   165	            .accessibilityLabel(label)
   166	            .accessibilityAddTraits(.isButton)
   167	            .accessibilityAction {
   168	                model.connection?.send(.button(b, down: true, modifiers: []))
   169	                model.connection?.send(.button(b, down: false, modifiers: []))
   170	            }
   171	    }
   172	}
   173	
   174	struct TrackpadRepresentable: UIViewRepresentable {
   175	    var onFirstUse: () -> Void
   176	
   177	    func makeUIView(context: Context) -> TrackpadSurface {
   178	        let v = TrackpadSurface()
   179	        v.onFirstUse = onFirstUse
   180	        return v
   181	    }
   182	
   183	    func updateUIView(_ uiView: TrackpadSurface, context: Context) {}
   184	}
   185	
   186	/// The touch surface: precise multi-touch in UIKit (PRD PAD-1 to PAD-11).
   187	final class TrackpadSurface: UIView {
   188	    var onFirstUse: (() -> Void)?
   189	
   190	    private enum Phase { case idle, pointer, holdDrag, scroll, threeFinger }
   191	    private var phase: Phase = .idle
   192	    private var touches: [UITouch: CGPoint] = [:]
   193	    private var startTime: TimeInterval = 0
   194	    private var startCentroid: CGPoint = .zero
   195	    private var maxMove: CGFloat = 0
   196	    private var maxCount = 0
   197	    private var holdTimer: Timer?
   198	    private var gestureFired = false
   199	    /// Drag lock: the button stays down after a hold-drag until the next tap (PRD PAD-2).
   200	    private var dragLocked = false
   201	
   202	    // Per-frame accumulation (sent on the display link).
   203	    private var pendingMove = CGVector.zero
   204	    private var pendingScroll = CGVector.zero
   205	    private var pendingTouchTime: UInt64 = 0
   206	    private var scrollStarted = false
   207	    private var scrollVelocity = CGVector.zero
   208	    private var momentum = CGVector.zero
   209	    private var momentumActive = false
   210	    private var link: CADisplayLink?
   211	    private var lastFrame: CFTimeInterval = 0
   212	    private let light = UIImpactFeedbackGenerator(style: .light)
   213	    private let medium = UIImpactFeedbackGenerator(style: .medium)
   214	
   215	    override init(frame: CGRect) {
   216	        super.init(frame: frame)
   217	        isMultipleTouchEnabled = true
   218	        backgroundColor = .clear
   219	        isAccessibilityElement = true
   220	        accessibilityTraits = .allowsDirectInteraction
   221	    }
   222	
   223	    required init?(coder: NSCoder) { fatalError() }
   224	
   225	    /// Three-finger swipes must reach the Mac, not iOS undo (PRD PAD-11).
   226	    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }
   227	
   228	    override func didMoveToWindow() {
   229	        super.didMoveToWindow()
   230	        link?.invalidate()
   231	        guard window != nil else { return }
   232	        let l = CADisplayLink(target: self, selector: #selector(frame(_:)))
   233	        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
   234	        l.add(to: .main, forMode: .common)
   235	        link = l
   236	    }
   237	
   238	    private var model: AppModel { AppModel.shared }
   239	    private var settings: InputSettings { model.settings }
   240	    private func send(_ e: InputEvent, at t: UInt64 = monotonicNanos()) { model.connection?.send(e, touchTime: t) }
   241	
   242	    private func centroid() -> CGPoint {
   243	        guard !touches.isEmpty else { return .zero }
   244	        let sum = touches.values.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
   245	        return CGPoint(x: sum.x / CGFloat(touches.count), y: sum.y / CGFloat(touches.count))
   246	    }
   247	
   248	    // MARK: Touches
   249	
   250	    override func touchesBegan(_ set: Set<UITouch>, with event: UIEvent?) {
   251	        onFirstUse?()
   252	        stopMomentum()
   253	        for t in set { touches[t] = t.location(in: self) }
   254	        if touches.count == set.count {
   255	            // A new gesture.
   256	            startTime = event?.timestamp ?? CACurrentMediaTime()
   257	            maxMove = 0
   258	            maxCount = 0
   259	            gestureFired = false
   260	            phase = .pointer
   261	            if settings.haptics { light.prepare() }
   262	            scheduleHold()
   263	        }
   264	        maxCount = max(maxCount, touches.count)
   265	        startCentroid = centroid()
   266	        if touches.count >= 2 { cancelHold() }
   267	        if touches.count == 2, phase != .holdDrag { phase = .scroll; scrollStarted = false }
   268	        if touches.count >= 3 { phase = .threeFinger }
   269	    }
   270	
   271	    override func touchesMoved(_ set: Set<UITouch>, with event: UIEvent?) {
   272	        let before = centroid()
   273	        var single = CGVector.zero
   274	        for t in set {
   275	            // Coalesced touches give every sample the hardware saw between frames.
   276	            let samples = event?.coalescedTouches(for: t) ?? [t]
   277	            if touches.count == 1, phase == .pointer || phase == .holdDrag, let first = samples.first {
   278	                var prev = touches[t] ?? first.precisePreviousLocation(in: self)
   279	                for s in samples {
   280	                    let p = s.preciseLocation(in: self)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:12:        #expect(StickMapper.directions(StickVector(x: 0.1, y: 0.1), deadZone: 0.2, mode: .eight).isEmpty)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:13:        #expect(StickMapper.strength(StickVector(x: 0.2, y: 0), deadZone: 0.2) == 0)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:14:        #expect(abs(StickMapper.strength(StickVector(x: 0.6, y: 0), deadZone: 0.2) - 0.5) < 1e-9)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:15:        #expect(StickMapper.strength(StickVector(x: 3, y: 0), deadZone: 0.2) == 1)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:25:            #expect(StickMapper.directions(Self.at(deg), deadZone: 0.2, mode: .eight) == want, "\(deg) degrees")
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:32:            #expect(StickMapper.directions(Self.at(deg), deadZone: 0.2, mode: .four) == want, "\(deg) degrees")
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:38:        #expect(StickMapper.directions(Self.at(26), deadZone: 0.2, mode: .eight, previous: [.right]) == [.right])
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:39:        #expect(StickMapper.directions(Self.at(26), deadZone: 0.2, mode: .eight) == [.up, .right])
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:41:        #expect(StickMapper.directions(Self.at(35), deadZone: 0.2, mode: .eight, previous: [.right]) == [.up, .right])
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:45:        let (dirs, keys) = StickMapper.keys(Self.at(135), config: StickConfig(keys: .wasd))
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:48:        let (_, arrows) = StickMapper.keys(Self.at(270), config: StickConfig(keys: .arrows, directions: .four))
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:53:        #expect(StickMapper.pointerVelocity(StickVector(x: 0.1, y: 0), deadZone: 0.2, speed: 1) == (0, 0))
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:54:        let full = StickMapper.pointerVelocity(StickVector(x: 0, y: 1), deadZone: 0.2, speed: 1)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:56:        let half = StickMapper.pointerVelocity(StickVector(x: 0.6, y: 0), deadZone: 0.2, speed: 2)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:64:        let right = TiltMapper.vector(ScreenGravity(x: s, y: 0, z: -c), reference: flat, fullTiltDegrees: 30)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:67:        let forward = TiltMapper.vector(ScreenGravity(x: 0, y: s, z: -c), reference: flat, fullTiltDegrees: 30)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:71:        let wheel = TiltMapper.vector(ScreenGravity(x: s, y: -c, z: 0), reference: upright, fullTiltDegrees: 30)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:74:        #expect(TiltMapper.vector(ScreenGravity(x: 1, y: 0, z: 0), reference: flat, fullTiltDegrees: 20).magnitude <= 1 + 1e-12)
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift:76:        #expect(TiltMapper.vector(upright, reference: upright, fullTiltDegrees: 30) == .zero)
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:42:        let back = try Layout.decode(data)
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:69:        let l = try Layout.decode(Data(json.utf8))
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:85:            #expect(try Layout.decode(l.fileData()) == l)
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:134:        let back = try Layout.decode(try JSONEncoder().encode(l))
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:162:        #expect(throws: LayoutFileError.newerVersion(2)) { try Layout.decode(try file(version: 2)) }
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:163:        #expect(throws: LayoutFileError.unsupportedVersion(0)) { try Layout.decode(try file(version: 0)) }
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:164:        #expect(try Layout.decode(try file(version: 1)) == Layout.video)
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:169:        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data("not json".utf8)) }
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:170:        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data(#"{"name": "x", "version": 1}"#.utf8)) }
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:171:        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data("[1, 2]".utf8)) }
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:173:            try Layout.decode(Data(#"{"format": "ferry.layout", "version": 1, "controls": [{"type": "warp", "frame": {"x":0,"y":0,"width":1,"height":1}}]}"#.utf8))
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:175:        #expect(throws: LayoutFileError.tooLarge) { try Layout.decode(Data(count: Layout.maxFileBytes + 1)) }
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:181:        let back = try Layout.decode(try l.fileData())
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift:225:        let back = try Layout.decode(try Layout(name: "S", controls: [c]).fileData())
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "swift -e 'import Foundation; for n in [100,500,1000,5000,20000,100000] { let s = \"{\\\"format\\\":\\\"ferry.layout\\\",\\\"version\\\":1,\\\"x\\\":\" + String(repeating:\"[\",count:n) + \"0\" + String(repeating:\"]\",count:n) + \"}\"; do { _ = try JSONSerialization.jsonObject(with: Data(s.utf8)); print(n,\"ok\") } catch { print(n,\"error\",error) } }'" in /Users/hatim/Desktop/ferry
 exited 1 in 1719ms:
swift: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
swift: error: couldn't create cache file '/tmp/xcrun_db-ATCZAQU0' (errno=Operation not permitted)
2026-10-10 23:44:35.843 xcodebuild[38289:650305]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 23:44:35.955 xcodebuild[38289:650304] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
2026-10-10 23:44:36.292 xcodebuild[38291:650317]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 23:44:36.403 xcodebuild[38291:650316] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
swift: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
swift: error: couldn't create cache file '/tmp/xcrun_db-FNjybupJ' (errno=Operation not permitted)
2026-10-10 23:44:36.752 xcodebuild[38293:650331]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 23:44:36.863 xcodebuild[38293:650330] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
error: permissionDenied

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Connection/FileSender.swift | sed -n '1,230p'; nl -ba FerryHost/Files/FileReceiver.swift | sed -n '1,210p'; nl -ba FerryHost/Session/ControlSession.swift | sed -n '1,490p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import CryptoKit
     2	import Foundation
     3	import Network
     4	import FerryKit
     5	
     6	/// Sends photos and files to the Mac's Downloads on the bulk channel (PRD FILE-1), keeping at most 4 MB
     7	/// unconfirmed so even large files never pile up in memory.
     8	@MainActor @Observable
     9	final class FileSender {
    10	    struct Item: Identifiable, Equatable {
    11	        enum State: Equatable { case waiting, sending, saved(String), failed(String) }
    12	        var id: UInt32
    13	        var name: String
    14	        var size: UInt64
    15	        var sent: UInt64 = 0
    16	        var state: State = .waiting
    17	        var fraction: Double { size == 0 ? 1 : Double(sent) / Double(size) }
    18	    }
    19	
    20	    enum Source { case data(Data), file(URL) }
    21	
    22	    private(set) var items: [Item] = []
    23	    private var queue: [(UInt32, String, Source)] = []
    24	    private var channel: SecureChannel?
    25	    private var nextID: UInt32 = 1
    26	    private var confirmed: [UInt32: UInt64] = [:]
    27	    private var waiter: CheckedContinuation<Void, Never>?
    28	    private var finished: [UInt32: CheckedContinuation<BulkMessage, Never>] = [:]
    29	    private var busy = false
    30	    private var readyWaiter: CheckedContinuation<Bool, Never>?
    31	    private var isReady = false
    32	
    33	    func add(name: String, source: Source, size: UInt64) {
    34	        let id = nextID
    35	        nextID += 1
    36	        items.append(Item(id: id, name: name, size: size))
    37	        queue.append((id, name, source))
    38	        if !busy { Task { await run() } }
    39	    }
    40	
    41	    private func run() async {
    42	        busy = true
    43	        defer { busy = false }
    44	        guard let c = AppModel.shared.connection, let welcome = c.welcome, let endpoint = c.endpoint else {
    45	            failAll(String(localized: "Not connected to the Mac."))
    46	            return
    47	        }
    48	        do {
    49	            guard case .channelToken(let token) = try await c.run(.openBulk) else { return }
    50	            let link = TCPLink(endpoint: endpoint, serviceClass: .background)
    51	            let ch = try SecureChannel(link: link, side: .initiator(role: .bulk, remoteStatic: c.mac.publicKey),
    52	                                       localStatic: AppModel.shared.identity, label: "ferry.phone.bulk")
    53	            channel = ch
    54	            isReady = false
    55	            ch.start(.init(ready: { _ in
    56	                // The hello goes out only once the handshake is done; offers wait for the Mac's ready below.
    57	                ch.send(.hello, json: Hello(role: .bulk, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    58	                                            deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token))
    59	            }))
    60	            ch.attach(frames: { frame in
    61	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
    62	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.received(m) } }
    63	            }, closed: { _ in
    64	                DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.files.channelClosed() } }
    65	            })
    66	            let ready = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
    67	                if isReady { c.resume(returning: true) } else { readyWaiter = c }
    68	                DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
    69	                    MainActor.assumeIsolated {
    70	                        guard let self, let w = self.readyWaiter else { return }
    71	                        self.readyWaiter = nil
    72	                        w.resume(returning: false)
    73	                    }
    74	                }
    75	            }
    76	            guard ready else {
    77	                ch.close()
    78	                channel = nil
    79	                failAll(String(localized: "The Mac did not accept the files."))
    80	                return
    81	            }
    82	            while !queue.isEmpty {
    83	                let (id, name, source) = queue.removeFirst()
    84	                await send(id: id, name: name, source: source, over: ch)
    85	            }
    86	            ch.close()
    87	            channel = nil
    88	        } catch let f as CommandFailure {
    89	            failAll(f.message)
    90	        } catch {
    91	            failAll(String(localized: "Could not send to the Mac."))
    92	        }
    93	    }
    94	
    95	    private func send(id: UInt32, name: String, source: Source, over ch: SecureChannel) async {
    96	        update(id) { $0.state = .sending }
    97	        var hash = SHA256()
    98	        var offset: UInt64 = 0
    99	        let size = items.first { $0.id == id }?.size ?? 0
   100	        ch.send(Frame(.bulk, BulkMessage.offer(id: id, size: size, name: name).encoded()))
   101	        let reader: (Int) -> Data?
   102	        switch source {
   103	        case .data(let d):
   104	            var pos = 0
   105	            reader = { n in
   106	                guard pos < d.count else { return nil }
   107	                let end = min(pos + n, d.count)
   108	                defer { pos = end }
   109	                return d.subdata(in: pos..<end)
   110	            }
   111	        case .file(let url):
   112	            let scoped = url.startAccessingSecurityScopedResource()
   113	            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
   114	            guard let h = try? FileHandle(forReadingFrom: url) else { update(id) { $0.state = .failed(String(localized: "Could not read the file.")) }; return }
   115	            reader = { n in
   116	                let d = (try? h.read(upToCount: n)) ?? nil
   117	                return d?.isEmpty == false ? d : nil
   118	            }
   119	        }
   120	        while let chunk = reader(BulkMessage.chunkSize) {
   121	            if case .failed = items.first(where: { $0.id == id })?.state { return }
   122	            while offset - (confirmed[id] ?? 0) > 4 * 1_048_576 {
   123	                await withCheckedContinuation { waiter = $0 }
   124	                if channel == nil { return }
   125	            }
   126	            hash.update(data: chunk)
   127	            ch.send(Frame(.bulk, BulkMessage.chunk(id: id, offset: offset, data: chunk).encoded()))
   128	            offset += UInt64(chunk.count)
   129	            update(id) { $0.sent = offset }
   130	        }
   131	        ch.send(Frame(.bulk, BulkMessage.done(id: id, sha256: Data(hash.finalize())).encoded()))
   132	        let result = await withCheckedContinuation { finished[id] = $0 }
   133	        switch result {
   134	        case .saved(_, let n): update(id) { $0.state = .saved(n); $0.sent = $0.size }
   135	        case .failed(_, let msg): update(id) { $0.state = .failed(msg) }
   136	        default: break
   137	        }
   138	    }
   139	
   140	    func received(_ m: BulkMessage) {
   141	        switch m {
   142	        case .ready:
   143	            isReady = true
   144	            readyWaiter?.resume(returning: true)
   145	            readyWaiter = nil
   146	        case let .progress(id, received):
   147	            confirmed[id] = received
   148	            waiter?.resume()
   149	            waiter = nil
   150	        case let .saved(id, _), let .failed(id, _):
   151	            if case .failed(_, let msg) = m { update(id) { $0.state = .failed(msg) } }
   152	            finished.removeValue(forKey: id)?.resume(returning: m)
   153	            waiter?.resume()
   154	            waiter = nil
   155	        default:
   156	            break
   157	        }
   158	    }
   159	
   160	    private func channelClosed() {
   161	        channel = nil
   162	        readyWaiter?.resume(returning: false)
   163	        readyWaiter = nil
   164	        waiter?.resume()
   165	        waiter = nil
   166	        for (id, c) in finished { c.resume(returning: .failed(id: id, message: "The connection closed.")) }
   167	        finished = [:]
   168	    }
   169	
   170	    private func failAll(_ message: String) {
   171	        for i in items.indices where items[i].state == .waiting || items[i].state == .sending { items[i].state = .failed(message) }
   172	        queue = []
   173	    }
   174	
   175	    private func update(_ id: UInt32, _ change: (inout Item) -> Void) {
   176	        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
   177	    }
   178	
   179	    func clearDone() {
   180	        items.removeAll { if case .saved = $0.state { return true }; return false }
   181	    }
   182	}
     1	import CryptoKit
     2	import Foundation
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Writes files from the phone into ~/Downloads (PRD FILE-1): names sanitised, never overwriting, marked as
     7	/// downloaded from elsewhere, size-capped, and checked against the phone's SHA-256 before they appear.
     8	final class FileReceiver: @unchecked Sendable {
     9	    /// The size cap from Ferry Host's settings (default 2 GB, PRD FILE-1).
    10	    static var maxSize: UInt64 {
    11	        let v = UserDefaults.standard.integer(forKey: "maxFileSizeMB")
    12	        return UInt64(v > 0 ? v : 2048) * 1_048_576
    13	    }
    14	    static let maxConcurrent = 4
    15	    static let maxQueuedBytes = 16 * 1_048_576
    16	
    17	    private struct Incoming {
    18	        var name: String
    19	        var size: UInt64
    20	        var received: UInt64 = 0
    21	        var handle: FileHandle
    22	        var temp: URL
    23	        var hash = SHA256()
    24	    }
    25	
    26	    private let queue = DispatchQueue(label: "ferry.host.files")
    27	    private var files: [UInt32: Incoming] = [:]
    28	    /// Bytes handed in but not yet written; a phone that ignores progress messages hits this and is cut off.
    29	    private let queued = Mutex(0)
    30	    private let phoneName: String
    31	    private let reply: @Sendable (BulkMessage) -> Void
    32	
    33	    init(phoneName: String, reply: @escaping @Sendable (BulkMessage) -> Void) {
    34	        self.phoneName = phoneName
    35	        self.reply = reply
    36	    }
    37	
    38	    private var downloads: URL { FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0] }
    39	
    40	    /// Takes one message; returns false when the phone broke the rules and the channel should close.
    41	    func handle(_ m: BulkMessage) -> Bool {
    42	        var bytes = 0
    43	        if case let .chunk(_, _, data) = m { bytes = data.count }
    44	        let ok = queued.withLock { q -> Bool in
    45	            guard q + bytes <= FileReceiver.maxQueuedBytes else { return false }
    46	            q += bytes
    47	            return true
    48	        }
    49	        guard ok else { return false }
    50	        let counted = bytes
    51	        queue.async { [self] in
    52	            defer { queued.withLock { $0 -= counted } }
    53	            switch m {
    54	            case let .offer(id, size, name):
    55	                guard files[id] == nil else { reply(.failed(id: id, message: "That file is already on its way.")); return }
    56	                guard files.count < FileReceiver.maxConcurrent else { reply(.failed(id: id, message: "Too many files at once. Send fewer.")); return }
    57	                guard size <= FileReceiver.maxSize else {
    58	                    reply(.failed(id: id, message: "Files over \(FileReceiver.maxSize / 1_048_576) MB do not go across. Change the limit in Ferry Host's settings."))
    59	                    return
    60	                }
    61	                let values = try? downloads.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
    62	                if let free = values?.volumeAvailableCapacityForImportantUsage, UInt64(free) < size + 100_000_000 {
    63	                    reply(.failed(id: id, message: "The Mac does not have room for this file."))
    64	                    return
    65	                }
    66	                let temp = downloads.appendingPathComponent(".ferry-\(UUID().uuidString).partial")
    67	                guard FileManager.default.createFile(atPath: temp.path, contents: nil),
    68	                      let h = try? FileHandle(forWritingTo: temp) else {
    69	                    reply(.failed(id: id, message: "Could not write to Downloads."))
    70	                    return
    71	                }
    72	                files[id] = Incoming(name: BulkMessage.safeName(name), size: size, handle: h, temp: temp)
    73	            case let .chunk(id, offset, data):
    74	                guard var f = files[id], offset == f.received, f.received + UInt64(data.count) <= f.size else {
    75	                    fail(id, "The file arrived out of order.")
    76	                    return
    77	                }
    78	                f.handle.write(data)
    79	                f.hash.update(data: data)
    80	                let before = f.received
    81	                f.received += UInt64(data.count)
    82	                files[id] = f
    83	                if f.received / 1_048_576 != before / 1_048_576 { reply(.progress(id: id, received: f.received)) }
    84	            case let .done(id, sha):
    85	                guard let f = files.removeValue(forKey: id) else { return }
    86	                try? f.handle.close()
    87	                let digest = Data(f.hash.finalize())
    88	                guard f.received == f.size, digest == sha else {
    89	                    try? FileManager.default.removeItem(at: f.temp)
    90	                    reply(.failed(id: id, message: "The file was damaged on the way. Send it again."))
    91	                    return
    92	                }
    93	                let final = uniqueURL(for: f.name)
    94	                do {
    95	                    // Mark it before it appears under its real name; an unmarked file never shows up.
    96	                    guard FileReceiver.quarantine(f.temp, from: phoneName) else {
    97	                        try? FileManager.default.removeItem(at: f.temp)
    98	                        reply(.failed(id: id, message: "Could not mark the file as downloaded. It was not saved."))
    99	                        return
   100	                    }
   101	                    try FileManager.default.moveItem(at: f.temp, to: final)
   102	                    reply(.saved(id: id, name: final.lastPathComponent))
   103	                    HostLog.write("file saved \(final.lastPathComponent) (\(f.size) bytes)")
   104	                } catch {
   105	                    try? FileManager.default.removeItem(at: f.temp)
   106	                    reply(.failed(id: id, message: "Could not save the file."))
   107	                }
   108	            case let .cancel(id):
   109	                fail(id, nil)
   110	            case .saved, .failed, .progress, .ready:
   111	                break
   112	            }
   113	        }
   114	        return true
   115	    }
   116	
   117	    func abandon() {
   118	        queue.async { [self] in
   119	            for (id, _) in files { fail(id, nil) }
   120	        }
   121	    }
   122	
   123	    private func fail(_ id: UInt32, _ message: String?) {
   124	        if let f = files.removeValue(forKey: id) {
   125	            try? f.handle.close()
   126	            try? FileManager.default.removeItem(at: f.temp)
   127	        }
   128	        if let message { reply(.failed(id: id, message: message)) }
   129	    }
   130	
   131	    /// "photo.jpg", then "photo 2.jpg", and so on; never replaces an existing file.
   132	    private func uniqueURL(for name: String) -> URL {
   133	        let base = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
   134	        var candidate = downloads.appendingPathComponent(name)
   135	        var n = 2
   136	        while FileManager.default.fileExists(atPath: candidate.path) {
   137	            candidate = downloads.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
   138	            n += 1
   139	        }
   140	        return candidate
   141	    }
   142	
   143	    /// Marks the file as downloaded from another device, as Safari and AirDrop do.
   144	    @discardableResult
   145	    static func quarantine(_ url: URL, from phone: String) -> Bool {
   146	        let value = String(format: "0081;%08x;Ferry;", Int(Date().timeIntervalSince1970))
   147	        let marked = value.withCString { setxattr(url.path, "com.apple.quarantine", $0, strlen($0), 0, 0) } == 0
   148	        if let plist = try? PropertyListSerialization.data(fromPropertyList: ["Ferry", phone], format: .binary, options: 0) {
   149	            _ = plist.withUnsafeBytes { setxattr(url.path, "com.apple.metadata:kMDItemWhereFroms", $0.baseAddress, plist.count, 0, 0) }
   150	        }
   151	        return marked
   152	    }
   153	}
     1	import AppKit
     2	import Synchronization
     3	import FerryKit
     4	
     5	/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
     6	final class ControlSession: @unchecked Sendable {
     7	    enum Ending: Sendable { case goodbye(Goodbye), silent }
     8	
     9	    let phone: PairedPhone
    10	    let address: String
    11	    private unowned let core: HostCore
    12	    private let channel: SecureChannel
    13	    private let queue = DispatchQueue(label: "ferry.host.session")
    14	    private var helloReceived = false
    15	    private(set) var oneShot = false
    16	    /// Read by the core's deadline timer: a mutex, never a sync onto this session's queue (that could deadlock).
    17	    private let helloFlag = Mutex(false)
    18	    var hasHello: Bool { helloFlag.withLock { $0 } }
    19	    /// The highest state-changing request ID run so far; the phone's IDs only grow, so anything at or below it
    20	    /// is a duplicate however long ago it ran (PRD CONN-9).
    21	    private var lastStateID: UInt32 = 0
    22	    private var pasteApps: Set<String> = []
    23	    /// Request IDs this session already ran, with their replies (PRD CONN-9).
    24	    private var completed: [UInt32: Result<ReplyValue, CommandFailure>] = [:]
    25	    private var inFlightIDs: Set<UInt32> = []
    26	    /// Modifiers held with each pressed key and button, so a re-press after a stall keeps them.
    27	    private var heldMods: [String: ModifierKeys] = [:]
    28	    private var permissions: Permissions
    29	    private var active = false
    30	    private var isLockedState = false
    31	    private var held = HeldInput()
    32	    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    33	    private var timer: DispatchSourceTimer?
    34	    private var historyID: UUID?
    35	    private var ended = false
    36	    private var timings: [InputTiming] = []
    37	    private var lastActivityReport: TimeInterval = 0
    38	    private let sessionID = PairingWindow.randomToken()
    39	    var sessionToken: Data { sessionID }
    40	    private var screen: ScreenStreamer?
    41	    private var video: SecureChannel?
    42	    private var pendingScreen: ScreenRequest?
    43	    private var bulk: SecureChannel?
    44	
    45	    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
    46	        self.core = core
    47	        self.channel = channel
    48	        self.phone = phone
    49	        self.address = address
    50	        self.permissions = phone.permissions
    51	    }
    52	
    53	    func start() {
    54	        channel.attach(
    55	            frames: { [weak self] frame in
    56	                guard let self else { return }
    57	                self.queue.async { self.handle(frame) }
    58	            },
    59	            closed: { [weak self] _ in
    60	                guard let self else { return }
    61	                self.queue.async { self.closed() }
    62	            }
    63	        )
    64	        let t = DispatchSource.makeTimerSource(queue: queue)
    65	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
    66	        t.setEventHandler { [weak self] in self?.tick() }
    67	        timer = t
    68	        t.resume()
    69	    }
    70	
    71	    // MARK: Frames
    72	
    73	    private func handle(_ frame: Frame) {
    74	        guard !ended else { return }
    75	        if !helloReceived {
    76	            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
    77	                end(.goodbye(Goodbye(.protocolError, "Expected hello.")))
    78	                return
    79	            }
    80	            guard hello.protocolVersion == ferryProtocolVersion else {
    81	                end(.goodbye(Goodbye(.versionMismatch, "This Mac runs Ferry protocol \(ferryProtocolVersion). Update the app.")))
    82	                return
    83	            }
    84	            helloReceived = true
    85	            helloFlag.withLock { $0 = true }
    86	            watch.heard(at: now)
    87	            historyID = core.history.begin(phoneID: phone.id, phoneName: phone.name)
    88	            oneShot = hello.oneShot == true
    89	            let result = core.queue.sync { core.register(self, oneShot: oneShot) }
    90	            active = result.active
    91	            isLockedState = core.isLocked
    92	            sendWelcome(controlledBy: result.controlledBy)
    93	            return
    94	        }
    95	        switch frame.type {
    96	        case .input:
    97	            guard let msg = try? InputMessage(decoding: frame.payload) else {
    98	                end(.goodbye(Goodbye(.protocolError, "Bad input frame.")))
    99	                return
   100	            }
   101	            input(msg)
   102	        case .ping:
   103	            guard let ping = try? Ping(decoding: frame.payload) else { return }
   104	            let received = monotonicNanos()
   105	            let pong = Pong(id: ping.id, phoneSent: ping.phoneSent, hostReceived: received, hostSent: monotonicNanos())
   106	            channel.send(Frame(.pong, pong.encoded()))
   107	            watch.heard(at: now)
   108	        case .command:
   109	            guard let env = try? WireJSON.decode(CommandEnvelope.self, from: frame.payload) else {
   110	                end(.goodbye(Goodbye(.protocolError, "Bad command.")))
   111	                return
   112	            }
   113	            command(env)
   114	        case .goodbye:
   115	            end(.silent)
   116	        default:
   117	            end(.goodbye(Goodbye(.protocolError, "Unexpected frame.")))
   118	        }
   119	    }
   120	
   121	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   122	
   123	    private func sendWelcome(controlledBy: String?) {
   124	        let welcome = Welcome(
   125	            hostID: core.identity.hostID, hostName: core.hostName, hostModel: SystemInfo.model,
   126	            osVersion: SystemInfo.osVersion, sessionID: sessionID, permissions: permissions,
   127	            capabilities: SystemInfo.capabilities(), locked: isLockedState, paused: core.isPaused,
   128	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
   129	        channel.send(.welcome, json: welcome)
   130	        send(event: .typingEpoch(core.currentEpoch))
   131	        send(event: .controlledBy(controlledBy))
   132	        if let (id, name) = core.lastFrontApp.withLock({ $0 }) {
   133	            send(event: .frontApp(bundleID: id, name: name))
   134	        } else if let front = NSWorkspace.shared.frontmostApplication {
   135	            send(event: .frontApp(bundleID: front.bundleIdentifier ?? "", name: front.localizedName ?? ""))
   136	        }
   137	        send(event: .focus(core.lastFocus.withLock { $0 }))
   138	    }
   139	
   140	    // MARK: Input (PRD 6.3, 6.4)
   141	
   142	    /// May this session's input reach the Mac right now?
   143	    private var inputAllowed: Bool {
   144	        !oneShot && active && permissions.contains(.input) && !isLockedState && !core.isPaused && !core.localInput.isPaused()
   145	    }
   146	
   147	    private func input(_ msg: InputMessage) {
   148	        watch.heard(at: now)
   149	        let injector = core.injector
   150	        if case let .heartbeat(keys, buttons) = msg.event {
   151	            guard inputAllowed else { releaseAll(); return }
   152	            let changes = held.reconcile(heldKeys: keys, heldButtons: buttons)
   153	            let mods = heldMods
   154	            if !changes.isEmpty { injector.queue.async { ControlSession.apply(changes, injector, mods: mods) } }
   155	            return
   156	        }
   157	        guard inputAllowed else {
   158	            releaseAll()
   159	            return
   160	        }
   161	        held.note(msg.event)
   162	        switch msg.event {
   163	        case let .key(code, down, mods): heldMods["k\(code)"] = down ? mods : nil
   164	        case let .button(b, down, mods): heldMods["b\(b.rawValue)"] = down ? mods : nil
   165	        default: break
   166	        }
   167	        let epochEnds: Bool
   168	        switch msg.event {
   169	        case .button(_, true, _), .scroll(_, _, .began, _): epochEnds = true
   170	        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
   171	        default: epochEnds = false
   172	        }
   173	        let epoch = core.currentEpoch
   174	        let seq = msg.seq, touch = msg.touchTime
   175	        let pasteApp = core.lastFrontApp.withLock { $0.map { pasteApps.contains($0.0) } } ?? false
   176	        injector.queue.async { [weak self] in
   177	            switch msg.event {
   178	            case let .move(dx, dy, raw):
   179	                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
   180	            case let .moveTo(display, x, y):
   181	                injector.move(toDisplay: display, x: Double(x), y: Double(y))
   182	            case let .button(b, down, mods):
   183	                injector.button(b, down: down, modifiers: Injector.flags(for: mods))
   184	            case let .scroll(dx, dy, phase, momentum):
   185	                injector.scroll(fingerDX: Double(dx), fingerDY: Double(dy), phase: phase, momentum: momentum)
   186	            case let .key(code, down, mods):
   187	                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
   188	            case let .text(e, delete, insert):
   189	                // Deletes only count inside the current epoch (PRD KEY-1).
   190	                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
   191	            case let .gesture(g):
   192	                injector.gesture(g)
   193	            case .heartbeat:
   194	                break
   195	            }
   196	            let injected = monotonicNanos()
   197	            guard let self else { return }
   198	            self.queue.async { self.recordTiming(seq: seq, touch: touch, injected: injected) }
   199	        }
   200	        if epochEnds { core.bumpEpoch() }
   201	        if now - lastActivityReport > 0.5 {
   202	            lastActivityReport = now
   203	            core.reportActivity(self, screen: screen != nil)
   204	        }
   205	    }
   206	
   207	    static func apply(_ changes: [HeldInput.Change], _ injector: Injector, mods: [String: ModifierKeys] = [:]) {
   208	        for c in changes {
   209	            switch c {
   210	            case .pressKey(let k): injector.key(k, down: true, modifiers: Injector.flags(for: mods["k\(k)"] ?? []))
   211	            case .releaseKey(let k): injector.key(k, down: false, modifiers: [])
   212	            case .pressButton(let b): injector.button(b, down: true, modifiers: Injector.flags(for: mods["b\(b.rawValue)"] ?? []))
   213	            case .releaseButton(let b): injector.button(b, down: false, modifiers: [])
   214	            }
   215	        }
   216	    }
   217	
   218	    private func releaseAll() {
   219	        let changes = held.releaseAll()
   220	        guard !changes.isEmpty else { return }
   221	        let injector = core.injector
   222	        injector.queue.async { ControlSession.apply(changes, injector) }
   223	    }
   224	
   225	    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
   226	        timings.append(InputTiming(seq: seq, touchTime: touch, injected: injected))
   227	        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
   228	    }
   229	
   230	    // MARK: Commands
   231	
   232	    private func command(_ env: CommandEnvelope) {
   233	        // Duplicates of a state-changing request never run twice.
   234	        if env.command.changesState {
   235	            if let done = completed[env.id] { channel.send(.reply, json: Reply(id: env.id, result: done)); return }
   236	            if inFlightIDs.contains(env.id) { return }
   237	            if env.id <= lastStateID {
   238	                channel.send(.reply, json: Reply(id: env.id, result: .failure(CommandFailure(.failed, "Already handled."))))
   239	                return
   240	            }
   241	            lastStateID = env.id
   242	        }
   243	        if oneShot, !env.command.allowedForOneShot {
   244	            reply(env.id, .failure(CommandFailure(.notPermitted, "Siri and the Action button cannot do that. Open Ferry.")))
   245	            return
   246	        }
   247	        if case .setPasteApps(let ids) = env.command {
   248	            pasteApps = Set(ids.prefix(200))
   249	            reply(env.id, .success(.done))
   250	            return
   251	        }
   252	        if isLockedState, !env.command.allowedWhileLocked {
   253	            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
   254	            return
   255	        }
   256	        if case .takeOver = env.command {
   257	            core.takeOver(self)
   258	            reply(env.id, .success(.done))
   259	            return
   260	        }
   261	        let perm = env.command.requiredPermission
   262	        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
   263	            reply(env.id, .failure(CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")))
   264	            return
   265	        }
   266	        if env.command.changesState, !active {
   267	            reply(env.id, .failure(CommandFailure(.busy, "Another phone is in control.")))
   268	            return
   269	        }
   270	        if let id = historyID, !perm.isEmpty { core.history.used(perm, in: id) }
   271	        if env.command.changesState { inFlightIDs.insert(env.id) }
   272	        switch env.command {
   273	        case .startScreen(let r):
   274	            guard SystemInfo.capabilities().canCaptureScreen else {
   275	                reply(env.id, .failure(CommandFailure(.permissionMissing, "Turn on Screen Recording for Ferry Host in System Settings, then try again.")))
   276	                return
   277	            }
   278	            stopScreen()
   279	            pendingScreen = r
   280	            guard let token = core.issueToken(for: self, role: .video, controlHash: channel.info?.handshakeHash ?? Data()) else {
   281	                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
   282	                return
   283	            }
   284	            reply(env.id, .success(.screenStarted(channelToken: token)))
   285	        case .updateScreen(let r):
   286	            pendingScreen = r
   287	            if let s = screen { Task { await s.update(r) } }
   288	            reply(env.id, .success(.done))
   289	        case .stopScreen:
   290	            stopScreen()
   291	            reply(env.id, .success(.done))
   292	        case .requestKeyframe:
   293	            screen?.requestKeyframe()
   294	            reply(env.id, .success(.done))
   295	        case .openBulk:
   296	            guard let token = core.issueToken(for: self, role: .bulk, controlHash: channel.info?.handshakeHash ?? Data()) else {
   297	                reply(env.id, .failure(CommandFailure(.busy, "Try again in a moment.")))
   298	                return
   299	            }
   300	            reply(env.id, .success(.channelToken(token)))
   301	        default:
   302	            let closeAfter = oneShot
   303	            core.commands.run(env, for: self) { [weak self] result in
   304	                guard let self else { return }
   305	                self.reply(env.id, result)
   306	                // A one-shot gets one command, then the connection ends (PRD INT-1).
   307	                if closeAfter { self.queue.asyncAfter(deadline: .now() + 0.5) { self.end(.silent) } }
   308	            }
   309	        }
   310	    }
   311	
   312	    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
   313	        queue.async { [self] in
   314	            if inFlightIDs.remove(id) != nil {
   315	                completed[id] = result
   316	                if completed.count > 256, let oldest = completed.keys.min() { completed[oldest] = nil }
   317	            }
   318	            // A reply over the frame limit would make the phone drop the channel; say so instead.
   319	            let encoded = (try? WireJSON.encode(Reply(id: id, result: result))) ?? Data()
   320	            if encoded.count > FrameType.reply.maxPayload {
   321	                channel.send(.reply, json: Reply(id: id, result: .failure(CommandFailure(.failed, "That is too large to send to the phone."))))
   322	            } else {
   323	                channel.send(Frame(.reply, encoded))
   324	            }
   325	        }
   326	    }
   327	
   328	    // MARK: Events and state
   329	
   330	    func send(event: HostEvent) {
   331	        queue.async { [self] in
   332	            guard helloReceived, !ended else { return }
   333	            channel.send(.event, json: event)
   334	        }
   335	    }
   336	
   337	    func setActive(_ value: Bool, controlledBy: String?) {
   338	        queue.async { [self] in
   339	            active = value
   340	            if !value { releaseAll() }
   341	            channel.send(.event, json: HostEvent.controlledBy(controlledBy))
   342	        }
   343	    }
   344	
   345	    /// The video channel arrived with a valid token: start capturing (PRD SCR-1).
   346	    func attachVideo(_ ch: SecureChannel) {
   347	        queue.async { [self] in
   348	            guard !ended, !isLockedState, let request = pendingScreen, permissions.contains(.screen) else { ch.close(); return }
   349	            video?.close()
   350	            video = ch
   351	            let streamer = ScreenStreamer(request: request, send: { frame in
   352	                ch.send(Frame(.videoFrame, frame.encoded()))
   353	            }, onError: { [weak self] message in
   354	                self?.send(event: .screenError(message))
   355	            })
   356	            screen = streamer
   357	            ch.attach(frames: { [weak streamer] frame in
   358	                if frame.type == .videoAck, let ack = try? VideoAck(decoding: frame.payload) { streamer?.ack(ack.number) }
   359	            }, closed: { [weak self] _ in
   360	                guard let self else { return }
   361	                self.queue.async { if self.video === ch { self.stopScreen() } }
   362	            })
   363	            core.reportActivity(self, screen: true)
   364	            Task { await streamer.start() }
   365	        }
   366	    }
   367	
   368	    /// The bulk channel arrived with a valid token: receive files into Downloads (PRD FILE-1).
   369	    func attachBulk(_ ch: SecureChannel) {
   370	        queue.async { [self] in
   371	            guard !ended, !isLockedState, permissions.contains(.files) else { ch.close(); return }
   372	            bulk?.close()
   373	            bulk = ch
   374	            let receiver = FileReceiver(phoneName: phone.name) { [weak ch] message in ch?.send(Frame(.bulk, message.encoded())) }
   375	            ch.attach(frames: { [weak ch] frame in
   376	                guard frame.type == .bulk, let m = try? BulkMessage(decoding: frame.payload) else { return }
   377	                if !receiver.handle(m) { ch?.close() }
   378	            }, closed: { _ in receiver.abandon() })
   379	            // Offers start only after this, so nothing the phone sends can arrive before the receiver exists.
   380	            ch.send(Frame(.bulk, BulkMessage.ready.encoded()))
   381	        }
   382	    }
   383	
   384	    private func stopScreen() {
   385	        screen?.stop()
   386	        screen = nil
   387	        video?.close()
   388	        video = nil
   389	        core.dropTokens(for: self)
   390	    }
   391	
   392	    func locked() {
   393	        queue.async { [self] in
   394	            isLockedState = true
   395	            stopScreen()
   396	            bulk?.close()
   397	            bulk = nil
   398	            releaseAll()
   399	            channel.send(.event, json: HostEvent.locked(true))
   400	        }
   401	    }
   402	
   403	    func updatePermissions(_ p: Permissions) {
   404	        queue.async { [self] in
   405	            permissions = p
   406	            if !p.contains(.input) { releaseAll() }
   407	            if !p.contains(.screen) { stopScreen() }
   408	            if !p.contains(.files) { bulk?.close(); bulk = nil }
   409	            if !p.contains(.sleep) { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
   410	            channel.send(.event, json: HostEvent.permissions(p))
   411	        }
   412	    }
   413	
   414	    private func tick() {
   415	        guard helloReceived, !ended else { return }
   416	        if watch.isSilent(at: now) { releaseAll() }
   417	        if !timings.isEmpty, Int(now * 10) % 10 == 0 {
   418	            channel.send(.event, json: HostEvent.inputTimings(timings))
   419	            timings = []
   420	        }
   421	    }
   422	
   423	    func end(_ how: Ending) {
   424	        queue.async { [self] in
   425	            guard !ended else { return }
   426	            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
   427	            else { channel.close() }
   428	            closed()
   429	        }
   430	    }
   431	
   432	    private func closed() {
   433	        guard !ended else { return }
   434	        ended = true
   435	        timer?.cancel()
   436	        stopScreen()
   437	        bulk?.close()
   438	        if !oneShot { core.commands.keepAwake.set(false, reason: "phone:\(phone.id)") }
   439	        releaseAll()
   440	        if let id = historyID { core.history.end(id) }
   441	        core.unregister(self)
   442	    }
   443	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Wire/Commands.swift | sed -n '1,125p'; nl -ba FerryHost/Session/HostCore.swift | sed -n '130,460p'; nl -ba FerryHost/Session/CommandRouter.swift | sed -n '1,180p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	
     3	public enum MediaAction: String, Codable, Sendable, CaseIterable {
     4	    case playPause, next, previous
     5	}
     6	
     7	public enum PowerAction: String, Codable, Sendable {
     8	    case lock, displayOff, sleep, restart, shutDown
     9	}
    10	
    11	/// A request from the phone. Every command that changes state carries a request ID (PRD CONN-9).
    12	public enum Command: Codable, Sendable, Equatable {
    13	    // Media and sound
    14	    case media(MediaAction)
    15	    case getVolume
    16	    case setVolume(Float)
    17	    case stepVolume(up: Bool)
    18	    case setMuted(Bool)
    19	    case setOutputDevice(id: UInt32)
    20	    case listOutputDevices
    21	    case stepBrightness(up: Bool)
    22	    case nowPlaying
    23	    // Apps
    24	    case listRunningApps
    25	    case listInstalledApps
    26	    case activateApp(bundleID: String)
    27	    case hideApp(bundleID: String)
    28	    case quitApp(bundleID: String)
    29	    case forceQuitApp(bundleID: String)
    30	    case launchApp(bundleID: String)
    31	    case appIcon(bundleID: String, size: Int)
    32	    case openURL(String)
    33	    // System
    34	    case power(PowerAction)
    35	    case keepAwake(Bool)
    36	    case systemStatus
    37	    // Shortcuts
    38	    case listShortcuts
    39	    case runShortcut(id: String, input: String?)
    40	    case cancel(requestID: UInt32)
    41	    // Clipboard
    42	    case pasteToMac(ClipboardItem)
    43	    case copyFromMac
    44	    // Files
    45	    case openBulk
    46	    // Keyboard
    47	    case keyboardClosed(fieldID: String)
    48	    /// Apps that ignore Unicode key events and need the paste path (PRD KEY-2), by bundle ID.
    49	    case setPasteApps([String])
    50	    // Screen
    51	    case startScreen(ScreenRequest)
    52	    case updateScreen(ScreenRequest)
    53	    case stopScreen
    54	    case requestKeyframe
    55	    // Session
    56	    case takeOver
    57	
    58	    /// Commands that change something on the Mac; the phone never resends these after a reconnect.
    59	    public var changesState: Bool {
    60	        switch self {
    61	        case .getVolume, .listOutputDevices, .nowPlaying, .listRunningApps, .listInstalledApps, .appIcon, .systemStatus,
    62	             .listShortcuts, .copyFromMac, .requestKeyframe:
    63	            false
    64	        default:
    65	            true
    66	        }
    67	    }
    68	
    69	    /// The permission this command needs (PRD PAIR-6).
    70	    public var requiredPermission: Permissions {
    71	        switch self {
    72	        case .media, .getVolume, .setVolume, .stepVolume, .setMuted, .setOutputDevice, .listOutputDevices, .stepBrightness, .nowPlaying:
    73	            .media
    74	        case .listRunningApps, .listInstalledApps, .activateApp, .hideApp, .quitApp, .forceQuitApp, .launchApp, .appIcon, .openURL:
    75	            .apps
    76	        case .power(let a):
    77	            switch a {
    78	            case .lock, .displayOff: .lockAndDisplay
    79	            case .sleep: .sleep
    80	            case .restart, .shutDown: .restart
    81	            }
    82	        case .keepAwake: .sleep
    83	        case .systemStatus, .cancel, .takeOver, .keyboardClosed, .setPasteApps: []
    84	        case .listShortcuts, .runShortcut: .shortcuts
    85	        case .pasteToMac, .copyFromMac: .clipboard
    86	        case .openBulk: .files
    87	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe: .screen
    88	        }
    89	    }
    90	
    91	    /// What a one-shot connection (Siri, the Action button) may ask for: one of these, then it closes (PRD INT-1).
    92	    public var allowedForOneShot: Bool {
    93	        switch self {
    94	        case .media, .getVolume, .setVolume, .stepVolume, .setMuted, .listShortcuts, .runShortcut, .systemStatus:
    95	            true
    96	        case .power(let a):
    97	            a == .lock || a == .displayOff
    98	        default:
    99	            false
   100	        }
   101	    }
   102	
   103	    /// Allowed while the Mac is locked (PRD CONN-7), still subject to `requiredPermission`.
   104	    public var allowedWhileLocked: Bool {
   105	        switch self {
   106	        case .media, .getVolume, .setVolume, .stepVolume, .setMuted:
   107	            true
   108	        case .power(let a):
   109	            a == .displayOff || a == .sleep
   110	        default:
   111	            false
   112	        }
   113	    }
   114	}
   115	
   116	public struct CommandEnvelope: Codable, Sendable, Equatable {
   117	    public var id: UInt32
   118	    public var command: Command
   119	    public init(id: UInt32, command: Command) { self.id = id; self.command = command }
   120	}
   121	
   122	public enum ClipboardItem: Codable, Sendable, Equatable {
   123	    case text(String)
   124	    case url(String)
   125	    case png(Data)
   130	    /// Decides inside the handshake whether a proven key may continue; it changes nothing.
   131	    private func authorize(role: ChannelRole, key: Data) -> Bool {
   132	        if trust.isBlocked(key) { return false }
   133	        switch role {
   134	        case .pair:
   135	            return queue.sync { pairing?.isOpen == true && !(pairing?.isExpired(at: now) ?? true) && !backoff.isBlocked(at: wallNow) }
   136	        case .control, .video, .bulk:
   137	            return trust.isTrusted(key)
   138	        }
   139	    }
   140	
   141	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   142	    /// The pairing backoff is saved across restarts and reboots, so it runs on the wall clock.
   143	    private var wallNow: TimeInterval { Date().timeIntervalSince1970 }
   144	    /// Recently consumed pairing tokens: a match is always reported as reuse, even after the window closed.
   145	    private var consumedTokens: [(token: Data, until: TimeInterval)] = []
   146	    /// Channels that finished the handshake but have not sent their first transport message yet.
   147	    private var preHello = 0
   148	    static let maxPreHello = 8
   149	
   150	    // MARK: Control sessions
   151	
   152	    /// A channel must send its first transport message within 3 s, and at most a few may wait at once, so a
   153	    /// replayed first handshake message cannot pile up sessions (Codex M1 review).
   154	    func admitPreHello(_ channel: SecureChannel, until hello: @escaping @Sendable () -> Bool) -> Bool {
   155	        guard preHello < HostCore.maxPreHello else { channel.close(); return false }
   156	        preHello += 1
   157	        queue.asyncAfter(deadline: .now() + 3) { [weak self, weak channel] in
   158	            guard let self else { return }
   159	            self.preHello -= 1
   160	            if !hello() { channel?.close() }
   161	        }
   162	        return true
   163	    }
   164	
   165	    private func startControlSession(channel: SecureChannel, info: ChannelInfo, address: String) {
   166	        guard let phone = trust.phone(forKey: info.remoteStaticKey) else { channel.close(); return }
   167	        let session = ControlSession(core: self, channel: channel, phone: phone, address: address)
   168	        guard admitPreHello(channel, until: { [weak session] in session?.hasHello ?? true }) else { return }
   169	        controls[ObjectIdentifier(session)] = session
   170	        session.start()
   171	    }
   172	
   173	    /// Called on `queue` once the session's hello has arrived.
   174	    func register(_ session: ControlSession, oneShot: Bool = false) -> (active: Bool, controlledBy: String?) {
   175	        if oneShot {
   176	            // Siri or the Action button: in control only if nobody else is (PRD INT-1).
   177	            let free = activeID == nil || controls[activeID!] == nil || controls[activeID!]?.phone.id == session.phone.id
   178	            publishSessions()
   179	            return (free, free ? nil : controls[activeID!]?.phone.name)
   180	        }
   181	        // The same phone reconnecting replaces its old session.
   182	        for (id, other) in controls where other !== session && other.phone.id == session.phone.id && !other.oneShot {
   183	            other.end(.goodbye(Goodbye(.takenOver, "Replaced by a new connection from the same phone.")))
   184	            controls[id] = nil
   185	            if activeID == id { activeID = nil }
   186	        }
   187	        if activeID == nil || controls[activeID!] == nil {
   188	            activeID = ObjectIdentifier(session)
   189	        }
   190	        trust.update(id: session.phone.id) { $0.lastSeen = Date() }
   191	        publishSessions()
   192	        let active = activeID == ObjectIdentifier(session)
   193	        return (active, active ? nil : controls[activeID!]?.phone.name)
   194	    }
   195	
   196	    func takeOver(_ session: ControlSession) {
   197	        queue.async { [self] in
   198	            guard controls[ObjectIdentifier(session)] != nil else { return }
   199	            if let id = activeID, id != ObjectIdentifier(session), let old = controls[id] {
   200	                old.end(.goodbye(Goodbye(.takenOver, "\(session.phone.name) took over.")))
   201	                controls[id] = nil
   202	            }
   203	            activeID = ObjectIdentifier(session)
   204	            publishSessions()
   205	            // The old session's release goes through its queue, then the injector's; activate after both.
   206	            let injector = injector
   207	            DispatchQueue.global().asyncAfter(deadline: .now() + 0.05) {
   208	                injector.queue.async { session.setActive(true, controlledBy: nil) }
   209	            }
   210	        }
   211	    }
   212	
   213	    func isActive(_ session: ControlSession) -> Bool {
   214	        queue.sync { activeID == ObjectIdentifier(session) }
   215	    }
   216	
   217	    func unregister(_ session: ControlSession) {
   218	        queue.async { [self] in
   219	            let id = ObjectIdentifier(session)
   220	            controls[id] = nil
   221	            if activeID == id {
   222	                activeID = nil
   223	                // Hand control to another connected phone, if any, as standby promoted.
   224	                if let (nextID, next) = controls.first {
   225	                    activeID = nextID
   226	                    next.setActive(true, controlledBy: nil)
   227	                }
   228	            }
   229	            publishSessions()
   230	        }
   231	    }
   232	
   233	    private func publishSessions() {
   234	        let list = controls.map { id, s in
   235	            SessionSummary(id: s.phone.id, phoneName: s.phone.name, model: s.phone.model, active: id == activeID, address: s.address)
   236	        }
   237	        ui(.sessions(list.sorted { $0.active && !$1.active }))
   238	    }
   239	
   240	    func reportActivity(_ session: ControlSession, screen: Bool) {
   241	        ui(.activity(phoneName: session.phone.name, screen: screen))
   242	    }
   243	
   244	    /// Sends an event to every connected phone.
   245	    func broadcast(_ e: HostEvent) {
   246	        queue.async { [self] in controls.values.forEach { $0.send(event: e) } }
   247	    }
   248	
   249	    func frontAppChanged(bundleID: String, name: String) {
   250	        lastFrontApp.withLock { $0 = (bundleID, name) }
   251	        broadcast(.frontApp(bundleID: bundleID, name: name))
   252	        bumpEpoch()
   253	    }
   254	
   255	    func focusChanged(_ field: FocusedField?) {
   256	        lastFocus.withLock { $0 = field }
   257	        broadcast(.focus(field))
   258	        bumpEpoch()
   259	    }
   260	
   261	    // MARK: Secondary channels
   262	
   263	    /// A 32-byte token for one secondary channel, bound to this phone key, the control handshake and the role,
   264	    /// valid 10 s and consumed on use.
   265	    /// At most one outstanding token per session and role, and at most 64 overall.
   266	    func issueToken(for session: ControlSession, role: ChannelRole, controlHash: Data) -> Data? {
   267	        let token = PairingWindow.randomToken() + PairingWindow.randomToken()
   268	        return queue.sync { () -> Data? in
   269	            let t = now
   270	            channelTokens = channelTokens.filter { $0.value.expires > t && $0.value.session != nil
   271	                && !($0.value.session === session && $0.value.role == role) }
   272	            guard channelTokens.count < 64 else { return nil }
   273	            channelTokens[token] = ChannelToken(session: session, role: role, phoneKey: session.phone.publicKey,
   274	                                                controlHash: controlHash, expires: t + 10)
   275	            return token
   276	        }
   277	    }
   278	
   279	    /// Invalidates every token a session holds: control closed, locked, revoked or handed over.
   280	    func dropTokens(for session: ControlSession) {
   281	        queue.async { [self] in channelTokens = channelTokens.filter { $0.value.session !== session && $0.value.session != nil } }
   282	    }
   283	
   284	    private func startSecondary(channel: SecureChannel, info: ChannelInfo) {
   285	        let role = channel.role
   286	        let got = Mutex(false)
   287	        guard admitPreHello(channel, until: { got.withLock { $0 } }) else { return }
   288	        channel.attach(frames: { [weak self] frame in
   289	            guard let self else { return }
   290	            self.queue.async {
   291	                // Nothing happens until the first transport message proves the token (PRD section 9).
   292	                let first = got.withLock { done in defer { done = true }; return !done }
   293	                guard first else { return }
   294	                // Every binding is checked before the token is consumed, so a copied token presented by another
   295	                // key cannot use up the real phone's token.
   296	                guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
   297	                      hello.protocolVersion == ferryProtocolVersion, hello.role == role, let token = hello.channelToken,
   298	                      let entry = self.channelTokens[token],
   299	                      entry.role == role, entry.expires > self.now, entry.phoneKey == info.remoteStaticKey,
   300	                      let session = entry.session, hello.sessionID == session.sessionToken else {
   301	                    channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid))) ?? Data()), thenClose: true)
   302	                    return
   303	                }
   304	                self.channelTokens[token] = nil
   305	                if role == .bulk { session.attachBulk(channel) } else { session.attachVideo(channel) }
   306	            }
   307	        }, closed: { _ in })
   308	    }
   309	
   310	    // MARK: Typing epochs (PRD KEY-1)
   311	
   312	    var currentEpoch: UInt32 { queue.sync { typingEpoch } }
   313	
   314	    /// Ends the typing epoch: the Mac's caret may have moved.
   315	    func bumpEpoch() {
   316	        queue.async { [self] in
   317	            typingEpoch &+= 1
   318	            let e = typingEpoch
   319	            for s in controls.values { s.send(event: .typingEpoch(e)) }
   320	        }
   321	    }
   322	
   323	    // MARK: Pause, lock, local input, sleep
   324	
   325	    func setPaused(_ value: Bool) {
   326	        paused.withLock { $0 = value }
   327	        if value { injector.queue.async { [injector] in injector.releaseEverything() } }
   328	        queue.async { [self] in controls.values.forEach { $0.send(event: .paused(value)) } }
   329	        ui(.paused(value))
   330	    }
   331	
   332	    private func localInputStarted() {
   333	        injector.queue.async { [injector] in injector.releaseEverything() }
   334	        bumpEpoch()
   335	        queue.async { [self] in controls.values.forEach { $0.send(event: .localInput) } }
   336	    }
   337	
   338	    private func lockChanged(_ locked: Bool) {
   339	        ui(.locked(locked))
   340	        queue.async { [self] in
   341	            if locked {
   342	                injector.queue.async { [injector] in injector.releaseEverything() }
   343	                controls.values.forEach { $0.locked() }
   344	            } else {
   345	                // A fresh handshake after unlock (PRD CONN-7): the phones reconnect by themselves.
   346	                controls.values.forEach { $0.end(.goodbye(Goodbye(.locked, "The Mac was unlocked. Reconnecting."))) }
   347	                controls.removeAll()
   348	                activeID = nil
   349	                publishSessions()
   350	            }
   351	        }
   352	    }
   353	
   354	    private func goingToSleep() {
   355	        queue.sync { controls.values.forEach { $0.send(event: .goingToSleep) } }
   356	    }
   357	
   358	    func revoke(phoneID: String) {
   359	        queue.async { [self] in
   360	            for (id, s) in controls where s.phone.id == phoneID {
   361	                s.end(.goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
   362	                controls[id] = nil
   363	                if activeID == id { activeID = nil }
   364	            }
   365	            publishSessions()
   366	        }
   367	    }
   368	
   369	    /// Stop from the pill or menu: ends the session but keeps the phone paired. The phone does not reconnect
   370	    /// by itself after this.
   371	    func revokeSession(phoneID: String) {
   372	        queue.async { [self] in
   373	            for (id, s) in controls where s.phone.id == phoneID {
   374	                s.end(.goodbye(Goodbye(.userStopped, "Stopped at the Mac.")))
   375	                controls[id] = nil
   376	                if activeID == id { activeID = nil }
   377	            }
   378	            publishSessions()
   379	        }
   380	    }
   381	
   382	    func permissionsChanged(phoneID: String) {
   383	        guard let phone = trust.all.first(where: { $0.id == phoneID }) else { return }
   384	        queue.async { [self] in
   385	            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
   386	        }
   387	    }
   388	
   389	    // MARK: Pairing (PRD PAIR-2, PAIR-3)
   390	
   391	    func openPairing() {
   392	        queue.async { [self] in
   393	            let window: PairingWindow
   394	            if pairing?.isOpen == true, let p = pairing, !p.isExpired(at: now) { window = p } else { window = PairingWindow(now: now) }
   395	            pairing = window
   396	            let invite = PairingInvite(hostPublicKey: identity.keyPair.publicKey, token: window.token,
   397	                                       port: server.port == 0 ? HostServer.defaultPort : server.port,
   398	                                       addresses: HostServer.localAddresses(), hostName: hostName)
   399	            guard let url = try? invite.url() else { return }
   400	            ui(.pairingOpened(invite: url, expiresAt: Date().addingTimeInterval(window.lifetime - (now - window.openedAt))))
   401	            queue.asyncAfter(deadline: .now() + window.lifetime + 0.5) { [weak self] in
   402	                guard let self, let p = self.pairing, p.token == window.token else { return }
   403	                self.closePairing()
   404	            }
   405	        }
   406	    }
   407	
   408	    func closePairing() {
   409	        queue.async { [self] in
   410	            pairing?.close()
   411	            pairing = nil
   412	            ui(.pairingClosed)
   413	        }
   414	    }
   415	
   416	    private func startPairSession(channel: SecureChannel, info: ChannelInfo) {
   417	        let s = PairSession(core: self, channel: channel, info: info)
   418	        guard admitPreHello(channel, until: { [weak s] in s?.hasHello ?? true }) else { return }
   419	        pairSessions[s.id] = s
   420	        s.start()
   421	    }
   422	
   423	    /// The token from a pair session's first transport message.
   424	    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
   425	        consumedTokens.removeAll { $0.until < now }
   426	        let tombstoned = consumedTokens.contains { PairingWindow.constantTimeEqual($0.token, token) }
   427	        var result: PairingWindow.Check
   428	        if tombstoned {
   429	            result = .reused
   430	        } else if var window = pairing {
   431	            result = window.check(token, at: now)
   432	            pairing = window
   433	            if result == .accepted { consumedTokens.append((token, now + 600)) }
   434	        } else {
   435	            result = .closed
   436	        }
   437	        switch result {
   438	        case .accepted:
   439	            backoff.succeeded()
   440	            _ = pairing
   441	        case .reused:
   442	            // Someone else holds this QR: cancel whatever is waiting for Allow.
   443	            for (id, other) in pairSessions where other !== session && other.awaitingAllow {
   444	                other.finish(.tokenReused)
   445	                pairSessions[id] = nil
   446	            }
   447	            ui(.allowCancelled("Someone else used this pairing code. Start pairing again."))
   448	            pairing?.close()
   449	            pairing = nil
   450	            ui(.pairingClosed)
   451	        case .wrong, .expired, .closed:
   452	            backoff.failed(at: wallNow)
   453	        }
   454	        if let d = try? JSONEncoder().encode(backoff) { UserDefaults.standard.set(d, forKey: "pairingBackoff") }
   455	        return result
   456	    }
   457	
   458	    func requestAllow(_ session: PairSession) {
   459	        ui(.allowRequest(AllowRequest(id: session.id, phoneName: session.phoneName, model: session.phoneModel,
   460	                                      matchCode: session.matchCode, publicKey: session.info.remoteStaticKey)))
     1	import AppKit
     2	import IOKit.pwr_mgt
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Carries out phone commands after `ControlSession` has checked permission, lock state and control.
     7	final class CommandRouter: @unchecked Sendable {
     8	    weak var core: HostCore?
     9	    let keepAwake = KeepAwake()
    10	    private let work = DispatchQueue(label: "ferry.host.commands", attributes: .concurrent)
    11	    /// Running Shortcuts by session and request ID (request IDs are only unique within one session).
    12	    private let running = Mutex<[String: Process]>([:])
    13	
    14	    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void
    15	
    16	    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
    17	        guard let core else { return }
    18	        let injector = core.injector
    19	        switch env.command {
    20	        // Media and sound
    21	        case .media(let a):
    22	            injector.queue.async {
    23	                injector.systemKey(a == .playPause ? .play : a == .next ? .next : .previous)
    24	                done(.success(.done))
    25	            }
    26	        case .getVolume:
    27	            done(.success(.volume(Audio.currentVolume())))
    28	        case .setVolume(let v):
    29	            done(Audio.setVolume(v) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    30	        case .stepVolume(let up):
    31	            let cur = Audio.currentVolume()
    32	            guard let level = cur.level else { done(.failure(noVolume())); return }
    33	            _ = Audio.setVolume(level + (up ? 0.0625 : -0.0625))
    34	            done(.success(.volume(Audio.currentVolume())))
    35	        case .setMuted(let m):
    36	            done(Audio.setMuted(m) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    37	        case .listOutputDevices:
    38	            done(.success(.outputDevices(Audio.outputDevices())))
    39	        case .setOutputDevice(let id):
    40	            done(Audio.setDefaultOutput(id) ? .success(.volume(Audio.currentVolume())) : .failure(CommandFailure(.failed, "Could not switch to that output.")))
    41	        case .stepBrightness(let up):
    42	            guard SystemInfo.hasBuiltInDisplay else {
    43	                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
    44	                return
    45	            }
    46	            injector.queue.async { injector.systemKey(up ? .brightnessUp : .brightnessDown); done(.success(.done)) }
    47	        case .nowPlaying:
    48	            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
    49	
    50	        // Apps
    51	        case .listRunningApps:
    52	            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
    53	        case .listInstalledApps:
    54	            work.async { done(.success(.installedApps(Apps.installed()))) }
    55	        case .activateApp(let id):
    56	            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    57	        case .hideApp(let id):
    58	            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    59	        case .quitApp(let id):
    60	            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    61	        case .forceQuitApp(let id):
    62	            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    63	        case .launchApp(let id):
    64	            Apps.launch(id) { ok in done(ok ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not installed."))) }
    65	        case .appIcon(let id, let size):
    66	            DispatchQueue.main.async {
    67	                if let png = Apps.icon(id, size: min(max(size, 16), 256)) { done(.success(.icon(png))) }
    68	                else { done(.failure(CommandFailure(.notFound, "No icon."))) }
    69	            }
    70	        case .openURL(let s):
    71	            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
    72	                done(.failure(CommandFailure(.notPermitted, "Only web links open from the phone.")))
    73	                return
    74	            }
    75	            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
    76	
    77	        // System
    78	        case .power(let a):
    79	            power(a, done: done)
    80	        case .keepAwake(let on):
    81	            keepAwake.set(on, reason: "phone:\(session.phone.id)")
    82	            done(.success(.systemStatus(status())))
    83	        case .systemStatus:
    84	            done(.success(.systemStatus(status())))
    85	
    86	        // Shortcuts
    87	        case .listShortcuts:
    88	            work.async { [self] in done(listShortcuts()) }
    89	        case .runShortcut(let id, let input):
    90	            let key = "\(ObjectIdentifier(session).hashValue):\(env.id)"
    91	            work.async { [self] in done(runShortcut(id, input: input, key: key)) }
    92	        case .cancel(let requestID):
    93	            let key = "\(ObjectIdentifier(session).hashValue):\(requestID)"
    94	            running.withLock { $0[key]?.terminate() }
    95	            done(.success(.done))
    96	
    97	        // Clipboard
    98	        case .pasteToMac(let item):
    99	            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
   100	        case .copyFromMac:
   101	            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }
   102	
   103	        case .keyboardClosed, .setPasteApps:
   104	            done(.success(.done))
   105	        case .openBulk:
   106	            done(.failure(CommandFailure(.failed, "Handled by the session.")))
   107	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe:
   108	            done(.failure(CommandFailure(.unsupported, "Screen arrives in a later build.")))
   109	        case .takeOver:
   110	            done(.success(.done))
   111	        }
   112	    }
   113	
   114	    private func noVolume() -> CommandFailure {
   115	        CommandFailure(.unsupported, "\(Audio.currentVolume().deviceName) has no volume control on the Mac. Use the device's own controls.")
   116	    }
   117	
   118	    func status() -> SystemStatus {
   119	        let b = SystemInfo.battery()
   120	        return SystemStatus(batteryPercent: b?.percent, charging: b?.charging, onPower: SystemInfo.onPower,
   121	                            keepingAwake: keepAwake.isOn, osVersion: SystemInfo.osVersion, model: SystemInfo.model)
   122	    }
   123	
   124	    // MARK: Power (PRD SYS-1 to SYS-3)
   125	
   126	    private func power(_ a: PowerAction, done: @escaping Done) {
   127	        guard let core else { return }
   128	        switch a {
   129	        case .lock:
   130	            core.injector.queue.async { core.injector.lockScreen() }
   131	            // Report success only once the session reads as locked.
   132	            work.asyncAfter(deadline: .now() + 1.5) {
   133	                done(SessionStateMonitor.readLocked() ? .success(.done) : .failure(CommandFailure(.failed, "The Mac did not lock. Its lock shortcut may be changed or turned off.")))
   134	            }
   135	        case .displayOff:
   136	            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
   137	        case .sleep:
   138	            work.asyncAfter(deadline: .now() + 0.3) {
   139	                let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
   140	                let r = IOPMSleepSystem(port)
   141	                IOServiceClose(port)
   142	                done(r == kIOReturnSuccess ? .success(.done) : .failure(CommandFailure(.failed, "The Mac refused to sleep.")))
   143	            }
   144	        case .restart, .shutDown:
   145	            let verb = a == .restart ? "restart" : "shut down"
   146	            DispatchQueue.main.async {
   147	                let script = NSAppleScript(source: "tell application \"System Events\" to \(verb)")
   148	                var error: NSDictionary?
   149	                script?.executeAndReturnError(&error)
   150	                if let error {
   151	                    done(.failure(CommandFailure(.permissionMissing, "The Mac did not \(verb): \(error[NSAppleScript.errorMessage] ?? "Automation is not allowed"). An open document may also be waiting at the Mac.")))
   152	                } else {
   153	                    done(.success(.done))
   154	                }
   155	            }
   156	        }
   157	    }
   158	
   159	    // MARK: Shortcuts (PRD SC-1)
   160	
   161	    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
   162	        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
   163	        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
   164	        let list = out.split(separator: "\n").compactMap { line -> ShortcutInfo? in
   165	            let s = String(line)
   166	            guard s.hasSuffix(")"), let open = s.range(of: " (", options: .backwards) else { return nil }
   167	            let id = String(s[open.upperBound..<s.index(before: s.endIndex)])
   168	            return ShortcutInfo(id: id, name: String(s[..<open.lowerBound]))
   169	        }
   170	        return .success(.shortcuts(list))
   171	    }
   172	
   173	    private func runShortcut(_ id: String, input: String?, key: String) -> Result<ReplyValue, CommandFailure> {
   174	        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
   175	        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
   176	        defer { try? FileManager.default.removeItem(at: dir) }
   177	        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
   178	        if let input {
   179	            let inURL = dir.appendingPathComponent("in.txt")
   180	            try? Data(String(input.prefix(100_000)).utf8).write(to: inURL)

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/Screen/ScreenStreamer.swift | sed -n '1,360p'; nl -ba Ferry/Connection/ScreenSession.swift | sed -n '1,340p'; nl -ba Ferry/Modes/Screen.swift | sed -n '1,330p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import CoreMedia
     3	import ScreenCaptureKit
     4	import VideoToolbox
     5	import FerryKit
     6	
     7	/// Captures a display and encodes it for the phone (PRD 6.5), following the screen spike (docs/spikes/screen.md):
     8	/// HEVC with low-latency rate control on the hardware encoder (H.264 as the fallback), keyframes only at the
     9	/// start, on request and on zoom jumps, parameter sets with every keyframe, and at most two frames in flight,
    10	/// dropping before encoding when the phone falls behind.
    11	final class ScreenStreamer: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    12	    let queue = DispatchQueue(label: "ferry.host.screen", qos: .userInteractive)
    13	    private var stream: SCStream?
    14	    private var encoder: VTCompressionSession?
    15	    private var codec: VideoFrame.Codec = .hevc
    16	    private var request: ScreenRequest
    17	    private var displayID: CGDirectDisplayID = 0
    18	    private var displayBounds: CGRect = .zero
    19	    private var region = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    20	    private var outputSize = CGSize(width: 1920, height: 1080)
    21	    private var forceKeyframe = true
    22	    private var inFlight: [UInt32: TimeInterval] = [:]
    23	    private var number: UInt32 = 0
    24	    private var stopped = false
    25	    /// The region of the last frame sent; a frame showing a different region is sent as a keyframe.
    26	    private var lastSentRegion: NormalizedRect?
    27	    /// Lifecycle calls (start, update, stop) run one after another, never interleaved.
    28	    private let chainLock = NSLock()
    29	    private var chain: Task<Void, Never>?
    30	    private let send: @Sendable (VideoFrame) -> Void
    31	    private let onError: @Sendable (String) -> Void
    32	
    33	    init(request: ScreenRequest, send: @escaping @Sendable (VideoFrame) -> Void, onError: @escaping @Sendable (String) -> Void) {
    34	        self.request = request
    35	        self.send = send
    36	        self.onError = onError
    37	    }
    38	
    39	    // MARK: Control
    40	
    41	    /// Runs lifecycle work strictly in call order.
    42	    private func enqueue(_ work: @escaping @Sendable () async -> Void) {
    43	        chainLock.lock()
    44	        let previous = chain
    45	        chain = Task {
    46	            await previous?.value
    47	            await work()
    48	        }
    49	        chainLock.unlock()
    50	    }
    51	
    52	    private var isStopped: Bool { queue.sync { stopped } }
    53	
    54	    func start() async {
    55	        let r = queue.sync { request }
    56	        enqueue { [self] in
    57	            do {
    58	                try await configure(r, restart: true)
    59	            } catch {
    60	                if !isStopped { onError("The screen could not start: \(error.localizedDescription). Check Screen Recording for Ferry Host in System Settings.") }
    61	            }
    62	        }
    63	    }
    64	
    65	    func update(_ r: ScreenRequest) async {
    66	        enqueue { [self] in
    67	            guard !isStopped else { return }
    68	            let old = queue.sync { request }
    69	            let rebuild = r.display != old.display || r.maxWidth != old.maxWidth || r.maxHeight != old.maxHeight || r.quality != old.quality
    70	            do {
    71	                try await configure(r, restart: rebuild)
    72	            } catch {
    73	                if !isStopped { onError("The screen could not change: \(error.localizedDescription)") }
    74	            }
    75	        }
    76	    }
    77	
    78	    func requestKeyframe() { queue.async { self.forceKeyframe = true } }
    79	
    80	    func ack(_ n: UInt32) { queue.async { self.inFlight[n] = nil } }
    81	
    82	    func stop() {
    83	        queue.sync { stopped = true }
    84	        enqueue { [self] in
    85	            let s: SCStream? = queue.sync {
    86	                let s = stream
    87	                stream = nil
    88	                if let e = encoder { VTCompressionSessionInvalidate(e) }
    89	                encoder = nil
    90	                return s
    91	            }
    92	            try? await s?.stopCapture()
    93	        }
    94	    }
    95	
    96	    // MARK: Setup
    97	
    98	    private func configure(_ r: ScreenRequest, restart: Bool) async throws {
    99	        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
   100	        guard let display = content.displays.first(where: { $0.displayID == r.display }) ?? content.displays.first else {
   101	            throw NSError(domain: "Ferry", code: 1, userInfo: [NSLocalizedDescriptionKey: "No display to capture"])
   102	        }
   103	        let bounds = CGDisplayBounds(display.displayID)
   104	        let reg = r.region ?? NormalizedRect(x: 0, y: 0, width: 1, height: 1)
   105	        let source = CGRect(x: reg.x * bounds.width, y: reg.y * bounds.height, width: reg.width * bounds.width, height: reg.height * bounds.height)
   106	        let size = ScreenStreamer.outputSize(region: source.size, request: r)
   107	        let config = SCStreamConfiguration()
   108	        config.width = Int(size.width)
   109	        config.height = Int(size.height)
   110	        config.pixelFormat = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
   111	        config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
   112	        config.queueDepth = 3
   113	        config.showsCursor = true
   114	        config.sourceRect = source
   115	        config.colorSpaceName = CGColorSpace.itur_709
   116	
   117	        guard !isStopped else { return }
   118	        // The region each frame shows comes from the frame itself; only the display and request change here.
   119	        queue.sync {
   120	            displayID = display.displayID
   121	            displayBounds = bounds
   122	            region = reg
   123	            request = r
   124	        }
   125	
   126	        let current = queue.sync { stream }
   127	        if restart || current == nil {
   128	            if let old = current { try? await old.stopCapture() }
   129	            let filter = SCContentFilter(display: display, excludingWindows: [])
   130	            let s = SCStream(filter: filter, configuration: config, delegate: self)
   131	            try s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
   132	            try queue.sync {
   133	                try makeEncoder(size: size, quality: r.quality)
   134	                stream = s
   135	                forceKeyframe = true
   136	                lastSentRegion = nil
   137	            }
   138	            try await s.startCapture()
   139	            // Stopped while starting: do not leave a capture running that nobody tracks.
   140	            if isStopped { try? await s.stopCapture() }
   141	        } else {
   142	            try await current?.updateConfiguration(config)
   143	        }
   144	    }
   145	
   146	    static func outputSize(region: CGSize, request r: ScreenRequest) -> CGSize {
   147	        let cap: CGSize = switch r.quality {
   148	        case .saver: CGSize(width: 1280, height: 720)
   149	        case .sharp: CGSize(width: 2560, height: 1440)
   150	        case .balanced, .automatic: CGSize(width: 1920, height: 1080)
   151	        }
   152	        let maxW = min(CGFloat(max(r.maxWidth, 320)), cap.width), maxH = min(CGFloat(max(r.maxHeight, 240)), cap.height)
   153	        let aspect = region.width / max(region.height, 1)
   154	        var w = maxW, h = maxW / aspect
   155	        if h > maxH { h = maxH; w = maxH * aspect }
   156	        func even(_ v: CGFloat) -> CGFloat { CGFloat(Int(v) & ~1) }
   157	        return CGSize(width: max(even(w), 64), height: max(even(h), 64))
   158	    }
   159	
   160	    private func makeEncoder(size: CGSize, quality: ScreenRequest.Quality) throws {
   161	        if let e = encoder { VTCompressionSessionInvalidate(e) }
   162	        encoder = nil
   163	        outputSize = size
   164	        let spec: [CFString: Any] = [
   165	            kVTVideoEncoderSpecification_EnableLowLatencyRateControl: true,
   166	            kVTVideoEncoderSpecification_RequireHardwareAcceleratedVideoEncoder: true,
   167	        ]
   168	        for (c, type) in [(VideoFrame.Codec.hevc, kCMVideoCodecType_HEVC), (.h264, kCMVideoCodecType_H264)] {
   169	            var session: VTCompressionSession?
   170	            let status = VTCompressionSessionCreate(allocator: nil, width: Int32(size.width), height: Int32(size.height), codecType: type,
   171	                                                    encoderSpecification: spec as CFDictionary, imageBufferAttributes: nil,
   172	                                                    compressedDataAllocator: nil, outputCallback: nil, refcon: nil, compressionSessionOut: &session)
   173	            guard status == noErr, let s = session else { continue }
   174	            let bitrate: Int = switch quality {
   175	            case .saver: 3_000_000
   176	            case .sharp: 12_000_000
   177	            case .balanced, .automatic: 8_000_000
   178	            }
   179	            let props: [CFString: Any] = [
   180	                kVTCompressionPropertyKey_RealTime: true,
   181	                kVTCompressionPropertyKey_AllowFrameReordering: false,
   182	                kVTCompressionPropertyKey_ProfileLevel: c == .hevc ? kVTProfileLevel_HEVC_Main_AutoLevel : kVTProfileLevel_H264_High_AutoLevel,
   183	                kVTCompressionPropertyKey_AverageBitRate: bitrate,
   184	                kVTCompressionPropertyKey_ExpectedFrameRate: 60,
   185	                kVTCompressionPropertyKey_MaxKeyFrameInterval: 100_000,
   186	                kVTCompressionPropertyKey_ColorPrimaries: kCVImageBufferColorPrimaries_ITU_R_709_2,
   187	                kVTCompressionPropertyKey_TransferFunction: kCVImageBufferTransferFunction_ITU_R_709_2,
   188	                kVTCompressionPropertyKey_YCbCrMatrix: kCVImageBufferYCbCrMatrix_ITU_R_709_2,
   189	            ]
   190	            for (k, v) in props { VTSessionSetProperty(s, key: k, value: v as CFTypeRef) }
   191	            VTCompressionSessionPrepareToEncodeFrames(s)
   192	            encoder = s
   193	            codec = c
   194	            return
   195	        }
   196	        throw NSError(domain: "Ferry", code: 2, userInfo: [NSLocalizedDescriptionKey: "No hardware video encoder"])
   197	    }
   198	
   199	    // MARK: Frames
   200	
   201	    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
   202	        guard type == .screen, !stopped, let encoder, sample.isValid,
   203	              let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
   204	              let info = attachments.first,
   205	              let statusRaw = info[.status] as? Int, SCFrameStatus(rawValue: statusRaw) == .complete,
   206	              let pixels = CMSampleBufferGetImageBuffer(sample) else { return }
   207	        // Drop before encoding while the phone has not shown the last two frames. They never age out; a phone
   208	        // that stops acknowledging for 3 s ends the stream instead of letting frames pile up.
   209	        let now = ProcessInfo.processInfo.systemUptime
   210	        if let oldest = inFlight.values.min(), now - oldest > 3 {
   211	            stopped = true
   212	            onError("The phone stopped showing the screen. Open Screen again.")
   213	            return
   214	        }
   215	        if inFlight.count >= 2 { return }
   216	
   217	        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
   218	        let captureNs = UInt64(max(0, CMTimeGetSeconds(pts)) * 1e9)
   219	        let cursor = cursorPosition()
   220	        // The region this frame actually shows: ScreenCaptureKit applies a new source rect a few frames late.
   221	        let frameRegion = shownRegion(info) ?? region
   222	        let regionChanged = lastSentRegion.map { ScreenStreamer.differs($0, frameRegion) } ?? true
   223	        let key = forceKeyframe || regionChanged
   224	        forceKeyframe = false
   225	        lastSentRegion = frameRegion
   226	        number &+= 1
   227	        let n = number
   228	        let display = displayID, size = outputSize, c = codec
   229	        inFlight[n] = now
   230	        let props: CFDictionary? = key ? [kVTEncodeFrameOptionKey_ForceKeyFrame: true] as CFDictionary : nil
   231	        VTCompressionSessionEncodeFrame(encoder, imageBuffer: pixels, presentationTimeStamp: pts, duration: .invalid,
   232	                                        frameProperties: props, infoFlagsOut: nil) { [weak self] status, _, encoded in
   233	            guard let self else { return }
   234	            guard status == noErr, let encoded, let frame = ScreenStreamer.frame(
   235	                from: encoded, number: n, codec: c, captureTime: captureNs, display: display, region: frameRegion,
   236	                size: size, cursor: cursor) else {
   237	                self.queue.async { self.inFlight[n] = nil; self.forceKeyframe = true }
   238	                return
   239	            }
   240	            self.send(frame)
   241	        }
   242	    }
   243	
   244	    func stream(_ stream: SCStream, didStopWithError error: Error) {
   245	        onError("The screen stopped: \(error.localizedDescription)")
   246	    }
   247	
   248	    /// The captured rectangle from the frame's own info, normalised to the display.
   249	    private func shownRegion(_ info: [SCStreamFrameInfo: Any]) -> NormalizedRect? {
   250	        guard let dict = info[.screenRect] as? NSDictionary, let r = CGRect(dictionaryRepresentation: dict as CFDictionary),
   251	              displayBounds.width > 0, displayBounds.height > 0 else { return nil }
   252	        var local = r
   253	        if !displayBounds.contains(CGPoint(x: r.midX, y: r.midY)), r.maxX <= displayBounds.width + 1 { local = r } else {
   254	            local = r.offsetBy(dx: -displayBounds.minX, dy: -displayBounds.minY)
   255	        }
   256	        let x = min(max(local.minX / displayBounds.width, 0), 1), y = min(max(local.minY / displayBounds.height, 0), 1)
   257	        let w = min(max(local.width / displayBounds.width, 0.01), 1 - x), h = min(max(local.height / displayBounds.height, 0.01), 1 - y)
   258	        return NormalizedRect(x: x, y: y, width: w, height: h)
   259	    }
   260	
   261	    private static func differs(_ a: NormalizedRect, _ b: NormalizedRect) -> Bool {
   262	        abs(a.x - b.x) > 0.02 || abs(a.y - b.y) > 0.02 || abs(a.width - b.width) > 0.02 || abs(a.height - b.height) > 0.02
   263	    }
   264	
   265	    private func cursorPosition() -> (Float, Float) {
   266	        let p = CGEvent(source: nil)?.location ?? .zero
   267	        guard displayBounds.contains(p) else { return (-1, -1) }
   268	        return (Float((p.x - displayBounds.minX) / displayBounds.width), Float((p.y - displayBounds.minY) / displayBounds.height))
   269	    }
   270	
   271	    static func frame(from sample: CMSampleBuffer, number: UInt32, codec: VideoFrame.Codec, captureTime: UInt64, display: UInt32,
   272	                      region: NormalizedRect, size: CGSize, cursor: (Float, Float)) -> VideoFrame? {
   273	        guard let block = CMSampleBufferGetDataBuffer(sample) else { return nil }
   274	        var length = 0
   275	        var pointer: UnsafeMutablePointer<CChar>?
   276	        guard CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer) == noErr,
   277	              let pointer else { return nil }
   278	        let payload = Data(bytes: pointer, count: length)
   279	        let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: false) as? [[CFString: Any]]
   280	        let notSync = attachments?.first?[kCMSampleAttachmentKey_NotSync] as? Bool ?? false
   281	        var sets: [Data] = []
   282	        if !notSync, let format = CMSampleBufferGetFormatDescription(sample) {
   283	            sets = parameterSets(format, codec: codec)
   284	        }
   285	        return VideoFrame(number: number, isKeyframe: !notSync, codec: codec, captureTime: captureTime, display: display,
   286	                          region: region, width: UInt16(size.width), height: UInt16(size.height),
   287	                          cursorX: cursor.0, cursorY: cursor.1, parameterSets: sets, payload: payload)
   288	    }
   289	
   290	    private static func parameterSets(_ format: CMFormatDescription, codec: VideoFrame.Codec) -> [Data] {
   291	        var count = 0
   292	        var out: [Data] = []
   293	        let get: (Int, UnsafeMutablePointer<UnsafePointer<UInt8>?>, UnsafeMutablePointer<Int>, UnsafeMutablePointer<Int>?) -> OSStatus = { i, ptr, size, countOut in
   294	            codec == .hevc
   295	                ? CMVideoFormatDescriptionGetHEVCParameterSetAtIndex(format, parameterSetIndex: i, parameterSetPointerOut: ptr, parameterSetSizeOut: size, parameterSetCountOut: countOut, nalUnitHeaderLengthOut: nil)
   296	                : CMVideoFormatDescriptionGetH264ParameterSetAtIndex(format, parameterSetIndex: i, parameterSetPointerOut: ptr, parameterSetSizeOut: size, parameterSetCountOut: countOut, nalUnitHeaderLengthOut: nil)
   297	        }
   298	        var p: UnsafePointer<UInt8>?
   299	        var size = 0
   300	        guard get(0, &p, &size, &count) == noErr else { return [] }
   301	        for i in 0..<count {
   302	            if get(i, &p, &size, nil) == noErr, let p { out.append(Data(bytes: p, count: size)) }
   303	        }
   304	        return out
   305	    }
   306	}
     1	import AVFoundation
     2	import CoreMedia
     3	import Network
     4	import Synchronization
     5	import UIKit
     6	import FerryKit
     7	
     8	/// Receives the Mac's screen on its own encrypted channel and shows it (PRD 6.5).
     9	///
    10	/// Frames are decoded by `AVSampleBufferDisplayLayer` straight from the channel's queue, never through the main
    11	/// thread. P-frames are dropped until a keyframe arrives; every shown frame is acknowledged so at most two are
    12	/// in flight.
    13	@MainActor @Observable
    14	final class ScreenSession {
    15	    enum State: Equatable { case idle, starting, streaming, failed(String) }
    16	
    17	    private(set) var state: State = .idle
    18	    private(set) var fps: Double = 0
    19	    private(set) var latencyMs: Double?
    20	    /// The display region the newest frame shows, for mapping touches (0...1 of the display).
    21	    private(set) var shownRegion = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    22	    private(set) var cursor: CGPoint?
    23	    private(set) var frameSize = CGSize(width: 16, height: 9)
    24	    private(set) var zoom: Double = 1
    25	    private(set) var request: ScreenRequest?
    26	
    27	    let layer = AVSampleBufferDisplayLayer()
    28	    private var sink: VideoSink?
    29	    private var channel: SecureChannel?
    30	    private var generation = 0
    31	    private var lastRegionSend = Date.distantPast
    32	
    33	    var display: UInt32 { request?.display ?? 0 }
    34	
    35	    func start(connection: MacConnection, maxPixels: CGSize, quality: ScreenRequest.Quality = .automatic, display chosen: UInt32? = nil) {
    36	        guard state == .idle || { if case .failed = state { return true }; return false }() else { return }
    37	        guard let welcome = connection.welcome else { return }
    38	        guard connection.permissions.contains(.screen) else {
    39	            state = .failed(String(localized: "Screen is off for this phone. Turn it on in Ferry Host's settings on the Mac."))
    40	            return
    41	        }
    42	        let displayID = chosen.flatMap { id in welcome.displays.first { $0.id == id }?.id }
    43	            ?? (welcome.displays.first(where: \.isMain) ?? welcome.displays.first)?.id ?? 0
    44	        let req = ScreenRequest(display: displayID, region: nil, maxWidth: Int(maxPixels.width), maxHeight: Int(maxPixels.height), quality: quality)
    45	        request = req
    46	        zoom = 1
    47	        state = .starting
    48	        generation += 1
    49	        let gen = generation
    50	        Task {
    51	            do {
    52	                guard case .screenStarted(let token) = try await connection.run(.startScreen(req)) else { return }
    53	                guard gen == generation else { return }
    54	                openChannel(connection: connection, welcome: welcome, token: token, gen: gen)
    55	            } catch let f as CommandFailure {
    56	                state = .failed(f.message)
    57	            } catch {
    58	                state = .failed(String(localized: "The screen did not start."))
    59	            }
    60	        }
    61	    }
    62	
    63	    private func openChannel(connection: MacConnection, welcome: Welcome, token: Data, gen: Int) {
    64	        guard let endpoint = connection.endpoint else { state = .failed(String(localized: "Lost the Mac.")); return }
    65	        let link = TCPLink(endpoint: endpoint, serviceClass: .interactiveVideo)
    66	        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .video, remoteStatic: connection.mac.publicKey),
    67	                                          localStatic: AppModel.shared.identity, label: "ferry.phone.video") else { return }
    68	        let sink = VideoSink(layer: layer, channel: ch, clockOffset: { connection.clockOffset })
    69	        self.sink = sink
    70	        channel = ch
    71	        layer.videoGravity = .resizeAspect
    72	        layer.flush()
    73	        ch.start(.init(ready: { _ in
    74	            let hello = Hello(role: .video, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    75	                              deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token)
    76	            ch.send(.hello, json: hello)
    77	        }))
    78	        nonisolated(unsafe) weak var me = self
    79	        ch.attach(frames: { frame in sink.handle(frame) }, closed: { _ in
    80	            DispatchQueue.main.async {
    81	                MainActor.assumeIsolated {
    82	                    guard let s = me, s.generation == gen, s.channel === ch else { return }
    83	                    if s.state == .streaming || s.state == .starting { s.state = .failed(String(localized: "The screen stopped. Tap to try again.")) }
    84	                    s.channel = nil
    85	                }
    86	            }
    87	        })
    88	        sink.onStats = { stats in
    89	            DispatchQueue.main.async {
    90	                MainActor.assumeIsolated {
    91	                    guard let s = me, s.generation == gen, s.channel === ch else { return }
    92	                    s.state = .streaming
    93	                    s.fps = stats.fps
    94	                    s.latencyMs = stats.latencyMs
    95	                    s.shownRegion = stats.region
    96	                    s.cursor = stats.cursor
    97	                    s.frameSize = stats.size
    98	                    s.followPointer()
    99	                }
   100	            }
   101	        }
   102	        sink.onNeedKeyframe = {
   103	            DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.connection?.perform(.requestKeyframe) } }
   104	        }
   105	    }
   106	
   107	    func stop() {
   108	        generation += 1
   109	        channel?.close()
   110	        channel = nil
   111	        sink = nil
   112	        if state != .idle { AppModel.shared.connection?.perform(.stopScreen) }
   113	        state = .idle
   114	        layer.flush()
   115	    }
   116	
   117	    // MARK: Zoom (PRD SCR-4): the zoomed region follows the pointer and is captured at full resolution.
   118	
   119	    func setZoom(_ z: Double) {
   120	        zoom = min(max(z, 1), 4)
   121	        sendRegion(force: true)
   122	    }
   123	
   124	    private func followPointer() {
   125	        guard zoom > 1.01, let c = cursor, let req = request, let r = req.region else { return }
   126	        // Move the region when the pointer leaves its middle 60 percent.
   127	        let inner = CGRect(x: r.x + r.width * 0.2, y: r.y + r.height * 0.2, width: r.width * 0.6, height: r.height * 0.6)
   128	        if !inner.contains(c) { sendRegion(force: false) }
   129	    }
   130	
   131	    private func sendRegion(force: Bool) {
   132	        guard var req = request else { return }
   133	        guard force || Date().timeIntervalSince(lastRegionSend) > 0.1 else { return }
   134	        lastRegionSend = Date()
   135	        if zoom <= 1.01 {
   136	            req.region = nil
   137	        } else {
   138	            let w = 1 / zoom, h = 1 / zoom
   139	            let c = cursor ?? CGPoint(x: 0.5, y: 0.5)
   140	            let x = min(max(c.x - w / 2, 0), 1 - w), y = min(max(c.y - h / 2, 0), 1 - h)
   141	            req.region = NormalizedRect(x: x, y: y, width: w, height: h)
   142	        }
   143	        request = req
   144	        AppModel.shared.connection?.perform(.updateScreen(req))
   145	    }
   146	
   147	    /// Maps a point in the picture (0...1 of the visible video) to the display (0...1).
   148	    func displayPoint(fromPicture u: CGPoint) -> CGPoint {
   149	        let r = shownRegion
   150	        return CGPoint(x: min(max(r.x + u.x * r.width, 0), 1), y: min(max(r.y + u.y * r.height, 0), 1))
   151	    }
   152	}
   153	
   154	/// Decodes on the channel's queue; reports stats to the main thread a few times a second.
   155	final class VideoSink: @unchecked Sendable {
   156	    struct Stats { var fps: Double; var latencyMs: Double?; var region: NormalizedRect; var cursor: CGPoint?; var size: CGSize }
   157	
   158	    private let layer: AVSampleBufferDisplayLayer
   159	    private weak var channel: SecureChannel?
   160	    private let clockOffset: @MainActor () -> Int64?
   161	    /// Written on the main thread, read on the channel's queue.
   162	    private let offset = Mutex<Int64?>(nil)
   163	    private var format: CMVideoFormatDescription?
   164	    private var waitingForKeyframe = true
   165	    private var lastNumber: UInt32 = 0
   166	    private var frames = 0
   167	    private var windowStart = CACurrentMediaTime()
   168	    private var latencies: [Double] = []
   169	    private var lastKeyframeAsk = 0.0
   170	    var onStats: (@Sendable (Stats) -> Void)?
   171	    var onNeedKeyframe: (@Sendable () -> Void)?
   172	
   173	    init(layer: AVSampleBufferDisplayLayer, channel: SecureChannel, clockOffset: @escaping @MainActor () -> Int64?) {
   174	        self.layer = layer
   175	        self.channel = channel
   176	        self.clockOffset = clockOffset
   177	    }
   178	
   179	    func handle(_ frame: Frame) {
   180	        guard frame.type == .videoFrame, let v = try? VideoFrame(decoding: frame.payload) else { return }
   181	        if v.isKeyframe {
   182	            format = VideoSink.formatDescription(v)
   183	            waitingForKeyframe = format == nil
   184	        } else if v.number != lastNumber &+ 1 {
   185	            // A gap breaks the chain of references until the next keyframe.
   186	            waitingForKeyframe = true
   187	        }
   188	        lastNumber = v.number
   189	        if layer.status == .failed {
   190	            layer.flush()
   191	            waitingForKeyframe = true
   192	        }
   193	        guard !waitingForKeyframe, let format, let sample = VideoSink.sampleBuffer(v.payload, format: format) else {
   194	            askKeyframe()
   195	            ack(v)
   196	            return
   197	        }
   198	        layer.enqueue(sample)
   199	        ack(v)
   200	        stats(v)
   201	    }
   202	
   203	    private func ack(_ v: VideoFrame) {
   204	        channel?.send(Frame(.videoAck, VideoAck(number: v.number, shownAt: monotonicNanos()).encoded()))
   205	    }
   206	
   207	    private func askKeyframe() {
   208	        let now = CACurrentMediaTime()
   209	        guard now - lastKeyframeAsk > 0.5 else { return }
   210	        lastKeyframeAsk = now
   211	        onNeedKeyframe?()
   212	    }
   213	
   214	    private func stats(_ v: VideoFrame) {
   215	        frames += 1
   216	        if let offset = offset.withLock({ $0 }) {
   217	            let ms = Double(Int64(bitPattern: monotonicNanos()) - (Int64(bitPattern: v.captureTime) - offset)) / 1e6
   218	            if ms > -100, ms < 3000 { latencies.append(ms) }
   219	        }
   220	        let now = CACurrentMediaTime()
   221	        guard now - windowStart >= 0.5 else { return }
   222	        let fps = Double(frames) / (now - windowStart)
   223	        frames = 0
   224	        windowStart = now
   225	        let sorted = latencies.sorted()
   226	        latencies.removeAll(keepingCapacity: true)
   227	        let latency = sorted.isEmpty ? nil : sorted[sorted.count / 2]
   228	        let cursor = v.cursorX >= 0 ? CGPoint(x: Double(v.cursorX), y: Double(v.cursorY)) : nil
   229	        onStats?(Stats(fps: fps, latencyMs: latency, region: v.region, cursor: cursor, size: CGSize(width: Int(v.width), height: Int(v.height))))
   230	        let getter = clockOffset
   231	        DispatchQueue.main.async { [weak self] in
   232	            let o = MainActor.assumeIsolated { getter() }
   233	            self?.offset.withLock { $0 = o }
   234	        }
   235	    }
   236	
   237	    static func formatDescription(_ v: VideoFrame) -> CMVideoFormatDescription? {
   238	        guard !v.parameterSets.isEmpty else { return nil }
   239	        let joined = v.parameterSets.reduce(Data(), +)
   240	        var offsets: [Int] = []
   241	        var o = 0
   242	        for p in v.parameterSets { offsets.append(o); o += p.count }
   243	        let sizes = v.parameterSets.map(\.count)
   244	        var out: CMVideoFormatDescription?
   245	        joined.withUnsafeBytes { raw in
   246	            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return }
   247	            let pointers = offsets.map { UnsafePointer(base + $0) }
   248	            pointers.withUnsafeBufferPointer { ptrs in
   249	                sizes.withUnsafeBufferPointer { sz in
   250	                    if v.codec == .hevc {
   251	                        CMVideoFormatDescriptionCreateFromHEVCParameterSets(allocator: nil, parameterSetCount: pointers.count,
   252	                                                                            parameterSetPointers: ptrs.baseAddress!, parameterSetSizes: sz.baseAddress!,
   253	                                                                            nalUnitHeaderLength: 4, extensions: nil, formatDescriptionOut: &out)
   254	                    } else {
   255	                        CMVideoFormatDescriptionCreateFromH264ParameterSets(allocator: nil, parameterSetCount: pointers.count,
   256	                                                                            parameterSetPointers: ptrs.baseAddress!, parameterSetSizes: sz.baseAddress!,
   257	                                                                            nalUnitHeaderLength: 4, formatDescriptionOut: &out)
   258	                    }
   259	                }
   260	            }
   261	        }
   262	        return out
   263	    }
   264	
   265	    static func sampleBuffer(_ payload: Data, format: CMVideoFormatDescription) -> CMSampleBuffer? {
   266	        var block: CMBlockBuffer?
   267	        guard CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: payload.count, blockAllocator: nil,
   268	                                                 customBlockSource: nil, offsetToData: 0, dataLength: payload.count, flags: 0,
   269	                                                 blockBufferOut: &block) == noErr, let block else { return nil }
   270	        let copied = payload.withUnsafeBytes { raw in
   271	            CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: payload.count)
   272	        }
   273	        guard copied == noErr else { return nil }
   274	        var sample: CMSampleBuffer?
   275	        var size = payload.count
   276	        guard CMSampleBufferCreateReady(allocator: nil, dataBuffer: block, formatDescription: format, sampleCount: 1,
   277	                                        sampleTimingEntryCount: 0, sampleTimingArray: nil, sampleSizeEntryCount: 1,
   278	                                        sampleSizeArray: &size, sampleBufferOut: &sample) == noErr, let sample else { return nil }
   279	        if let attachments = CMSampleBufferGetSampleAttachmentsArray(sample, createIfNecessary: true), CFArrayGetCount(attachments) > 0 {
   280	            let dict = unsafeBitCast(CFArrayGetValueAtIndex(attachments, 0), to: CFMutableDictionary.self)
   281	            CFDictionarySetValue(dict, Unmanaged.passUnretained(kCMSampleAttachmentKey_DisplayImmediately).toOpaque(),
   282	                                 Unmanaged.passUnretained(kCFBooleanTrue).toOpaque())
   283	        }
   284	        return sample
   285	    }
   286	}
     1	import AVFoundation
     2	import SwiftUI
     3	import UIKit
     4	import FerryKit
     5	
     6	/// The Mac's screen (PRD 6.5): picture above a trackpad on iPhone portrait, full screen sideways,
     7	/// Touch mode to tap exactly where you point.
     8	struct ScreenView: View {
     9	    @Environment(AppModel.self) private var model
    10	    @Environment(\.palette) private var palette
    11	    @Environment(\.verticalSizeClass) private var vSize
    12	    @State private var session = ScreenSession()
    13	    @State private var touchMode = UIDevice.current.userInterfaceIdiom == .pad
    14	    @State private var quality: ScreenRequest.Quality = .automatic
    15	    @State private var display: UInt32?
    16	
    17	    var body: some View {
    18	        let landscape = vSize == .compact
    19	        VStack(spacing: 8) {
    20	            picture(landscape: landscape)
    21	            if !landscape {
    22	                HStack(spacing: 8) {
    23	                    Picker("Mode", selection: $touchMode) {
    24	                        Text("Trackpad").tag(false)
    25	                        Text("Touch").tag(true)
    26	                    }
    27	                    .pickerStyle(.segmented).frame(width: 190)
    28	                    Spacer()
    29	                    Menu {
    30	                        if let displays = model.connection?.welcome?.displays, displays.count > 1 {
    31	                            Picker("Display", selection: Binding(get: { display ?? session.display }, set: { display = $0 })) {
    32	                                ForEach(displays) { Text($0.name).tag($0.id) }
    33	                            }
    34	                        }
    35	                        Picker("Quality", selection: $quality) {
    36	                            Text("Automatic").tag(ScreenRequest.Quality.automatic)
    37	                            Text("Saver").tag(ScreenRequest.Quality.saver)
    38	                            Text("Balanced").tag(ScreenRequest.Quality.balanced)
    39	                            Text("Sharp").tag(ScreenRequest.Quality.sharp)
    40	                        }
    41	                    } label: {
    42	                        Text(statusText).font(Tok.sans(12.5)).foregroundStyle(palette.text)
    43	                    }
    44	                }
    45	                if !touchMode {
    46	                    ZStack {
    47	                        TrackpadRepresentable(onFirstUse: {}).environment(\.layoutDirection, .leftToRight)
    48	                        if session.zoom > 1.01 {
    49	                            Text("Glide to move the pointer. The zoomed picture follows it.")
    50	                                .font(Tok.sans(12.5)).foregroundStyle(palette.text.opacity(0.7)).allowsHitTesting(false)
    51	                        }
    52	                    }
    53	                    if model.settings.clickButtons { ClickButtons().frame(height: 58).environment(\.layoutDirection, .leftToRight) }
    54	                } else {
    55	                    Text("Tap to click. Hold to right click. Drag to drag. Two fingers scroll. Pinch the picture to zoom.")
    56	                        .font(Tok.sans(13)).foregroundStyle(palette.text).frame(maxWidth: .infinity, alignment: .leading)
    57	                    Spacer()
    58	                }
    59	            }
    60	        }
    61	        .onAppear { model.screen = session; begin() }
    62	        .onDisappear {
    63	            session.stop()
    64	            if model.screen === session { model.screen = nil }
    65	            UIApplication.shared.isIdleTimerDisabled = false
    66	        }
    67	        .onChange(of: quality) { _, _ in session.stop(); begin() }
    68	        .onChange(of: display) { _, _ in session.stop(); begin() }
    69	        .onChange(of: model.connection?.state) { _, s in if s == .connected, session.state == .idle { begin() } }
    70	    }
    71	
    72	    private var statusText: String {
    73	        switch session.state {
    74	        case .streaming:
    75	            let q = quality == .automatic ? "Auto" : quality.rawValue.capitalized
    76	            // Latency against the moment the Mac itself shows the frame: at or below zero the phone keeps up with it.
    77	            let lag = session.latencyMs.map { $0 <= 2 ? " · in step" : " · \(Int($0)) ms behind" } ?? ""
    78	            return "\(q) · \(Int(session.fps.rounded())) fps" + lag
    79	        case .starting: return "Starting"
    80	        case .failed: return "Stopped"
    81	        case .idle: return ""
    82	        }
    83	    }
    84	
    85	    private func begin() {
    86	        guard let c = model.connection, c.state == .connected else { return }
    87	        let px = UIScreen.main.nativeBounds.size
    88	        UIApplication.shared.isIdleTimerDisabled = true
    89	        session.start(connection: c, maxPixels: CGSize(width: max(px.width, px.height), height: min(px.width, px.height)), quality: quality, display: display)
    90	    }
    91	
    92	    @ViewBuilder private func picture(landscape: Bool) -> some View {
    93	        ZStack(alignment: .topTrailing) {
    94	            Rectangle().fill(Tok.ink2)
    95	            VideoLayerView(layer: session.layer, session: session, touchMode: touchMode || landscape)
    96	            if landscape && !touchMode {
    97	                TrackpadRepresentable(onFirstUse: {})
    98	            }
    99	            switch session.state {
   100	            case .starting:
   101	                WeaveIndicator(color: Tok.paper, lineWidth: 2).frame(width: 64).frame(maxWidth: .infinity, maxHeight: .infinity)
   102	            case .failed(let why):
   103	                VStack(spacing: 12) {
   104	                    Text(why).font(Tok.sans(14)).foregroundStyle(Tok.paper).multilineTextAlignment(.center)
   105	                    Button("Try again") { begin() }.buttonStyle(LoomButtonStyle(kind: .line, height: 40)).environment(\.palette, .night).frame(width: 160)
   106	                }
   107	                .padding(20).frame(maxWidth: .infinity, maxHeight: .infinity)
   108	            default:
   109	                EmptyView()
   110	            }
   111	            HStack(spacing: 0) {
   112	                zoomButton("minus.magnifyingglass", "Zoom out") { session.setZoom(session.zoom / 1.5) }
   113	                if session.zoom > 1.01 {
   114	                    Text(String(format: "%.1f×", session.zoom)).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head).padding(.horizontal, 6)
   115	                }
   116	                zoomButton("plus.magnifyingglass", "Zoom in") { session.setZoom(session.zoom * 1.5) }
   117	            }
   118	            .glass().padding(8)
   119	        }
   120	        .aspectRatio(landscape ? nil : session.frameSize.width / max(session.frameSize.height, 1), contentMode: .fit)
   121	        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
   122	        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(palette.line))
   123	        .accessibilityElement(children: .contain)
   124	        .accessibilityLabel("The Mac's screen")
   125	    }
   126	
   127	    private func zoomButton(_ icon: String, _ label: String, _ action: @escaping () -> Void) -> some View {
   128	        Button(action: action) { Icon(name: icon, size: 16).foregroundStyle(palette.head).frame(width: 34, height: 32) }
   129	            .buttonStyle(.plain).accessibilityLabel(label)
   130	    }
   131	}
   132	
   133	/// Hosts the display layer and, in Touch mode, turns touches into absolute pointer input.
   134	struct VideoLayerView: UIViewRepresentable {
   135	    let layer: AVSampleBufferDisplayLayer
   136	    let session: ScreenSession
   137	    let touchMode: Bool
   138	
   139	    func makeUIView(context: Context) -> VideoTouchView {
   140	        let v = VideoTouchView()
   141	        v.attach(layer)
   142	        v.session = session
   143	        return v
   144	    }
   145	
   146	    func updateUIView(_ v: VideoTouchView, context: Context) {
   147	        v.touchMode = touchMode
   148	        v.isUserInteractionEnabled = true
   149	    }
   150	}
   151	
   152	final class VideoTouchView: UIView {
   153	    weak var session: ScreenSession?
   154	    var touchMode = false {
   155	        didSet {
   156	            // Leaving Touch mode mid-drag must not leave the button held.
   157	            if !touchMode, dragging, !scrolling { connection?.send(.button(.left, down: false, modifiers: [])) }
   158	            if !touchMode { dragging = false; scrolling = false; active = [:] }
   159	        }
   160	    }
   161	    private weak var videoLayer: AVSampleBufferDisplayLayer?
   162	    private var active: [UITouch: CGPoint] = [:]
   163	    private var start: CGPoint = .zero
   164	    private var startTime: TimeInterval = 0
   165	    private var dragging = false
   166	    private var scrolling = false
   167	    private var longTimer: Timer?
   168	    private var longFired = false
   169	    private var pinchBase: Double = 1
   170	
   171	    func attach(_ l: AVSampleBufferDisplayLayer) {
   172	        layer.addSublayer(l)
   173	        videoLayer = l
   174	        isMultipleTouchEnabled = true
   175	        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
   176	        pinch.cancelsTouchesInView = false
   177	        addGestureRecognizer(pinch)
   178	    }
   179	
   180	    override func layoutSubviews() {
   181	        super.layoutSubviews()
   182	        CATransaction.begin()
   183	        CATransaction.setDisableActions(true)
   184	        videoLayer?.frame = bounds
   185	        CATransaction.commit()
   186	    }
   187	
   188	    @objc private func pinched(_ g: UIPinchGestureRecognizer) {
   189	        guard let s = session else { return }
   190	        if g.state == .began { pinchBase = s.zoom }
   191	        if g.state == .changed || g.state == .ended { s.setZoom(pinchBase * Double(g.scale)) }
   192	    }
   193	
   194	    private var connection: MacConnection? { AppModel.shared.connection }
   195	
   196	    /// The rectangle the video occupies inside the view (aspect fit).
   197	    private var videoRect: CGRect {
   198	        guard let s = session else { return bounds }
   199	        return AVMakeRect(aspectRatio: s.frameSize, insideRect: bounds)
   200	    }
   201	
   202	    private func displayPoint(_ p: CGPoint) -> CGPoint? {
   203	        guard let s = session else { return nil }
   204	        let r = videoRect
   205	        guard r.width > 0, r.height > 0 else { return nil }
   206	        let u = CGPoint(x: min(max((p.x - r.minX) / r.width, 0), 1), y: min(max((p.y - r.minY) / r.height, 0), 1))
   207	        return s.displayPoint(fromPicture: u)
   208	    }
   209	
   210	    private func moveTo(_ p: CGPoint) {
   211	        guard let s = session, let d = displayPoint(p) else { return }
   212	        connection?.send(.moveTo(display: s.display, x: Float(d.x), y: Float(d.y)))
   213	    }
   214	
   215	    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
   216	        guard touchMode else { return }
   217	        for t in touches { active[t] = t.location(in: self) }
   218	        if active.count == 1, let p = active.values.first {
   219	            start = p
   220	            startTime = event?.timestamp ?? CACurrentMediaTime()
   221	            dragging = false
   222	            scrolling = false
   223	            longFired = false
   224	            longTimer?.invalidate()
   225	            longTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { [weak self] _ in
   226	                MainActor.assumeIsolated {
   227	                    guard let self, !self.dragging, !self.scrolling, self.active.count == 1 else { return }
   228	                    self.longFired = true
   229	                    self.moveTo(self.start)
   230	                    self.connection?.send(.button(.right, down: true, modifiers: []))
   231	                    self.connection?.send(.button(.right, down: false, modifiers: []))
   232	                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
   233	                }
   234	            }
   235	        } else if active.count == 2 {
   236	            longTimer?.invalidate()
   237	            // A drag that gains a second finger becomes a scroll: let go of the button first.
   238	            if dragging, !scrolling { connection?.send(.button(.left, down: false, modifiers: [])) }
   239	            dragging = false
   240	            scrolling = true
   241	        }
   242	    }
   243	
   244	    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
   245	        guard touchMode else { return }
   246	        let before = centroid()
   247	        for t in touches { active[t] = t.location(in: self) }
   248	        let after = centroid()
   249	        if scrolling, active.count == 2 {
   250	            connection?.send(.scroll(dx: Float(after.x - before.x) * 1.5, dy: Float(after.y - before.y) * 1.5,
   251	                                     phase: dragging ? .changed : .began, momentum: .none))
   252	            dragging = true
   253	            return
   254	        }
   255	        guard active.count == 1, let p = touches.first?.location(in: self) else { return }
   256	        if !dragging, hypot(p.x - start.x, p.y - start.y) > 8, !longFired {
   257	            dragging = true
   258	            longTimer?.invalidate()
   259	            moveTo(start)
   260	            connection?.send(.button(.left, down: true, modifiers: StickyModifiers.shared.consume()))
   261	        }
   262	        if dragging { moveTo(p) }
   263	    }
   264	
   265	    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: false) }
   266	    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, cancelled: true) }
   267	
   268	    private func finish(_ touches: Set<UITouch>, cancelled: Bool) {
   269	        guard touchMode else { return }
   270	        for t in touches { active[t] = nil }
   271	        guard active.isEmpty else { return }
   272	        longTimer?.invalidate()
   273	        if scrolling {
   274	            if dragging { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
   275	        } else if dragging {
   276	            connection?.send(.button(.left, down: false, modifiers: []))
   277	        } else if cancelled {
   278	            // Nothing to send: no button went down.
   279	        } else if !longFired, !cancelled {
   280	            moveTo(start)
   281	            let m = StickyModifiers.shared.consume()
   282	            connection?.send(.button(.left, down: true, modifiers: m))
   283	            connection?.send(.button(.left, down: false, modifiers: m))
   284	            UIImpactFeedbackGenerator(style: .light).impactOccurred()
   285	        }
   286	        dragging = false
   287	        scrolling = false
   288	    }
   289	
   290	    private func centroid() -> CGPoint {
   291	        guard !active.isEmpty else { return .zero }
   292	        let s = active.values.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
   293	        return CGPoint(x: s.x / CGFloat(active.count), y: s.y / CGFloat(active.count))
   294	    }
   295	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Connection/ScreenSession.swift | sed -n '1,240p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AVFoundation
     2	import CoreMedia
     3	import Network
     4	import Synchronization
     5	import UIKit
     6	import FerryKit
     7	
     8	/// Receives the Mac's screen on its own encrypted channel and shows it (PRD 6.5).
     9	///
    10	/// Frames are decoded by `AVSampleBufferDisplayLayer` straight from the channel's queue, never through the main
    11	/// thread. P-frames are dropped until a keyframe arrives; every shown frame is acknowledged so at most two are
    12	/// in flight.
    13	@MainActor @Observable
    14	final class ScreenSession {
    15	    enum State: Equatable { case idle, starting, streaming, failed(String) }
    16	
    17	    private(set) var state: State = .idle
    18	    private(set) var fps: Double = 0
    19	    private(set) var latencyMs: Double?
    20	    /// The display region the newest frame shows, for mapping touches (0...1 of the display).
    21	    private(set) var shownRegion = NormalizedRect(x: 0, y: 0, width: 1, height: 1)
    22	    private(set) var cursor: CGPoint?
    23	    private(set) var frameSize = CGSize(width: 16, height: 9)
    24	    private(set) var zoom: Double = 1
    25	    private(set) var request: ScreenRequest?
    26	
    27	    let layer = AVSampleBufferDisplayLayer()
    28	    private var sink: VideoSink?
    29	    private var channel: SecureChannel?
    30	    private var generation = 0
    31	    private var lastRegionSend = Date.distantPast
    32	
    33	    var display: UInt32 { request?.display ?? 0 }
    34	
    35	    func start(connection: MacConnection, maxPixels: CGSize, quality: ScreenRequest.Quality = .automatic, display chosen: UInt32? = nil) {
    36	        guard state == .idle || { if case .failed = state { return true }; return false }() else { return }
    37	        guard let welcome = connection.welcome else { return }
    38	        guard connection.permissions.contains(.screen) else {
    39	            state = .failed(String(localized: "Screen is off for this phone. Turn it on in Ferry Host's settings on the Mac."))
    40	            return
    41	        }
    42	        let displayID = chosen.flatMap { id in welcome.displays.first { $0.id == id }?.id }
    43	            ?? (welcome.displays.first(where: \.isMain) ?? welcome.displays.first)?.id ?? 0
    44	        let req = ScreenRequest(display: displayID, region: nil, maxWidth: Int(maxPixels.width), maxHeight: Int(maxPixels.height), quality: quality)
    45	        request = req
    46	        zoom = 1
    47	        state = .starting
    48	        generation += 1
    49	        let gen = generation
    50	        Task {
    51	            do {
    52	                guard case .screenStarted(let token) = try await connection.run(.startScreen(req)) else { return }
    53	                guard gen == generation else { return }
    54	                openChannel(connection: connection, welcome: welcome, token: token, gen: gen)
    55	            } catch let f as CommandFailure {
    56	                state = .failed(f.message)
    57	            } catch {
    58	                state = .failed(String(localized: "The screen did not start."))
    59	            }
    60	        }
    61	    }
    62	
    63	    private func openChannel(connection: MacConnection, welcome: Welcome, token: Data, gen: Int) {
    64	        guard let endpoint = connection.endpoint else { state = .failed(String(localized: "Lost the Mac.")); return }
    65	        let link = TCPLink(endpoint: endpoint, serviceClass: .interactiveVideo)
    66	        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .video, remoteStatic: connection.mac.publicKey),
    67	                                          localStatic: AppModel.shared.identity, label: "ferry.phone.video") else { return }
    68	        let sink = VideoSink(layer: layer, channel: ch, clockOffset: { connection.clockOffset })
    69	        self.sink = sink
    70	        channel = ch
    71	        layer.videoGravity = .resizeAspect
    72	        layer.flush()
    73	        ch.start(.init(ready: { _ in
    74	            let hello = Hello(role: .video, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    75	                              deviceModel: DeviceInfo.model, sessionID: welcome.sessionID, channelToken: token)
    76	            ch.send(.hello, json: hello)
    77	        }))
    78	        nonisolated(unsafe) weak var me = self
    79	        ch.attach(frames: { frame in sink.handle(frame) }, closed: { _ in
    80	            DispatchQueue.main.async {
    81	                MainActor.assumeIsolated {
    82	                    guard let s = me, s.generation == gen, s.channel === ch else { return }
    83	                    if s.state == .streaming || s.state == .starting { s.state = .failed(String(localized: "The screen stopped. Tap to try again.")) }
    84	                    s.channel = nil
    85	                }
    86	            }
    87	        })
    88	        sink.onStats = { stats in
    89	            DispatchQueue.main.async {
    90	                MainActor.assumeIsolated {
    91	                    guard let s = me, s.generation == gen, s.channel === ch else { return }
    92	                    s.state = .streaming
    93	                    s.fps = stats.fps
    94	                    s.latencyMs = stats.latencyMs
    95	                    s.shownRegion = stats.region
    96	                    s.cursor = stats.cursor
    97	                    s.frameSize = stats.size
    98	                    s.followPointer()
    99	                }
   100	            }
   101	        }
   102	        sink.onNeedKeyframe = {
   103	            DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.connection?.perform(.requestKeyframe) } }
   104	        }
   105	    }
   106	
   107	    func stop() {
   108	        generation += 1
   109	        channel?.close()
   110	        channel = nil
   111	        sink = nil
   112	        if state != .idle { AppModel.shared.connection?.perform(.stopScreen) }
   113	        state = .idle
   114	        layer.flush()
   115	    }
   116	
   117	    // MARK: Zoom (PRD SCR-4): the zoomed region follows the pointer and is captured at full resolution.
   118	
   119	    func setZoom(_ z: Double) {
   120	        zoom = min(max(z, 1), 4)
   121	        sendRegion(force: true)
   122	    }
   123	
   124	    private func followPointer() {
   125	        guard zoom > 1.01, let c = cursor, let req = request, let r = req.region else { return }
   126	        // Move the region when the pointer leaves its middle 60 percent.
   127	        let inner = CGRect(x: r.x + r.width * 0.2, y: r.y + r.height * 0.2, width: r.width * 0.6, height: r.height * 0.6)
   128	        if !inner.contains(c) { sendRegion(force: false) }
   129	    }
   130	
   131	    private func sendRegion(force: Bool) {
   132	        guard var req = request else { return }
   133	        guard force || Date().timeIntervalSince(lastRegionSend) > 0.1 else { return }
   134	        lastRegionSend = Date()
   135	        if zoom <= 1.01 {
   136	            req.region = nil
   137	        } else {
   138	            let w = 1 / zoom, h = 1 / zoom
   139	            let c = cursor ?? CGPoint(x: 0.5, y: 0.5)
   140	            let x = min(max(c.x - w / 2, 0), 1 - w), y = min(max(c.y - h / 2, 0), 1 - h)
   141	            req.region = NormalizedRect(x: x, y: y, width: w, height: h)
   142	        }
   143	        request = req
   144	        AppModel.shared.connection?.perform(.updateScreen(req))
   145	    }
   146	
   147	    /// Maps a point in the picture (0...1 of the visible video) to the display (0...1).
   148	    func displayPoint(fromPicture u: CGPoint) -> CGPoint {
   149	        let r = shownRegion
   150	        return CGPoint(x: min(max(r.x + u.x * r.width, 0), 1), y: min(max(r.y + u.y * r.height, 0), 1))
   151	    }
   152	}
   153	
   154	/// Decodes on the channel's queue; reports stats to the main thread a few times a second.
   155	final class VideoSink: @unchecked Sendable {
   156	    struct Stats { var fps: Double; var latencyMs: Double?; var region: NormalizedRect; var cursor: CGPoint?; var size: CGSize }
   157	
   158	    private let layer: AVSampleBufferDisplayLayer
   159	    private weak var channel: SecureChannel?
   160	    private let clockOffset: @MainActor () -> Int64?
   161	    /// Written on the main thread, read on the channel's queue.
   162	    private let offset = Mutex<Int64?>(nil)
   163	    private var format: CMVideoFormatDescription?
   164	    private var waitingForKeyframe = true
   165	    private var lastNumber: UInt32 = 0
   166	    private var frames = 0
   167	    private var windowStart = CACurrentMediaTime()
   168	    private var latencies: [Double] = []
   169	    private var lastKeyframeAsk = 0.0
   170	    var onStats: (@Sendable (Stats) -> Void)?
   171	    var onNeedKeyframe: (@Sendable () -> Void)?
   172	
   173	    init(layer: AVSampleBufferDisplayLayer, channel: SecureChannel, clockOffset: @escaping @MainActor () -> Int64?) {
   174	        self.layer = layer
   175	        self.channel = channel
   176	        self.clockOffset = clockOffset
   177	    }
   178	
   179	    func handle(_ frame: Frame) {
   180	        guard frame.type == .videoFrame, let v = try? VideoFrame(decoding: frame.payload) else { return }
   181	        if v.isKeyframe {
   182	            format = VideoSink.formatDescription(v)
   183	            waitingForKeyframe = format == nil
   184	        } else if v.number != lastNumber &+ 1 {
   185	            // A gap breaks the chain of references until the next keyframe.
   186	            waitingForKeyframe = true
   187	        }
   188	        lastNumber = v.number
   189	        if layer.status == .failed {
   190	            layer.flush()
   191	            waitingForKeyframe = true
   192	        }
   193	        guard !waitingForKeyframe, let format, let sample = VideoSink.sampleBuffer(v.payload, format: format) else {
   194	            askKeyframe()
   195	            ack(v)
   196	            return
   197	        }
   198	        layer.enqueue(sample)
   199	        ack(v)
   200	        stats(v)
   201	    }
   202	
   203	    private func ack(_ v: VideoFrame) {
   204	        channel?.send(Frame(.videoAck, VideoAck(number: v.number, shownAt: monotonicNanos()).encoded()))
   205	    }
   206	
   207	    private func askKeyframe() {
   208	        let now = CACurrentMediaTime()
   209	        guard now - lastKeyframeAsk > 0.5 else { return }
   210	        lastKeyframeAsk = now
   211	        onNeedKeyframe?()
   212	    }
   213	
   214	    private func stats(_ v: VideoFrame) {
   215	        frames += 1
   216	        if let offset = offset.withLock({ $0 }) {
   217	            let ms = Double(Int64(bitPattern: monotonicNanos()) - (Int64(bitPattern: v.captureTime) - offset)) / 1e6
   218	            if ms > -100, ms < 3000 { latencies.append(ms) }
   219	        }
   220	        let now = CACurrentMediaTime()
   221	        guard now - windowStart >= 0.5 else { return }
   222	        let fps = Double(frames) / (now - windowStart)
   223	        frames = 0
   224	        windowStart = now
   225	        let sorted = latencies.sorted()
   226	        latencies.removeAll(keepingCapacity: true)
   227	        let latency = sorted.isEmpty ? nil : sorted[sorted.count / 2]
   228	        let cursor = v.cursorX >= 0 ? CGPoint(x: Double(v.cursorX), y: Double(v.cursorY)) : nil
   229	        onStats?(Stats(fps: fps, latencyMs: latency, region: v.region, cursor: cursor, size: CGSize(width: Int(v.width), height: Int(v.height))))
   230	        let getter = clockOffset
   231	        DispatchQueue.main.async { [weak self] in
   232	            let o = MainActor.assumeIsolated { getter() }
   233	            self?.offset.withLock { $0 = o }
   234	        }
   235	    }
   236	
   237	    static func formatDescription(_ v: VideoFrame) -> CMVideoFormatDescription? {
   238	        guard !v.parameterSets.isEmpty else { return nil }
   239	        let joined = v.parameterSets.reduce(Data(), +)
   240	        var offsets: [Int] = []

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Keyboard.swift | sed -n '1,230p'; nl -ba Ferry/Modes/MainShell.swift | sed -n '1,150p'; nl -ba Ferry/App/AppModel.swift | sed -n '25,120p'; nl -ba Ferry/Intents/FerryIntents.swift | sed -n '1,250p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import SwiftUI
     2	import UIKit
     3	import FerryKit
     4	
     5	/// The keyboard (PRD 6.4): the iOS keyboard typing into the Mac through the typing shadow, with Mac keys and
     6	/// shortcuts riding above it.
     7	struct KeyboardBridge: UIViewRepresentable {
     8	    @Environment(AppModel.self) private var model
     9	    @Environment(\.palette) private var palette
    10	
    11	    func makeUIView(context: Context) -> FerryTextView {
    12	        let v = FerryTextView()
    13	        v.configure(settings: model.settings, palette: palette)
    14	        DispatchQueue.main.async { _ = v.becomeFirstResponder() }
    15	        return v
    16	    }
    17	
    18	    func updateUIView(_ v: FerryTextView, context: Context) {
    19	        let resets = model.connection?.epochResets ?? 0
    20	        let epoch = model.connection?.typingEpoch ?? 0
    21	        if resets != v.seenResets {
    22	            v.seenResets = resets
    23	            v.resetShadow(epoch: epoch)
    24	        }
    25	        v.limitToWord = model.connection?.focus == nil
    26	        if !v.isFirstResponder { DispatchQueue.main.async { _ = v.becomeFirstResponder() } }
    27	    }
    28	
    29	    static func dismantleUIView(_ v: FerryTextView, coordinator: ()) {
    30	        v.resignFirstResponder()
    31	    }
    32	
    33	    // MARK: Follow focus (PRD KEY-4)
    34	
    35	    @MainActor private static var suppressedField: String?
    36	    @MainActor private static var autoOpened = false
    37	
    38	    @MainActor static func focusChanged(_ field: FocusedField?) {
    39	        let m = AppModel.shared
    40	        guard m.settings.followFocus == .automatic else { return }
    41	        if let f = field {
    42	            guard f.id != suppressedField, !m.settings.followFocusOffApps.contains(f.appBundleID) else { return }
    43	            // Someone at the Mac moved the focus themselves; the phone stays out of their way.
    44	            if let c = m.connection, Date().timeIntervalSince(c.lastLocalInput) < 3 { return }
    45	            suppressedField = nil
    46	            guard m.mode == .pad || m.mode == .screen, !m.keyboardOpen else { return }
    47	            m.keyboardOpen = true
    48	            autoOpened = true
    49	        } else {
    50	            suppressedField = nil
    51	            if autoOpened { m.keyboardOpen = false }
    52	            autoOpened = false
    53	        }
    54	    }
    55	
    56	    /// Whether Ask mode should offer the keyboard for this field (PRD KEY-4).
    57	    @MainActor static func offers(_ field: FocusedField) -> Bool {
    58	        let m = AppModel.shared
    59	        return m.settings.followFocus == .ask && field.id != suppressedField && !m.settings.followFocusOffApps.contains(field.appBundleID)
    60	    }
    61	
    62	    @MainActor static func userClosed(_ field: FocusedField) {
    63	        suppressedField = field.id
    64	        autoOpened = false
    65	        AppModel.shared.connection?.perform(.keyboardClosed(fieldID: field.id))
    66	    }
    67	}
    68	
    69	/// A text view that is never seen: it holds exactly what Ferry typed in this epoch.
    70	final class FerryTextView: UITextView, UITextViewDelegate {
    71	    private var shadow = TypingShadow()
    72	    var seenResets = -1
    73	    var limitToWord = false { didSet { shadow.limitToCurrentWord = limitToWord } }
    74	    private var inDelete = false
    75	    private var accessory: UIHostingController<AnyView>?
    76	
    77	    func configure(settings: InputSettings, palette: Palette) {
    78	        delegate = self
    79	        autocorrectionType = settings.autocorrect ? .yes : .no
    80	        autocapitalizationType = settings.autocorrect ? .sentences : .none
    81	        spellCheckingType = settings.autocorrect ? .yes : .no
    82	        smartQuotesType = .no
    83	        smartDashesType = .no
    84	        smartInsertDeleteType = .no
    85	        keyboardAppearance = palette.isNight ? .dark : .light
    86	        backgroundColor = .clear
    87	        textColor = .clear
    88	        tintColor = .clear
    89	        let host = UIHostingController(rootView: AnyView(KeyAccessory().environment(AppModel.shared).environment(\.palette, palette)))
    90	        host.view.backgroundColor = .clear
    91	        host.sizingOptions = .intrinsicContentSize
    92	        host.view.frame = CGRect(x: 0, y: 0, width: 400, height: 116)
    93	        host.view.autoresizingMask = [.flexibleWidth]
    94	        accessory = host
    95	        inputAccessoryView = host.view
    96	    }
    97	
    98	    private var connection: MacConnection? { AppModel.shared.connection }
    99	
   100	    func resetShadow(epoch: UInt32) {
   101	        shadow.reset(epoch: epoch)
   102	        if !text.isEmpty, markedTextRange == nil { text = "" }
   103	    }
   104	
   105	    /// After a Return or Tab the Mac's caret has moved on; start fresh locally.
   106	    private func localReset() {
   107	        shadow.reset(epoch: shadow.epoch)
   108	        text = ""
   109	    }
   110	
   111	    func textViewDidChange(_ textView: UITextView) {
   112	        guard !inDelete, markedTextRange == nil else { return }
   113	        let edits = shadow.update(to: text)
   114	        for e in edits { connection?.send(e.inputEvent) }
   115	        if let last = text.last, last == "\n" || last == "\t" { localReset() }
   116	    }
   117	
   118	    override func deleteBackward() {
   119	        // An explicit backspace always goes through as the Delete key, even with nothing typed here.
   120	        let before = text.count
   121	        inDelete = true
   122	        super.deleteBackward()
   123	        inDelete = false
   124	        if markedTextRange != nil { return }
   125	        let removed = max(1, before - text.count)
   126	        for _ in 0..<removed { connection?.tap(KeyCode.delete) }
   127	        shadow.adopt(text)
   128	    }
   129	}
   130	
   131	/// Mac keys in pages, and the shortcut strip, above the iOS keyboard (PRD KEY-3, KEY-5).
   132	struct KeyAccessory: View {
   133	    @Environment(AppModel.self) private var model
   134	    @Environment(\.palette) private var palette
   135	    @State private var mods = StickyModifiers.shared
   136	    @State private var page = 0
   137	
   138	    private let keysPage: [(String, UInt16)] = [
   139	        ("esc", KeyCode.escape), ("tab", KeyCode.tab), ("←", KeyCode.left), ("↑", KeyCode.up), ("↓", KeyCode.down),
   140	        ("→", KeyCode.right), ("⌦", KeyCode.forwardDelete), ("return", KeyCode.returnKey),
   141	    ]
   142	    private var functionPage: [(String, UInt16)] {
   143	        KeyCode.functionKeys.enumerated().map { ("F\($0.offset + 1)", $0.element) } +
   144	            [("home", KeyCode.home), ("end", KeyCode.end), ("pg up", KeyCode.pageUp), ("pg dn", KeyCode.pageDown)]
   145	    }
   146	    private let shortcuts: [(LocalizedStringKey, String, UInt16, ModifierKeys)] = [
   147	        ("Copy", "⌘C", KeyCode.c, .command), ("Paste", "⌘V", KeyCode.v, .command), ("Cut", "⌘X", KeyCode.x, .command),
   148	        ("Undo", "⌘Z", KeyCode.z, .command), ("Redo", "⇧⌘Z", KeyCode.z, [.command, .shift]),
   149	        ("Select all", "⌘A", KeyCode.a, .command), ("Find", "⌘F", KeyCode.f, .command),
   150	        ("Spotlight", "⌘ space", KeyCode.space, .command), ("New tab", "⌘T", KeyCode.t, .command),
   151	        ("Close", "⌘W", KeyCode.w, .command), ("Quit app", "⌘Q", KeyCode.q, .command),
   152	        ("Screenshot", "⇧⌘5", KeyCode.five, [.command, .shift]),
   153	    ]
   154	
   155	    var body: some View {
   156	        VStack(spacing: 6) {
   157	            HStack(spacing: 8) {
   158	                if let f = model.connection?.focus {
   159	                    Menu {
   160	                        let paste = model.settings.pasteApps.contains(f.appBundleID)
   161	                        Button(paste ? "Type into \(f.appName) normally" : "Paste into \(f.appName) instead of typing") {
   162	                            if paste { model.settings.pasteApps.removeAll { $0 == f.appBundleID } } else { model.settings.pasteApps.append(f.appBundleID) }
   163	                        }
   164	                        Button("Do not open the keyboard for \(f.appName)") {
   165	                            model.settings.followFocusOffApps.append(f.appBundleID)
   166	                            KeyboardBridge.userClosed(f)
   167	                            model.keyboardOpen = false
   168	                        }
   169	                    } label: {
   170	                        Text("Typing into ").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   171	                            + Text(f.appName).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head)
   172	                            + Text(f.label.isEmpty ? "" : " · \(f.label)").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   173	                    }
   174	                } else if let app = model.connection?.frontApp {
   175	                    Text("Typing into \(app.name)").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   176	                }
   177	                Spacer()
   178	                Button {
   179	                    if let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
   180	                    model.keyboardOpen = false
   181	                } label: {
   182	                    Text("Done").font(Tok.sans(13, medium: true, fixed: true)).foregroundStyle(palette.head)
   183	                }
   184	                .accessibilityLabel("Close the keyboard")
   185	            }
   186	            .padding(.horizontal, 12)
   187	            ScrollView(.horizontal, showsIndicators: false) {
   188	                HStack(spacing: 6) {
   189	                    Button { page = 1 - page } label: {
   190	                        cap(page == 0 ? "fn" : "keys", active: false, wide: true)
   191	                    }.buttonStyle(.plain).accessibilityLabel(page == 0 ? "Function keys" : "Keys")
   192	                    if page == 0 {
   193	                        modifier("⌘", .command, "Command"); modifier("⌥", .option, "Option")
   194	                        modifier("⌃", .control, "Control"); modifier("⇧", .shift, "Shift")
   195	                        ForEach(keysPage, id: \.1) { label, code in key(label, code) }
   196	                    } else {
   197	                        ForEach(functionPage, id: \.1) { label, code in key(label, code) }
   198	                    }
   199	                }
   200	                .padding(.horizontal, 12)
   201	            }
   202	            ScrollView(.horizontal, showsIndicators: false) {
   203	                HStack(spacing: 6) {
   204	                    ForEach(Array(shortcuts.enumerated()), id: \.offset) { _, item in
   205	                        let (name, hint, code, m) = item
   206	                        Button {
   207	                            model.connection?.tap(code, modifiers: m.union(mods.consume()))
   208	                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
   209	                        } label: {
   210	                            HStack(spacing: 6) {
   211	                                Text(name).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head)
   212	                                Text(hint).font(.system(size: 11, weight: .medium)).foregroundStyle(palette.quiet)
   213	                            }
   214	                            .padding(.horizontal, 11).frame(height: 32).glass()
   215	                        }
   216	                        .buttonStyle(.plain)
   217	                        .accessibilityLabel(name)
   218	                    }
   219	                }
   220	                .padding(.horizontal, 12)
   221	            }
   222	        }
   223	        .padding(.vertical, 6)
   224	        .frame(height: 116)
   225	        // Mac keys stay in keyboard order in every language.
   226	        .environment(\.layoutDirection, .leftToRight)
   227	    }
   228	
   229	    private func cap(_ label: String, active: Bool, wide: Bool = false, locked: Bool = false) -> some View {
   230	        // Mac key symbols come from the system font; Thmanyah has no glyphs for them.
     1	import SwiftUI
     2	import FerryKit
     3	
     4	/// Top band, the current mode, and the bottom bar with the Keys key (PRD section 7).
     5	struct MainShell: View {
     6	    @Environment(AppModel.self) private var model
     7	    @Environment(\.palette) private var palette
     8	    @Environment(\.verticalSizeClass) private var vSize
     9	
    10	    var body: some View {
    11	        @Bindable var model = model
    12	        let landscape = vSize == .compact
    13	        Group {
    14	            if landscape {
    15	                HStack(spacing: 8) {
    16	                    content
    17	                    ModeBar(vertical: true)
    18	                }
    19	                .padding(.horizontal, 8).padding(.vertical, 6)
    20	            } else {
    21	                VStack(spacing: 8) {
    22	                    TopBand()
    23	                    if let c = model.connection, case .lost(let why) = c.state { FailNotice(text: "\(why) \(String(localized: "Keys and clicks were released."))").padding(.horizontal, 12) }
    24	                    if let n = model.notice { NoticeLine(text: n) }
    25	                    content
    26	                    if !model.keyboardOpen { ModeBar(vertical: false) }
    27	                }
    28	                .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 4)
    29	            }
    30	        }
    31	        .sheet(isPresented: $model.showMore) { MoreSheet().environment(\.palette, palette).presentationDetents([.large]) }
    32	        .sheet(isPresented: $model.showMacs) { MacSwitcher().environment(\.palette, palette).presentationDetents([.medium, .large]) }
    33	        .overlay(alignment: .bottom) {
    34	            if model.keyboardOpen { KeyboardBridge().frame(width: 1, height: 1).opacity(0.01) }
    35	        }
    36	        .overlay(alignment: .topTrailing) {
    37	            // Ask mode: a small chip offers the keyboard when a Mac text field has focus (PRD KEY-4).
    38	            if !model.keyboardOpen, model.mode == .pad || model.mode == .screen, let f = model.connection?.focus, KeyboardBridge.offers(f) {
    39	                Button { model.keyboardOpen = true } label: {
    40	                    Label("Keyboard", systemImage: "keyboard").font(Tok.sans(13, medium: true)).foregroundStyle(palette.head)
    41	                        .padding(.horizontal, 12).frame(height: 36).glass()
    42	                }
    43	                .buttonStyle(.plain)
    44	                .padding(.top, 60).padding(.trailing, 12)
    45	                .accessibilityLabel("Open the keyboard for \(f.appName)")
    46	            }
    47	        }
    48	        .onChange(of: model.connection?.focus) { _, field in KeyboardBridge.focusChanged(field) }
    49	        .persistentSystemOverlays(.hidden)
    50	        .defersSystemGestures(on: .bottom)
    51	        .onAppear {
    52	            model.connection?.connect()
    53	            LayoutLibrary.shared.startWatching()
    54	            if BuildExpiry.warnSoon {
    55	                model.notice = String(localized: "This build of Ferry stops opening \(BuildExpiry.text.lowercased()). Plug the iPhone into the Mac to reinstall it.")
    56	            }
    57	        }
    58	    }
    59	
    60	    @ViewBuilder private var content: some View {
    61	        switch model.mode {
    62	        case .pad: PadView()
    63	        case .screen: ScreenView()
    64	        case .media: MediaView()
    65	        case .apps: AppsView()
    66	        case .layouts: LayoutsView()
    67	        }
    68	    }
    69	}
    70	
    71	/// The Mac name with the connection dot (the one place connection state lives), and More.
    72	struct TopBand: View {
    73	    @Environment(AppModel.self) private var model
    74	    @Environment(\.palette) private var palette
    75	
    76	    var body: some View {
    77	        HStack(spacing: 8) {
    78	            Button { model.showMacs = true } label: {
    79	                HStack(spacing: 9) {
    80	                    StatusDot(state: model.connection?.dotState ?? .idle)
    81	                    Text(model.connection?.welcome?.hostName ?? model.connection?.mac.name ?? "Mac")
    82	                        .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head).lineLimit(1)
    83	                    if let w = model.connection?.statusWord {
    84	                        Text(w).font(Tok.sans(12.5)).foregroundStyle(palette.quiet)
    85	                    } else {
    86	                        Icon(name: "chevron.down", size: 12).foregroundStyle(palette.quiet)
    87	                    }
    88	                }
    89	                .padding(.horizontal, 12).frame(height: 40).glass()
    90	            }
    91	            .buttonStyle(.plain)
    92	            .accessibilityLabel("Mac: \(model.connection?.mac.name ?? ""), \(model.connection?.statusWord ?? "connected")")
    93	            Spacer()
    94	            Button { model.showMore = true } label: {
    95	                Icon(name: "ellipsis", size: 18).foregroundStyle(palette.head).frame(width: 40, height: 40).glass()
    96	            }
    97	            .buttonStyle(.plain)
    98	            .accessibilityLabel("More")
    99	        }
   100	    }
   101	}
   102	
   103	struct NoticeLine: View {
   104	    let text: String
   105	    @Environment(AppModel.self) private var model
   106	    @Environment(\.palette) private var palette
   107	
   108	    var body: some View {
   109	        HStack {
   110	            Text(LocalizedStringKey(text)).font(Tok.sans(13)).foregroundStyle(palette.text)
   111	            Spacer()
   112	            Button { model.notice = nil } label: { Icon(name: "xmark", size: 12).foregroundStyle(palette.quiet) }
   113	                .accessibilityLabel("Dismiss")
   114	        }
   115	        .padding(.horizontal, 12).padding(.vertical, 8).glass()
   116	        .task(id: text) {
   117	            try? await Task.sleep(for: .seconds(6))
   118	            if model.notice == text { model.notice = nil }
   119	        }
   120	    }
   121	}
   122	
   123	/// Five modes and the Keys key (PRD section 7). A rail on the trailing edge in landscape.
   124	struct ModeBar: View {
   125	    var vertical: Bool
   126	    @Environment(AppModel.self) private var model
   127	    @Environment(\.palette) private var palette
   128	
   129	    var body: some View {
   130	        let layout = vertical ? AnyLayout(VStackLayout(spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
   131	        layout {
   132	            ForEach(Mode.allCases) { m in
   133	                item(icon: m.icon, label: m.label, on: model.mode == m) {
   134	                    withAnimation(Tok.feedback) { model.mode = m }
   135	                }
   136	            }
   137	            Rectangle().fill(palette.line).frame(width: vertical ? nil : 1, height: vertical ? 1 : nil).padding(vertical ? .horizontal : .vertical, 8)
   138	            item(icon: "keyboard", label: String(localized: "Keys"), on: model.keyboardOpen) {
   139	                model.keyboardOpen.toggle()
   140	                if !model.keyboardOpen, let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
   141	            }
   142	        }
   143	        .padding(4)
   144	        .frame(width: vertical ? 64 : nil, height: vertical ? nil : 64)
   145	        .glass()
   146	    }
   147	
   148	    private func item(icon: String, label: String, on: Bool, action: @escaping () -> Void) -> some View {
   149	        Button(action: action) {
   150	            VStack(spacing: 4) {
    25	        }
    26	    }
    27	}
    28	
    29	/// Settings that shape input (PRD 6.14).
    30	struct InputSettings: Codable, Equatable {
    31	    var pointerSpeed: Double = 1.0
    32	    var scrollSpeed: Double = 1.0
    33	    var tapToClick = true
    34	    var dragLock = false
    35	    var haptics = true
    36	    var gestureShortcuts = true
    37	    /// Relative pointer for games: raw deltas, cursor recentred at the edges (PRD PAD-9).
    38	    var relativePointer = false
    39	    var clickButtons = true
    40	    var followFocus: FollowFocus = .automatic
    41	    /// Apps where Follow focus never opens the keyboard.
    42	    var followFocusOffApps: [String] = []
    43	    /// Apps that need the paste path because they ignore Unicode key events (PRD KEY-2).
    44	    var pasteApps: [String] = []
    45	    var autocorrect = true
    46	    var appearance: Appearance = .system
    47	
    48	    enum FollowFocus: String, Codable, CaseIterable { case automatic, ask, off }
    49	
    50	    init() {}
    51	
    52	    /// Settings saved by an older build may lack newer keys; each missing key keeps its default.
    53	    init(from decoder: Decoder) throws {
    54	        let c = try decoder.container(keyedBy: CodingKeys.self)
    55	        let d = InputSettings()
    56	        pointerSpeed = try c.decodeIfPresent(Double.self, forKey: .pointerSpeed) ?? d.pointerSpeed
    57	        scrollSpeed = try c.decodeIfPresent(Double.self, forKey: .scrollSpeed) ?? d.scrollSpeed
    58	        tapToClick = try c.decodeIfPresent(Bool.self, forKey: .tapToClick) ?? d.tapToClick
    59	        dragLock = try c.decodeIfPresent(Bool.self, forKey: .dragLock) ?? d.dragLock
    60	        haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? d.haptics
    61	        gestureShortcuts = try c.decodeIfPresent(Bool.self, forKey: .gestureShortcuts) ?? d.gestureShortcuts
    62	        relativePointer = try c.decodeIfPresent(Bool.self, forKey: .relativePointer) ?? d.relativePointer
    63	        clickButtons = try c.decodeIfPresent(Bool.self, forKey: .clickButtons) ?? d.clickButtons
    64	        followFocus = try c.decodeIfPresent(FollowFocus.self, forKey: .followFocus) ?? d.followFocus
    65	        followFocusOffApps = try c.decodeIfPresent([String].self, forKey: .followFocusOffApps) ?? d.followFocusOffApps
    66	        pasteApps = try c.decodeIfPresent([String].self, forKey: .pasteApps) ?? d.pasteApps
    67	        autocorrect = try c.decodeIfPresent(Bool.self, forKey: .autocorrect) ?? d.autocorrect
    68	        appearance = try c.decodeIfPresent(Appearance.self, forKey: .appearance) ?? d.appearance
    69	    }
    70	
    71	    static func load() -> InputSettings {
    72	        guard let d = UserDefaults.standard.data(forKey: "inputSettings"), let s = try? JSONDecoder().decode(InputSettings.self, from: d) else { return InputSettings() }
    73	        return s
    74	    }
    75	
    76	    func save() {
    77	        if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: "inputSettings") }
    78	    }
    79	}
    80	
    81	@MainActor @Observable
    82	final class AppModel {
    83	    static let shared = AppModel()
    84	
    85	    let identity = PhoneIdentity.loadOrCreate()
    86	    let discovery = Discovery()
    87	    private let store = MacStore()
    88	
    89	    private(set) var macs: [PairedMac] = []
    90	    var connection: MacConnection?
    91	    var pairing: PairingFlow?
    92	    var screen: ScreenSession?
    93	    let files = FileSender()
    94	    var mode: Mode = .pad
    95	    var keyboardOpen = false
    96	    var showMore = false
    97	    var showMacs = false
    98	    var notice: String?
    99	    var settings = InputSettings.load() {
   100	        didSet {
   101	            settings.save()
   102	            if settings.pasteApps != oldValue.pasteApps { connection?.perform(.setPasteApps(settings.pasteApps)) }
   103	        }
   104	    }
   105	    var onboarding: Onboarding = .welcome
   106	    private var didSendSample = false
   107	
   108	    enum Onboarding: Equatable { case welcome, find, scan, address }
   109	
   110	    private init() {
   111	        macs = store.load()
   112	        if let last = UserDefaults.standard.string(forKey: "currentMac"), let mac = macs.first(where: { $0.hostID == last }) ?? macs.first {
   113	            connection = MacConnection(mac: mac)
   114	        } else if let mac = macs.first {
   115	            connection = MacConnection(mac: mac)
   116	        }
   117	    }
   118	
   119	    var hasMac: Bool { connection != nil }
   120	
     1	import AppIntents
     2	import Network
     3	import FerryKit
     4	
     5	/// Siri, Shortcuts and the Action button (PRD INT-1). Each intent uses the app's live connection when there is
     6	/// one; otherwise it opens a one-shot control channel to the Mac's saved addresses within 4 s, sends one command,
     7	/// and closes. A one-shot never replaces this phone's session, never takes over and never holds input.
     8	enum OneShot {
     9	    @MainActor
    10	    static func run(_ command: Command) async throws -> ReplyValue {
    11	        let model = AppModel.shared
    12	        if let c = model.connection, c.state == .connected {
    13	            return try await c.run(command, timeout: command.isLongRunning ? 70 : 8)
    14	        }
    15	        guard let mac = model.connection?.mac ?? model.macs.first else {
    16	            throw CommandFailure(.failed, "Pair Ferry with a Mac first.")
    17	        }
    18	        return try await withThrowingTaskGroup(of: ReplyValue.self) { group in
    19	            group.addTask { try await OneShotClient(mac: mac, identity: model.identity).send(command) }
    20	            group.addTask {
    21	                try await Task.sleep(for: .seconds(command.isLongRunning ? 70 : 4))
    22	                throw CommandFailure(.timedOut, "The Mac did not answer. Is it awake and on this network?")
    23	            }
    24	            let first = try await group.next()!
    25	            group.cancelAll()
    26	            return first
    27	        }
    28	    }
    29	
    30	    static func say(_ value: ReplyValue) -> String {
    31	        switch value {
    32	        case .volume(let v): v.level.map { "Volume \(Int(($0 * 100).rounded()))." } ?? "This output has no volume control."
    33	        case .shortcutOutput(let s): s.isEmpty ? "Done." : String(s.prefix(300))
    34	        default: "Done."
    35	        }
    36	    }
    37	}
    38	
    39	extension Command {
    40	    var isLongRunning: Bool { if case .runShortcut = self { return true } else { return false } }
    41	}
    42	
    43	/// A single-command control connection.
    44	final class OneShotClient: @unchecked Sendable {
    45	    private let mac: PairedMac
    46	    private let identity: NoiseKeyPair
    47	
    48	    init(mac: PairedMac, identity: NoiseKeyPair) {
    49	        self.mac = mac
    50	        self.identity = identity
    51	    }
    52	
    53	    func send(_ command: Command) async throws -> ReplyValue {
    54	        guard let port = NWEndpoint.Port(rawValue: mac.port), let host = mac.addresses.first else {
    55	            throw CommandFailure(.failed, "No address for this Mac.")
    56	        }
    57	        let link = TCPLink(endpoint: .hostPort(host: NWEndpoint.Host(host), port: port))
    58	        let ch = try SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
    59	                                   localStatic: identity, handshakeTimeout: 3, label: "ferry.oneshot")
    60	        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<ReplyValue, Error>) in
    61	            let state = OneShotState(cont)
    62	            ch.start(.init(ready: { _ in
    63	                ch.send(.hello, json: Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    64	                                            deviceModel: DeviceInfo.model, oneShot: true))
    65	            }))
    66	            ch.attach(frames: { frame in
    67	                switch frame.type {
    68	                case .welcome:
    69	                    ch.send(.command, json: CommandEnvelope(id: 1, command: command))
    70	                case .reply:
    71	                    if let r = try? WireJSON.decode(Reply.self, from: frame.payload) {
    72	                        switch r.result {
    73	                        case .success(let v): state.finish(.success(v))
    74	                        case .failure(let f): state.finish(.failure(f))
    75	                        }
    76	                        ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
    77	                    }
    78	                case .goodbye:
    79	                    let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
    80	                    state.finish(.failure(CommandFailure(.failed, g?.message.isEmpty == false ? g!.message : "The Mac closed the connection.")))
    81	                default:
    82	                    break
    83	                }
    84	            }, closed: { _ in
    85	                state.finish(.failure(CommandFailure(.failed, "Could not reach the Mac.")))
    86	            })
    87	        }
    88	    }
    89	}
    90	
    91	private final class OneShotState: @unchecked Sendable {
    92	    private let lock = NSLock()
    93	    private var cont: CheckedContinuation<ReplyValue, Error>?
    94	    init(_ c: CheckedContinuation<ReplyValue, Error>) { cont = c }
    95	    func finish(_ r: Result<ReplyValue, Error>) {
    96	        lock.lock()
    97	        let c = cont
    98	        cont = nil
    99	        lock.unlock()
   100	        c?.resume(with: r)
   101	    }
   102	}
   103	
   104	// MARK: Intents
   105	
   106	struct PlayPauseMacIntent: AppIntent {
   107	    @available(iOS 26.0, *)
   108	    static var supportedModes: IntentModes { .background }
   109	    static let title: LocalizedStringResource = "Play or pause on the Mac"
   110	    static let description = IntentDescription("Plays or pauses whatever is playing on your Mac.")
   111	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   112	        _ = try await OneShot.run(.media(.playPause))
   113	        return .result(dialog: "Done.")
   114	    }
   115	}
   116	
   117	struct NextTrackMacIntent: AppIntent {
   118	    @available(iOS 26.0, *)
   119	    static var supportedModes: IntentModes { .background }
   120	    static let title: LocalizedStringResource = "Next track on the Mac"
   121	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   122	        _ = try await OneShot.run(.media(.next))
   123	        return .result(dialog: "Done.")
   124	    }
   125	}
   126	
   127	struct MacVolumeUpIntent: AppIntent {
   128	    @available(iOS 26.0, *)
   129	    static var supportedModes: IntentModes { .background }
   130	    static let title: LocalizedStringResource = "Turn the Mac's volume up"
   131	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   132	        let v = try await OneShot.run(.stepVolume(up: true))
   133	        return .result(dialog: "\(OneShot.say(v))")
   134	    }
   135	}
   136	
   137	struct MacVolumeDownIntent: AppIntent {
   138	    @available(iOS 26.0, *)
   139	    static var supportedModes: IntentModes { .background }
   140	    static let title: LocalizedStringResource = "Turn the Mac's volume down"
   141	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   142	        let v = try await OneShot.run(.stepVolume(up: false))
   143	        return .result(dialog: "\(OneShot.say(v))")
   144	    }
   145	}
   146	
   147	struct MuteMacIntent: AppIntent {
   148	    @available(iOS 26.0, *)
   149	    static var supportedModes: IntentModes { .background }
   150	    static let title: LocalizedStringResource = "Mute or unmute the Mac"
   151	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   152	        guard case .volume(let v) = try await OneShot.run(.getVolume), let muted = v.muted else {
   153	            return .result(dialog: "This output cannot be muted from the Mac.")
   154	        }
   155	        _ = try await OneShot.run(.setMuted(!muted))
   156	        return .result(dialog: muted ? "Unmuted." : "Muted.")
   157	    }
   158	}
   159	
   160	struct LockMacIntent: AppIntent {
   161	    @available(iOS 26.0, *)
   162	    static var supportedModes: IntentModes { .background }
   163	    static let title: LocalizedStringResource = "Lock the Mac"
   164	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   165	        _ = try await OneShot.run(.power(.lock))
   166	        return .result(dialog: "The Mac is locked.")
   167	    }
   168	}
   169	
   170	struct MacDisplayOffIntent: AppIntent {
   171	    @available(iOS 26.0, *)
   172	    static var supportedModes: IntentModes { .background }
   173	    static let title: LocalizedStringResource = "Turn the Mac's display off"
   174	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   175	        _ = try await OneShot.run(.power(.displayOff))
   176	        return .result(dialog: "The display is off.")
   177	    }
   178	}
   179	
   180	struct RunMacShortcutIntent: AppIntent {
   181	    @available(iOS 26.0, *)
   182	    static var supportedModes: IntentModes { .background }
   183	    static let title: LocalizedStringResource = "Run a shortcut on the Mac"
   184	    static let description = IntentDescription("Runs one of your Mac's shortcuts by name.")
   185	    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication
   186	
   187	    @Parameter(title: "Shortcut name") var name: String
   188	
   189	    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
   190	        // Only shortcuts pinned in Ferry can run from Siri or the Action button (PRD INT-1).
   191	        let pinned = Set(UserDefaults.standard.stringArray(forKey: "pinnedShortcuts") ?? [])
   192	        guard case .shortcuts(let all) = try await OneShot.run(.listShortcuts) else { return .result(dialog: "The Mac did not answer.") }
   193	        let list = all.filter { pinned.contains($0.id) }
   194	        guard let match = list.first(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame })
   195	                ?? list.first(where: { $0.name.localizedCaseInsensitiveContains(name) }) else {
   196	            return .result(dialog: "No pinned shortcut called \(name). Pin it in Ferry first.")
   197	        }
   198	        let out = try await OneShot.run(.runShortcut(id: match.id, input: nil))
   199	        return .result(dialog: "\(OneShot.say(out))")
   200	    }
   201	}
   202	
   203	enum FerryModeChoice: String, AppEnum {
   204	    case pad, screen, media, apps, layouts
   205	    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Ferry mode"
   206	    static let caseDisplayRepresentations: [FerryModeChoice: DisplayRepresentation] = [
   207	        .pad: "Pad", .screen: "Screen", .media: "Media", .apps: "Apps", .layouts: "Layouts",
   208	    ]
   209	}
   210	
   211	struct OpenFerryIntent: AppIntent {
   212	    static let title: LocalizedStringResource = "Open Ferry"
   213	    static let openAppWhenRun = true
   214	    @available(iOS 26.0, *)
   215	    static var supportedModes: IntentModes { .foreground }
   216	    @Parameter(title: "Mode", default: .pad) var mode: FerryModeChoice
   217	
   218	    @MainActor func perform() async throws -> some IntentResult {
   219	        AppModel.shared.mode = Mode(rawValue: mode.rawValue) ?? .pad
   220	        return .result()
   221	    }
   222	}
   223	
   224	struct FerryShortcuts: AppShortcutsProvider {
   225	    static var appShortcuts: [AppShortcut] {
   226	        AppShortcut(intent: PlayPauseMacIntent(), phrases: ["Play or pause my Mac with \(.applicationName)", "Pause my Mac with \(.applicationName)"],
   227	                    shortTitle: "Play or pause", systemImageName: "playpause")
   228	        AppShortcut(intent: MacVolumeUpIntent(), phrases: ["Turn my Mac up with \(.applicationName)"], shortTitle: "Volume up", systemImageName: "speaker.plus")
   229	        AppShortcut(intent: MacVolumeDownIntent(), phrases: ["Turn my Mac down with \(.applicationName)"], shortTitle: "Volume down", systemImageName: "speaker.minus")
   230	        AppShortcut(intent: LockMacIntent(), phrases: ["Lock my Mac with \(.applicationName)"], shortTitle: "Lock the Mac", systemImageName: "lock")
   231	        AppShortcut(intent: MacDisplayOffIntent(), phrases: ["Turn off my Mac's screen with \(.applicationName)"], shortTitle: "Display off", systemImageName: "display")
   232	        AppShortcut(intent: OpenFerryIntent(), phrases: ["Open \(.applicationName)"], shortTitle: "Open Ferry", systemImageName: "rectangle.and.hand.point.up.left")
   233	    }
   234	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/More.swift | sed -n '260,330p'; rg -n 'followFocusOffApps' Ferry" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   260	    @Environment(\.palette) private var palette
   261	
   262	    var body: some View {
   263	        @Bindable var model = model
   264	        ZStack {
   265	            WeaveBackground().ignoresSafeArea()
   266	            Form {
   267	                Section("Pointer") {
   268	                    LabeledSlider(title: "Pointer speed", value: $model.settings.pointerSpeed, range: 0.4...2.5)
   269	                    LabeledSlider(title: "Scroll speed", value: $model.settings.scrollSpeed, range: 0.4...2.5)
   270	                    Toggle("Tap to click", isOn: $model.settings.tapToClick)
   271	                    Toggle("Drag lock", isOn: $model.settings.dragLock)
   272	                    Toggle("Relative pointer for games", isOn: $model.settings.relativePointer)
   273	                    Toggle("Click buttons at the bottom", isOn: $model.settings.clickButtons)
   274	                    Toggle("Three-finger shortcuts", isOn: $model.settings.gestureShortcuts)
   275	                    Toggle("Haptics", isOn: $model.settings.haptics)
   276	                }
   277	                Section("Keyboard") {
   278	                    Picker("Open the keyboard on Mac text fields", selection: $model.settings.followFocus) {
   279	                        Text("Automatically").tag(InputSettings.FollowFocus.automatic)
   280	                        Text("Ask").tag(InputSettings.FollowFocus.ask)
   281	                        Text("Never").tag(InputSettings.FollowFocus.off)
   282	                    }
   283	                    Toggle("Autocorrect and capitals", isOn: $model.settings.autocorrect)
   284	                }
   285	                Section("This phone") {
   286	                    TextField("Name the Mac sees", text: Binding(
   287	                        get: { UserDefaults.standard.string(forKey: "deviceName") ?? "" },
   288	                        set: { UserDefaults.standard.set($0, forKey: "deviceName") }), prompt: Text(DeviceInfo.name))
   289	                    .textInputAutocapitalization(.words)
   290	                }
   291	                Section("Look") {
   292	                    Picker("Appearance", selection: $model.settings.appearance) {
   293	                        ForEach(Appearance.allCases, id: \.self) { Text($0.label).tag($0) }
   294	                    }
   295	                }
   296	                Section("Diagnostics") {
   297	                    LabeledContent("Round trip", value: model.connection?.rttMs.map { String(format: "%.1f ms", $0) } ?? "–")
   298	                    LabeledContent("Input latency", value: model.connection?.inputLatencyMs.map { String(format: "p50 %.1f ms · p95 %.1f ms", $0.p50, $0.p95) } ?? "Measuring")
   299	                    LabeledContent("Link", value: model.connection?.quality.rawValue.capitalized ?? "–")
   300	                    LabeledContent("This build expires", value: BuildExpiry.text)
   301	                }
   302	            }
   303	            .font(Tok.sans(15))
   304	            .scrollContentBackground(.hidden)
   305	        }
   306	        .navigationTitle("Settings")
   307	    }
   308	}
   309	
   310	struct LabeledSlider: View {
   311	    let title: String
   312	    @Binding var value: Double
   313	    let range: ClosedRange<Double>
   314	    var body: some View {
   315	        VStack(alignment: .leading) {
   316	            Text(title)
   317	            Slider(value: $value, in: range)
   318	        }
   319	    }
   320	}
   321	
   322	/// Free-account builds expire after 7 days; read the embedded profile so it never fails silently (PRD INT-4).
   323	enum BuildExpiry {
   324	    static var date: Date? {
   325	        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
   326	              let data = try? Data(contentsOf: url),
   327	              let start = data.range(of: Data("<plist".utf8)), let end = data.range(of: Data("</plist>".utf8)) else { return nil }
   328	        let plist = data[start.lowerBound..<end.upperBound]
   329	        let dict = (try? PropertyListSerialization.propertyList(from: plist, format: nil)) as? [String: Any]
   330	        return dict?["ExpirationDate"] as? Date
Ferry/Modes/Keyboard.swift:42:            guard f.id != suppressedField, !m.settings.followFocusOffApps.contains(f.appBundleID) else { return }
Ferry/Modes/Keyboard.swift:59:        return m.settings.followFocus == .ask && field.id != suppressedField && !m.settings.followFocusOffApps.contains(field.appBundleID)
Ferry/Modes/Keyboard.swift:165:                            model.settings.followFocusOffApps.append(f.appBundleID)
Ferry/App/AppModel.swift:42:    var followFocusOffApps: [String] = []
Ferry/App/AppModel.swift:65:        followFocusOffApps = try c.decodeIfPresent([String].self, forKey: .followFocusOffApps) ?? d.followFocusOffApps

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'UIInterfaceOrientationLandscapeLeft|case landscapeLeft' /Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/System/Library/Frameworks/UIKit.framework/Headers /Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/usr/lib/swift 2>/dev/null | head -30" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/System/Library/Frameworks/UIKit.framework/Headers/UIOrientation.h:39:// Note that UIInterfaceOrientationLandscapeLeft is equal to UIDeviceOrientationLandscapeRight (and vice versa).
/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/System/Library/Frameworks/UIKit.framework/Headers/UIOrientation.h:45:    UIInterfaceOrientationLandscapeLeft      = UIDeviceOrientationLandscapeRight,
/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/System/Library/Frameworks/UIKit.framework/Headers/UIOrientation.h:51:    UIInterfaceOrientationMaskLandscapeLeft = (1 << UIInterfaceOrientationLandscapeLeft),
/Applications/Xcode.app/Contents/Developer/Platforms/iPhoneOS.platform/Developer/SDKs/iPhoneOS.sdk/System/Library/Frameworks/UIKit.framework/Headers/UIOrientation.h:64:    return ((orientation) == UIInterfaceOrientationLandscapeLeft || (orientation) == UIInterfaceOrientationLandscapeRight);

codex
One M5 edge is clearly unsafe: shared mouse buttons are not reference-counted, unlike keys. I’m also validating the landscape tilt-axis convention against Apple’s orientation semantics before deciding whether it is a genuine mapping defect.
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/documentation/uikit/uiinterfaceorientation/landscapeleft home button right ...
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Tests/FerryKitTests/LayoutStickTests.swift | sed -n '1,130p'; nl -ba FerryKit/Tests/FerryKitTests/LayoutModelTests.swift | sed -n '1,270p'; rg -n 'PlayEngine|PlaySurface|LayoutLibrary|oneShot|allowedForOneShot|ScreenStreamer|FileReceiver' FerryKit/Tests FerryHostTests FerryTests 2>/dev/null | head -400" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	import Testing
     3	@testable import FerryKit
     4	
     5	@Suite("Layout sticks and tilt")
     6	struct LayoutStickTests {
     7	    static func at(_ degrees: Double, _ r: Double = 1) -> StickVector {
     8	        StickVector(x: r * cos(degrees * .pi / 180), y: r * sin(degrees * .pi / 180))
     9	    }
    10	
    11	    @Test func deadZoneHoldsNothing() {
    12	        #expect(StickMapper.directions(StickVector(x: 0.1, y: 0.1), deadZone: 0.2, mode: .eight).isEmpty)
    13	        #expect(StickMapper.strength(StickVector(x: 0.2, y: 0), deadZone: 0.2) == 0)
    14	        #expect(abs(StickMapper.strength(StickVector(x: 0.6, y: 0), deadZone: 0.2) - 0.5) < 1e-9)
    15	        #expect(StickMapper.strength(StickVector(x: 3, y: 0), deadZone: 0.2) == 1)
    16	    }
    17	
    18	    @Test func eightWayPressesDiagonals() {
    19	        let cases: [(Double, Set<StickDirection>)] = [
    20	            (0, [.right]), (45, [.up, .right]), (90, [.up]), (135, [.up, .left]),
    21	            (180, [.left]), (225, [.down, .left]), (270, [.down]), (315, [.down, .right]),
    22	            (20, [.right]), (25, [.up, .right]), (359, [.right]),
    23	        ]
    24	        for (deg, want) in cases {
    25	            #expect(StickMapper.directions(Self.at(deg), deadZone: 0.2, mode: .eight) == want, "\(deg) degrees")
    26	        }
    27	    }
    28	
    29	    @Test func fourWayPressesOneKey() {
    30	        let cases: [(Double, Set<StickDirection>)] = [(0, [.right]), (44, [.right]), (46, [.up]), (135, [.left]), (226, [.down]), (316, [.right])]
    31	        for (deg, want) in cases {
    32	            #expect(StickMapper.directions(Self.at(deg), deadZone: 0.2, mode: .four) == want, "\(deg) degrees")
    33	        }
    34	    }
    35	
    36	    @Test func hysteresisStopsFlicker() {
    37	        // Just past the 22.5 degree boundary, a stick that was holding right keeps holding right.
    38	        #expect(StickMapper.directions(Self.at(26), deadZone: 0.2, mode: .eight, previous: [.right]) == [.right])
    39	        #expect(StickMapper.directions(Self.at(26), deadZone: 0.2, mode: .eight) == [.up, .right])
    40	        // Far past it, the new sector wins.
    41	        #expect(StickMapper.directions(Self.at(35), deadZone: 0.2, mode: .eight, previous: [.right]) == [.up, .right])
    42	    }
    43	
    44	    @Test func keysFollowTheConfig() {
    45	        let (dirs, keys) = StickMapper.keys(Self.at(135), config: StickConfig(keys: .wasd))
    46	        #expect(dirs == [.up, .left])
    47	        #expect(keys == [KeyCode.w, KeyCode.a])
    48	        let (_, arrows) = StickMapper.keys(Self.at(270), config: StickConfig(keys: .arrows, directions: .four))
    49	        #expect(arrows == [KeyCode.down])
    50	    }
    51	
    52	    @Test func pointerVelocityScalesWithDeflection() {
    53	        #expect(StickMapper.pointerVelocity(StickVector(x: 0.1, y: 0), deadZone: 0.2, speed: 1) == (0, 0))
    54	        let full = StickMapper.pointerVelocity(StickVector(x: 0, y: 1), deadZone: 0.2, speed: 1)
    55	        #expect(abs(full.dx) < 1e-9 && abs(full.dy + 1400) < 1e-9, "stick up moves the pointer up the screen")
    56	        let half = StickMapper.pointerVelocity(StickVector(x: 0.6, y: 0), deadZone: 0.2, speed: 2)
    57	        #expect(abs(half.dx - 1400 * 2 * 0.25) < 1e-9)
    58	    }
    59	
    60	    @Test func tiltFlatAndUpright() {
    61	        // Flat on a table, tipping the right edge down by 15 degrees, with full travel at 30 degrees.
    62	        let flat = ScreenGravity(x: 0, y: 0, z: -1)
    63	        let s = sin(15 * Double.pi / 180), c = cos(15 * Double.pi / 180)
    64	        let right = TiltMapper.vector(ScreenGravity(x: s, y: 0, z: -c), reference: flat, fullTiltDegrees: 30)
    65	        #expect(abs(right.x - 0.5) < 1e-9 && abs(right.y) < 1e-9)
    66	        // Tipping the top edge away.
    67	        let forward = TiltMapper.vector(ScreenGravity(x: 0, y: s, z: -c), reference: flat, fullTiltDegrees: 30)
    68	        #expect(abs(forward.y - 0.5) < 1e-9 && abs(forward.x) < 1e-9)
    69	        // Upright like a steering wheel, turned clockwise.
    70	        let upright = ScreenGravity(x: 0, y: -1, z: 0)
    71	        let wheel = TiltMapper.vector(ScreenGravity(x: s, y: -c, z: 0), reference: upright, fullTiltDegrees: 30)
    72	        #expect(abs(wheel.x - 0.5) < 1e-9 && abs(wheel.y) < 1e-9)
    73	        // Past full travel it stays on the unit circle.
    74	        #expect(TiltMapper.vector(ScreenGravity(x: 1, y: 0, z: 0), reference: flat, fullTiltDegrees: 20).magnitude <= 1 + 1e-12)
    75	        // At the reference, nothing.
    76	        #expect(TiltMapper.vector(upright, reference: upright, fullTiltDegrees: 30) == .zero)
    77	    }
    78	
    79	    @Test func sensitivityNarrowsTheTilt() {
    80	        #expect(StickConfig(sensitivity: 0).fullTiltDegrees == 45)
    81	        #expect(StickConfig(sensitivity: 1).fullTiltDegrees == 10)
    82	    }
    83	}
     1	import Foundation
     2	import Testing
     3	@testable import FerryKit
     4	
     5	@Suite("Layout model and file format")
     6	struct LayoutModelTests {
     7	    /// One control of every kind, every action shape and every Ferry action.
     8	    static var kitchenSink: Layout {
     9	        var controls: [Control] = [
    10	            Control(kind: .button(ButtonConfig(action: .key(KeyPress(KeyCode.p, modifiers: [.option, .command])), repeatWhileHeld: false)),
    11	                    frame: NormalizedFrame(x: 0.1, y: 0.1, width: 0.2, height: 0.1), label: "Start", icon: "play"),
    12	            Control(kind: .button(ButtonConfig(action: .combo([KeyCode.shift, KeyCode.w]))),
    13	                    frame: NormalizedFrame(x: 0.3, y: 0.1, width: 0.2, height: 0.1), label: "Sprint"),
    14	            Control(kind: .button(ButtonConfig(action: .sequence([SequenceStep(KeyPress(KeyCode.escape)),
    15	                                                                  SequenceStep(KeyPress(KeyCode.s, modifiers: .command), delayMs: 250)]))),
    16	                    frame: NormalizedFrame(x: 0.5, y: 0.1, width: 0.2, height: 0.1), label: "Save"),
    17	            Control(kind: .joystick(StickConfig(drives: .keys, keys: .arrows, deadZone: 0.3, directions: .four)),
    18	                    frame: NormalizedFrame(x: 0.1, y: 0.3, width: 0.3, height: 0.3), label: "Move"),
    19	            Control(kind: .tiltStick(StickConfig(drives: .pointer, deadZone: 0.1, pointerSpeed: 2, sensitivity: 0.8)),
    20	                    frame: NormalizedFrame(x: 0.5, y: 0.3, width: 0.3, height: 0.3), label: "Steer"),
    21	            Control(kind: .touchRegion(TouchRegionConfig(mode: .absolute, speed: 2, tapClicks: true)),
    22	                    frame: NormalizedFrame(x: 0, y: 0.6, width: 0.5, height: 0.2), label: "Point"),
    23	            Control(kind: .clickRegion(ClickRegionConfig(button: .combined, press: .double)),
    24	                    frame: NormalizedFrame(x: 0.5, y: 0.6, width: 0.2, height: 0.2), label: "Click"),
    25	            Control(kind: .scrollRegion(ScrollRegionConfig(axis: .horizontal, speed: 2.5)),
    26	                    frame: NormalizedFrame(x: 0.7, y: 0.6, width: 0.3, height: 0.1), label: "Scroll"),
    27	            Control(kind: .slider(SliderConfig(binding: .brightness)),
    28	                    frame: NormalizedFrame(x: 0.7, y: 0.7, width: 0.3, height: 0.1), label: "Light"),
    29	        ]
    30	        for (i, f) in (FerryAction.fixed + [.openApp(bundleID: "com.apple.Music", name: "Music"), .shortcut(id: "ABC-1", name: "Lights")]).enumerated() {
    31	            controls.append(Control(kind: .button(ButtonConfig(action: .ferry(f))),
    32	                                    frame: NormalizedFrame(x: Double(i % 10) * 0.1, y: 0.85, width: 0.1, height: 0.1), label: f.title))
    33	        }
    34	        return Layout(name: "Everything", background: .tint2, orientation: .any, controls: controls,
    35	                      linkedApps: ["com.apple.iWork.Keynote"], locked: true,
    36	                      exitButton: ExitButtonSettings(size: 56, fadeDelay: 5, restingOpacity: 0.3), showsTimer: true)
    37	    }
    38	
    39	    @Test func roundTripKeepsEverything() throws {
    40	        let original = Self.kitchenSink
    41	        let data = try original.fileData()
    42	        let back = try Layout.decode(data)
    43	        #expect(back == original)
    44	        // And a second trip is byte-identical: sorted keys make files diff cleanly.
    45	        #expect(try back.fileData() == data)
    46	    }
    47	
    48	    @Test func fileReadsPlainly() throws {
    49	        let json = String(decoding: try Layout.presentation.fileData(), as: UTF8.self)
    50	        #expect(json.contains("\"format\" : \"ferry.layout\""))
    51	        #expect(json.contains("\"version\" : 1"))
    52	        #expect(json.contains("\"modifiers\" : [\n"))
    53	        #expect(json.contains("\"option\""))
    54	        #expect(json.contains("\"type\" : \"button\""))
    55	    }
    56	
    57	    @Test func handWrittenFileDecodes() throws {
    58	        let json = """
    59	        {"format": "ferry.layout", "version": 1, "name": "  Keys  ",
    60	         "controls": [
    61	           {"type": "button", "label": "Undo", "frame": {"x": 0.1, "y": 0.1, "width": 0.3, "height": 0.2},
    62	            "config": {"action": {"type": "key", "key": {"code": 6, "modifiers": ["command"]}}, "repeatWhileHeld": false}},
    63	           {"type": "joystick", "label": "Move", "frame": {"x": 0.5, "y": 0.5, "width": 0.4, "height": 0.4},
    64	            "config": {"drives": "keys"}},
    65	           {"type": "button", "label": "Volume", "frame": {"x": 0, "y": 0, "width": 0.1, "height": 0.1},
    66	            "config": {"action": {"type": "ferry", "ferry": {"do": "volumeUp"}}, "repeatWhileHeld": true}}
    67	         ]}
    68	        """
    69	        let l = try Layout.decode(Data(json.utf8))
    70	        #expect(l.name == "Keys")
    71	        #expect(l.orientation == .any)
    72	        #expect(l.background == .paper)
    73	        #expect(l.controls.count == 3)
    74	        #expect(l.controls[0].kind == .button(ButtonConfig(action: .key(KeyPress(KeyCode.z, modifiers: .command)), repeatWhileHeld: false)))
    75	        #expect(l.controls[1].kind == .joystick(StickConfig()))
    76	        #expect(l.controls[2].summary == "Volume up")
    77	        #expect(l.validationIssues().isEmpty)
    78	    }
    79	
    80	    @Test func startersAreValid() throws {
    81	        #expect(Layout.starters.map(\.name) == ["Presentation", "Video", "Game WASD"])
    82	        for l in Layout.starters {
    83	            #expect(l.validationIssues().isEmpty, "\(l.name): \(l.validationIssues())")
    84	            #expect(Layout.isStarter(l.id))
    85	            #expect(try Layout.decode(l.fileData()) == l)
    86	            // No two controls overlap, so every touch has one owner.
    87	            for (i, a) in l.controls.enumerated() {
    88	                for b in l.controls[(i + 1)...] {
    89	                    #expect(!a.frame.intersects(b.frame), "\(l.name): \(a.label) overlaps \(b.label)")
    90	                }
    91	            }
    92	        }
    93	    }
    94	
    95	    @Test func startersSendWhatThePRDSays() {
    96	        let p = Layout.presentation
    97	        #expect(p.showsTimer)
    98	        #expect(p.linkedApps.contains("com.apple.iWork.Keynote"))
    99	        #expect(p.controls.map(\.summary) == ["→", "←", "B", "⌥⌘P"])
   100	
   101	        let v = Layout.video
   102	        let videoKeys = Set(v.controls.flatMap(\.kind.keyCodes))
   103	        #expect(videoKeys == [KeyCode.left, KeyCode.right, KeyCode.j, KeyCode.k, KeyCode.l, KeyCode.space, KeyCode.f, KeyCode.m])
   104	
   105	        let g = Layout.gameWASD
   106	        guard case .joystick(let stick) = g.controls[0].kind else { Issue.record("no joystick"); return }
   107	        #expect(stick.keys == .wasd)
   108	        #expect(stick.directions == .eight)
   109	        guard case .touchRegion(let look) = g.controls[1].kind else { Issue.record("no look region"); return }
   110	        #expect(look.mode == .relative)
   111	        #expect(!look.tapClicks)
   112	        #expect(Set(g.controls.flatMap(\.kind.keyCodes)) == [KeyCode.w, KeyCode.a, KeyCode.s, KeyCode.d, KeyCode.space, KeyCode.e, KeyCode.r, KeyCode.shift])
   113	    }
   114	
   115	    @Test func framesClampIntoTheCanvas() {
   116	        #expect(NormalizedFrame(x: -0.2, y: 0.5, width: 0.3, height: 0.2).clamped() == NormalizedFrame(x: 0, y: 0.5, width: 0.3, height: 0.2))
   117	        // Too wide: shrunk to the canvas and moved to its edge.
   118	        #expect(NormalizedFrame(x: 0.4, y: 0, width: 1.5, height: 0.2).clamped() == NormalizedFrame(x: 0, y: 0, width: 1, height: 0.2))
   119	        // Hanging off the far edge: moved back, never shrunk.
   120	        let moved = NormalizedFrame(x: 0.9, y: 0.95, width: 0.3, height: 0.2).clamped()
   121	        #expect(abs(moved.x - 0.7) < 1e-12 && abs(moved.y - 0.8) < 1e-12 && moved.width == 0.3 && moved.height == 0.2)
   122	        // Too small: grown to the minimum side.
   123	        #expect(NormalizedFrame(x: 0.5, y: 0.5, width: 0, height: -1).clamped().width == NormalizedFrame.minSide)
   124	        // Not a number: a small centred frame.
   125	        let nan = NormalizedFrame(x: .nan, y: .infinity, width: .nan, height: 0.2).clamped()
   126	        #expect(nan.width == 0.2 && abs(nan.x - 0.4) < 1e-12 && abs(nan.y - 0.4) < 1e-12)
   127	    }
   128	
   129	    @Test func decodingClampsWhatAHandEditedFileGetsWrong() throws {
   130	        var l = Layout(name: "Edges", controls: [
   131	            Control(kind: .joystick(StickConfig(deadZone: 3, pointerSpeed: -1)), frame: NormalizedFrame(x: 2, y: -1, width: 0.5, height: 0.5), label: "   "),
   132	        ], exitButton: ExitButtonSettings(size: 400, fadeDelay: -5, restingOpacity: 0))
   133	        l.linkedApps = ["com.apple.Safari", " com.apple.Safari ", ""]
   134	        let back = try Layout.decode(try JSONEncoder().encode(l))
   135	        let c = back.controls[0]
   136	        #expect(c.frame == NormalizedFrame(x: 0.5, y: 0, width: 0.5, height: 0.5))
   137	        #expect(c.label == "Joystick")
   138	        guard case .joystick(let s) = c.kind else { Issue.record("kind changed"); return }
   139	        #expect(s.deadZone == StickConfig.deadZoneRange.upperBound)
   140	        #expect(s.pointerSpeed == StickConfig.speedRange.lowerBound)
   141	        #expect(back.exitButton == ExitButtonSettings(size: 72, fadeDelay: 0, restingOpacity: 0.15))
   142	        #expect(back.linkedApps == ["com.apple.Safari"])
   143	    }
   144	
   145	    @Test func snapsToTheGrid() {
   146	        // A 22-point grid on a 440 × 880 canvas: steps of 0.05 and 0.025.
   147	        let f = NormalizedFrame(x: 0.12, y: 0.31, width: 0.33, height: 0.11).snapped(gridX: 0.05, gridY: 0.025)
   148	        #expect(abs(f.x - 0.1) < 1e-9 && abs(f.y - 0.3) < 1e-9 && abs(f.width - 0.35) < 1e-9 && abs(f.height - 0.1) < 1e-9)
   149	        // Past the far edge: the last grid line that fits.
   150	        let edge = NormalizedFrame(x: 0.93, y: 0.99, width: 0.2, height: 0.1).snapped(gridX: 0.05, gridY: 0.025)
   151	        #expect(abs(edge.x - 0.8) < 1e-9 && abs(edge.maxX - 1) < 1e-9 && abs(edge.y - 0.9) < 1e-9)
   152	        // Never smaller than one step.
   153	        #expect(abs(NormalizedFrame(x: 0, y: 0, width: 0.001, height: 0.001).snapped(gridX: 0.05, gridY: 0.05).width - 0.05) < 1e-9)
   154	    }
   155	
   156	    @Test func refusesNewerAndUnknownVersions() throws {
   157	        func file(version: Int) throws -> Data {
   158	            var obj = try JSONSerialization.jsonObject(with: Layout.video.fileData()) as! [String: Any]
   159	            obj["version"] = version
   160	            return try JSONSerialization.data(withJSONObject: obj)
   161	        }
   162	        #expect(throws: LayoutFileError.newerVersion(2)) { try Layout.decode(try file(version: 2)) }
   163	        #expect(throws: LayoutFileError.unsupportedVersion(0)) { try Layout.decode(try file(version: 0)) }
   164	        #expect(try Layout.decode(try file(version: 1)) == Layout.video)
   165	        #expect(LayoutFileError.newerVersion(2).message == "This layout was made with a newer Ferry. Update Ferry to open it.")
   166	    }
   167	
   168	    @Test func refusesWhatIsNotALayout() {
   169	        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data("not json".utf8)) }
   170	        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data(#"{"name": "x", "version": 1}"#.utf8)) }
   171	        #expect(throws: LayoutFileError.notALayout) { try Layout.decode(Data("[1, 2]".utf8)) }
   172	        #expect(throws: LayoutFileError.damaged) {
   173	            try Layout.decode(Data(#"{"format": "ferry.layout", "version": 1, "controls": [{"type": "warp", "frame": {"x":0,"y":0,"width":1,"height":1}}]}"#.utf8))
   174	        }
   175	        #expect(throws: LayoutFileError.tooLarge) { try Layout.decode(Data(count: Layout.maxFileBytes + 1)) }
   176	    }
   177	
   178	    @Test func duplicateIDsInAFileAreSeparated() throws {
   179	        let c = Control(kind: .button(ButtonConfig(action: .key(KeyPress(KeyCode.a)))), frame: NormalizedFrame(x: 0, y: 0, width: 0.1, height: 0.1), label: "A")
   180	        let l = Layout(name: "Twins", controls: [c, c])
   181	        let back = try Layout.decode(try l.fileData())
   182	        #expect(back.controls[0].id != back.controls[1].id)
   183	    }
   184	
   185	    @Test func duplicateMakesAnUnlockedCopy() {
   186	        var l = Layout.gameWASD
   187	        l.locked = true
   188	        let copy = l.duplicated()
   189	        #expect(copy.id != l.id)
   190	        #expect(copy.name == "Game WASD copy")
   191	        #expect(!copy.locked)
   192	        #expect(Set(copy.controls.map(\.id)).isDisjoint(with: l.controls.map(\.id)))
   193	        #expect(copy.controls.map(\.frame) == l.controls.map(\.frame))
   194	    }
   195	
   196	    @Test func fileNameIsSafe() {
   197	        #expect(Layout(name: "Keynote / talks: 2026").fileName == "Keynote   talks  2026.ferrylayout")
   198	        #expect(Layout.presentation.fileName == "Presentation.ferrylayout")
   199	    }
   200	
   201	    @Test func ferryActionsMapToCommands() {
   202	        #expect(FerryAction.volume(up: true).command(muted: nil) == .stepVolume(up: true))
   203	        #expect(FerryAction.toggleMute.command(muted: true) == .setMuted(false))
   204	        #expect(FerryAction.toggleMute.command(muted: false) == .setMuted(true))
   205	        #expect(FerryAction.lock.command(muted: nil) == .power(.lock))
   206	        #expect(FerryAction.openApp(bundleID: "com.apple.Music", name: "Music").command(muted: nil) == .launchApp(bundleID: "com.apple.Music"))
   207	        #expect(FerryAction.gesture(.missionControl).command(muted: nil) == nil)
   208	        #expect(FerryAction.gesture(.missionControl).inputEvent == .gesture(.missionControl))
   209	        // Destructive power actions are not on offer.
   210	        #expect(!FerryAction.fixed.contains { a in
   211	            if case .power(let p)? = a.command(muted: nil) { return p == .restart || p == .shutDown }
   212	            return false
   213	        })
   214	    }
   215	
   216	    @Test func keyPressReadsTheMacWay() {
   217	        #expect(KeyPress(KeyCode.p, modifiers: [.command, .option]).display == "⌥⌘P")
   218	        #expect(KeyPress(KeyCode.z, modifiers: [.command, .shift, .control]).display == "⌃⇧⌘Z")
   219	        #expect(ModifierKeys(names: ModifierKeys([.shift, .function]).names) == [.shift, .function])
   220	    }
   221	
   222	    @Test func comboAndSequenceLimits() throws {
   223	        let many = Array(repeating: SequenceStep(KeyPress(KeyCode.a), delayMs: 99_999), count: 50)
   224	        let c = Control(kind: .button(ButtonConfig(action: .sequence(many))), frame: NormalizedFrame(x: 0, y: 0, width: 0.2, height: 0.2), label: "Spam")
   225	        let back = try Layout.decode(try Layout(name: "S", controls: [c]).fileData())
   226	        guard case .button(let b) = back.controls[0].kind, case .sequence(let steps) = b.action else { Issue.record("lost the sequence"); return }
   227	        #expect(steps.count == ControlAction.maxSequenceSteps)
   228	        #expect(steps.allSatisfy { $0.delayMs == SequenceStep.maxDelayMs })
   229	        #expect(ControlAction.combo([KeyCode.a, KeyCode.a, KeyCode.b]).clamped() == .combo([KeyCode.a, KeyCode.b]))
   230	    }
   231	
   232	    @Test func validationFindsProblems() {
   233	        let l = Layout(name: "Bad", controls: [
   234	            Control(kind: .button(ButtonConfig(action: .combo([]))), frame: NormalizedFrame(x: 0.9, y: 0, width: 0.5, height: 0.1), label: "Empty"),
   235	            Control(kind: .button(ButtonConfig(action: .key(KeyPress(0x7F)))), frame: NormalizedFrame(x: 0, y: 0, width: 0.1, height: 0.1), label: "Odd"),
   236	        ])
   237	        let issues = l.validationIssues()
   238	        #expect(issues.contains("Empty: sends nothing"))
   239	        #expect(issues.contains("Empty: frame out of range"))
   240	        #expect(issues.contains("Odd: unknown key 127"))
   241	    }
   242	}
FerryKit/Tests/FerryKitTests/WireVideoBulkTests.swift:78:    func oneShotAllowlist() {
FerryKit/Tests/FerryKitTests/WireVideoBulkTests.swift:81:        for c in allowed { #expect(c.allowedForOneShot, "\(c)") }
FerryKit/Tests/FerryKitTests/WireVideoBulkTests.swift:85:        for c in refused { #expect(!c.allowedForOneShot, "\(c)") }

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg --files | rg 'Tests/.+\\.swift"'$'"' | sort | sed -n '1,240p'; rg -n 'FileReceiver|ControlSession|ScreenStreamer|oneShot|lastStateID|channelToken|keepAwake|VideoSink' --glob '*Tests*.swift' . | head -500" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Tests/FerryKitTests/LayoutModelTests.swift
FerryKit/Tests/FerryKitTests/LayoutStickTests.swift
FerryKit/Tests/FerryKitTests/NoiseCipherTests.swift
FerryKit/Tests/FerryKitTests/NoiseFramerTests.swift
FerryKit/Tests/FerryKitTests/NoiseHandshakeTests.swift
FerryKit/Tests/FerryKitTests/NoiseSecurityTests.swift
FerryKit/Tests/FerryKitTests/NoiseVectorTests.swift
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift
FerryKit/Tests/FerryKitTests/SessionClockSyncTests.swift
FerryKit/Tests/FerryKitTests/SessionFaultRunTests.swift
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift
FerryKit/Tests/FerryKitTests/SessionLinkTests.swift
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift
FerryKit/Tests/FerryKitTests/WireBytesTests.swift
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift
FerryKit/Tests/FerryKitTests/WireInputTests.swift
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift
FerryKit/Tests/FerryKitTests/WireVideoBulkTests.swift
./FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:65:                          sessionID: Data(repeating: 2, count: 16), channelToken: Data(repeating: 3, count: 32))
./FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:77:                        channelTokens: ["video": Data(repeating: 4, count: 32), "bulk": Data(repeating: 5, count: 32)],
./FerryKit/Tests/FerryKitTests/WireVideoBulkTests.swift:78:    func oneShotAllowlist() {
./FerryKit/Tests/FerryKitTests/WireVideoBulkTests.swift:83:                                  .startScreen(ScreenRequest(display: 1, maxWidth: 1, maxHeight: 1)), .keepAwake(true),
./FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:27:        .keepAwake(true), .systemStatus,
./FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:61:        case .keepAwake: "keepAwake"
./FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:118:            (.power(.restart), .restart), (.power(.shutDown), .restart), (.keepAwake(false), .sleep),
./FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:137:                                  .power(.lock), .power(.restart), .power(.shutDown), .keepAwake(true),
./FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:154:                                   .keepAwake(true), .takeOver, .startScreen(Self.screen)]
./FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:180:        .screenStarted(channelToken: Data(repeating: 6, count: 32)),
./FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:181:        .channelToken(Data(repeating: 7, count: 32)),
./FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:198:        case .channelToken: "channelToken"

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'final class SecureChannel|func attach|struct Handlers|enum State' FerryKit/Sources/FerryKit -g '*.swift'; nl -ba FerryKit/Sources/FerryKit/Session/SecureChannel.swift | sed -n '1,280p' 2>/dev/null || true; rg -n 'enum BulkMessage|case ready|chunkSize' FerryKit/Sources/FerryKit/Wire/Bulk.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:25:public final class SecureChannel: @unchecked Sendable {
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:30:    public struct Handlers: Sendable {
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:181:    public func attach(frames: @escaping @Sendable (Frame) -> Void, closed: @escaping @Sendable (Error?) -> Void) {
FerryKit/Sources/FerryKit/Noise/NoiseTransport.swift:17:    private enum State {
     1	import Synchronization
     2	import Foundation
     3	
     4	/// Facts about a finished handshake.
     5	public struct ChannelInfo: Sendable, Equatable {
     6	    /// The Noise handshake hash: channel binding and the source of the pairing match code.
     7	    public var handshakeHash: Data
     8	    /// The other device's long-term public key, as proven by the handshake.
     9	    public var remoteStaticKey: Data
    10	}
    11	
    12	public enum ChannelError: Error, Equatable, Sendable {
    13	    case handshakeTimeout
    14	    case handshakeFailed(String)
    15	    case rejectedPeer
    16	    case notReady
    17	    case closed
    18	    case protocolError(String)
    19	}
    20	
    21	/// A Noise IK channel over a byte link: handshake, then encrypted, framed messages.
    22	///
    23	/// The initiator (the phone) knows the responder's (the Mac's) public key in advance. All state lives on one
    24	/// serial queue; callbacks run on that queue, in order.
    25	public final class SecureChannel: @unchecked Sendable {
    26	    /// The initiator knows its role and the responder's key; the responder learns the role from the first
    27	    /// byte (a cleartext role tag that the prologue then binds, so a changed tag breaks the handshake).
    28	    public enum Side: Sendable { case initiator(role: ChannelRole, remoteStatic: Data), responder(allowed: Set<ChannelRole>) }
    29	
    30	    public struct Handlers: Sendable {
    31	        /// Responder only: decide whether a proven peer key may continue in this role (for example, is it paired?).
    32	        public var authorize: @Sendable (ChannelRole, Data) -> Bool
    33	        public var ready: @Sendable (ChannelInfo) -> Void
    34	        /// Frames before `attach(frames:closed:)`, if the owner wants them here instead.
    35	        public var frame: (@Sendable (Frame) -> Void)?
    36	        public var closed: @Sendable (Error?) -> Void
    37	
    38	        public init(authorize: @escaping @Sendable (ChannelRole, Data) -> Bool = { _, _ in true },
    39	                    ready: @escaping @Sendable (ChannelInfo) -> Void = { _ in },
    40	                    frame: (@Sendable (Frame) -> Void)? = nil,
    41	                    closed: @escaping @Sendable (Error?) -> Void = { _ in }) {
    42	            self.authorize = authorize
    43	            self.ready = ready
    44	            self.frame = frame
    45	            self.closed = closed
    46	        }
    47	    }
    48	
    49	    /// Largest plaintext in one Noise message.
    50	    public static let maxNoisePlaintext = 65_519
    51	
    52	    private let roleBox = Mutex<ChannelRole?>(nil)
    53	    /// The channel's role: known up front for the initiator, from the role tag for the responder.
    54	    public var role: ChannelRole? { roleBox.withLock { $0 } }
    55	    private let link: ByteLink
    56	    private let localStatic: NoiseKeyPair
    57	    private let queue: DispatchQueue
    58	    private let side: Side
    59	    private let handshakeTimeout: TimeInterval
    60	
    61	    private var handshake: NoiseHandshake?
    62	    private var transport: NoiseTransport?
    63	    private var streamDecoder = NoiseStreamDecoder()
    64	    private var frameDecoder = FrameDecoder()
    65	    private var handlers = Handlers()
    66	    private var frameSink: (@Sendable (Frame) -> Void)?
    67	    private var buffered: [Frame] = []
    68	    private var bufferedBytes = 0
    69	    /// Most bytes of frames held for an owner that has not attached yet.
    70	    public static let maxBufferedBytes = 1_048_576
    71	    private var finished = false
    72	    private let infoBox = Mutex<ChannelInfo?>(nil)
    73	    /// Facts about the finished handshake, readable from any thread.
    74	    public var info: ChannelInfo? { infoBox.withLock { $0 } }
    75	
    76	    public init(link: ByteLink, side: Side, localStatic: NoiseKeyPair,
    77	                handshakeTimeout: TimeInterval = 5, label: String = "ferry.channel") throws {
    78	        self.link = link
    79	        self.side = side
    80	        self.localStatic = localStatic
    81	        self.handshakeTimeout = handshakeTimeout
    82	        self.queue = DispatchQueue(label: label)
    83	        if case let .initiator(role, remoteStatic) = side {
    84	            roleBox.withLock { $0 = role }
    85	            handshake = try NoiseHandshake(pattern: .IK, role: .initiator, prologue: role.prologue,
    86	                                           localStatic: localStatic, remoteStatic: remoteStatic)
    87	        }
    88	    }
    89	
    90	    /// One-byte cleartext role tags sent before the handshake.
    91	    static let roleTags: [ChannelRole: UInt8] = [.pair: 1, .control: 2, .video: 3, .bulk: 4]
    92	
    93	    public func start(_ handlers: Handlers) {
    94	        queue.async { [self] in
    95	            if finished {
    96	                handlers.closed(ChannelError.closed)
    97	                return
    98	            }
    99	            self.handlers = handlers
   100	            link.start(
   101	                onReceive: { [weak self] data in
   102	                    guard let self else { return }
   103	                    self.queue.async { self.received(data) }
   104	                },
   105	                onClose: { [weak self] error in
   106	                    guard let self else { return }
   107	                    self.queue.async { self.end(error ?? ChannelError.closed) }
   108	                }
   109	            )
   110	            if case let .initiator(role, _) = side {
   111	                do {
   112	                    let msg1 = try handshake!.writeMessage(payload: Data())
   113	                    var out = Data([SecureChannel.roleTags[role]!])
   114	                    out.append(NoiseFramer.frame(msg1))
   115	                    link.send(out)
   116	                } catch {
   117	                    end(ChannelError.handshakeFailed("\(error)"))
   118	                    return
   119	                }
   120	            }
   121	            queue.asyncAfter(deadline: .now() + handshakeTimeout) { [weak self] in
   122	                guard let self, self.transport == nil, !self.finished else { return }
   123	                self.end(ChannelError.handshakeTimeout)
   124	            }
   125	        }
   126	    }
   127	
   128	    /// Sends a frame, splitting it across Noise messages when it is larger than one.
   129	    public func send(_ frame: Frame) {
   130	        queue.async { [self] in
   131	            guard !finished else { return }
   132	            guard transport != nil else { end(ChannelError.notReady); return }
   133	            if let out = sealed(frame) { link.send(out) }
   134	        }
   135	    }
   136	
   137	    public func close() {
   138	        queue.async { [self] in end(nil) }
   139	    }
   140	
   141	    /// Encodes and seals a frame across as many Noise messages as it needs. Runs on `queue`. A frame over its
   142	    /// type's size limit is refused here, before it can make the other side drop the channel.
   143	    private func sealed(_ frame: Frame) -> Data? {
   144	        guard frame.payload.count <= frame.type.maxPayload else { return nil }
   145	        let bytes = frame.encoded()
   146	        var offset = 0
   147	        do {
   148	            var out = Data()
   149	            while offset < bytes.count {
   150	                let stop = min(offset + SecureChannel.maxNoisePlaintext, bytes.count)
   151	                out.append(NoiseFramer.frame(try transport!.seal(bytes.subdata(in: offset..<stop))))
   152	                offset = stop
   153	            }
   154	            return out
   155	        } catch {
   156	            end(ChannelError.protocolError("seal: \(error)"))
   157	            return nil
   158	        }
   159	    }
   160	
   161	    /// Sends a frame, then closes once it is on its way.
   162	    /// Sends a frame, then closes once its bytes have left (or after 2 s at most), so a final result such as a
   163	    /// pairing decision is never cut off by the close.
   164	    public func send(_ frame: Frame, thenClose: Bool) {
   165	        guard thenClose else { send(frame); return }
   166	        queue.async { [self] in
   167	            guard !finished, transport != nil else { end(nil); return }
   168	            guard let out = sealed(frame) else { return }
   169	            let once = Mutex(false)
   170	            let finish: @Sendable () -> Void = { [weak self] in
   171	                guard once.withLock({ done in defer { done = true }; return !done }), let self else { return }
   172	                self.queue.async { self.end(nil) }
   173	            }
   174	            link.send(out, completion: finish)
   175	            queue.asyncAfter(deadline: .now() + 2, execute: finish)
   176	        }
   177	    }
   178	
   179	    /// Routes frames (and the close) to a new owner. Frames that arrived before this call are delivered first,
   180	    /// so a hello sent right after the handshake is never lost.
   181	    public func attach(frames: @escaping @Sendable (Frame) -> Void, closed: @escaping @Sendable (Error?) -> Void) {
   182	        queue.async { [self] in
   183	            handlers.closed = closed
   184	            frameSink = frames
   185	            let early = buffered
   186	            buffered = []
   187	            bufferedBytes = 0
   188	            early.forEach(frames)
   189	            if finished { closed(ChannelError.closed) }
   190	        }
   191	    }
   192	
   193	    private func received(_ data: Data) {
   194	        guard !finished else { return }
   195	        var data = data
   196	        if handshake == nil, transport == nil, case let .responder(allowed) = side {
   197	            // The first byte names the role; build the handshake with that role's prologue.
   198	            guard let tag = data.first,
   199	                  let role = SecureChannel.roleTags.first(where: { $0.value == tag })?.key,
   200	                  allowed.contains(role) else {
   201	                end(ChannelError.rejectedPeer)
   202	                return
   203	            }
   204	            data = data.dropFirst()
   205	            roleBox.withLock { $0 = role }
   206	            do {
   207	                handshake = try NoiseHandshake(pattern: .IK, role: .responder, prologue: role.prologue,
   208	                                               localStatic: localStatic, remoteStatic: nil)
   209	            } catch {
   210	                end(ChannelError.handshakeFailed("\(error)"))
   211	                return
   212	            }
   213	            if data.isEmpty { return }
   214	        }
   215	        let messages: [Data]
   216	        do {
   217	            messages = try streamDecoder.append(Data(data))
   218	        } catch {
   219	            end(ChannelError.protocolError("stream: \(error)"))
   220	            return
   221	        }
   222	        for message in messages {
   223	            guard !finished else { return }
   224	            if transport == nil {
   225	                handshakeMessage(message)
   226	            } else {
   227	                transportMessage(message)
   228	            }
   229	        }
   230	    }
   231	
   232	    private func handshakeMessage(_ message: Data) {
   233	        guard let hs = handshake else { return }
   234	        do {
   235	            _ = try hs.readMessage(message)
   236	            if case .responder = side {
   237	                guard let peer = hs.remoteStaticKey, let role, handlers.authorize(role, peer) else {
   238	                    handshake = hs
   239	                    end(ChannelError.rejectedPeer)
   240	                    return
   241	                }
   242	                let msg2 = try hs.writeMessage(payload: Data())
   243	                link.send(NoiseFramer.frame(msg2))
   244	            }
   245	            guard hs.isComplete, let peer = hs.remoteStaticKey else {
   246	                handshake = hs
   247	                end(ChannelError.handshakeFailed("incomplete"))
   248	                return
   249	            }
   250	            let hash = hs.handshakeHash
   251	            transport = try hs.finish()
   252	            handshake = nil
   253	            let info = ChannelInfo(handshakeHash: hash, remoteStaticKey: peer)
   254	            infoBox.withLock { $0 = info }
   255	            handlers.ready(info)
   256	        } catch {
   257	            end(ChannelError.handshakeFailed("\(error)"))
   258	        }
   259	    }
   260	
   261	    private func transportMessage(_ message: Data) {
   262	        do {
   263	            let plain = try transport!.open(message)
   264	            for frame in try frameDecoder.append(plain) {
   265	                // The attached sink gets every frame; until it exists, frames wait in a buffer capped by bytes.
   266	                // A start handler, when given, also sees each frame as it arrives (the apps pass none).
   267	                if let frameSink {
   268	                    frameSink(frame)
   269	                } else if bufferedBytes + frame.payload.count <= SecureChannel.maxBufferedBytes {
   270	                    buffered.append(frame)
   271	                    bufferedBytes += frame.payload.count
   272	                } else {
   273	                    end(ChannelError.protocolError("too much before attach"))
   274	                    return
   275	                }
   276	                handlers.frame?(frame)
   277	                if finished { return }
   278	            }
   279	        } catch {
   280	            end(ChannelError.protocolError("\(error)"))
4:public enum BulkMessage: Sendable, Equatable {
19:    case ready
22:    public static let chunkSize = 256 * 1024
51:            guard rest.count <= BulkMessage.chunkSize else { throw WireError.invalidValue("chunk too large") }

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Session/SecureChannel.swift | sed -n '280,340p'; nl -ba FerryKit/Sources/FerryKit/Wire/Bulk.swift | sed -n '1,140p'; nl -ba Ferry/Connection/MacConnection.swift | sed -n '250,325p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   280	            end(ChannelError.protocolError("\(error)"))
   281	        }
   282	    }
   283	
   284	    private func end(_ error: Error?) {
   285	        guard !finished else { return }
   286	        finished = true
   287	        transport = nil
   288	        handshake = nil
   289	        link.close()
   290	        handlers.closed(error)
   291	        handlers = Handlers()
   292	    }
   293	}
   294	
   295	extension SecureChannel {
   296	    /// Encodes a JSON frame and sends it.
   297	    public func send<T: Encodable>(_ type: FrameType, json value: T) {
   298	        do {
   299	            send(Frame(type, try WireJSON.encode(value)))
   300	        } catch {
   301	            close()
   302	        }
   303	    }
   304	}
     1	import Foundation
     2	
     3	/// Messages on the bulk channel: files from the phone to the Mac's Downloads (PRD FILE-1).
     4	public enum BulkMessage: Sendable, Equatable {
     5	    /// Phone to Mac: a file is coming.
     6	    case offer(id: UInt32, size: UInt64, name: String)
     7	    /// Phone to Mac: the next bytes of a file, in order.
     8	    case chunk(id: UInt32, offset: UInt64, data: Data)
     9	    /// Phone to Mac: the whole file has been sent; its SHA-256.
    10	    case done(id: UInt32, sha256: Data)
    11	    case cancel(id: UInt32)
    12	    /// Mac to phone: saved under this name in Downloads.
    13	    case saved(id: UInt32, name: String)
    14	    /// Mac to phone: not saved, and why.
    15	    case failed(id: UInt32, message: String)
    16	    /// Mac to phone: bytes written so far, so the phone keeps only a few megabytes in flight.
    17	    case progress(id: UInt32, received: UInt64)
    18	    /// Mac to phone: the channel is attached and checked; offers may start (id is 0).
    19	    case ready
    20	
    21	    /// Largest chunk the phone sends.
    22	    public static let chunkSize = 256 * 1024
    23	
    24	    private enum Kind: UInt8 { case offer = 1, chunk, done, cancel, saved = 10, failed, progress, ready }
    25	
    26	    public func encoded() -> Data {
    27	        var w = ByteWriter()
    28	        switch self {
    29	        case let .offer(id, size, name): w.u8(Kind.offer.rawValue); w.u32(id); w.u64(size); w.string(name)
    30	        case let .chunk(id, offset, data): w.u8(Kind.chunk.rawValue); w.u32(id); w.u64(offset); w.bytes(data)
    31	        case let .done(id, sha): w.u8(Kind.done.rawValue); w.u32(id); w.bytes(sha.prefix(32))
    32	        case let .cancel(id): w.u8(Kind.cancel.rawValue); w.u32(id)
    33	        case let .saved(id, name): w.u8(Kind.saved.rawValue); w.u32(id); w.string(name)
    34	        case let .failed(id, message): w.u8(Kind.failed.rawValue); w.u32(id); w.string(message)
    35	        case let .progress(id, received): w.u8(Kind.progress.rawValue); w.u32(id); w.u64(received)
    36	        case .ready: w.u8(Kind.ready.rawValue); w.u32(0)
    37	        }
    38	        return w.data
    39	    }
    40	
    41	    public init(decoding data: Data) throws {
    42	        var r = ByteReader(data)
    43	        let raw = try r.u8()
    44	        guard let kind = Kind(rawValue: raw) else { throw WireError.unknownSubtype(raw) }
    45	        let id = try r.u32()
    46	        switch kind {
    47	        case .offer: self = .offer(id: id, size: try r.u64(), name: try r.string())
    48	        case .chunk:
    49	            let offset = try r.u64()
    50	            let rest = r.rest()
    51	            guard rest.count <= BulkMessage.chunkSize else { throw WireError.invalidValue("chunk too large") }
    52	            self = .chunk(id: id, offset: offset, data: rest)
    53	        case .done:
    54	            let sha = try r.bytes(32)
    55	            self = .done(id: id, sha256: sha)
    56	        case .cancel: self = .cancel(id: id)
    57	        case .saved: self = .saved(id: id, name: try r.string())
    58	        case .failed: self = .failed(id: id, message: try r.string())
    59	        case .progress: self = .progress(id: id, received: try r.u64())
    60	        case .ready: self = .ready
    61	        }
    62	    }
    63	
    64	    /// A file name safe to create in Downloads: no paths, no leading dots, no control characters, at most 200 bytes.
    65	    public static func safeName(_ raw: String) -> String {
    66	        var name = (raw as NSString).lastPathComponent
    67	        name = String(name.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) && $0 != "/" && $0 != ":" })
    68	        while name.hasPrefix(".") { name.removeFirst() }
    69	        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    70	        if name.isEmpty { name = "From Ferry" }
    71	        while name.utf8.count > 200 { name.removeLast() }
    72	        return name
    73	    }
    74	}
   250	                if ms > -50, ms < 2000 { latencySamples.append(ms) }
   251	            }
   252	            if latencySamples.count > 600 { latencySamples.removeFirst(latencySamples.count - 600) }
   253	            let s = latencySamples.sorted()
   254	            if !s.isEmpty { inputLatencyMs = (s[s.count / 2], s[min(s.count - 1, Int(Double(s.count) * 0.95))]) }
   255	        }
   256	    }
   257	
   258	    private func startTimers() {
   259	        timers.forEach { $0.invalidate() }
   260	        let hb = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
   261	            MainActor.assumeIsolated { self?.heartbeat() }
   262	        }
   263	        let pinger = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
   264	            MainActor.assumeIsolated { self?.ping() }
   265	        }
   266	        RunLoop.main.add(hb, forMode: .common)
   267	        RunLoop.main.add(pinger, forMode: .common)
   268	        timers = [hb, pinger]
   269	        ping()
   270	    }
   271	
   272	    private func heartbeat() {
   273	        guard state == .connected else { return }
   274	        send(.heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons)))
   275	    }
   276	
   277	    private func ping() {
   278	        pingID &+= 1
   279	        channel?.send(Frame(.ping, Ping(id: pingID, phoneSent: monotonicNanos()).encoded()))
   280	    }
   281	
   282	    // MARK: Input (hot path)
   283	
   284	    private func nextSeq() -> UInt32 {
   285	        seq &+= 1
   286	        return seq
   287	    }
   288	
   289	    /// Sends one input event; `touchTime` is the phone monotonic time of the touch that caused it.
   290	    func send(_ event: InputEvent, touchTime: UInt64 = monotonicNanos()) {
   291	        switch event {
   292	        case let .key(code, down, _):
   293	            if down { heldKeys.insert(code) } else { heldKeys.remove(code) }
   294	        case let .button(b, down, _):
   295	            if down { heldButtons.insert(b) } else { heldButtons.remove(b) }
   296	        default: break
   297	        }
   298	        guard state == .connected, let channel else { return }
   299	        channel.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: touchTime, event: event).encoded()))
   300	    }
   301	
   302	    /// Presses and releases a key with modifiers.
   303	    func tap(_ code: UInt16, modifiers: ModifierKeys = []) {
   304	        send(.key(code: code, down: true, modifiers: modifiers))
   305	        send(.key(code: code, down: false, modifiers: modifiers))
   306	    }
   307	
   308	    /// Lets go of everything at once: the app is leaving the foreground (PRD CONN-4).
   309	    func releaseAll() {
   310	        for k in heldKeys { send(.key(code: k, down: false, modifiers: [])) }
   311	        for b in heldButtons { send(.button(b, down: false, modifiers: [])) }
   312	        heldKeys = []
   313	        heldButtons = []
   314	        send(.heartbeat(heldKeys: [], heldButtons: []))
   315	    }
   316	
   317	    // MARK: Commands
   318	
   319	    func run(_ command: Command, timeout: TimeInterval = 15) async throws -> ReplyValue {
   320	        guard state == .connected || (state == .locked && command.allowedWhileLocked), let channel else {
   321	            throw CommandFailure(.failed, state == .locked ? "The Mac is locked." : "Not connected to the Mac.")
   322	        }
   323	        commandID &+= 1
   324	        let id = commandID
   325	        let gen = generation

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "plutil -p Ferry/Info.plist | sed -n '1,160p'; rg -n 'UIFileSharingEnabled|LSSupportsOpeningDocumentsInPlace|CFBundleDocumentTypes|UTExportedTypeDeclarations' Ferry/Info.plist Ferry.xcodeproj/project.pbxproj Ferry -g '*.plist'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
{
  "CFBundleDevelopmentRegion" => "en"
  "CFBundleDisplayName" => "Ferry"
  "CFBundleDocumentTypes" => [
    0 => {
      "CFBundleTypeName" => "Ferry layout"
      "CFBundleTypeRole" => "Editor"
      "LSHandlerRank" => "Owner"
      "LSItemContentTypes" => [
        0 => "com.hatim.ferry.layout"
      ]
    }
  ]
  "CFBundleExecutable" => "$(EXECUTABLE_NAME)"
  "CFBundleIdentifier" => "$(PRODUCT_BUNDLE_IDENTIFIER)"
  "CFBundleInfoDictionaryVersion" => "6.0"
  "CFBundleLocalizations" => [
    0 => "en"
    1 => "ar"
  ]
  "CFBundleName" => "$(PRODUCT_NAME)"
  "CFBundlePackageType" => "$(PRODUCT_BUNDLE_PACKAGE_TYPE)"
  "CFBundleShortVersionString" => "$(MARKETING_VERSION)"
  "CFBundleURLTypes" => [
    0 => {
      "CFBundleURLName" => "com.hatim.ferry"
      "CFBundleURLSchemes" => [
        0 => "ferry"
      ]
    }
  ]
  "CFBundleVersion" => "$(CURRENT_PROJECT_VERSION)"
  "ITSAppUsesNonExemptEncryption" => false
  "LSRequiresIPhoneOS" => true
  "LSSupportsOpeningDocumentsInPlace" => false
  "NSBonjourServices" => [
    0 => "_ferry._tcp"
  ]
  "NSCameraUsageDescription" => "Ferry scans the pairing code shown on your Mac."
  "NSLocalNetworkUsageDescription" => "Ferry finds and talks to your Mac on this network."
  "NSPhotoLibraryAddUsageDescription" => "Ferry saves screenshots of your Mac to Photos."
  "UIAppFonts" => [
    0 => "thmanyahserifdisplay-Light.otf"
    1 => "thmanyahsans-Regular.otf"
    2 => "thmanyahsans-Medium.otf"
  ]
  "UIApplicationSceneManifest" => {
    "UIApplicationSupportsMultipleScenes" => false
  }
  "UILaunchScreen" => {
    "UIColorName" => "LaunchPaper"
  }
  "UIRequiredDeviceCapabilities" => [
    0 => "arm64"
  ]
  "UIStatusBarStyle" => "UIStatusBarStyleDefault"
  "UISupportedInterfaceOrientations" => [
    0 => "UIInterfaceOrientationPortrait"
    1 => "UIInterfaceOrientationLandscapeLeft"
    2 => "UIInterfaceOrientationLandscapeRight"
  ]
  "UISupportedInterfaceOrientations~ipad" => [
    0 => "UIInterfaceOrientationPortrait"
    1 => "UIInterfaceOrientationPortraitUpsideDown"
    2 => "UIInterfaceOrientationLandscapeLeft"
    3 => "UIInterfaceOrientationLandscapeRight"
  ]
  "UTExportedTypeDeclarations" => [
    0 => {
      "UTTypeConformsTo" => [
        0 => "public.json"
        1 => "public.data"
      ]
      "UTTypeDescription" => "Ferry layout"
      "UTTypeIdentifier" => "com.hatim.ferry.layout"
      "UTTypeTagSpecification" => {
        "public.filename-extension" => [
          0 => "ferrylayout"
        ]
      }
    }
  ]
}
Ferry/Info.plist:17:	<key>CFBundleDocumentTypes</key>
Ferry/Info.plist:24:	<key>UTExportedTypeDeclarations</key>
Ferry/Info.plist:31:	<key>LSSupportsOpeningDocumentsInPlace</key><false/>
Ferry/Info.plist:17:	<key>CFBundleDocumentTypes</key>
Ferry/Info.plist:24:	<key>UTExportedTypeDeclarations</key>
Ferry/Info.plist:31:	<key>LSSupportsOpeningDocumentsInPlace</key><false/>

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'enum FrameType|maxPayload|case bulk' FerryKit/Sources/FerryKit/Wire FerryKit/Sources/FerryKit -g '*.swift' | head -100; nl -ba FerryKit/Sources/FerryKit/Wire/Frame.swift | sed -n '1,130p' 2>/dev/null || true; rg -n 'func string|mutating func string' FerryKit/Sources/FerryKit/Wire" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:144:        guard frame.payload.count <= frame.type.maxPayload else { return nil }
FerryKit/Sources/FerryKit/Wire/Frame.swift:4:public enum FrameType: UInt8, Sendable, CaseIterable {
FerryKit/Sources/FerryKit/Wire/Frame.swift:25:    case bulk = 0x60
FerryKit/Sources/FerryKit/Wire/Frame.swift:30:    public var maxPayload: Int {
FerryKit/Sources/FerryKit/Wire/Frame.swift:84:            guard length <= type.maxPayload else { throw WireError.frameTooLarge(type: rawType, length: length) }
FerryKit/Sources/FerryKit/Wire/Frame.swift:4:public enum FrameType: UInt8, Sendable, CaseIterable {
FerryKit/Sources/FerryKit/Wire/Frame.swift:25:    case bulk = 0x60
FerryKit/Sources/FerryKit/Wire/Frame.swift:30:    public var maxPayload: Int {
FerryKit/Sources/FerryKit/Wire/Frame.swift:84:            guard length <= type.maxPayload else { throw WireError.frameTooLarge(type: rawType, length: length) }
     1	import Foundation
     2	
     3	/// The kinds of frame carried inside an encrypted channel.
     4	public enum FrameType: UInt8, Sendable, CaseIterable {
     5	    /// First transport message from the phone: versions, names, tokens (JSON).
     6	    case hello = 0x01
     7	    /// The host's answer to hello: session, permissions, capabilities (JSON).
     8	    case welcome = 0x02
     9	    /// Hot input from the phone: pointer, buttons, scroll, keys, text, heartbeat (binary).
    10	    case input = 0x10
    11	    /// A request from the phone (JSON).
    12	    case command = 0x20
    13	    /// The host's reply to a command (JSON).
    14	    case reply = 0x21
    15	    /// Something changed on the host (JSON).
    16	    case event = 0x30
    17	    /// Clock sync and round-trip measurement (binary).
    18	    case ping = 0x40
    19	    case pong = 0x41
    20	    /// Screen stream configuration (JSON), frames (binary) and acknowledgements (binary).
    21	    case videoConfig = 0x50
    22	    case videoFrame = 0x51
    23	    case videoAck = 0x52
    24	    /// Bulk transfers: file offers, chunks, completion (binary header + data).
    25	    case bulk = 0x60
    26	    /// Orderly close with a reason (JSON).
    27	    case goodbye = 0x7F
    28	
    29	    /// The largest payload this frame type may carry; checked before any allocation.
    30	    public var maxPayload: Int {
    31	        switch self {
    32	        case .hello, .welcome, .goodbye: 16 * 1024
    33	        case .input: 8 * 1024
    34	        case .command, .reply: 256 * 1024
    35	        case .event: 512 * 1024
    36	        case .ping, .pong, .videoAck: 64
    37	        case .videoConfig: 4 * 1024
    38	        case .videoFrame: 8 * 1024 * 1024
    39	        case .bulk: 1024 * 1024
    40	        }
    41	    }
    42	}
    43	
    44	/// One decoded frame.
    45	public struct Frame: Sendable, Equatable {
    46	    public var type: FrameType
    47	    public var payload: Data
    48	
    49	    public init(_ type: FrameType, _ payload: Data) {
    50	        self.type = type
    51	        self.payload = payload
    52	    }
    53	
    54	    /// Header layout: u32 little-endian payload length, then u8 type.
    55	    public static let headerSize = 5
    56	
    57	    public func encoded() -> Data {
    58	        var w = ByteWriter(capacity: Frame.headerSize + payload.count)
    59	        w.u32(UInt32(payload.count))
    60	        w.u8(type.rawValue)
    61	        w.bytes(payload)
    62	        return w.data
    63	    }
    64	}
    65	
    66	/// Reassembles frames from the decrypted byte stream, rejecting oversized or unknown frames.
    67	public struct FrameDecoder: Sendable {
    68	    private var buffer = Data()
    69	    /// Most frames one call may return; more in one chunk is treated as an attack.
    70	    public static let maxFramesPerAppend = 4096
    71	
    72	    public init() {}
    73	
    74	    /// Parses with a moving offset and compacts the buffer once per call, so many small frames cost linear time.
    75	    public mutating func append(_ bytes: Data) throws -> [Frame] {
    76	        buffer.append(bytes)
    77	        var frames: [Frame] = []
    78	        var offset = buffer.startIndex
    79	        while buffer.endIndex - offset >= Frame.headerSize {
    80	            var r = ByteReader(buffer[offset..<(offset + Frame.headerSize)])
    81	            let length = Int(try r.u32())
    82	            let rawType = try r.u8()
    83	            guard let type = FrameType(rawValue: rawType) else { throw WireError.unknownFrameType(rawType) }
    84	            guard length <= type.maxPayload else { throw WireError.frameTooLarge(type: rawType, length: length) }
    85	            let start = offset + Frame.headerSize
    86	            guard buffer.endIndex - start >= length else { break }
    87	            frames.append(Frame(type, Data(buffer[start..<(start + length)])))
    88	            offset = start + length
    89	            if frames.count > FrameDecoder.maxFramesPerAppend { throw WireError.invalidValue("too many frames") }
    90	        }
    91	        buffer = offset == buffer.endIndex ? Data() : Data(buffer[offset...])
    92	        return frames
    93	    }
    94	}
FerryKit/Sources/FerryKit/Wire/Bytes.swift:27:    public mutating func string(_ s: String) {
FerryKit/Sources/FerryKit/Wire/Bytes.swift:85:    public mutating func string() throws -> String {

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Wire/Bytes.swift | sed -n '1,115p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	
     3	/// Errors raised while decoding untrusted bytes from the other device.
     4	public enum WireError: Error, Equatable, Sendable {
     5	    case truncated
     6	    case frameTooLarge(type: UInt8, length: Int)
     7	    case unknownFrameType(UInt8)
     8	    case unknownSubtype(UInt8)
     9	    case invalidUTF8
    10	    case invalidValue(String)
    11	}
    12	
    13	/// Appends little-endian values to a byte buffer.
    14	public struct ByteWriter: Sendable {
    15	    public private(set) var data = Data()
    16	
    17	    public init(capacity: Int = 32) { data.reserveCapacity(capacity) }
    18	
    19	    public mutating func u8(_ v: UInt8) { data.append(v) }
    20	    public mutating func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    21	    public mutating func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    22	    public mutating func u64(_ v: UInt64) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    23	    public mutating func f32(_ v: Float) { u32(v.bitPattern) }
    24	    public mutating func bytes(_ d: Data) { data.append(d) }
    25	
    26	    /// A u16 length followed by UTF-8 bytes.
    27	    public mutating func string(_ s: String) {
    28	        let utf8 = Data(s.utf8)
    29	        u16(UInt16(clamping: utf8.count))
    30	        data.append(utf8.prefix(Int(UInt16.max)))
    31	    }
    32	}
    33	
    34	/// Reads little-endian values from untrusted bytes; every read is bounds-checked.
    35	public struct ByteReader: Sendable {
    36	    private let data: Data
    37	    private var offset: Int
    38	
    39	    public init(_ data: Data) {
    40	        self.data = data
    41	        self.offset = data.startIndex
    42	    }
    43	
    44	    public var remaining: Int { data.endIndex - offset }
    45	    public var isAtEnd: Bool { remaining == 0 }
    46	
    47	    private mutating func take(_ n: Int) throws -> Data {
    48	        guard n >= 0, remaining >= n else { throw WireError.truncated }
    49	        let slice = data[offset..<(offset + n)]
    50	        offset += n
    51	        return slice
    52	    }
    53	
    54	    public mutating func u8() throws -> UInt8 { try take(1).first! }
    55	
    56	    public mutating func u16() throws -> UInt16 {
    57	        let b = try take(2)
    58	        return b.withUnsafeBytes { UInt16(littleEndian: $0.loadUnaligned(as: UInt16.self)) }
    59	    }
    60	
    61	    public mutating func u32() throws -> UInt32 {
    62	        let b = try take(4)
    63	        return b.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self)) }
    64	    }
    65	
    66	    public mutating func u64() throws -> UInt64 {
    67	        let b = try take(8)
    68	        return b.withUnsafeBytes { UInt64(littleEndian: $0.loadUnaligned(as: UInt64.self)) }
    69	    }
    70	
    71	    public mutating func f32() throws -> Float {
    72	        let v = Float(bitPattern: try u32())
    73	        guard v.isFinite else { throw WireError.invalidValue("non-finite float") }
    74	        return v
    75	    }
    76	
    77	    public mutating func bytes(_ n: Int) throws -> Data { Data(try take(n)) }
    78	
    79	    public mutating func rest() -> Data {
    80	        let d = Data(data[offset..<data.endIndex])
    81	        offset = data.endIndex
    82	        return d
    83	    }
    84	
    85	    public mutating func string() throws -> String {
    86	        let n = Int(try u16())
    87	        guard let s = String(data: try take(n), encoding: .utf8) else { throw WireError.invalidUTF8 }
    88	        return s
    89	    }
    90	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '121,137p' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
### 6.2 Connection and sessions

| ID | Requirement | Tier |
|---|---|---|
| CONN-1 | Bonjour discovery and direct connection on the local network, including Personal Hotspot. | L |
| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
| CONN-3 | Reconnect within 2 s without a tap after the cases in section 4. | L |
| CONN-4 | Heartbeat every 100 ms carrying the phone's full held-input state. Ferry Host releases everything a session holds 1 s after the last heartbeat, re-presses keys still held when a stalled link recovers, and releases at once when the app leaves the foreground. | L |
| CONN-5 | One phone in control at a time. A second paired phone asks to take over; the Mac shows the handoff in the pill. Each session releases only its own held input. | L |
| CONN-6 | Link quality from measured round trip and loss, shown as the shape of the connection dot (solid, ring, rust diamond) with a word next to it when not good. Diagnostics shows the numbers. | L |
| CONN-7 | **Locked Mac.** When the screen locks, Ferry Host releases input, closes the video and bulk channels, invalidates their tokens, and keeps the control session in a Locked state that allows exactly these, each only if the phone holds the grant: play or pause, next, previous, volume and mute (Media; output and brightness are refused while locked); display off (Lock and display off); sleep (Sleep and keep awake). The phone shows "Mac is locked". On unlock, Ferry Host closes that session and the phone reconnects with a fresh handshake (within 2 s). Logging out or switching user closes every session; each Mac user runs their own Ferry Host. | L |
| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
| CONN-10 | **Phone-side permissions.** Ferry declares its Bonjour service, Local Network and camera reasons. When Local Network is off it says so and offers Add by address; when the camera is off, Scan says how to turn it on. | L |
| CONN-11 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
| CONN-12 | USB cable transport. | Later (experiment) |


hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/Modes/Layouts/LayoutTheme.swift | sed -n '240,310p'; nl -ba Ferry/Modes/Layouts/LayoutInspector.swift | sed -n '260,315p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   240	                        .frame(width: 24, height: 24)
   241	                        .offset(x: vertical ? 0 : (value - 0.5) * length, y: vertical ? (0.5 - value) * length : 0)
   242	                }
   243	                Image(systemName: ends.0).font(.system(size: 11)).foregroundStyle(theme.regionText)
   244	                    .position(vertical ? CGPoint(x: size.width / 2, y: size.height - 11) : CGPoint(x: 11, y: size.height / 2))
   245	                Image(systemName: ends.1).font(.system(size: 11)).foregroundStyle(theme.regionText)
   246	                    .position(vertical ? CGPoint(x: size.width / 2, y: 11) : CGPoint(x: size.width - 11, y: size.height / 2))
   247	            }
   248	        }
   249	    }
   250	}
   251	
   252	/// Key glyphs (⌘ ⌥ ⌃ ⇧, arrows) draw in the system font, as on the pad's modifier keys; Thmanyah draws them
   253	/// thin and uneven. Words stay in Thmanyah.
   254	func keyFont(_ text: String, size: CGFloat) -> Font {
   255	    let glyphs: Set<Character> = ["⌘", "⌥", "⌃", "⇧", "⌦", "←", "→", "↑", "↓", "⇪"]
   256	    return text.contains(where: { glyphs.contains($0) }) ? .system(size: size, weight: .medium) : Tok.sans(size, medium: true, fixed: true)
   257	}
   258	
   259	/// A small picture of a layout for the list.
   260	struct LayoutThumbnail: View {
   261	    let layout: FerryLayout
   262	
   263	    var body: some View {
   264	        let theme = LayoutTheme(background: layout.background)
   265	        let landscape = layout.orientation == .landscape
   266	        let box = landscape ? CGSize(width: 60, height: 32) : CGSize(width: 30, height: 54)
   267	        Canvas { ctx, size in
   268	            for c in layout.controls {
   269	                let r = CGRect(x: c.frame.x * size.width, y: c.frame.y * size.height, width: c.frame.width * size.width, height: c.frame.height * size.height)
   270	                let side = min(r.width, r.height)
   271	                let round: Bool = switch c.kind {
   272	                case .joystick, .tiltStick: true
   273	                case .button: ControlFace.isRound(CGSize(width: c.frame.width * (landscape ? 734 : 390), height: c.frame.height * (landscape ? 372 : 760)))
   274	                default: false
   275	                }
   276	                let path = round ? Path(ellipseIn: CGRect(x: r.midX - side / 2, y: r.midY - side / 2, width: side, height: side))
   277	                                 : Path(roundedRect: r, cornerRadius: 1)
   278	                ctx.fill(path, with: .color(theme.capFill))
   279	                ctx.stroke(path, with: .color(theme.capEdge), lineWidth: 0.8)
   280	            }
   281	        }
   282	        .frame(width: box.width, height: box.height)
   283	        .background(theme.ground)
   284	        .clipShape(RoundedRectangle(cornerRadius: Tok.corner))
   285	        .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(Tok.ink.opacity(0.2), lineWidth: 1))
   286	        .frame(width: 64, height: 58)
   287	        .accessibilityHidden(true)
   288	    }
   289	}
   290	
   291	/// FerryKit's layout model. SwiftUI has its own `Layout` protocol, so the app names the model this way
   292	/// instead of shadowing SwiftUI's.
   293	typealias FerryLayout = FerryKit.Layout
   260	    @State private var pickingApps = false
   261	    @Environment(\.palette) private var palette
   262	
   263	    var body: some View {
   264	        let l = model.layout
   265	        VStack(alignment: .leading, spacing: 0) {
   266	            Eyebrow(text: "Layout")
   267	            TextField("Name", text: model.setting(\.name, key: "name"))
   268	                .font(Tok.serif(24)).foregroundStyle(palette.head).padding(.top, 2)
   269	                .submitLabel(.done)
   270	                .disabled(l.locked)
   271	            Group {
   272	                InspectorField("Background") {
   273	                    HStack(spacing: 8) {
   274	                        ForEach(LayoutBackground.allCases, id: \.self) { b in
   275	                            Button { model.edit { $0.background = b } } label: {
   276	                                RoundedRectangle(cornerRadius: Tok.corner).fill(LayoutTheme(background: b).ground)
   277	                                    .frame(width: 28, height: 28)
   278	                                    .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(l.background == b ? palette.head : palette.line, lineWidth: l.background == b ? 2 : 1))
   279	                                    .padding(2)
   280	                            }
   281	                            .buttonStyle(.plain)
   282	                            .accessibilityLabel(b.name)
   283	                            .accessibilityAddTraits(l.background == b ? .isSelected : [])
   284	                        }
   285	                    }
   286	                }
   287	                InspectorField("Orientation") {
   288	                    Segments(options: LayoutOrientation.allCases.map { ($0, $0.name) },
   289	                             selection: Binding(get: { model.layout.orientation }, set: { o in
   290	                                 model.edit { $0.orientation = o }
   291	                                 LayoutStage.orient(o)
   292	                             }))
   293	                }
   294	                InspectorField("Opens with", note: l.linkedApps.isEmpty ? "Link Mac apps and this layout opens by itself when one comes to the front." : nil) {
   295	                    Button { pickingApps = true } label: {
   296	                        HStack(spacing: 6) {
   297	                            Text(l.linkedApps.isEmpty ? "No apps" : l.linkedApps.map { LayoutLibrary.shared.appName($0) }.joined(separator: ", "))
   298	                                .font(Tok.sans(14, medium: true)).foregroundStyle(palette.head).lineLimit(1)
   299	                            Icon(name: "chevron.right", size: 12).foregroundStyle(palette.quiet)
   300	                        }
   301	                    }
   302	                    .buttonStyle(.plain)
   303	                }
   304	                InspectorField("Timer", note: "A running clock for talks while the layout plays.") {
   305	                    Toggle("", isOn: model.setting(\.showsTimer, key: nil)).labelsHidden()
   306	                }
   307	                Eyebrow(text: "Exit button").padding(.top, 18)
   308	                InspectorField("Size") {
   309	                    ValueSlider(value: model.setting(\.exitButton.size, key: "exitSize"), range: ExitButtonSettings.sizeRange, text: "\(Int(l.exitButton.size)) pt")
   310	                }
   311	                InspectorField("Fades after") {
   312	                    ValueSlider(value: model.setting(\.exitButton.fadeDelay, key: "exitFade"), range: ExitButtonSettings.fadeDelayRange, text: "\(Int(l.exitButton.fadeDelay)) s")
   313	                }
   314	                InspectorField("Resting opacity") {
   315	                    ValueSlider(value: model.setting(\.exitButton.restingOpacity, key: "exitOpacity"), range: ExitButtonSettings.restingOpacityRange,

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'class ControlLive|struct ControlLive' Ferry/Modes/Layouts/LayoutTheme.swift; nl -ba Ferry/Modes/Layouts/LayoutTheme.swift | sed -n '1,80p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
49:final class ControlLive {
     1	import SwiftUI
     2	import FerryKit
     3	
     4	/// A layout's ground and the colours its controls are drawn in, from Loom's tokens only (LAY-8).
     5	/// Light grounds draw controls in ink with inked cap edges at 45 percent; dark grounds draw them in paper.
     6	struct LayoutTheme {
     7	    let background: LayoutBackground
     8	
     9	    var dark: Bool { background.isDark }
    10	
    11	    var ground: Color {
    12	        switch background {
    13	        case .paper: Tok.paper
    14	        case .night: Tok.ink2
    15	        case .tint1: Tok.tint1
    16	        case .tint2: Tok.tint2
    17	        case .ink: Tok.ink
    18	        }
    19	    }
    20	
    21	    /// Text and marks on the ground.
    22	    var ink: Color { dark ? Tok.paper : Tok.ink }
    23	    /// Quieter text: key hints under a label.
    24	    var hint: Color { dark ? Tok.paper.opacity(0.62) : Tok.ink.opacity(0.62) }
    25	    var capFill: Color { dark ? Tok.paper.opacity(0.05) : Tok.paper2 }
    26	    var capEdge: Color { dark ? Tok.paper.opacity(0.35) : Tok.ink.opacity(0.45) }
    27	    var pressedFill: Color { dark ? Tok.paper : Tok.ink }
    28	    var pressedInk: Color { dark ? Tok.ink : Tok.paper }
    29	    var regionEdge: Color { dark ? Tok.paper.opacity(0.25) : Tok.ink.opacity(0.3) }
    30	    var regionText: Color { dark ? Tok.paper.opacity(0.6) : Tok.ink.opacity(0.62) }
    31	    var regionTouched: Color { dark ? Tok.paper.opacity(0.06) : Tok.ink.opacity(0.05) }
    32	    var stickRing: Color { dark ? Tok.paper.opacity(0.28) : Tok.ink.opacity(0.35) }
    33	    var stickFill: Color { dark ? Tok.paper.opacity(0.04) : Tok.ink.opacity(0.04) }
    34	    var knob: Color { dark ? Tok.paper.opacity(0.9) : Tok.ink.opacity(0.88) }
    35	    var track: Color { dark ? Tok.paper.opacity(0.2) : Tok.tint3 }
    36	
    37	    /// The app palette with this ground, for the weave, glass chips and the status dot.
    38	    var palette: Palette {
    39	        var p = dark ? Palette.night : Palette.paper
    40	        p.ground = ground
    41	        if background == .ink { p.glass = Tok.ink2.opacity(0.9) }
    42	        return p
    43	    }
    44	}
    45	
    46	/// What one control looks like at this moment. Each control observes only its own, so a moving stick
    47	/// redraws one view.
    48	@MainActor @Observable
    49	final class ControlLive {
    50	    var pressed = false
    51	    /// Stick knob, -1...1 with y down.
    52	    var knob: CGPoint = .zero
    53	    /// Finger position inside a region, 0...1, while touched.
    54	    var point: CGPoint?
    55	    /// Slider thumb, 0...1, nil while unknown.
    56	    var value: Double?
    57	    /// An honest state, such as "Tilt needs a real iPhone".
    58	    var note: String?
    59	}
    60	
    61	/// Draws one control in Ferry's style. Shared by play, the editor and the list thumbnails.
    62	struct ControlFace: View {
    63	    let control: Control
    64	    let theme: LayoutTheme
    65	    /// The control's size in points on screen.
    66	    let size: CGSize
    67	    var live: ControlLive?
    68	    var editing = false
    69	    /// The size the shape is decided on (round or cap). The editor passes the size in play, so a scaled
    70	    /// canvas shows the same shapes.
    71	    var shapeBasis: CGSize?
    72	
    73	    var body: some View {
    74	        ZStack {
    75	            switch control.kind {
    76	            case .button: button
    77	            case .joystick(let s): stick(s, tilt: false)
    78	            case .tiltStick(let s): stick(s, tilt: true)
    79	            case .touchRegion(let t): region(icon: t.mode == .relative ? nil : "cursorarrow", dashed: true)
    80	            case .clickRegion(let c): clickRegion(c)

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'screenError' Ferry/Connection/MacConnection.swift FerryKit/Sources/FerryKit/Wire/Messages.swift Ferry -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Connection/MacConnection.swift:43:    private(set) var screenError: String?
Ferry/Connection/MacConnection.swift:243:        case .screenError(let message):
Ferry/Connection/MacConnection.swift:244:            screenError = message
Ferry/Connection/MacConnection.swift:43:    private(set) var screenError: String?
Ferry/Connection/MacConnection.swift:243:        case .screenError(let message):
Ferry/Connection/MacConnection.swift:244:            screenError = message

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/App/AppModel.swift | sed -n '155,180p'; nl -ba FerryHost/Session/HostCore.swift | sed -n '1,130p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   155	        UserDefaults.standard.set(mac.hostID, forKey: "currentMac")
   156	        let c = MacConnection(mac: mac)
   157	        connection = c
   158	        c.connect()
   159	    }
   160	
   161	    func forget(_ mac: PairedMac) {
   162	        macs.removeAll { $0.hostID == mac.hostID }
   163	        store.save(macs)
   164	        if connection?.mac.hostID == mac.hostID {
   165	            connection?.disconnect()
   166	            connection = macs.first.map { MacConnection(mac: $0) }
   167	            connection?.connect()
   168	        }
   169	    }
   170	
   171	    func macConnected(_ c: MacConnection, welcome: Welcome) {
   172	        if !settings.pasteApps.isEmpty { c.perform(.setPasteApps(settings.pasteApps)) }
   173	        #if DEBUG
   174	        // Test runs only: send a small generated file once, to check the bulk channel end to end.
   175	        if ProcessInfo.processInfo.arguments.contains("-FerryTestSendSample"), !didSendSample {
   176	            didSendSample = true
   177	            let body = Data((0..<300_000).map { UInt8($0 % 251) })
   178	            files.add(name: "Ferry test \(Int(Date().timeIntervalSince1970)).bin", source: .data(body), size: UInt64(body.count))
   179	        }
   180	        #endif
     1	import AppKit
     2	import Synchronization
     3	import FerryKit
     4	
     5	/// What the menu, pill and windows need to know, sent to the main thread in order.
     6	enum HostUIEvent: Sendable {
     7	    case advertising(HostServer.Advertising)
     8	    case sessions([SessionSummary])
     9	    case pairingOpened(invite: URL, expiresAt: Date)
    10	    case pairingClosed
    11	    case allowRequest(AllowRequest)
    12	    case allowCancelled(String)
    13	    case paired(PairedPhone)
    14	    case paused(Bool)
    15	    case locked(Bool)
    16	    case activity(phoneName: String, screen: Bool)
    17	    case phonesChanged
    18	}
    19	
    20	struct SessionSummary: Sendable, Equatable, Identifiable {
    21	    var id: String
    22	    var phoneName: String
    23	    var model: String
    24	    var active: Bool
    25	    var address: String
    26	}
    27	
    28	struct AllowRequest: Sendable, Equatable, Identifiable {
    29	    var id: UUID
    30	    var phoneName: String
    31	    var model: String
    32	    var matchCode: String
    33	    var publicKey: Data
    34	}
    35	
    36	/// Everything Ferry Host does for phones. Sessions, pairing and policy live on `queue`; input runs on the
    37	/// injector's queue in arrival order.
    38	final class HostCore: @unchecked Sendable {
    39	    let identity: HostIdentity
    40	    let trust: TrustStore
    41	    let history: History
    42	    let injector = Injector()
    43	    let commands: CommandRouter
    44	    private(set) var server: HostServer!
    45	    private(set) var localInput: LocalInputMonitor!
    46	    private(set) var sessionState: SessionStateMonitor!
    47	    let paused = Mutex<Bool>(false)
    48	    /// The focused Mac text field and front app right now, for new sessions.
    49	    let lastFocus = Mutex<FocusedField?>(nil)
    50	    let lastFrontApp = Mutex<(String, String)?>(nil)
    51	    let hostName = Host.current().localizedName ?? "Mac"
    52	
    53	    let queue = DispatchQueue(label: "ferry.host.core")
    54	    private var controls: [ObjectIdentifier: ControlSession] = [:]
    55	    private var activeID: ObjectIdentifier?
    56	    private var pairing: PairingWindow?
    57	    private var pairSessions: [UUID: PairSession] = [:]
    58	    private var backoff: PairingBackoff
    59	    private var typingEpoch: UInt32 = 1
    60	    /// Single-use secondary-channel tokens (PRD section 9, channel binding).
    61	    private struct ChannelToken {
    62	        weak var session: ControlSession?
    63	        var role: ChannelRole
    64	        var phoneKey: Data
    65	        var controlHash: Data
    66	        var expires: TimeInterval
    67	    }
    68	    private var channelTokens: [Data: ChannelToken] = [:]
    69	    private let ui: @Sendable (HostUIEvent) -> Void
    70	
    71	    init(identity: HostIdentity, supportDirectory: URL, ui: @escaping @Sendable (HostUIEvent) -> Void) {
    72	        self.identity = identity
    73	        self.trust = TrustStore(directory: supportDirectory)
    74	        self.history = History(directory: supportDirectory)
    75	        self.ui = ui
    76	        self.commands = CommandRouter()
    77	        if let d = UserDefaults.standard.data(forKey: "pairingBackoff"), let b = try? JSONDecoder().decode(PairingBackoff.self, from: d) {
    78	            backoff = b
    79	        } else {
    80	            backoff = PairingBackoff()
    81	        }
    82	        commands.core = self
    83	        localInput = LocalInputMonitor(injector: injector) { [weak self] in self?.localInputStarted() }
    84	        sessionState = SessionStateMonitor(
    85	            onLockChange: { [weak self] locked in self?.lockChanged(locked) },
    86	            onSleep: { [weak self] in self?.goingToSleep() }
    87	        )
    88	        server = HostServer(identity: identity, onConnection: { [weak self] link in self?.accept(link) },
    89	                            onAdvertising: { [weak self] a in self?.ui(.advertising(a)) })
    90	    }
    91	
    92	    func start() {
    93	        server.start()
    94	        localInput.start()
    95	        sessionState.start()
    96	        ui(.locked(isLocked))
    97	    }
    98	
    99	    var isLocked: Bool { sessionState.locked.withLock { $0 } }
   100	    var isPaused: Bool { paused.withLock { $0 } }
   101	
   102	    // MARK: Connections
   103	
   104	    private func accept(_ link: TCPLink) {
   105	        let channel: SecureChannel
   106	        do {
   107	            channel = try SecureChannel(link: link, side: .responder(allowed: [.pair, .control, .video, .bulk]),
   108	                                        localStatic: identity.keyPair, label: "ferry.host.channel")
   109	        } catch {
   110	            link.close()
   111	            return
   112	        }
   113	        let address = link.remoteDescription
   114	        channel.start(.init(
   115	            authorize: { [weak self] role, key in self?.authorize(role: role, key: key) ?? false },
   116	            ready: { [weak self] info in
   117	                guard let self else { return }
   118	                self.queue.async {
   119	                    switch channel.role {
   120	                    case .pair?: self.startPairSession(channel: channel, info: info)
   121	                    case .control?: self.startControlSession(channel: channel, info: info, address: address)
   122	                    case .video?, .bulk?: self.startSecondary(channel: channel, info: info)
   123	                    default: channel.close()
   124	                    }
   125	                }
   126	            }
   127	        ))
   128	    }
   129	
   130	    /// Decides inside the handshake whether a proven key may continue; it changes nothing.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '168,194p' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
### 6.5 Screen

| ID | Requirement | Tier |
|---|---|---|
| SCR-1 | Live view of a Mac display: captured with ScreenCaptureKit, hardware encoded (H.264, no B-frames, low-latency rate control; HEVC if measured better), scaled before encoding to the phone's needs. | L |
| SCR-2 | iPhone portrait default: the picture above a trackpad that drives the pointer on it. Landscape and iPad: the picture fills the screen. | L |
| SCR-3 | **Touch mode**: tap clicks at that point, long press right clicks, drag drags, two fingers scroll. Default on iPad. | L |
| SCR-4 | Zoom: pinch to zoom the picture; the zoomed region follows the pointer and is captured at full resolution for that region, so text stays sharp. | L |
| SCR-5 | Display picker for more than one display. Each stream announces the display's global bounds, scale factor and content rectangle, so touches map exactly on mixed and arranged displays. | L |
| SCR-6 | Quality: Automatic, or Saver, Balanced, Sharp. | L |
| SCR-7 | The key row and keyboard work over the screen. | L |
| SCR-8 | Streaming runs only while Screen is open and the app is in front; the phone keeps its display awake while it runs. | L |
| SCR-9 | Single-window streaming; phone as a second display; audio. | Later |

### 6.6 Media and sound

| ID | Requirement | Tier |
|---|---|---|
| MED-1 | Play or pause, next, previous through the Mac's media keys. Tested in Music, Spotify and Safari (YouTube); other apps best effort. | L |
| MED-2 | Volume slider and mute on the current output. Ferry Host checks which controls the output exposes (main, per channel, mute) and disables the slider with a reason when there are none (most HDMI TVs). The slider follows changes made on the Mac. | L |
| MED-3 | Brightness up and down for built-in and Apple displays; other displays show "not available". | L |
| MED-4 | Output picker (speakers, AirPods, display). | L |
| MED-5 | Now Playing title, artist and artwork for Music and Spotify, through their scripting support (asks for Automation on first run). | L |
| MED-6 | A Video starter layout: ← and → seek, J K L, Space, F, M. | L |
| MED-7 | Phone volume buttons set the Mac's volume while Ferry is open. | 1.x |
| MED-8 | Seek bar and playback position for Music and Spotify. | 1.x |


hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Wire/Messages.swift | sed -n '75,115p'; nl -ba FerryHost/System/SystemInfo.swift | sed -n '35,65p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
    75	        self.appVersion = appVersion
    76	        self.deviceName = deviceName
    77	        self.deviceModel = deviceModel
    78	        self.pairingToken = pairingToken
    79	        self.sessionID = sessionID
    80	        self.channelToken = channelToken
    81	        self.oneShot = oneShot
    82	    }
    83	}
    84	
    85	/// A Mac display as the phone needs to know it. Bounds are in global points, top-left origin.
    86	public struct DisplayInfo: Codable, Sendable, Equatable, Identifiable {
    87	    public var id: UInt32
    88	    public var name: String
    89	    public var x: Double
    90	    public var y: Double
    91	    public var width: Double
    92	    public var height: Double
    93	    public var scale: Double
    94	    public var isMain: Bool
    95	
    96	    public init(id: UInt32, name: String, x: Double, y: Double, width: Double, height: Double, scale: Double, isMain: Bool) {
    97	        self.id = id; self.name = name; self.x = x; self.y = y
    98	        self.width = width; self.height = height; self.scale = scale; self.isMain = isMain
    99	    }
   100	}
   101	
   102	/// What works on this Mac right now, so the phone can disable what does not.
   103	public struct Capabilities: Codable, Sendable, Equatable {
   104	    public var canPostEvents: Bool
   105	    public var canReadAccessibility: Bool
   106	    public var canCaptureScreen: Bool
   107	    public var volumeAvailable: Bool
   108	    public var brightnessAvailable: Bool
   109	    public var hasBattery: Bool
   110	
   111	    public init(canPostEvents: Bool = false, canReadAccessibility: Bool = false, canCaptureScreen: Bool = false,
   112	                volumeAvailable: Bool = false, brightnessAvailable: Bool = false, hasBattery: Bool = false) {
   113	        self.canPostEvents = canPostEvents
   114	        self.canReadAccessibility = canReadAccessibility
   115	        self.canCaptureScreen = canCaptureScreen
    35	            return (cur * 100 / max, charging, onPower)
    36	        }
    37	        return nil
    38	    }
    39	
    40	    static var onPower: Bool {
    41	        guard let b = battery() else { return true }
    42	        return b.onPower
    43	    }
    44	
    45	    static func displays() -> [DisplayInfo] {
    46	        NSScreen.screens.compactMap { screen in
    47	            guard let n = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
    48	            let id = CGDirectDisplayID(n.uint32Value)
    49	            let b = CGDisplayBounds(id)
    50	            return DisplayInfo(id: id, name: screen.localizedName, x: b.minX, y: b.minY, width: b.width, height: b.height,
    51	                               scale: screen.backingScaleFactor, isMain: CGDisplayIsMain(id) != 0)
    52	        }
    53	    }
    54	
    55	    static var hasBuiltInDisplay: Bool {
    56	        NSScreen.screens.contains { s in
    57	            guard let n = s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return false }
    58	            return CGDisplayIsBuiltin(CGDirectDisplayID(n.uint32Value)) != 0
    59	        }
    60	    }
    61	
    62	    static func capabilities() -> Capabilities {
    63	        Capabilities(canPostEvents: CGPreflightPostEventAccess(), canReadAccessibility: AXIsProcessTrusted(),
    64	                     canCaptureScreen: CGPreflightScreenCaptureAccess(), volumeAvailable: Audio.currentVolume().level != nil,
    65	                     brightnessAvailable: hasBuiltInDisplay, hasBattery: hasBattery)

codex
## A. M5 Layout findings

1. **Major** — [PlayEngine.swift:16](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:16), [PlayEngine.swift:150](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:150), [PlayEngine.swift:170](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:170): held keys are counted only by key code; the first control’s modifiers remain authoritative. Hold ⌘S, then hold plain S, then release ⌘S: the host continues repeating ⌘S while only plain S remains touched. A non-repeating tap of the same held key can similarly replace the host repeat modifiers. Track all owners and modifier sets per code; when the effective owner changes, send key-up with the old flags followed by key-down with the remaining owner’s flags.

2. **Major** — [PlayEngine.swift:124](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:124), [PlayEngine.swift:378](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:378), [PlayEngine.swift:402](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:402): mouse buttons are not reference-counted. Holding two left-click regions sends two downs—potentially interpreted as a double-click—and lifting either sends the sole up while the other remains held. Count owners per mouse button and emit only the first down and final up.

3. **Major** — [PlaySurface.swift:92](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlaySurface.swift:92): `control(at:)` skips a touched topmost control and falls through to an overlapping control. Because the editor/import format permits overlaps, a second finger on the visible control can trigger a hidden control, including Sleep or Lock. Resolve the topmost control first, then reject the touch if that control already has an owner.

4. **Major** — [LayoutLibrary.swift:121](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/LayoutLibrary.swift:121), [Layout.swift:196](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/Layout.swift:196), [ControlAction.swift:134](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/ControlAction.swift:134): the size check is advisory; if a file provider omits/lies about `fileSize`, `Data(contentsOf:)` allocates the entire hostile file before `decode` enforces 512 KB. Control and sequence limits are also checked only after their complete arrays are decoded. Read at most `maxFileBytes + 1` through a coordinated `FileHandle`, and manually reject oversized unkeyed containers before decoding their elements.

## B. Previous-fix verification

- **Bulk ready handshake — OK:** [FileSender.swift:55](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:55) awaits `.ready`; [ControlSession.swift:374](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:374) installs the receiver before sending it.
- **Bulk closed on lock/revoke — NOT OK (major):** [ControlSession.swift:392](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:392) closes it, but [FileReceiver.swift:117](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:117) queues abandonment behind accepted chunks/done, so a file can become visible after lock. [FileSender.swift:122](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:122) can also install a waiter after closure and hang. Use an immediate atomic cancellation flag and check channel state before waiting.
- **FileReceiver quotas/quarantine — NOT OK (major):** quarantine-before-move is correct at [FileReceiver.swift:93](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:93), but [FileReceiver.swift:42](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:42) counts only chunk bytes. Unlimited offers/done/cancel messages can backlog the dispatch queue. Account for every queued message and its payload before enqueueing.
- **One-shot allowlist — NOT OK (major):** the allowlist is correct, but [ControlSession.swift:302](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:302) closes only after an asynchronous reply. A client can pipeline many allowed commands first. Atomically mark the first command consumed before routing it.
- **Secondary token validation/cap — OK:** [HostCore.swift:265](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:265) enforces per-session/role and global caps; [HostCore.swift:294](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:294) validates all bindings before consumption.
- **Hello deadline — OK:** [ControlSession.swift:16](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:16) uses a mutex without cross-queue synchronization.
- **Monotonic request IDs — OK:** [ControlSession.swift:232](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:232) rejects every state-changing ID at or below the high-water mark, even after reply eviction.
- **Shortcuts keyed by session — NOT OK (major):** [CommandRouter.swift:90](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:90) uses `ObjectIdentifier.hashValue`, which can collide and can repeat after session deallocation/address reuse while an old Shortcut still runs. Use a stable random session identifier plus request ID.
- **Keep-awake cleared on close — OK:** [ControlSession.swift:438](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:438) removes the session’s reason.
- **ScreenStreamer lifecycle/region/ACK timeout — NOT OK (major):** serialization exists, but [ScreenStreamer.swift:118](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:118) switches display metadata before the old capture stops, allowing old-display frames to be mislabeled. [ScreenStreamer.swift:207](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:207) marks `stopped` after timeout without stopping capture or closing video. Generation-check callbacks, swap metadata after stopping, and perform serialized stop/channel close on timeout.
- **VideoSink mutex/exact callbacks — NOT OK (major):** the offset mutex and stats/close identity checks are correct, but [ScreenSession.swift:102](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:102) still requests a keyframe through `AppModel.shared.connection`; an obsolete sink can command a replacement session. Capture and identity-check the exact connection/channel.
- **Touch drag-to-scroll release — OK:** [Screen.swift:235](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:235) releases left-button drag before entering scroll.
- **Display picker — OK:** [Screen.swift:29](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:29) selects a display and restarts with that ID.
- **Paste apps — OK:** settings are synchronized at [AppModel.swift:102](/Users/hatim/Desktop/ferry/Ferry/App/AppModel.swift:102) and consumed at [ControlSession.swift:175](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:175).
- **Ask chip/per-app Off — OK:** [MainShell.swift:37](/Users/hatim/Desktop/ferry/Ferry/Modes/MainShell.swift:37) supplies Ask; [Keyboard.swift:56](/Users/hatim/Desktop/ferry/Ferry/Modes/Keyboard.swift:56) enforces suppression.
- **Intents pinned-only/supportedModes — OK:** [FerryIntents.swift:180](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:180) filters against pinned IDs, and the intents declare background/foreground modes appropriately.
hook: Stop
hook: Stop Completed
tokens used
225,754
## A. M5 Layout findings

1. **Major** — [PlayEngine.swift:16](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:16), [PlayEngine.swift:150](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:150), [PlayEngine.swift:170](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:170): held keys are counted only by key code; the first control’s modifiers remain authoritative. Hold ⌘S, then hold plain S, then release ⌘S: the host continues repeating ⌘S while only plain S remains touched. A non-repeating tap of the same held key can similarly replace the host repeat modifiers. Track all owners and modifier sets per code; when the effective owner changes, send key-up with the old flags followed by key-down with the remaining owner’s flags.

2. **Major** — [PlayEngine.swift:124](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:124), [PlayEngine.swift:378](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:378), [PlayEngine.swift:402](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlayEngine.swift:402): mouse buttons are not reference-counted. Holding two left-click regions sends two downs—potentially interpreted as a double-click—and lifting either sends the sole up while the other remains held. Count owners per mouse button and emit only the first down and final up.

3. **Major** — [PlaySurface.swift:92](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/PlaySurface.swift:92): `control(at:)` skips a touched topmost control and falls through to an overlapping control. Because the editor/import format permits overlaps, a second finger on the visible control can trigger a hidden control, including Sleep or Lock. Resolve the topmost control first, then reject the touch if that control already has an owner.

4. **Major** — [LayoutLibrary.swift:121](/Users/hatim/Desktop/ferry/Ferry/Modes/Layouts/LayoutLibrary.swift:121), [Layout.swift:196](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/Layout.swift:196), [ControlAction.swift:134](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Layout/ControlAction.swift:134): the size check is advisory; if a file provider omits/lies about `fileSize`, `Data(contentsOf:)` allocates the entire hostile file before `decode` enforces 512 KB. Control and sequence limits are also checked only after their complete arrays are decoded. Read at most `maxFileBytes + 1` through a coordinated `FileHandle`, and manually reject oversized unkeyed containers before decoding their elements.

## B. Previous-fix verification

- **Bulk ready handshake — OK:** [FileSender.swift:55](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:55) awaits `.ready`; [ControlSession.swift:374](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:374) installs the receiver before sending it.
- **Bulk closed on lock/revoke — NOT OK (major):** [ControlSession.swift:392](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:392) closes it, but [FileReceiver.swift:117](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:117) queues abandonment behind accepted chunks/done, so a file can become visible after lock. [FileSender.swift:122](/Users/hatim/Desktop/ferry/Ferry/Connection/FileSender.swift:122) can also install a waiter after closure and hang. Use an immediate atomic cancellation flag and check channel state before waiting.
- **FileReceiver quotas/quarantine — NOT OK (major):** quarantine-before-move is correct at [FileReceiver.swift:93](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:93), but [FileReceiver.swift:42](/Users/hatim/Desktop/ferry/FerryHost/Files/FileReceiver.swift:42) counts only chunk bytes. Unlimited offers/done/cancel messages can backlog the dispatch queue. Account for every queued message and its payload before enqueueing.
- **One-shot allowlist — NOT OK (major):** the allowlist is correct, but [ControlSession.swift:302](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:302) closes only after an asynchronous reply. A client can pipeline many allowed commands first. Atomically mark the first command consumed before routing it.
- **Secondary token validation/cap — OK:** [HostCore.swift:265](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:265) enforces per-session/role and global caps; [HostCore.swift:294](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:294) validates all bindings before consumption.
- **Hello deadline — OK:** [ControlSession.swift:16](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:16) uses a mutex without cross-queue synchronization.
- **Monotonic request IDs — OK:** [ControlSession.swift:232](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:232) rejects every state-changing ID at or below the high-water mark, even after reply eviction.
- **Shortcuts keyed by session — NOT OK (major):** [CommandRouter.swift:90](/Users/hatim/Desktop/ferry/FerryHost/Session/CommandRouter.swift:90) uses `ObjectIdentifier.hashValue`, which can collide and can repeat after session deallocation/address reuse while an old Shortcut still runs. Use a stable random session identifier plus request ID.
- **Keep-awake cleared on close — OK:** [ControlSession.swift:438](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:438) removes the session’s reason.
- **ScreenStreamer lifecycle/region/ACK timeout — NOT OK (major):** serialization exists, but [ScreenStreamer.swift:118](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:118) switches display metadata before the old capture stops, allowing old-display frames to be mislabeled. [ScreenStreamer.swift:207](/Users/hatim/Desktop/ferry/FerryHost/Screen/ScreenStreamer.swift:207) marks `stopped` after timeout without stopping capture or closing video. Generation-check callbacks, swap metadata after stopping, and perform serialized stop/channel close on timeout.
- **VideoSink mutex/exact callbacks — NOT OK (major):** the offset mutex and stats/close identity checks are correct, but [ScreenSession.swift:102](/Users/hatim/Desktop/ferry/Ferry/Connection/ScreenSession.swift:102) still requests a keyframe through `AppModel.shared.connection`; an obsolete sink can command a replacement session. Capture and identity-check the exact connection/channel.
- **Touch drag-to-scroll release — OK:** [Screen.swift:235](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:235) releases left-button drag before entering scroll.
- **Display picker — OK:** [Screen.swift:29](/Users/hatim/Desktop/ferry/Ferry/Modes/Screen.swift:29) selects a display and restarts with that ID.
- **Paste apps — OK:** settings are synchronized at [AppModel.swift:102](/Users/hatim/Desktop/ferry/Ferry/App/AppModel.swift:102) and consumed at [ControlSession.swift:175](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:175).
- **Ask chip/per-app Off — OK:** [MainShell.swift:37](/Users/hatim/Desktop/ferry/Ferry/Modes/MainShell.swift:37) supplies Ask; [Keyboard.swift:56](/Users/hatim/Desktop/ferry/Ferry/Modes/Keyboard.swift:56) enforces suppression.
- **Intents pinned-only/supportedModes — OK:** [FerryIntents.swift:180](/Users/hatim/Desktop/ferry/Ferry/Intents/FerryIntents.swift:180) filters against pinned IDs, and the intents declare background/foreground modes appropriately.
exit 0
