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
session id: 01a1271b-0931-71a3-80a3-8b550cee57ed
--------
user
Round 2 review. You reviewed v0.1 of docs/PRD.md before and rejected it (your review is in docs/reviews/round1-codex.md, see the final '# PRD review' section near the end). The PRD is now v0.2. Read docs/PRD.md fully, including Appendix A which records how each round-1 finding was handled and where the author disagreed with you and why. Context: this is first built as a personal prototype for one owner (free Apple developer account, his own MacBook Air M4 on macOS 26.5 and iPhone 15 Pro on iOS 26.5); a public release phase is explicitly separate. Tasks: (1) For each of your round-1 blockers, say resolved / partly / not resolved and why. (2) Judge each recorded disagreement: accept the author's reasoning, or explain concretely why it is still wrong. (3) Scrutinise the new security design in section 9 (Noise_IK_25519_ChaChaPoly_SHA256 via CryptoKit, QR pairing with a 128-bit one-time token and Mac public key plus Allow at the Mac, session token channel binding for video and bulk channels, per-phone permissions, lock behaviour) for real holes, and the new text input design (KEY-1, KEY-2, KEY-4). (4) List any NEW problems introduced in v0.2, and anything still untestable. Number findings with severity (blocker/major/minor) and a concrete fix. Keep it under 1200 words. End with a verdict: approve, approve after listed changes, or reject.
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
hook: SessionStart
hook: SessionStart Completed
hook: UserPromptSubmit
hook: UserPromptSubmit Completed
codex
I’ll cross-check the full v0.2 PRD against the exact round-one review, then pressure-test the security and text-input flows before giving a concise verdict.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "wc -l docs/PRD.md docs/reviews/round1-codex.md && rg -n '"'^#|''^##|''^###|Noise|KEY-|Appendix'"' docs/PRD.md docs/reviews/round1-codex.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     479 docs/PRD.md
    3113 docs/reviews/round1-codex.md
    3592 total
docs/PRD.md:1:# Ferry: product requirements
docs/PRD.md:11:## 0. Two-minute read
docs/PRD.md:22:## 1. Summary
docs/PRD.md:30:## 2. Who it is for and the jobs
docs/PRD.md:38:## 3. Competition
docs/PRD.md:64:## 4. Goals, non-goals and measures
docs/PRD.md:94:## 5. Principles
docs/PRD.md:103:## 6. Features
docs/PRD.md:107:### 6.1 Pairing, trust and permissions
docs/PRD.md:121:### 6.2 Connection and sessions
docs/PRD.md:137:### 6.3 Trackpad
docs/PRD.md:153:### 6.4 Keyboard
docs/PRD.md:157:| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it has typed and sends only the difference, so autocorrect becomes backspaces plus the corrected word. Text being composed (marked text, dictation still revising) is sent only once committed. | L |
docs/PRD.md:158:| KEY-2 | Three insertion paths, chosen per character and per app: key codes for characters on the Mac's current keyboard layout (best for Terminal and games); Unicode events for everything else (Arabic, emoji); and a paste path (pasteboard then ⌘V, previous clipboard restored) that the user can turn on for apps that ignore Unicode events. The app matrix in section 13 records which path each tested app needs. | L |
docs/PRD.md:159:| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
docs/PRD.md:160:| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
docs/PRD.md:161:| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
docs/PRD.md:162:| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
docs/PRD.md:163:| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
docs/PRD.md:164:| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
docs/PRD.md:165:| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |
docs/PRD.md:167:### 6.5 Screen
docs/PRD.md:181:### 6.6 Media and sound
docs/PRD.md:194:### 6.7 Apps and windows
docs/PRD.md:204:### 6.8 System
docs/PRD.md:216:### 6.9 Mac Shortcuts
docs/PRD.md:223:### 6.10 Clipboard and files
docs/PRD.md:232:### 6.11 Layouts
docs/PRD.md:264:### 6.12 Siri and the system
docs/PRD.md:272:### 6.13 Ferry Host (Mac)
docs/PRD.md:283:| HOST-8 | Sends the front app's identity to the phone when it changes (for LAY-18 and KEY-4). | L |
docs/PRD.md:286:### 6.14 Ferry on the phone: settings
docs/PRD.md:290:## 7. Screens
docs/PRD.md:318:## 8. Design: Loom's contract on native
docs/PRD.md:338:## 9. Architecture
docs/PRD.md:343:│ Ferry (SwiftUI)           │  control: TCP + Noise │ Ferry Host (SwiftUI + AppKit)│
docs/PRD.md:345:│  Input engine, text diff  │  video: TCP + Noise   │  Injector (CGEvent)          │
docs/PRD.md:347:│                           │  bulk: TCP + Noise    │  Capture + encoder           │
docs/PRD.md:354:**FerryKit** is one local Swift package used by both apps: wire schema, framing, the Noise handshake and transport, pairing, the layout model, the text diff engine, and an in-memory transport with a fault injector for tests.
docs/PRD.md:360:- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. That gives mutual authentication, forward secrecy and encrypted frames, built from CryptoKit's X25519, ChaChaPoly, SHA-256 and HKDF. The implementation must pass the published Noise test vectors before anything uses it.
docs/PRD.md:366:**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
docs/PRD.md:384:## 10. Quality bar
docs/PRD.md:392:## 11. Constraints and risks
docs/PRD.md:404:| Own Noise implementation | A crypto mistake would undo pairing and sessions | Only standard primitives from CryptoKit; must pass published test vectors; fuzzed; reviewed by Codex. |
docs/PRD.md:406:## 12. Milestones
docs/PRD.md:412:| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (test vectors), schema, framing, in-memory transport, fault injector; tokens, fonts and the mark in both apps; `make build test` | Both apps build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors and fuzzing |
docs/PRD.md:422:## 13. Test plan
docs/PRD.md:425:- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
docs/PRD.md:431:## 14. Open questions for Hatim
docs/PRD.md:437:## Appendix A. Review log
docs/PRD.md:439:### Round 1 (2026-10-10): Claude, a fresh-eyes reviewer, Codex
docs/PRD.md:445:- Plain TLS-PSK lacked forward secrecy and is a legacy corner of Network.framework (fresh, Codex). Now Noise IK with long-term keys per device.
docs/PRD.md:453:- Relative mode overclaimed for games; key repeat and click counts missing (fresh, Codex). PAD-9 scoped, KEY-7, PAD-2.
docs/PRD.md:473:- *Codex: use mutual TLS 1.3 with certificates instead of a custom handshake.* Generating and importing self-signed identities on iOS without third-party code is heavy and easy to get wrong. Noise IK is a published, widely deployed protocol (WireGuard and WhatsApp use the Noise framework) built from three CryptoKit primitives, and its correctness can be checked against published test vectors. The risk is our own implementation; the vectors, fuzzing and code review address it.
docs/PRD.md:479:- *Fresh reviewer: default Follow focus to Ask.* The automatic keyboard is the feature iKontroller's users asked for. The rules in KEY-4 (focus changes only, debounce, never reopen for the same field, per-app off) handle editors that keep a field focused. If the matrix shows a high false-open rate, the default changes.
docs/reviews/round1-codex.md:41:# Ferry: product requirements
docs/reviews/round1-codex.md:51:## 1. Summary
docs/reviews/round1-codex.md:59:## 2. Who it is for and the jobs
docs/reviews/round1-codex.md:67:## 3. Competition
docs/reviews/round1-codex.md:92:## 4. Goals, non-goals and how we measure
docs/reviews/round1-codex.md:120:## 5. Principles
docs/reviews/round1-codex.md:128:## 6. Features
docs/reviews/round1-codex.md:132:### 6.1 Pairing and trust
docs/reviews/round1-codex.md:144:### 6.2 Connection
docs/reviews/round1-codex.md:155:### 6.3 Trackpad
docs/reviews/round1-codex.md:169:### 6.4 Keyboard
docs/reviews/round1-codex.md:173:| KEY-1 | The iOS keyboard types into the Mac as Unicode text: any language, emoji, autocorrect and dictation. Return, delete, tab and arrows map to their keys. | P0 |
docs/reviews/round1-codex.md:174:| KEY-2 | A Mac key row above the keyboard: Esc, Tab, ⌘ ⌥ ⌃ ⇧ (tap for one press, double tap to lock), arrows, forward delete, Home, End, Page Up, Page Down, and an F1 to F12 strip. | P0 |
docs/reviews/round1-codex.md:175:| KEY-3 | **Follow focus.** When a text field gets focus on the Mac, the phone opens the keyboard. Setting: automatic, ask, or off. | P0 |
docs/reviews/round1-codex.md:176:| KEY-4 | **Edit on phone.** For the focused Mac field, pull its text into a phone editor, edit with iOS selection, paste and dictation, and send it back. | P1 |
docs/reviews/round1-codex.md:177:| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | P0 |
docs/reviews/round1-codex.md:178:| KEY-6 | A full Mac-layout keyboard drawn by Ferry for key-exact input in games and shortcuts. | P1 |
docs/reviews/round1-codex.md:179:| KEY-7 | Autocorrect and auto-capitalisation can be turned off for typing code or passwords. | P0 |
docs/reviews/round1-codex.md:181:### 6.5 Screen
docs/reviews/round1-codex.md:195:### 6.6 Media and sound
docs/reviews/round1-codex.md:206:### 6.7 Apps and windows
docs/reviews/round1-codex.md:217:### 6.8 System
docs/reviews/round1-codex.md:230:### 6.9 Mac Shortcuts
docs/reviews/round1-codex.md:237:### 6.10 Clipboard and files
docs/reviews/round1-codex.md:246:### 6.11 Layouts (iKontroller parity and beyond)
docs/reviews/round1-codex.md:276:### 6.12 Ferry Host (Mac)
docs/reviews/round1-codex.md:288:### 6.13 Ferry on the phone: settings
docs/reviews/round1-codex.md:292:## 7. Screens
docs/reviews/round1-codex.md:322:## 8. Design: Loom's contract on native
docs/reviews/round1-codex.md:340:## 9. Architecture
docs/reviews/round1-codex.md:370:## 10. Quality bar
docs/reviews/round1-codex.md:380:## 11. Constraints and risks
docs/reviews/round1-codex.md:393:## 12. Milestones
docs/reviews/round1-codex.md:401:| M2 | Keyboard (KEY-1, 2, 3, 5, 7) | idb types English and Arabic; the probe app receives exactly that text; focusing a Mac text field opens the phone keyboard |
docs/reviews/round1-codex.md:407:## 13. Test plan
docs/reviews/round1-codex.md:415:## 14. Open questions for Hatim
docs/reviews/round1-codex.md:421:## Appendix A. Review log
docs/reviews/round1-codex.md:682:#ifdef __BLOCKS__
docs/reviews/round1-codex.md:731:#endif // __BLOCKS__
docs/reviews/round1-codex.md:2398:   133	| KEY-1 | The iOS keyboard types into the Mac as Unicode text: any language, emoji, autocorrect and dictation. Return, delete, tab and arrows map to their keys. | P0 |
docs/reviews/round1-codex.md:2399:   134	| KEY-2 | A Mac key row above the keyboard: Esc, Tab, ⌘ ⌥ ⌃ ⇧ (tap for one press, double tap to lock), arrows, forward delete, Home, End, Page Up, Page Down, and an F1 to F12 strip. | P0 |
docs/reviews/round1-codex.md:2400:   135	| KEY-3 | **Follow focus.** When a text field gets focus on the Mac, the phone opens the keyboard. Setting: automatic, ask, or off. | P0 |
docs/reviews/round1-codex.md:2401:   136	| KEY-4 | **Edit on phone.** For the focused Mac field, pull its text into a phone editor, edit with iOS selection, paste and dictation, and send it back. | P1 |
docs/reviews/round1-codex.md:2402:   137	| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | P0 |
docs/reviews/round1-codex.md:2403:   138	| KEY-6 | A full Mac-layout keyboard drawn by Ferry for key-exact input in games and shortcuts. | P1 |
docs/reviews/round1-codex.md:2404:   139	| KEY-7 | Autocorrect and auto-capitalisation can be turned off for typing code or passwords. | P0 |
docs/reviews/round1-codex.md:2620:   355	| M2 | Keyboard (KEY-1, 2, 3, 5, 7) | idb types English and Arabic; the probe app receives exactly that text; focusing a Mac text field opens the phone keyboard |
docs/reviews/round1-codex.md:2640:   375	## Appendix A. Review log
docs/reviews/round1-codex.md:2661:# PRD review
docs/reviews/round1-codex.md:2667:## 1. Wrong or risky technical claims
docs/reviews/round1-codex.md:2705:13. **major — KEY-4 can destroy user content.** Replacing a field’s entire AX value can lose rich text, selections, undo history or concurrent edits. “Text-capable element” is not a sufficient contract.  
docs/reviews/round1-codex.md:2726:## 2. Security holes in pairing and sessions
docs/reviews/round1-codex.md:2764:## 3. Missing product features
docs/reviews/round1-codex.md:2793:## 4. Priority mistakes
docs/reviews/round1-codex.md:2804:44. **major — several P1 product differentiators must be P0.** SCR-4, LAY-12, LAY-16, LAY-17 and KEY-6 are necessary to support the claims already made in the summary.  
docs/reviews/round1-codex.md:2810:## 5. Vague or untestable acceptance criteria
docs/reviews/round1-codex.md:2842:## 6. Architecture decisions to change
docs/reviews/round1-codex.md:2871:## Verdict
docs/reviews/round1-codex.md:2889:# PRD review
docs/reviews/round1-codex.md:2895:## 1. Wrong or risky technical claims
docs/reviews/round1-codex.md:2933:13. **major — KEY-4 can destroy user content.** Replacing a field’s entire AX value can lose rich text, selections, undo history or concurrent edits. “Text-capable element” is not a sufficient contract.  
docs/reviews/round1-codex.md:2954:## 2. Security holes in pairing and sessions
docs/reviews/round1-codex.md:2992:## 3. Missing product features
docs/reviews/round1-codex.md:3021:## 4. Priority mistakes
docs/reviews/round1-codex.md:3032:44. **major — several P1 product differentiators must be P0.** SCR-4, LAY-12, LAY-16, LAY-17 and KEY-6 are necessary to support the claims already made in the summary.  
docs/reviews/round1-codex.md:3038:## 5. Vague or untestable acceptance criteria
docs/reviews/round1-codex.md:3070:## 6. Architecture decisions to change
docs/reviews/round1-codex.md:3099:## Verdict

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '1,240p' docs/PRD.md && sed -n '241,520p' docs/PRD.md && sed -n '2889,3113p' docs/reviews/round1-codex.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
# Ferry: product requirements

| | |
|---|---|
| Product | Ferry, an iPhone and iPad app that controls a Mac, plus Ferry Host, the Mac app it talks to |
| Owner | Hatim Alshehri |
| Status | v0.2, 2026-10-10. Revised after review round 1 (Claude, a fresh-eyes reviewer, Codex). Under review round 2. |
| Design source | Loom's UI contract (`~/Desktop/Loom/loom-site/docs/DESIGN.md`), applied to native iOS and macOS. Sketch: `docs/design/ferry-screens.html` |
| Benchmark | iKontroller 2.3 (iOS app plus iKontroller Desktop for Mac) |

## 0. Two-minute read

| Question | Answer |
|---|---|
| What is it | Your iPhone becomes the trackpad, keyboard, screen, remote and game controller for your Mac. Ferry Host sits in the Mac's menu bar and carries out what the phone asks. |
| Why it beats iKontroller | iKontroller is a layout builder for gaming-style control. Ferry matches every iKontroller control, then adds a keyboard with Mac keys that opens by itself when you click into a text field on the Mac (iKontroller's top review asks for exactly this), a live screen, media and volume, app switching, lock and sleep, Mac Shortcuts, clipboard, Siri, and layouts that switch with the app in front. |
| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
| How it pairs | Scan a QR code on the Mac, then click Allow on the Mac. After that the two devices recognise each other with keys stored in their Keychains, and every byte between them is encrypted. |
| What the build covers | The Launch scope in section 6: pairing, trackpad, keyboard, screen, media, apps, system, Shortcuts, clipboard, layouts, Siri, Ferry Host. |
| How it is proven | Real apps on real devices. The iPhone joins testing from milestone 1. A probe app on the Mac records what actually arrives. |

## 1. Summary

Ferry gives an iPhone or iPad everyday control of a Mac on the same network: trackpad, keyboard, live screen, media and sound, apps, system actions, Mac Shortcuts, clipboard and files, and custom controller layouts for games and presentations. Ferry Host, a menu bar app on the Mac, pairs once by QR code and then does what the phone asks, within the permissions the Mac's owner grants to that phone.

The look is Loom's: paper and deep green, Thmanyah type, the weave as texture and as the only working indicator, calm screens with one place per signal.

**What Ferry does not promise.** It cannot unlock the login screen or FileVault, type into admin password sheets, capture protected video, control apps that hide from Accessibility, or drive games that read raw hardware input. Brightness works on built-in and Apple displays only, and volume works on outputs that expose a software volume. Each of these shows as a clear "not available here" state.

## 2. Who it is for and the jobs

1. **The couch.** The Mac is on the TV or across the room. Play, pause, volume, seek in the video, type a search, pick an app.
2. **The presenter.** Next slide, previous slide, black screen, see the screen, without touching the laptop.
3. **The desk.** The phone as an extra trackpad, macro pad or shortcut deck beside the keyboard.
4. **The player.** WASD on a joystick, buttons, tilt to steer, a touch region for camera look.
5. **The helper.** From another room: lock the Mac, put it to sleep, see what is on the screen, send it a photo, run a Shortcut. Siri and the Action button do the common ones without opening the app.

## 3. Competition

Facts from the App Store pages read on 2026-10-10 (saved in `docs/research/`) and from the iKontroller Desktop 2.3 bundle on this Mac. "Not listed" means the store page does not mention it.

| | iKontroller 2.3 | TouchNow Remote | Remote, Mouse and Keyboard | **Ferry at launch** |
|---|---|---|---|---|
| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
| Controller layouts | Buttons, joystick, gyrostick, grid editor, layout store | Customisable gamepad, physical controllers | Custom panels | Buttons, joystick, tilt stick, regions, sliders, grid editor, starter layouts, file sharing |
| Mac keys (Esc, F-keys, modifiers) | Single mapped keys | Full Mac keyboard, sticky modifiers | Keyboard | Key row with sticky modifiers, F-keys page |
| Keyboard opens on Mac text focus | No (top review asks for it) | Not listed | Not listed | **Yes** |
| Live screen | No | 1080p60 HEVC, single window, second display, PiP | Live screen view | Screen with zoom that follows the pointer, multi-display |
| Media and volume | Through mapped keys | Audio streaming | Volume, playback | Transport, volume, output, Now Playing for Music and Spotify |
| Apps | No | No | Launch or quit apps | Switch, launch, hide, quit |
| Mac Shortcuts | No | No | Shortcuts and scripts | Whole library, pin to layouts |
| Clipboard and files | No | Clipboard sync | Not listed | Clipboard both ways, send files to Mac |
| Siri, widgets, Live Activity | Not listed | Siri, Home Screen widget, Live Activity | Not listed | Siri and Action button at launch; Control Center and Live Activity in 1.x |
| Layout follows front app | No | Yes | Not listed | Yes |
| Away from home | Wi-Fi, cellular, USB cable | Paid relay | Same Wi-Fi only | Same network, Personal Hotspot, or a Tailscale address |
| Mac-side safety | Pairing code, block list | QR or PIN, red banner, history | Not listed | QR plus Mac approval, per-phone permissions, control pill, kill hotkey, history |
| Price | Free, Gold $14.99 or $0.99/month | Free locally, relay $2.99 or $19.99 | Free, Pro up to $39.99 | Decided at the release phase |

What this says:
- Ferry beats iKontroller outright. Its layout builder is matched control for control (section 6.11) and everything else is added.
- TouchNow is the strongest all-rounder and leads on streaming (single window, second display, audio). Ferry's edge over it is focus-following text input, apps, Shortcuts, per-phone permissions, and Ferry actions inside layouts. Streaming parity is 1.x work.
- Ferry types Unicode text, so Arabic, emoji and dictation work in apps that accept it; section 6.4 says which paths cover which apps.

## 4. Goals, non-goals and measures

**Goals**
1. Match every iKontroller 2.3 control (section 6.11), with tests.
2. Cover the everyday Mac beyond iKontroller: keyboard, screen, media, apps, system, Shortcuts, clipboard, Siri.
3. Feel local on the same Wi-Fi (targets below).
4. Safe by default: nothing controls the Mac without a pairing the owner approved at the Mac; each phone gets only the permissions the owner grants; the Mac always shows when it is being controlled, and the person at the Mac can always take over.
5. Loom-grade design on both apps.

**Non-goals for this build**
- Our own relay for reaching the Mac from outside the network.
- USB cable transport (kept as a later experiment, section 12).
- Windows, Linux, Android.
- Unlocking the login screen; typing into secure system sheets.
- A public layout store with accounts.
- Audio streaming, single-window streaming, phone as a second display.
- App Store or notarised distribution (the release phase, section 12).

**Measures.** Measured on the iPhone 15 Pro and the MacBook Air M4 on the home 5 GHz Wi-Fi, 3 m from the router, 10-minute runs.

| Measure | Target | Method |
|---|---|---|
| Input latency: touch timestamp on the phone to injection on the Mac | p50 ≤ 12 ms, p95 ≤ 30 ms | Phone and Mac clocks synchronised over the control channel (offset from round trips); each input carries its touch timestamp; Ferry Host logs injection time. Spot-checked once with a 240 fps video of the phone and the Mac screen. |
| Longest stall in a 10-minute run | ≤ 250 ms | Same log, with Continuity and AirDrop left on |
| Screen pipeline: capture on the Mac to display on the phone | p50 ≤ 80 ms, p95 ≤ 150 ms at 30 fps | Capture timestamps travel with frames; the phone records display time on the synchronised clock |
| Screen frame rate | 30 fps sustained; 60 fps when the link allows | Phone frame counter |
| Reconnect | ≤ 2 s after: phone unlock, app back to foreground, Wi-Fi off and on, Mac IP change, Mac wake | Timed in the device pass, 10 trials each |
| Held input released when the phone goes away | ≤ 1 s after the last heartbeat (configurable); at once when the app leaves the foreground | Probe app records key-up and button-up for each case in section 13 |
| Ferry Host idle cost | No phone: < 0.5% CPU. Phone connected, idle: < 1.5% CPU. Physical footprint < 80 MB. | Instruments, 30 minutes per state |

## 5. Principles

1. **The trackpad is home.** Everything else is one tap away and never under a moving finger.
2. **Typing sends characters.** Words arrive as text, so any language works where the app accepts it. Key codes are used for keys without a character and for games.
3. **The Mac decides.** Pairing approval, per-phone permissions, the pause hotkey and the control pill all live on the Mac. Local input always wins.
4. **Honest states.** When something cannot work here (no software volume on this output, a field that hides from Accessibility, Mac locked), Ferry says so and disables the control.
5. **One place per signal.** Connection state lives in one spot on each app. Rust appears only when something failed.
6. **Nothing leaves the room.** No accounts, no analytics, no cloud. Every byte between the devices is encrypted and authenticated.

## 6. Features

Tiers: **L** is Launch, built in this build and blocks Ferry's first version. **1.x** follows Launch. **Later** is planned beyond that.

### 6.1 Pairing, trust and permissions

| ID | Requirement | Tier |
|---|---|---|
| PAIR-1 | Ferry Host advertises itself by Bonjour only while running; it lists nothing about paired phones. The phone lists nearby Macs by computer name. | L |
| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
| PAIR-3 | The phone scans the QR, connects, proves it holds the token, and sends its name and public key. The Mac then shows "Eight wants to control this Mac" with the phone's key fingerprint and the permission switches (PAIR-6). Nothing is trusted until the owner clicks Allow at the Mac. | L |
| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
| PAIR-6 | Per-phone permissions, set at Allow time and changed in Settings: Pointer and keyboard (always on), Screen, Clipboard, Files, Shortcuts, Power (lock, sleep, restart, shut down), Apps (launch and quit). | L |
| PAIR-7 | Connection history on the Mac: phone, start, end, permissions used. Kept for 30 days. | L |
| PAIR-8 | A phone can be paired with several Macs and switch between them. | L |
| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used. | 1.x |

### 6.2 Connection and sessions

| ID | Requirement | Tier |
|---|---|---|
| CONN-1 | Bonjour discovery and direct connection on the local network, including Personal Hotspot. | L |
| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
| CONN-3 | Reconnect within 2 s without a tap after the cases in section 4. | L |
| CONN-4 | Heartbeat every 100 ms carrying the phone's full held-input state. Ferry Host releases everything a session holds 1 s after the last heartbeat, re-presses keys still held when a stalled link recovers, and releases at once when the app leaves the foreground. | L |
| CONN-5 | One phone in control at a time. A second paired phone asks to take over; the Mac shows the handoff in the pill. Each session releases only its own held input. | L |
| CONN-6 | Link quality from measured round trip and loss, shown as the shape of the connection dot (solid, ring, rust diamond) with a word next to it when not good. Diagnostics shows the numbers. | L |
| CONN-7 | When the Mac locks, logs out or switches user: Ferry Host releases input, stops the screen stream and refuses everything except media keys, volume, display sleep and sleep. The phone shows "Mac is locked". | L |
| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
| CONN-10 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
| CONN-11 | USB cable transport. | Later (experiment) |

### 6.3 Trackpad

| ID | Requirement | Tier |
|---|---|---|
| PAD-1 | One finger moves the pointer with an acceleration curve; speed adjustable. | L |
| PAD-2 | Tap to click; two-finger tap to right click; tap then hold and move to drag; drag lock option. Ferry Host sets click counts itself so double and triple clicks select words and lines. | L |
| PAD-3 | Two-finger scroll in pixels with scroll phases and momentum after release, following the Mac's natural scrolling setting. Horizontal scroll must not trigger Safari's back swipe by accident (tested). | L |
| PAD-4 | **Gesture shortcuts**: three-finger swipe up opens Mission Control, down App Exposé, left and right change Space. They are sent as the matching shortcuts or by opening Mission Control directly, can be turned off, and have buttons as a fallback. | L |
| PAD-5 | Pinch sends ⌘+ and ⌘− (app zoom). | 1.x |
| PAD-6 | Click and right-click buttons along the bottom of the pad (setting). | L |
| PAD-7 | Modifier keys (⌘ ⌥ ⌃ ⇧) at the top of the pad for ⌘-click and ⇧-click. | L |
| PAD-8 | Haptic tick on click and on drag start. | L |
| PAD-9 | **Relative pointer mode** for games and 3D apps that read normal mouse events: motion deltas without a cursor limit, with optional cursor recentring. Games that read raw hardware input are out of reach and listed as such. | L |
| PAD-10 | Landscape: the pad fills the screen and the mode bar becomes a rail on the trailing edge. | L |
| PAD-11 | The bottom screen edge defers system gestures, and three-finger iOS editing gestures are disabled on the pad, so iOS never steals a swipe. | L |

### 6.4 Keyboard

| ID | Requirement | Tier |
|---|---|---|
| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it has typed and sends only the difference, so autocorrect becomes backspaces plus the corrected word. Text being composed (marked text, dictation still revising) is sent only once committed. | L |
| KEY-2 | Three insertion paths, chosen per character and per app: key codes for characters on the Mac's current keyboard layout (best for Terminal and games); Unicode events for everything else (Arabic, emoji); and a paste path (pasteboard then ⌘V, previous clipboard restored) that the user can turn on for apps that ignore Unicode events. The app matrix in section 13 records which path each tested app needs. | L |
| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |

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

### 6.7 Apps and windows

| ID | Requirement | Tier |
|---|---|---|
| APP-1 | Running apps with icons, front app first; tap to switch; hide; quit; force quit with confirmation on the phone. | L |
| APP-2 | Launch any installed app, with search and pinned favourites. | L |
| APP-3 | Open a link on the Mac: http and https open directly; other schemes ask on the Mac first. | L |
| APP-4 | Mission Control, App Exposé, Show Desktop and Space switching as buttons. | L |
| APP-5 | Windows of the front app: bring forward, minimise, close, full screen; tile left, right, full. | 1.x |

### 6.8 System

| ID | Requirement | Tier |
|---|---|---|
| SYS-1 | Lock the Mac. Success is reported only once the session reads as locked. | L |
| SYS-2 | Turn the display off. Sleep the Mac (power management call, then CONN-8). | L |
| SYS-3 | Restart and shut down, each confirmed on the phone; open documents may still stop it on the Mac, and the phone says so. | L |
| SYS-4 | Keep the Mac awake while a switch is on (power assertion, released when the session ends). | L |
| SYS-5 | Battery level and charging state for laptops. | L |
| SYS-6 | Light and dark appearance switch. | 1.x |
| SYS-7 | Screenshot of the Mac sent to the phone. | 1.x |

### 6.9 Mac Shortcuts

| ID | Requirement | Tier |
|---|---|---|
| SC-1 | List the Shortcuts library by stable identifier, run a shortcut with optional text input, show its text output. Shortcuts that wait for Mac-side input time out after 60 s and say so; the phone can cancel. Input and output are size-capped. | L |
| SC-2 | Pin shortcuts; pinned shortcuts can be placed on layouts. | L |

### 6.10 Clipboard and files

| ID | Requirement | Tier |
|---|---|---|
| CLIP-1 | Paste to Mac: the phone's clipboard (text, link, image) through the system paste button, so iOS never shows a paste prompt. | L |
| CLIP-2 | Copy from Mac: the Mac's clipboard to the phone. | L |
| FILE-1 | Send photos and files to the Mac's Downloads folder with progress, on a separate bulk channel; names sanitised, never overwriting, marked as downloaded from elsewhere, size-capped by a setting (default 2 GB). | L |
| FILE-2 | Browse Mac folders and fetch a file. | Later |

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

### 6.12 Siri and the system

| ID | Requirement | Tier |
|---|---|---|
| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. | L |
| INT-2 | The phone stays awake in Screen and Layouts, and in Media while something plays. | L |
| INT-3 | Control Center controls and a Live Activity with media controls. | 1.x (needs an extension; checked against the free account's limits first) |

### 6.13 Ferry Host (Mac)

| ID | Requirement | Tier |
|---|---|---|
| HOST-1 | Menu bar app with no Dock icon: status, Pair a phone, Pause control, phones, permissions, Settings, Quit. | L |
| HOST-2 | First run walks through Accessibility (checked two ways: posting events and reading other apps), Screen Recording, and Automation for System Events, Music and Spotify, each with its live state. Local Network has no status call, so Ferry Host reports what it observes (listening, refused). Revoked permissions are noticed and shown. | L |
| HOST-3 | **Control pill**, always on while a phone is in control: floats at the top centre over every Space and full-screen app, names the phone and what it is using (pointer, screen), with Stop. | L |
| HOST-4 | **Pause hotkey** ⌃⌥⌘P pauses and resumes control from the Mac keyboard. | L |
| HOST-5 | **Local input wins.** When the Mac's own keyboard, mouse or trackpad is used, phone input pauses for 2 s. | L |
| HOST-6 | Start at login. | L |
| HOST-7 | Settings: phones (permissions, forget, block), history, start at login, pointer speed. | L |
| HOST-8 | Sends the front app's identity to the phone when it changes (for LAY-18 and KEY-4). | L |
| HOST-9 | Hardened runtime and outside the App Sandbox (the sandbox forbids controlling other apps). Signed with the same Apple Development identity on every build, so macOS keeps its permission grants across rebuilds. | L |

### 6.14 Ferry on the phone: settings

Pointer speed, scroll speed, tap to click, drag lock, haptics, gesture shortcuts on or off, Follow focus mode and per-app list, autocorrect, paste path per app, screen quality, appearance (Paper, Night, follow system), paired Macs (rename, forget), Diagnostics (round trip, loss, input latency, frame rate, log export), About. Tier L.

## 7. Screens

Sketched in `docs/design/ferry-screens.html`.

**iPhone and iPad**
1. Welcome.
2. Find your Mac: nearby Macs, Scan the code, Add by address.
3. Scan: camera with the QR frame; then "Waiting for Allow on the Mac".
4. Pad: the weave as the touch surface, modifier keys on top, click buttons at the bottom.
5. Keyboard: key row pages and shortcut strip over the iOS keyboard, with "Typing into Notes · new note".
6. Screen: picture above a trackpad in portrait; full screen in landscape; Touch or Trackpad switch; zoom; display and quality.
7. Media: Now Playing, transport, volume, output, brightness.
8. Apps: search, open now (swipe for Hide and Quit), pinned.
9. Layouts: play (with the floating exit button), list, editor with inspector.
10. More (sheet from the top band): system tiles, Shortcuts, clipboard and files, Settings.
11. Mac switcher (from the Mac name).

**Bottom bar.** Pad, Screen, Media, Apps, Layouts, and the Keys key at the end. It is a custom bar in Ferry's style (not the system tab bar). In landscape it becomes a rail on the trailing edge; in a playing layout it hides behind the floating exit button.

**Top band.** The Mac name with the connection dot (opens the Mac switcher) and More.

**Mac**
1. Menu.
2. Control pill.
3. Pair a phone: QR, then the Allow sheet with the phone's name, key fingerprint and permission switches.
4. First run.
5. Settings: phones, history, general.

## 8. Design: Loom's contract on native

Taken as is from Loom's `DESIGN.md`:
- **Tokens.** `paper #F6F3EB`, `paper-2 #FBF9F4`, `ink #284734`, `ink-2 #1F3328`, `sage #8FA394`, `rule #DAD5C8`, `tint-1 #E3E7DF`, `tint-2 #C9D3CA`, `tint-3 #A9B8AC`, `rust #9C4A2E` (failures only), pressed ink `#1f3a2a`, and alpha versions of these. Nothing else.
- **Type.** Thmanyah Serif Display Light for titles; Thmanyah Sans 400 and 500 for everything else; SF Mono only for addresses and Diagnostics. Loom's size table, in points, scaled with Dynamic Type on list and text screens.
- **The weave.** The dot weave at 22 pt is the trackpad surface and the page ground. The mark's thread draw is the only working indicator. No spinners.
- **Shape.** 2 pt corners on cards, buttons, keys and bars.
- **Glass.** Floating panels use paper at 92 percent with an 8 pt blur.
- **Motion.** Structural moves on `(.22, .8, .2, 1)` over 0.34 s; feedback 0.15 s. Reduce Motion stops all of it.
- **Calm.** Connection state only in the top band (phone) and the menu bar mark and pill (Mac). One pill per row. Secondary controls stay quiet.
- **Copy.** Short declarative sentences; buttons say the action; no exclamation marks, no em-dashes, no "AI".
- **Accessibility.** A visible ink focus ring; every icon button labelled; `sage` never carries text someone must read to act.

Where Ferry goes past the contract:
- **Night**, built only from tokens: ground `ink-2`, raised surfaces `ink`, text `paper`, quiet text `sage`, lines paper at 14 percent. Failures are paper text on a rust fill (contrast 5.5:1), because rust text on ink-2 is unreadable.
- **The Ferry mark**: two small woven squares, the phone and the Mac, joined by one thread. Loom's thread language, its own shape, so Ferry is never mistaken for Loom.
- **Key caps** get an ink edge at 45 percent, because tint-on-paper caps have almost no contrast.
- **The connection dot** carries its state in its shape (solid, ring, rust diamond, pale for asleep) with a word when not good, so colour is never the only signal.
- **iOS's own glass** shows on the system keyboard and sheets; Ferry's own bars and panels use Loom's glass.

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
- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. That gives mutual authentication, forward secrecy and encrypted frames, built from CryptoKit's X25519, ChaChaPoly, SHA-256 and HKDF. The implementation must pass the published Noise test vectors before anything uses it.
- **Pairing** uses the same handshake with the Mac key from the QR code; the first payload carries the one-time token, the phone's name and model. The token is checked in constant time, used once, and expires in 2 minutes; the Mac still requires Allow.
- **Channel binding.** After the control handshake, Ferry Host issues a random 32-byte session token over the encrypted channel. The video and bulk handshakes carry it in their first payload, with their role, so they are bound to that session.
- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs.

**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.

**Input injection.** CGEvent through a private event source: pointer moves with deltas, buttons with click state, scroll in pixels with phases and momentum, keys by code with host-generated repeat, Unicode text events, media and brightness through system-defined events. Volume and output through Core Audio, after probing what the device exposes.

**Focus watcher.** One Accessibility observer per front app, recreated on every app switch with an immediate query; debounced; calls time out; roles and subroles classified; secure fields excluded. Chrome and Electron apps may need their accessibility switched on; tested in the matrix.

**Screen.** ScreenCaptureKit stream of the chosen display (or a region of it while zoomed), at most two frames in flight with the phone acknowledging each, frames dropped before encoding when the phone falls behind, a keyframe on request or after loss, parameter sets sent with every keyframe. The phone decodes into `AVSampleBufferDisplayLayer`.

**Apps.** `NSWorkspace` for running and installed apps and their icons.

**System.** Lock by the system lock shortcut, confirmed by reading the session state; display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.

**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.

**Local input wins.** Ferry Host watches seconds since the last hardware input event (no extra permission needed) and pauses phone input for 2 s after local activity.

**On the phone.** Paired Macs and keys in the Keychain; layouts as JSON in Documents; settings in `UserDefaults`.

## 10. Quality bar

- Latency, frame rate, reconnect and release targets in section 4.
- **Privacy.** No accounts, analytics or third-party SDKs.
- **Accessibility.** VoiceOver labels on every control, Dynamic Type on list and text screens, Reduce Motion honoured.
- **Languages.** English and Arabic. Arabic mirrors lists, menus and text; the pad, key row and layouts keep their physical geometry.
- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.

## 11. Constraints and risks

| Risk | Effect | Plan |
|---|---|---|
| Free developer account | iPhone builds expire after 7 days; 10 App IDs a week; 3 apps per device; no App Store, no notarisation | Ferry uses one App ID and no extensions at Launch. Reinstall by cable when it expires. Public release needs the paid account (section 12). |
| macOS permissions | Ferry Host can do nothing until Accessibility and Screen Recording are granted | First run with live checks; same signing identity on every build so grants survive. Hatim grants them once. |
| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |
| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
| Accessibility in browsers and Electron | Follow focus may not see their fields | Matrix tests; Ask mode and the Keys button always work. |
| Now Playing on recent macOS | The system Now Playing interface is closed to third-party apps | Media keys everywhere; Music and Spotify details through their scripting. |
| Secure input on the Mac | Password fields turn on secure input | Follow focus ignores secure fields; whether typing reaches them is tested and documented. |
| Testing drives the real Mac | Automated input moves Hatim's real pointer and keyboard | Input tests run in short, announced windows against the probe app. |
| Own Noise implementation | A crypto mistake would undo pairing and sessions | Only standard primitives from CryptoKit; must pass published test vectors; fuzzed; reviewed by Codex. |

## 12. Milestones

Every milestone ends with a run on the real apps, the iPhone included from M1, my review and a Codex review of the code.

| # | Scope | Exit test |
|---|---|---|
| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (test vectors), schema, framing, in-memory transport, fault injector; tokens, fonts and the mark in both apps; `make build test` | Both apps build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors and fuzzing |
| M1 | Bonjour, QR pairing with Allow, sessions with heartbeat and release, reconnect, policy; the Pad (PAD rows), Ferry Host menu, pill, pause hotkey, local input wins | Simulator and iPhone each pair with the real Ferry Host; swipes move the real pointer by the expected amount; clicks, double clicks and scrolls arrive at the probe; every release case in section 13 passes |
| M2 | Keyboard (KEY L rows), Follow focus | Typed English, Arabic, emoji and a dictated sentence arrive intact at the probe's text view and web page; the app matrix is filled in; focus opens the phone keyboard in the matrix apps |
| M3 | Media, apps, system, Shortcuts, clipboard, files, App Intents | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state, a test Shortcut's output, the pasteboard, the received file's bytes |
| M4 | Screen (SCR L rows) | The phone shows the Mac display; touches hit known targets in the probe on each display arrangement available; frame rate and pipeline latency recorded |
| M5 | Layouts (LAY L rows), starter layouts, import and export | Five held controls at once arrive as five held keys in the probe; joystick diagonals, tilt, repeat and per-app switching verified |
| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
| Release phase | Paid account, Developer ID signing and notarisation, host updates, TestFlight, persistent-capture entitlement request, pricing | Decided with Hatim |
| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |

## 13. Test plan

- **Real apps, real devices.** End-to-end runs use the built Ferry Host and the built iOS app, in the simulator and on the iPhone from M1.
- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
- **Ferry Probe** (a Mac test app, never shipped) records what really arrives: an AppKit text view with input methods, a web page logging keydown, input and wheel events with phases, click targets with coordinates, a GameController mouse reader, and a key-hold log. It is the independent witness.
- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
- **App matrix** for typing and Follow focus: TextEdit, Notes, Safari (address bar and a web form), Chrome, Terminal, Xcode, VS Code or Slack, Spotlight, Finder rename, a password field. Recorded: insertion path needed, Follow focus hit, false opens.
- **Simulator** driven with idb (`describe-all`, `tap`, `swipe`, `text`). It cannot do multi-touch, gyroscope, dictation, haptics or real Wi-Fi, so those run on the iPhone.

## 14. Open questions for Hatim

1. **Distribution.** Personal first, App Store later? This sets when the paid account is worth it.
2. **Desktop folder colour.** Teal (personal) or red (commercial venture).
3. **The mark.** Two woven squares joined by one thread (sketch), or another direction.

## Appendix A. Review log

### Round 1 (2026-10-10): Claude, a fresh-eyes reviewer, Codex

Raw reviews: `docs/reviews/round1-codex.md`, `docs/reviews/round1-fresh.md`.

**Accepted and changed**
- Pairing could be broken offline because a six-digit code became the key (all three reviewers). Now QR pairing with a 128-bit one-time token and the Mac's public key, plus Allow at the Mac; code comparison moved to 1.x.
- Plain TLS-PSK lacked forward secrecy and is a legacy corner of Network.framework (fresh, Codex). Now Noise IK with long-term keys per device.
- Control and video connections were not bound to one session (Codex). Session token in every secondary handshake.
- No Mac-side approval, no per-phone permissions, sessions survived lock, destructive commands could replay, concurrent phones undefined (Codex). PAIR-3, PAIR-6, CONN-5, CONN-7, CONN-9.
- Keychain lifecycle undefined (Codex). PAIR-4.
- Indicator optional and hotkey P1, while the menu bar cannot be clicked when someone else drives the pointer (fresh, Codex). Pill always on, hotkey at Launch, local input wins.
- usbmuxd is private and iKontroller's cable mode is likely plain networking (fresh, Codex). USB moved to an experiment; Personal Hotspot covered as a normal network.
- Unicode events are ignored by some apps; autocorrect and dictation revise text (fresh, Codex). Shadow buffer diff, committed text only, three insertion paths, an app matrix.
- Follow focus too optimistic (fresh, Codex). Explicit rules, matrix tests, per-app off.
- Relative mode overclaimed for games; key repeat and click counts missing (fresh, Codex). PAD-9 scoped, KEY-7, PAD-2.
- "Real trackpad gestures" was untrue (Codex). Renamed gesture shortcuts with buttons as fallback.
- Dropping encoded frames breaks the stream; zoom on a downscaled stream blurs; coordinates across displays undefined (fresh, Codex). Drop before encoding, acknowledgements, keyframes on request, region capture while zoomed, display geometry in each stream, multi-display at Launch.
- Portrait screen too small to tap (fresh). Picture above a trackpad by default on iPhone.
- Heartbeat at 500 ms would release a held key during ordinary Wi-Fi stalls (fresh). 100 ms heartbeat with full held state, 1 s release, re-press on recovery, immediate release on background.
- Volume and brightness are not universal; sleep via `pmset` weaker than the power call; Shortcuts CLI needs timeouts and identifiers (fresh, Codex). Probing, honest disabled states, MED-2, MED-3, SYS-2, SC-1.
- Free account limits incomplete; distribution undecided; Mac App Store impossible for this host (Codex). Section 11, HOST-9, Release phase.
- P0 and P1 both shipped, so the tiers meant nothing; security items were P1 (Codex). Tiers are now Launch, 1.x, Later; QR, history, hotkey and pill are Launch.
- The daily couch and helper flow needed Siri and fewer taps (fresh). App Intents at Launch; Control Center and Live Activity in 1.x after the extension check.
- Mode bar put the keyboard at the top; landscape undefined; layouts had no way out; modifiers missing for ⌘-click (fresh). Keys key in the bottom bar, landscape rail, floating exit button at Launch, PAD-7, PAD-11.
- Night contrast failures and a colour-only connection dot (fresh). Paper on rust, inked key edges, shaped dot states.
- Competitor table stale and overclaiming (Codex). Rewritten from the saved pages, with TouchNow's full list.
- Measures were proxies (fresh, Codex). Clock-synchronised input latency, capture-to-display pipeline latency, longest stall, named reconnect triggers, idle cost split by state.
- Simulator-only exit tests would miss multi-touch, dictation, gyroscope and real Wi-Fi (fresh). The iPhone joins from M1.
- Tests need determinism (Codex). In-memory transport, fault injector, fuzzing, alongside the real-app runs.
- Layout parity was a list of nouns (Codex). Chording, dead zones, diagonals, repeat, undo, duplicate, locking, starter layouts, per-app switching all at Launch.
- Edit on phone could destroy content (Codex). Moved to 1.x with plain-field and revision rules.
- Deployment matrix too wide to test (fresh, Codex). Targets iOS 18 and macOS 15, tested on 26.5 only, stated plainly.

**Disagreed, with reasons**
- *Codex: use mutual TLS 1.3 with certificates instead of a custom handshake.* Generating and importing self-signed identities on iOS without third-party code is heavy and easy to get wrong. Noise IK is a published, widely deployed protocol (WireGuard and WhatsApp use the Noise framework) built from three CryptoKit primitives, and its correctness can be checked against published test vectors. The risk is our own implementation; the vectors, fuzzing and code review address it.
- *Codex: use a PAKE for code pairing.* CryptoKit has none, and adding one means third-party crypto. QR pairing carries a high-entropy secret and needs no PAKE; code comparison at 1.x uses a commit-then-reveal exchange and asks the user to compare on both screens.
- *Codex: cut apps, Shortcuts, clipboard pull, manual address, keep awake and Ferry actions from Launch.* Hatim asked for the whole Mac from the phone, and these are among the cheapest features to build (`NSWorkspace`, the `shortcuts` tool, the pasteboard). They are also what separates Ferry from iKontroller. They stay, behind per-phone permissions.
- *Codex: split Ferry Host into a sandboxed network broker and a privileged service over XPC.* Right for a public product, too heavy for this build. The decoder is bounded and fuzzed, and every command passes one policy check. The split is listed for the release phase.
- *Codex: require Mac-side confirmation at first use of screen, clipboard, files, Shortcuts and power.* With per-phone permission switches granted at Allow time and the control pill naming what is in use, a second confirmation per feature adds friction for the owner without adding much safety. Kept as a possible setting.
- *Codex: 10,000 fault-injection cycles and named Intel hardware.* The fault injector runs thousands of cycles in unit tests cheaply; on-device runs use the named cases in section 13. There is no Intel Mac to test on.
- *Fresh reviewer: default Follow focus to Ask.* The automatic keyboard is the feature iKontroller's users asked for. The rules in KEY-4 (focus changes only, debounce, never reopen for the same field, per-app off) handle editors that keep a field focused. If the matrix shows a high false-open rate, the default changes.
# PRD review

Verdict up front: the concept is strong, but this PRD is not ready to build. Its pairing design is insecure, its distribution assumptions are incompatible with the Mac host’s capabilities, several platform claims are overstated, and “v1” is roughly three releases of work.

I reviewed the [PRD](/Users/hatim/Desktop/ferry/docs/PRD.md:1) against the macOS 26.5 SDK in Xcode 26.6 and current Apple documentation.

## 1. Wrong or risky technical claims

1. **major — Network.framework TLS-PSK is a legacy corner, not Apple’s current peer-to-peer pattern.** Apple says TLS-PSK works only with the old `NWConnection` API, not TLS 1.3 or QUIC. Current guidance uses authenticated identities and certificate validation. The claim at [PRD line 312](/Users/hatim/Desktop/ferry/docs/PRD.md:312) is misleading. [Apple’s current guidance](https://developer.apple.com/documentation/technotes/tn3213-moving-from-multipeer-connectivity-to-network-framework?language=obj_5).  
   **Fix:** Use TLS 1.3 with per-device identities, certificate/public-key pinning and mutual authentication. Do not base the production architecture on TLS-PSK.

2. **blocker — HKDF does not turn a six-digit code into a secure TLS key.** The PIN has at most one million possibilities. A captured TLS-PSK handshake permits offline guessing; adding the Mac’s public identity to HKDF adds no entropy. Low-entropy PSKs require a PAKE. [RFC 9257](https://www.rfc-editor.org/rfc/rfc9257.html).  
   **Fix:** Use an audited SPAKE2+/OPAQUE-style pairing exchange with explicit transcript confirmation. For QR pairing, embed a random 128-bit bootstrap secret and the Mac identity fingerprint—not the six-digit PIN.

3. **major — “Unicode text just works everywhere” is false.** Apple explicitly warns that applications may ignore the Unicode string attached to a `CGEvent` and translate the virtual keycode themselves. Terminals, games, Java apps, Electron apps, secure fields and IME-heavy text are separate cases. [Apple documentation](https://developer.apple.com/documentation/coregraphics/cgevent/keyboardsetunicodestring%28stringlength%3Aunicodestring%3A%29).  
   **Fix:** Define three tested insertion paths: Unicode `CGEvent`, AX selected-text insertion for supported fields, and an opt-in pasteboard fallback. Publish an app/input matrix for Arabic, emoji sequences, dead keys, terminals and secure fields.

4. **major — input injection requires more than one vague “Accessibility” check.** `CGEvent` posting has `CGPreflightPostEventAccess`; AX access uses `AXIsProcessTrusted`. On macOS 26 these can behave as distinct authorization paths. A Mac App Store sandbox also conflicts with controlling other apps. Apple lists assistive AX control, arbitrary Apple events and terminating apps as sandbox-forbidden activities. [App Sandbox restrictions](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox).  
   **Fix:** Check AX and post-event authorization separately, react to revocation, and commit to direct Mac distribution.

5. **major — PAD-8 is not “raw motion.”** Mouse deltas inside a `CGEvent` are still WindowServer synthetic events. Games reading IOHID/raw-device input can ignore them, and camera movement can hit screen edges. A real virtual HID requires Apple’s managed virtual-HID entitlement. [Virtual HID entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.driverkit.family.hid.virtual.device?language=objc).  
   **Fix:** Rename this “relative Quartz pointer mode,” document compatible game classes, implement cursor recentering, and test named games. Do not promise universal game support. A virtual-HID edition would be a separate, paid-program project.

6. **major — “real trackpad gestures” is dishonest.** The PRD later admits that three-finger swipes and pinch are keyboard shortcuts, not gestures. `⌘+` is app zoom, not pinch semantics, and Mission Control shortcuts can be remapped or disabled.  
   **Fix:** Call them “gesture shortcuts,” query/configure the actual configured shortcuts where possible, provide buttons as a fallback, and remove “real trackpad gestures” from the comparison table.

7. **major — ScreenCaptureKit permission and product classification are unresolved.** Apple now recommends `SCContentSharingPicker`; it also provides a managed Persistent Content Capture entitlement specifically for VNC apps. Ferry is plainly VNC-like. [Persistent Content Capture](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.persistent-content-capture?changes=_7&language=objc).  
   **Fix:** Decide whether Ferry is strictly user-initiated, on-demand screen capture or needs the VNC entitlement. Prototype both on macOS 26 before committing. Include grant, denial, revocation, app-restart and protected-content behavior in the PRD.

8. **blocker — dropping arbitrary encoded H.264 frames corrupts the dependency chain.** “Keep only the newest frame when the socket backs up” works before encoding, not after arbitrary P-frames have entered the stream. The decoder cannot use a P-frame whose reference was discarded.  
   **Fix:** Configure VideoToolbox for low latency and no B-frames, bound the pre-encode queue, drop before encoding, and reset the GOP/request an IDR whenever encoded output is discarded. Define SPS/PPS transport, timestamps and decoder reset behavior. Apple provides a specific [low-latency encoding configuration](https://developer.apple.com/documentation/videotoolbox/encoding-video-for-low-latency-conferencing).

9. **major — native-display H.264 is underspecified.** A 5K/6K display may exceed the chosen hardware encoder’s supported dimensions or target bandwidth. Hardware encoding is not established merely by using VideoToolbox.  
   **Fix:** Negotiate resolution, codec and frame rate; query whether the selected encoder is hardware-backed; scale before encoding; use even dimensions; define SDR color conversion; and specify a software/failure fallback.

10. **major — direct-touch coordinate conversion is missing.** ScreenCaptureKit reports content rectangles, logical-point source rectangles, output pixels and scale factors separately. Multiple displays may have negative global coordinates and different scale factors.  
    **Fix:** Put the complete display ID, global point bounds, stream content rect, pixel dimensions and scale factor in each stream configuration message. Add round-trip corner/centre tests on mixed-DPI and vertically arranged displays.

11. **blocker — `usbmuxd` is not a supported third-party transport contract.** It is an undocumented daemon/protocol used by Apple development and device-management tooling. The plan assumes arbitrary app-port forwarding, device trust, foreground lifetime and compatibility across iOS releases without proving any of them.  
    **Fix:** Remove USB from v1. Treat it as an experimental spike after LAN works. Prefer Network.framework peer-to-peer Wi‑Fi; only advertise USB if a real-device prototype survives lock, reconnect and App Store review constraints.

12. **major — the AX focus watcher is too optimistic.** An `AXObserver` observes one process, so it must be recreated on every front-app change. Notifications can be unsupported or delayed, apps can return `kAXErrorCannotComplete`, and many web/rich editors do not expose a simple settable `AXValue`. [AX observer model](https://developer.apple.com/documentation/applicationservices/axnotificationconstants_h?changes=__3).  
    **Fix:** Immediately query focus after every app switch, install one observer per front process, debounce events, classify role/subrole/settable attributes, time out AX calls, and expose “unsupported in this field.”

13. **major — KEY-4 can destroy user content.** Replacing a field’s entire AX value can lose rich text, selections, undo history or concurrent edits. “Text-capable element” is not a sufficient contract.  
    **Fix:** Limit Edit on Phone to plain `AXTextField`/approved `AXTextArea` cases with a revision token and selection range. Make it P2 until tested. Never read or replace secure fields.

14. **major — media and brightness events are best-effort, not universal.** Synthetic system-defined media events are not guaranteed to reach “whatever app is playing.” Display-brightness events normally affect supported built-in/Apple displays, not arbitrary external monitors.  
    **Fix:** Specify supported devices and apps. Report “unsupported” rather than pretending success. Treat external-monitor brightness as a separate DDC feature, likely post-v1.

15. **major — Core Audio has no universal “real output volume.”** Some HDMI, USB, aggregate and digital devices expose no settable master volume or mute; others expose per-channel controls. Apple explicitly says not every device supports master or channel volume. [Apple Core Audio note](https://developer.apple.com/library/archive/qa/qa1016/_index.html).  
    **Fix:** Probe virtual-main, main and channel controls for settable state; subscribe to device and property changes; disable the slider with an explanation when unsupported. Define whether Ferry changes default output, system-effects output, or both.

16. **major — the lock/sleep implementation chooses weaker mechanisms than available APIs.** `pmset` is an external CLI. macOS exposes `IOPMSleepSystem` for the console user and IOPM assertions for keep-awake. A lock shortcut is synthetic and needs verification; restart/shutdown through System Events adds Automation permission and can encounter unsaved-document UI. [IOPMSleepSystem](https://developer.apple.com/documentation/iokit/1557121-iopmsleepsystem).  
    **Fix:** Use `IOPMSleepSystem` for system sleep and IOPM assertions for awake state. Keep display sleep and lock behind tested adapters. Define success only after observing the resulting workspace/session state.

17. **major — the Shortcuts CLI exists, but SC-1 overpromises it.** Input is file-based, output may be text or another type, and a shortcut that asks for input pauses waiting for Mac UI. Apple recommends command-line shortcuts that do not show alerts or ask for input. [Apple Shortcuts CLI guide](https://support.apple.com/en-au/guide/shortcuts-mac/apd455c82f02/mac).  
    **Fix:** List with stable identifiers, not names; support only noninteractive shortcuts; run with a timeout and cancellation; cap input/output; return typed file output or a structured error.

18. **blocker — the free-signing analysis is incomplete.** A Personal Team is limited to ten App IDs, three devices, three apps per device and seven-day profiles. It cannot distribute through the App Store or notarize a Mac product. Managed VNC/virtual-HID capabilities are also not a free-account plan. [Apple account limits](https://developer.apple.com/help/account/basics/about-your-developer-account).  
    **Fix:** State clearly that free signing supports only a personal prototype. A shippable Ferry requires paid membership, iOS App Store/TestFlight distribution, Developer ID signing and notarization for the Mac host.

19. **minor — Local Network “live check” is not generally available.** macOS Local Network privacy begins at macOS 15, not 14, and Apple does not provide a simple overall authorization-status API. Bonjour failures must drive the UI. [TN3179](https://developer.apple.com/documentation/Technotes/tn3179-understanding-local-network-privacy?changes=l__4_5&language=objc).  
    **Fix:** Make this onboarding step conditional on OS version and show observed states such as browsing, policy-denied, empty and functioning—not a fabricated permission checkbox.

## 2. Security holes in pairing and sessions

20. **blocker — pairing has no explicit Mac-side approval.** A phone asks, the Mac displays a code, and possession of the code completes pairing. That does not prove the owner approved that specific phone; the phone name is attacker-controlled.  
    **Fix:** Require an explicit Mac click showing the phone name, device key fingerprint and requested capabilities. Require final confirmation on both devices after cryptographic key confirmation.

21. **major — the retry policy is trivially resettable.** “Five wrong codes end the attempt” says nothing about starting another attempt, parallel attempts or distributed attempts. It also permits pairing-window spam.  
    **Fix:** Pairing must be disabled by default, activated locally for 60–120 seconds, limited globally and per source, and protected by exponential cooldown persisted across relaunches.

22. **major — the blocked-list promise is impossible as written.** After a phone’s secret is deleted, Ferry has no reliable identity with which to recognize a reinstalled or reset phone. Names and device IDs supplied before authentication are spoofable.  
    **Fix:** Define “blocked” as revocation of a known public key. A device with a new key may pair only during a new locally initiated pairing window. Do not promise permanent hardware blocking.

23. **major — credential lifecycle is absent.** There is no keychain accessibility class, synchronisation policy, rotation, backup/restore behavior or identity-change handling.  
    **Fix:** Store non-synchronizing, this-device-only credentials; use independent device keypairs; record creation and last-use times; support rotation and atomic revocation; fail closed if either peer’s identity changes.

24. **blocker — the control and video connections are not cryptographically bound to one session.** Reusing the same device PSK does not establish that two independently accepted sockets belong to the same connection or even have the intended roles.  
    **Fix:** After one authenticated control handshake, issue a short-lived random session ID and channel tokens derived from both handshake transcripts. Bind device ID, session ID, channel role, protocol version and nonces.

25. **major — reconnect semantics can replay destructive commands.** TLS protects a connection, but the application protocol says nothing about duplicate requests across reconnects. A retry could run a Shortcut, paste a file, force-quit or shut down twice.  
    **Fix:** Give commands monotonic sequence numbers and unique request IDs. Define which operations are idempotent and maintain a bounded duplicate-response cache per session. Disable TLS early data.

26. **major — concurrent controllers and input ownership are undefined.** Two phones can hold the same modifier or mouse button, and one disconnecting could release another phone’s state.  
    **Fix:** Permit one active controller by default. Track every held input by session, release only that session’s state, and require a visible Mac-side handoff to replace the active controller.

27. **blocker — sessions do not terminate on lock or user switching.** Locking the Mac while Ferry retains screen, clipboard, Shortcut and input authority is a serious security failure.  
    **Fix:** On screen lock, logout, fast-user switch or screen-saver lock: release all input, stop capture, invalidate session tokens and stop sensitive commands. Require a newly unlocked console session before reconnecting.

28. **blocker — a paired phone receives undifferentiated total authority.** Screen capture, clipboard exfiltration, file writes, force quit, custom URL schemes, shutdown and “run any Shortcut” are not equivalent permissions. A Shortcut may send messages, delete files or execute scripts.  
    **Fix:** Add per-phone capability grants controlled on the Mac. Require local confirmation for first screen access, clipboard pull, file receipt, Shortcuts and power actions. Allow “trackpad and keyboard only.”

29. **major — file, clipboard and URL inputs lack defensive limits.** No maximum frame/file/image size, filename sanitisation, collision policy, disk-space check, decompression limit or URL-scheme policy exists.  
    **Fix:** Bound every length before allocation; stream files into an isolated temporary directory; sanitize names; use exclusive creation; quarantine received files; allow `http`/`https` by default; require confirmation for other schemes.

30. **major — the control indicator contradicts the safety goal.** The PRD says the Mac “always shows” control, but makes the only prominent pill optional. The menu bar can be hidden in full screen.  
    **Fix:** Make an always-on-top, all-Spaces control indicator mandatory during input or capture. Show the phone and active capabilities, and include Stop. Promote the global kill hotkey to P0.

31. **major — manual-address mode silently widens the threat surface.** A listener that supports “any routable address” likely binds to every interface, including hostile networks, while pairing remains remotely triggerable.  
    **Fix:** Separate discovery from listening. Pair only during local pairing mode; reject unauthenticated requests otherwise; display the interface used; prefer LAN/Tailscale paths; never configure port forwarding automatically.

## 3. Missing product features

32. **major — the competitor table is materially stale despite citing the saved pages.** The saved [TouchNow snapshot](/Users/hatim/Desktop/ferry/docs/research/id6790185433.html:33) advertises physical controllers, single-window streaming, second-display mode, PiP, Live Activity, audio streaming, Wake-on-LAN and multi-display switching. Ferry places several of those in P2 or explicitly excludes them.  
    **Fix:** Rewrite the table from the saved evidence and maintain a dated capability/test matrix. Ferry currently has specific differentiators, not overall feature leadership.

33. **major — “control everything” is an indefensible promise.** Ferry cannot control FileVault/login, admin authentication sheets, protected video, unsupported AX apps, raw-HID-only games, every external monitor, or arbitrary secure fields.  
    **Fix:** Position it as “control your everyday Mac from your phone,” and publish explicit limitations in the PRD and onboarding.

34. **major — the game-controller model is not good enough to claim iKontroller parity.** Missing requirements include simultaneous multitouch/chording, key-down duration, repeat, per-control dead zones, diagonal policy, joystick cancellation, orientation locking, haptic state, editor undo/redo, duplication, labels/icons and control locking.  
    **Fix:** Add these to the parity matrix and test them with at least four simultaneous touches. “A joystick fires four keys” is an implementation fragment, not a controller requirement.

35. **major — Ferry lacks a launch-ready layout experience.** Starter layouts, import/export and automatic per-app switching—the pieces that make layouts useful without an hour of setup—are P1.  
    **Fix:** Ship polished Presentation, Media and WASD layouts; import/export; duplicate/edit; and per-app activation as release blockers. The blank editor is not a competitive product.

36. **major — the couch job is not delivered.** The job says scrub and pick the next video, but seek is P2 and no queue/content selection exists. “Next track” is not “pick the next video.”  
    **Fix:** Either narrow the couch job to transport/volume/search or promote Now Playing, position/seek and supported-app browsing to P0 with a named support matrix.

37. **major — the presenter job is shallow.** Next, previous and black-screen shortcuts are not specified, nor are timer, notes, laser pointer/highlight, accidental-tap protection or presentation-app compatibility.  
    **Fix:** Define a Presentation mode for Keynote, PowerPoint and browser slides with explicit bindings, timer, black screen, pointer and presenter lock.

38. **major — the screen remote is missing expected fundamentals.** Multi-display selection is not optional for a direct-touch remote. It also lacks cursor shape/state, scaling mode, display rotation handling, protected-content messaging and clipboard-assisted drag/drop.  
    **Fix:** Make multi-display P0 and specify the rest. Add single-window streaming soon after launch; it is already standard in the strongest competitor.

39. **major — remote availability is too weak for the “helper” story.** Manual Tailscale addressing, no Wake-on-LAN until P2, and no clear behavior after Mac sleep means the phone often cannot reach the Mac when help is needed.  
    **Fix:** Either constrain v1 to “same network while the Mac is awake” or make Wake-on-LAN, saved VPN hostname and sleep-state messaging part of the job.

40. **major — shipping fundamentals are absent.** There is no notarized installation flow, host update mechanism, protocol compatibility window, crash recovery, permission migration or uninstall/revoke path.  
    **Fix:** Add signed/notarized host packaging, signed automatic updates, rollback policy, two-version protocol compatibility, and an uninstall tool that removes login items and credentials.

## 4. Priority mistakes

41. **blocker — P0/P1 has no usable meaning.** P0 and P1 both “ship in v1,” so every P1 is also a v1 release dependency.  
    **Fix:** Define `Must for launch`, `Post-launch 1.x`, and `Later`. Give launch a fixed exit gate and date-independent scope.

42. **major — the launch scope needs a hard cut.** Apps, all installed-app discovery, URL launching, whole-library Shortcuts, clipboard pull, Tailscale entry, keep-awake and “any Ferry action” layouts are less important than making input, screen and controllers excellent.  
    **Fix:** Move CONN-2, CONN-6, APP-1/2/3/6, SC-1/2, CLIP-2, SYS-4 and broad LAY-13 actions out of launch. Keep secure LAN pairing, trackpad, keyboard, screen, media and controller layouts.

43. **blocker — several P1 security items must be P0.** QR pairing, connection history and the kill hotkey are currently secondary.  
    **Fix:** Replace QR with high-entropy secure QR pairing and promote it, immutable recent-session history, the kill hotkey and mandatory indicator to launch blockers.

44. **major — several P1 product differentiators must be P0.** SCR-4, LAY-12, LAY-16, LAY-17 and KEY-6 are necessary to support the claims already made in the summary.  
    **Fix:** Promote multi-display, layout import/export, per-app switching, starter layouts and the full exact-key keyboard—or remove those claims from v1 marketing.

45. **major — priority does not follow the stated jobs.** Sending a photo is a named helper job but FILE-1 is P1; scrubbing is a couch job but MED-6 is P2; presentation exists only as a future starter layout.  
    **Fix:** Either promote the requirements that complete each launch job or delete that job from the v1 persona list.

## 5. Vague or untestable acceptance criteria

46. **major — control latency measures the wrong thing.** Ping RTT does not measure finger-to-pointer latency, and “within one frame” does not define whether that means 60 Hz or 120 Hz.  
    **Fix:** Measure touch timestamp to observed cursor motion with a high-speed camera or synchronized instrumentation. Define device, refresh rate, Mac model, AP, distance, sample count and percentile.

47. **major — the glass-to-glass method is invalid.** A phone screenshot of a clock inside the stream does not independently capture when the Mac displayed that frame.  
    **Fix:** Use synchronized source timecodes plus the phone render timestamp, validated by a 240 fps external camera. State whether the 150 ms target is p50 or p95.

48. **major — reliability criteria use absolutes or omit conditions.** “Zero stuck keys,” “reconnect ≤2 s” and “screen recovers from loss” do not define trials, loss patterns, lock/sleep exceptions or failure outcome.  
    **Fix:** Specify 10,000 fault-injection cycles; 0.5%, 2% and 5% loss; 50/200 ms jitter; Wi‑Fi roaming; app backgrounding; phone kill; host restart; and required recovery state.

49. **minor — the idle resource target is not reproducible.** Activity Monitor over five minutes does not define hardware, sampling, connected state, video state or memory metric.  
    **Fix:** Name reference Intel and Apple-silicon Macs; measure disconnected, connected-idle and active-input states for 30 minutes; use Instruments and physical footprint.

50. **major — keyboard acceptance is far too narrow.** `idb text` proving Arabic reached one probe app does not validate the iOS keyboard, autocorrect, dictation, IME composition, emoji clusters, secure fields or app compatibility.  
    **Fix:** Add real-device tests against TextEdit, Safari, Terminal, Xcode, Office, Electron and one game. Define exact expected normalization and unsupported cases.

51. **major — Follow Focus/Edit on Phone have no qualifying rules.** “Text field gets focus” does not define supported roles, debounce, background behavior, secure-field behavior, stale edits or what “ask” means.  
    **Fix:** Write a state machine with qualifying AX roles/subroles, a 150–300 ms debounce, foreground-only phone behavior, secure-field suppression and revision-conflict handling.

52. **major — media, sound and system criteria ignore partial capability.** “Volume read back” is not enough when the selected device has no volume; “brightness works” ignores external displays; a Shortcut may wait forever; sleep makes reconnect impossible.  
    **Fix:** Create a hardware/app capability matrix and explicit `supported`, `unsupported`, `permission denied`, `timed out` and `completed` outcomes.

53. **major — “works with every Mac keyboard layout” is not testable.** There are many input sources, dead-key rules and custom layouts.  
    **Fix:** Guarantee physical keycodes independent of layout and separately guarantee text insertion for a named language/input-source matrix. Do not say “every.”

54. **major — “equal or better quality than iKontroller” has no benchmark.** The parity table lists feature nouns, not behavior, latency, ergonomics or failure cases.  
    **Fix:** Build a side-by-side script covering setup time, layout creation time, four-touch chording, key repeat, gyro drift, reconnect, latency and device adaptation. Define which scores Ferry must meet or beat.

55. **major — “real apps only, no mocked transport” is bad test architecture.** It makes loss, reordering, reconnect, timeout and parser edge cases slow and nondeterministic. `idb` is also an unofficial dependency and does not validate dictation or physical-device behavior.  
    **Fix:** Keep end-to-end tests, but add an in-memory transport, virtual clock, fault injector, parser fuzzing and property tests. Use XCUITest for supported UI automation and real devices from M1 onward.

## 6. Architecture decisions to change

56. **blocker — decide distribution before implementation.** A Mac App Store build conflicts with AX control, app termination, broad file access and arbitrary Apple events; a directly distributed build requires Developer ID and notarization.  
    **Fix:** Choose an iOS App Store app plus a directly distributed, hardened-runtime, notarized Mac host. Make paid membership and host delivery M0 requirements.

57. **blocker — replace PSK transport with identity-based TLS 1.3.**  
    **Fix:** Generate a Mac identity and per-phone identity, pair with PAKE/high-entropy QR, pin public keys, use mutual TLS 1.3, disable early data and use a fixed ALPN. This provides a cleaner revocation and upgrade model.

58. **major — split the network attack surface from privileged control.** Today one process parses hostile network input and has screen, AX, clipboard, file and Automation authority.  
    **Fix:** Put listening/framing in a sandboxed broker and expose a narrow authenticated XPC interface to a user-session control service. Validate policy again inside the privileged side.

59. **major — replace ad hoc messages with a session state machine.** `u32 length · u8 type` lacks maximum lengths, request IDs, capability negotiation, ordering, flow control and unknown-field rules.  
    **Fix:** Define a versioned schema with hard size limits, hello/auth/capability/active/closing states, sequence numbers, structured errors and fuzz-tested decoders.

60. **major — redesign video transport around latency, not just socket separation.** A second TCP connection prevents control/video head-of-line interaction but still accumulates latency during video loss.  
    **Fix:** Spike QUIC datagrams/streams with authenticated channel binding against a bounded low-latency TCP implementation. Select using measured p95 latency under loss. In both cases, enforce bounded queues and explicit IDR recovery.

61. **major — build capability adapters rather than assuming APIs work uniformly.** Input, AX, media, audio, display and power functionality all vary by app or hardware.  
    **Fix:** Give every subsystem `probe`, `execute`, `observe` and `explainFailure` interfaces. Send the resulting capability map to the phone and disable unavailable controls.

62. **major — isolate long-running and bulk operations.** Shortcuts, file transfer and screenshots cannot share the latency-sensitive control stream without backpressure and cancellation problems.  
    **Fix:** Use bounded task runners with deadlines and cancellation, temporary files and argument arrays—never a shell string. Put file and screenshot payloads on a separately flow-controlled bulk channel.

63. **major — remove raw USB from the committed architecture.** It adds an unsupported protocol, a reverse listener on iOS and a second reconnection system before the core product exists.  
    **Fix:** Move USB to an experimental post-v1 milestone with a pass/fail prototype gate. Do not mention it in the v1 comparison table until it works on retail devices without Xcode.

64. **major — the deployment matrix is unnecessarily expensive.** Supporting iOS 17 through 26, macOS 14 through 26, Intel and Apple silicon while adopting current networking, capture and privacy behavior multiplies QA and forces older APIs.  
    **Fix:** For the first public release, strongly consider iOS 18+/macOS 15+ while retaining Intel only if measured demand justifies it. If 17/14 remain, add a per-OS architecture and permission matrix.

## Verdict

**Reject.**

I would reconsider after:

- replacing the pairing/session design;
- committing to paid, direct Mac distribution;
- removing USB from v1;
- defining lock/concurrency/capability security;
- correcting the ScreenCaptureKit/video pipeline;
- recutting launch scope;
- rewriting the competitor table and promises; and
- replacing aspirational acceptance criteria with reproducible tests.
exit 0

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '150,385p' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
| PAD-10 | Landscape: the pad fills the screen and the mode bar becomes a rail on the trailing edge. | L |
| PAD-11 | The bottom screen edge defers system gestures, and three-finger iOS editing gestures are disabled on the pad, so iOS never steals a swipe. | L |

### 6.4 Keyboard

| ID | Requirement | Tier |
|---|---|---|
| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it has typed and sends only the difference, so autocorrect becomes backspaces plus the corrected word. Text being composed (marked text, dictation still revising) is sent only once committed. | L |
| KEY-2 | Three insertion paths, chosen per character and per app: key codes for characters on the Mac's current keyboard layout (best for Terminal and games); Unicode events for everything else (Arabic, emoji); and a paste path (pasteboard then ⌘V, previous clipboard restored) that the user can turn on for apps that ignore Unicode events. The app matrix in section 13 records which path each tested app needs. | L |
| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |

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

### 6.7 Apps and windows

| ID | Requirement | Tier |
|---|---|---|
| APP-1 | Running apps with icons, front app first; tap to switch; hide; quit; force quit with confirmation on the phone. | L |
| APP-2 | Launch any installed app, with search and pinned favourites. | L |
| APP-3 | Open a link on the Mac: http and https open directly; other schemes ask on the Mac first. | L |
| APP-4 | Mission Control, App Exposé, Show Desktop and Space switching as buttons. | L |
| APP-5 | Windows of the front app: bring forward, minimise, close, full screen; tile left, right, full. | 1.x |

### 6.8 System

| ID | Requirement | Tier |
|---|---|---|
| SYS-1 | Lock the Mac. Success is reported only once the session reads as locked. | L |
| SYS-2 | Turn the display off. Sleep the Mac (power management call, then CONN-8). | L |
| SYS-3 | Restart and shut down, each confirmed on the phone; open documents may still stop it on the Mac, and the phone says so. | L |
| SYS-4 | Keep the Mac awake while a switch is on (power assertion, released when the session ends). | L |
| SYS-5 | Battery level and charging state for laptops. | L |
| SYS-6 | Light and dark appearance switch. | 1.x |
| SYS-7 | Screenshot of the Mac sent to the phone. | 1.x |

### 6.9 Mac Shortcuts

| ID | Requirement | Tier |
|---|---|---|
| SC-1 | List the Shortcuts library by stable identifier, run a shortcut with optional text input, show its text output. Shortcuts that wait for Mac-side input time out after 60 s and say so; the phone can cancel. Input and output are size-capped. | L |
| SC-2 | Pin shortcuts; pinned shortcuts can be placed on layouts. | L |

### 6.10 Clipboard and files

| ID | Requirement | Tier |
|---|---|---|
| CLIP-1 | Paste to Mac: the phone's clipboard (text, link, image) through the system paste button, so iOS never shows a paste prompt. | L |
| CLIP-2 | Copy from Mac: the Mac's clipboard to the phone. | L |
| FILE-1 | Send photos and files to the Mac's Downloads folder with progress, on a separate bulk channel; names sanitised, never overwriting, marked as downloaded from elsewhere, size-capped by a setting (default 2 GB). | L |
| FILE-2 | Browse Mac folders and fetch a file. | Later |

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

### 6.12 Siri and the system

| ID | Requirement | Tier |
|---|---|---|
| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. | L |
| INT-2 | The phone stays awake in Screen and Layouts, and in Media while something plays. | L |
| INT-3 | Control Center controls and a Live Activity with media controls. | 1.x (needs an extension; checked against the free account's limits first) |

### 6.13 Ferry Host (Mac)

| ID | Requirement | Tier |
|---|---|---|
| HOST-1 | Menu bar app with no Dock icon: status, Pair a phone, Pause control, phones, permissions, Settings, Quit. | L |
| HOST-2 | First run walks through Accessibility (checked two ways: posting events and reading other apps), Screen Recording, and Automation for System Events, Music and Spotify, each with its live state. Local Network has no status call, so Ferry Host reports what it observes (listening, refused). Revoked permissions are noticed and shown. | L |
| HOST-3 | **Control pill**, always on while a phone is in control: floats at the top centre over every Space and full-screen app, names the phone and what it is using (pointer, screen), with Stop. | L |
| HOST-4 | **Pause hotkey** ⌃⌥⌘P pauses and resumes control from the Mac keyboard. | L |
| HOST-5 | **Local input wins.** When the Mac's own keyboard, mouse or trackpad is used, phone input pauses for 2 s. | L |
| HOST-6 | Start at login. | L |
| HOST-7 | Settings: phones (permissions, forget, block), history, start at login, pointer speed. | L |
| HOST-8 | Sends the front app's identity to the phone when it changes (for LAY-18 and KEY-4). | L |
| HOST-9 | Hardened runtime and outside the App Sandbox (the sandbox forbids controlling other apps). Signed with the same Apple Development identity on every build, so macOS keeps its permission grants across rebuilds. | L |

### 6.14 Ferry on the phone: settings

Pointer speed, scroll speed, tap to click, drag lock, haptics, gesture shortcuts on or off, Follow focus mode and per-app list, autocorrect, paste path per app, screen quality, appearance (Paper, Night, follow system), paired Macs (rename, forget), Diagnostics (round trip, loss, input latency, frame rate, log export), About. Tier L.

## 7. Screens

Sketched in `docs/design/ferry-screens.html`.

**iPhone and iPad**
1. Welcome.
2. Find your Mac: nearby Macs, Scan the code, Add by address.
3. Scan: camera with the QR frame; then "Waiting for Allow on the Mac".
4. Pad: the weave as the touch surface, modifier keys on top, click buttons at the bottom.
5. Keyboard: key row pages and shortcut strip over the iOS keyboard, with "Typing into Notes · new note".
6. Screen: picture above a trackpad in portrait; full screen in landscape; Touch or Trackpad switch; zoom; display and quality.
7. Media: Now Playing, transport, volume, output, brightness.
8. Apps: search, open now (swipe for Hide and Quit), pinned.
9. Layouts: play (with the floating exit button), list, editor with inspector.
10. More (sheet from the top band): system tiles, Shortcuts, clipboard and files, Settings.
11. Mac switcher (from the Mac name).

**Bottom bar.** Pad, Screen, Media, Apps, Layouts, and the Keys key at the end. It is a custom bar in Ferry's style (not the system tab bar). In landscape it becomes a rail on the trailing edge; in a playing layout it hides behind the floating exit button.

**Top band.** The Mac name with the connection dot (opens the Mac switcher) and More.

**Mac**
1. Menu.
2. Control pill.
3. Pair a phone: QR, then the Allow sheet with the phone's name, key fingerprint and permission switches.
4. First run.
5. Settings: phones, history, general.

## 8. Design: Loom's contract on native

Taken as is from Loom's `DESIGN.md`:
- **Tokens.** `paper #F6F3EB`, `paper-2 #FBF9F4`, `ink #284734`, `ink-2 #1F3328`, `sage #8FA394`, `rule #DAD5C8`, `tint-1 #E3E7DF`, `tint-2 #C9D3CA`, `tint-3 #A9B8AC`, `rust #9C4A2E` (failures only), pressed ink `#1f3a2a`, and alpha versions of these. Nothing else.
- **Type.** Thmanyah Serif Display Light for titles; Thmanyah Sans 400 and 500 for everything else; SF Mono only for addresses and Diagnostics. Loom's size table, in points, scaled with Dynamic Type on list and text screens.
- **The weave.** The dot weave at 22 pt is the trackpad surface and the page ground. The mark's thread draw is the only working indicator. No spinners.
- **Shape.** 2 pt corners on cards, buttons, keys and bars.
- **Glass.** Floating panels use paper at 92 percent with an 8 pt blur.
- **Motion.** Structural moves on `(.22, .8, .2, 1)` over 0.34 s; feedback 0.15 s. Reduce Motion stops all of it.
- **Calm.** Connection state only in the top band (phone) and the menu bar mark and pill (Mac). One pill per row. Secondary controls stay quiet.
- **Copy.** Short declarative sentences; buttons say the action; no exclamation marks, no em-dashes, no "AI".
- **Accessibility.** A visible ink focus ring; every icon button labelled; `sage` never carries text someone must read to act.

Where Ferry goes past the contract:
- **Night**, built only from tokens: ground `ink-2`, raised surfaces `ink`, text `paper`, quiet text `sage`, lines paper at 14 percent. Failures are paper text on a rust fill (contrast 5.5:1), because rust text on ink-2 is unreadable.
- **The Ferry mark**: two small woven squares, the phone and the Mac, joined by one thread. Loom's thread language, its own shape, so Ferry is never mistaken for Loom.
- **Key caps** get an ink edge at 45 percent, because tint-on-paper caps have almost no contrast.
- **The connection dot** carries its state in its shape (solid, ring, rust diamond, pale for asleep) with a word when not good, so colour is never the only signal.
- **iOS's own glass** shows on the system keyboard and sheets; Ferry's own bars and panels use Loom's glass.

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
- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. That gives mutual authentication, forward secrecy and encrypted frames, built from CryptoKit's X25519, ChaChaPoly, SHA-256 and HKDF. The implementation must pass the published Noise test vectors before anything uses it.
- **Pairing** uses the same handshake with the Mac key from the QR code; the first payload carries the one-time token, the phone's name and model. The token is checked in constant time, used once, and expires in 2 minutes; the Mac still requires Allow.
- **Channel binding.** After the control handshake, Ferry Host issues a random 32-byte session token over the encrypted channel. The video and bulk handshakes carry it in their first payload, with their role, so they are bound to that session.
- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs.

**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.

**Input injection.** CGEvent through a private event source: pointer moves with deltas, buttons with click state, scroll in pixels with phases and momentum, keys by code with host-generated repeat, Unicode text events, media and brightness through system-defined events. Volume and output through Core Audio, after probing what the device exposes.

**Focus watcher.** One Accessibility observer per front app, recreated on every app switch with an immediate query; debounced; calls time out; roles and subroles classified; secure fields excluded. Chrome and Electron apps may need their accessibility switched on; tested in the matrix.

**Screen.** ScreenCaptureKit stream of the chosen display (or a region of it while zoomed), at most two frames in flight with the phone acknowledging each, frames dropped before encoding when the phone falls behind, a keyframe on request or after loss, parameter sets sent with every keyframe. The phone decodes into `AVSampleBufferDisplayLayer`.

**Apps.** `NSWorkspace` for running and installed apps and their icons.

**System.** Lock by the system lock shortcut, confirmed by reading the session state; display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.

**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.

**Local input wins.** Ferry Host watches seconds since the last hardware input event (no extra permission needed) and pauses phone input for 2 s after local activity.

**On the phone.** Paired Macs and keys in the Keychain; layouts as JSON in Documents; settings in `UserDefaults`.

## 10. Quality bar


hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '384,500p' docs/PRD.md && sed -n '2889,2960p' docs/reviews/round1-codex.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
## 10. Quality bar

- Latency, frame rate, reconnect and release targets in section 4.
- **Privacy.** No accounts, analytics or third-party SDKs.
- **Accessibility.** VoiceOver labels on every control, Dynamic Type on list and text screens, Reduce Motion honoured.
- **Languages.** English and Arabic. Arabic mirrors lists, menus and text; the pad, key row and layouts keep their physical geometry.
- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.

## 11. Constraints and risks

| Risk | Effect | Plan |
|---|---|---|
| Free developer account | iPhone builds expire after 7 days; 10 App IDs a week; 3 apps per device; no App Store, no notarisation | Ferry uses one App ID and no extensions at Launch. Reinstall by cable when it expires. Public release needs the paid account (section 12). |
| macOS permissions | Ferry Host can do nothing until Accessibility and Screen Recording are granted | First run with live checks; same signing identity on every build so grants survive. Hatim grants them once. |
| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |
| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
| Accessibility in browsers and Electron | Follow focus may not see their fields | Matrix tests; Ask mode and the Keys button always work. |
| Now Playing on recent macOS | The system Now Playing interface is closed to third-party apps | Media keys everywhere; Music and Spotify details through their scripting. |
| Secure input on the Mac | Password fields turn on secure input | Follow focus ignores secure fields; whether typing reaches them is tested and documented. |
| Testing drives the real Mac | Automated input moves Hatim's real pointer and keyboard | Input tests run in short, announced windows against the probe app. |
| Own Noise implementation | A crypto mistake would undo pairing and sessions | Only standard primitives from CryptoKit; must pass published test vectors; fuzzed; reviewed by Codex. |

## 12. Milestones

Every milestone ends with a run on the real apps, the iPhone included from M1, my review and a Codex review of the code.

| # | Scope | Exit test |
|---|---|---|
| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (test vectors), schema, framing, in-memory transport, fault injector; tokens, fonts and the mark in both apps; `make build test` | Both apps build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors and fuzzing |
| M1 | Bonjour, QR pairing with Allow, sessions with heartbeat and release, reconnect, policy; the Pad (PAD rows), Ferry Host menu, pill, pause hotkey, local input wins | Simulator and iPhone each pair with the real Ferry Host; swipes move the real pointer by the expected amount; clicks, double clicks and scrolls arrive at the probe; every release case in section 13 passes |
| M2 | Keyboard (KEY L rows), Follow focus | Typed English, Arabic, emoji and a dictated sentence arrive intact at the probe's text view and web page; the app matrix is filled in; focus opens the phone keyboard in the matrix apps |
| M3 | Media, apps, system, Shortcuts, clipboard, files, App Intents | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state, a test Shortcut's output, the pasteboard, the received file's bytes |
| M4 | Screen (SCR L rows) | The phone shows the Mac display; touches hit known targets in the probe on each display arrangement available; frame rate and pipeline latency recorded |
| M5 | Layouts (LAY L rows), starter layouts, import and export | Five held controls at once arrive as five held keys in the probe; joystick diagonals, tilt, repeat and per-app switching verified |
| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
| Release phase | Paid account, Developer ID signing and notarisation, host updates, TestFlight, persistent-capture entitlement request, pricing | Decided with Hatim |
| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |

## 13. Test plan

- **Real apps, real devices.** End-to-end runs use the built Ferry Host and the built iOS app, in the simulator and on the iPhone from M1.
- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
- **Ferry Probe** (a Mac test app, never shipped) records what really arrives: an AppKit text view with input methods, a web page logging keydown, input and wheel events with phases, click targets with coordinates, a GameController mouse reader, and a key-hold log. It is the independent witness.
- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
- **App matrix** for typing and Follow focus: TextEdit, Notes, Safari (address bar and a web form), Chrome, Terminal, Xcode, VS Code or Slack, Spotlight, Finder rename, a password field. Recorded: insertion path needed, Follow focus hit, false opens.
- **Simulator** driven with idb (`describe-all`, `tap`, `swipe`, `text`). It cannot do multi-touch, gyroscope, dictation, haptics or real Wi-Fi, so those run on the iPhone.

## 14. Open questions for Hatim

1. **Distribution.** Personal first, App Store later? This sets when the paid account is worth it.
2. **Desktop folder colour.** Teal (personal) or red (commercial venture).
3. **The mark.** Two woven squares joined by one thread (sketch), or another direction.

## Appendix A. Review log

### Round 1 (2026-10-10): Claude, a fresh-eyes reviewer, Codex

Raw reviews: `docs/reviews/round1-codex.md`, `docs/reviews/round1-fresh.md`.

**Accepted and changed**
- Pairing could be broken offline because a six-digit code became the key (all three reviewers). Now QR pairing with a 128-bit one-time token and the Mac's public key, plus Allow at the Mac; code comparison moved to 1.x.
- Plain TLS-PSK lacked forward secrecy and is a legacy corner of Network.framework (fresh, Codex). Now Noise IK with long-term keys per device.
- Control and video connections were not bound to one session (Codex). Session token in every secondary handshake.
- No Mac-side approval, no per-phone permissions, sessions survived lock, destructive commands could replay, concurrent phones undefined (Codex). PAIR-3, PAIR-6, CONN-5, CONN-7, CONN-9.
- Keychain lifecycle undefined (Codex). PAIR-4.
- Indicator optional and hotkey P1, while the menu bar cannot be clicked when someone else drives the pointer (fresh, Codex). Pill always on, hotkey at Launch, local input wins.
- usbmuxd is private and iKontroller's cable mode is likely plain networking (fresh, Codex). USB moved to an experiment; Personal Hotspot covered as a normal network.
- Unicode events are ignored by some apps; autocorrect and dictation revise text (fresh, Codex). Shadow buffer diff, committed text only, three insertion paths, an app matrix.
- Follow focus too optimistic (fresh, Codex). Explicit rules, matrix tests, per-app off.
- Relative mode overclaimed for games; key repeat and click counts missing (fresh, Codex). PAD-9 scoped, KEY-7, PAD-2.
- "Real trackpad gestures" was untrue (Codex). Renamed gesture shortcuts with buttons as fallback.
- Dropping encoded frames breaks the stream; zoom on a downscaled stream blurs; coordinates across displays undefined (fresh, Codex). Drop before encoding, acknowledgements, keyframes on request, region capture while zoomed, display geometry in each stream, multi-display at Launch.
- Portrait screen too small to tap (fresh). Picture above a trackpad by default on iPhone.
- Heartbeat at 500 ms would release a held key during ordinary Wi-Fi stalls (fresh). 100 ms heartbeat with full held state, 1 s release, re-press on recovery, immediate release on background.
- Volume and brightness are not universal; sleep via `pmset` weaker than the power call; Shortcuts CLI needs timeouts and identifiers (fresh, Codex). Probing, honest disabled states, MED-2, MED-3, SYS-2, SC-1.
- Free account limits incomplete; distribution undecided; Mac App Store impossible for this host (Codex). Section 11, HOST-9, Release phase.
- P0 and P1 both shipped, so the tiers meant nothing; security items were P1 (Codex). Tiers are now Launch, 1.x, Later; QR, history, hotkey and pill are Launch.
- The daily couch and helper flow needed Siri and fewer taps (fresh). App Intents at Launch; Control Center and Live Activity in 1.x after the extension check.
- Mode bar put the keyboard at the top; landscape undefined; layouts had no way out; modifiers missing for ⌘-click (fresh). Keys key in the bottom bar, landscape rail, floating exit button at Launch, PAD-7, PAD-11.
- Night contrast failures and a colour-only connection dot (fresh). Paper on rust, inked key edges, shaped dot states.
- Competitor table stale and overclaiming (Codex). Rewritten from the saved pages, with TouchNow's full list.
- Measures were proxies (fresh, Codex). Clock-synchronised input latency, capture-to-display pipeline latency, longest stall, named reconnect triggers, idle cost split by state.
- Simulator-only exit tests would miss multi-touch, dictation, gyroscope and real Wi-Fi (fresh). The iPhone joins from M1.
- Tests need determinism (Codex). In-memory transport, fault injector, fuzzing, alongside the real-app runs.
- Layout parity was a list of nouns (Codex). Chording, dead zones, diagonals, repeat, undo, duplicate, locking, starter layouts, per-app switching all at Launch.
- Edit on phone could destroy content (Codex). Moved to 1.x with plain-field and revision rules.
- Deployment matrix too wide to test (fresh, Codex). Targets iOS 18 and macOS 15, tested on 26.5 only, stated plainly.

**Disagreed, with reasons**
- *Codex: use mutual TLS 1.3 with certificates instead of a custom handshake.* Generating and importing self-signed identities on iOS without third-party code is heavy and easy to get wrong. Noise IK is a published, widely deployed protocol (WireGuard and WhatsApp use the Noise framework) built from three CryptoKit primitives, and its correctness can be checked against published test vectors. The risk is our own implementation; the vectors, fuzzing and code review address it.
- *Codex: use a PAKE for code pairing.* CryptoKit has none, and adding one means third-party crypto. QR pairing carries a high-entropy secret and needs no PAKE; code comparison at 1.x uses a commit-then-reveal exchange and asks the user to compare on both screens.
- *Codex: cut apps, Shortcuts, clipboard pull, manual address, keep awake and Ferry actions from Launch.* Hatim asked for the whole Mac from the phone, and these are among the cheapest features to build (`NSWorkspace`, the `shortcuts` tool, the pasteboard). They are also what separates Ferry from iKontroller. They stay, behind per-phone permissions.
- *Codex: split Ferry Host into a sandboxed network broker and a privileged service over XPC.* Right for a public product, too heavy for this build. The decoder is bounded and fuzzed, and every command passes one policy check. The split is listed for the release phase.
- *Codex: require Mac-side confirmation at first use of screen, clipboard, files, Shortcuts and power.* With per-phone permission switches granted at Allow time and the control pill naming what is in use, a second confirmation per feature adds friction for the owner without adding much safety. Kept as a possible setting.
- *Codex: 10,000 fault-injection cycles and named Intel hardware.* The fault injector runs thousands of cycles in unit tests cheaply; on-device runs use the named cases in section 13. There is no Intel Mac to test on.
- *Fresh reviewer: default Follow focus to Ask.* The automatic keyboard is the feature iKontroller's users asked for. The rules in KEY-4 (focus changes only, debounce, never reopen for the same field, per-app off) handle editors that keep a field focused. If the matrix shows a high false-open rate, the default changes.
# PRD review

Verdict up front: the concept is strong, but this PRD is not ready to build. Its pairing design is insecure, its distribution assumptions are incompatible with the Mac host’s capabilities, several platform claims are overstated, and “v1” is roughly three releases of work.

I reviewed the [PRD](/Users/hatim/Desktop/ferry/docs/PRD.md:1) against the macOS 26.5 SDK in Xcode 26.6 and current Apple documentation.

## 1. Wrong or risky technical claims

1. **major — Network.framework TLS-PSK is a legacy corner, not Apple’s current peer-to-peer pattern.** Apple says TLS-PSK works only with the old `NWConnection` API, not TLS 1.3 or QUIC. Current guidance uses authenticated identities and certificate validation. The claim at [PRD line 312](/Users/hatim/Desktop/ferry/docs/PRD.md:312) is misleading. [Apple’s current guidance](https://developer.apple.com/documentation/technotes/tn3213-moving-from-multipeer-connectivity-to-network-framework?language=obj_5).  
   **Fix:** Use TLS 1.3 with per-device identities, certificate/public-key pinning and mutual authentication. Do not base the production architecture on TLS-PSK.

2. **blocker — HKDF does not turn a six-digit code into a secure TLS key.** The PIN has at most one million possibilities. A captured TLS-PSK handshake permits offline guessing; adding the Mac’s public identity to HKDF adds no entropy. Low-entropy PSKs require a PAKE. [RFC 9257](https://www.rfc-editor.org/rfc/rfc9257.html).  
   **Fix:** Use an audited SPAKE2+/OPAQUE-style pairing exchange with explicit transcript confirmation. For QR pairing, embed a random 128-bit bootstrap secret and the Mac identity fingerprint—not the six-digit PIN.

3. **major — “Unicode text just works everywhere” is false.** Apple explicitly warns that applications may ignore the Unicode string attached to a `CGEvent` and translate the virtual keycode themselves. Terminals, games, Java apps, Electron apps, secure fields and IME-heavy text are separate cases. [Apple documentation](https://developer.apple.com/documentation/coregraphics/cgevent/keyboardsetunicodestring%28stringlength%3Aunicodestring%3A%29).  
   **Fix:** Define three tested insertion paths: Unicode `CGEvent`, AX selected-text insertion for supported fields, and an opt-in pasteboard fallback. Publish an app/input matrix for Arabic, emoji sequences, dead keys, terminals and secure fields.

4. **major — input injection requires more than one vague “Accessibility” check.** `CGEvent` posting has `CGPreflightPostEventAccess`; AX access uses `AXIsProcessTrusted`. On macOS 26 these can behave as distinct authorization paths. A Mac App Store sandbox also conflicts with controlling other apps. Apple lists assistive AX control, arbitrary Apple events and terminating apps as sandbox-forbidden activities. [App Sandbox restrictions](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox).  
   **Fix:** Check AX and post-event authorization separately, react to revocation, and commit to direct Mac distribution.

5. **major — PAD-8 is not “raw motion.”** Mouse deltas inside a `CGEvent` are still WindowServer synthetic events. Games reading IOHID/raw-device input can ignore them, and camera movement can hit screen edges. A real virtual HID requires Apple’s managed virtual-HID entitlement. [Virtual HID entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.driverkit.family.hid.virtual.device?language=objc).  
   **Fix:** Rename this “relative Quartz pointer mode,” document compatible game classes, implement cursor recentering, and test named games. Do not promise universal game support. A virtual-HID edition would be a separate, paid-program project.

6. **major — “real trackpad gestures” is dishonest.** The PRD later admits that three-finger swipes and pinch are keyboard shortcuts, not gestures. `⌘+` is app zoom, not pinch semantics, and Mission Control shortcuts can be remapped or disabled.  
   **Fix:** Call them “gesture shortcuts,” query/configure the actual configured shortcuts where possible, provide buttons as a fallback, and remove “real trackpad gestures” from the comparison table.

7. **major — ScreenCaptureKit permission and product classification are unresolved.** Apple now recommends `SCContentSharingPicker`; it also provides a managed Persistent Content Capture entitlement specifically for VNC apps. Ferry is plainly VNC-like. [Persistent Content Capture](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.persistent-content-capture?changes=_7&language=objc).  
   **Fix:** Decide whether Ferry is strictly user-initiated, on-demand screen capture or needs the VNC entitlement. Prototype both on macOS 26 before committing. Include grant, denial, revocation, app-restart and protected-content behavior in the PRD.

8. **blocker — dropping arbitrary encoded H.264 frames corrupts the dependency chain.** “Keep only the newest frame when the socket backs up” works before encoding, not after arbitrary P-frames have entered the stream. The decoder cannot use a P-frame whose reference was discarded.  
   **Fix:** Configure VideoToolbox for low latency and no B-frames, bound the pre-encode queue, drop before encoding, and reset the GOP/request an IDR whenever encoded output is discarded. Define SPS/PPS transport, timestamps and decoder reset behavior. Apple provides a specific [low-latency encoding configuration](https://developer.apple.com/documentation/videotoolbox/encoding-video-for-low-latency-conferencing).

9. **major — native-display H.264 is underspecified.** A 5K/6K display may exceed the chosen hardware encoder’s supported dimensions or target bandwidth. Hardware encoding is not established merely by using VideoToolbox.  
   **Fix:** Negotiate resolution, codec and frame rate; query whether the selected encoder is hardware-backed; scale before encoding; use even dimensions; define SDR color conversion; and specify a software/failure fallback.

10. **major — direct-touch coordinate conversion is missing.** ScreenCaptureKit reports content rectangles, logical-point source rectangles, output pixels and scale factors separately. Multiple displays may have negative global coordinates and different scale factors.  
    **Fix:** Put the complete display ID, global point bounds, stream content rect, pixel dimensions and scale factor in each stream configuration message. Add round-trip corner/centre tests on mixed-DPI and vertically arranged displays.

11. **blocker — `usbmuxd` is not a supported third-party transport contract.** It is an undocumented daemon/protocol used by Apple development and device-management tooling. The plan assumes arbitrary app-port forwarding, device trust, foreground lifetime and compatibility across iOS releases without proving any of them.  
    **Fix:** Remove USB from v1. Treat it as an experimental spike after LAN works. Prefer Network.framework peer-to-peer Wi‑Fi; only advertise USB if a real-device prototype survives lock, reconnect and App Store review constraints.

12. **major — the AX focus watcher is too optimistic.** An `AXObserver` observes one process, so it must be recreated on every front-app change. Notifications can be unsupported or delayed, apps can return `kAXErrorCannotComplete`, and many web/rich editors do not expose a simple settable `AXValue`. [AX observer model](https://developer.apple.com/documentation/applicationservices/axnotificationconstants_h?changes=__3).  
    **Fix:** Immediately query focus after every app switch, install one observer per front process, debounce events, classify role/subrole/settable attributes, time out AX calls, and expose “unsupported in this field.”

13. **major — KEY-4 can destroy user content.** Replacing a field’s entire AX value can lose rich text, selections, undo history or concurrent edits. “Text-capable element” is not a sufficient contract.  
    **Fix:** Limit Edit on Phone to plain `AXTextField`/approved `AXTextArea` cases with a revision token and selection range. Make it P2 until tested. Never read or replace secure fields.

14. **major — media and brightness events are best-effort, not universal.** Synthetic system-defined media events are not guaranteed to reach “whatever app is playing.” Display-brightness events normally affect supported built-in/Apple displays, not arbitrary external monitors.  
    **Fix:** Specify supported devices and apps. Report “unsupported” rather than pretending success. Treat external-monitor brightness as a separate DDC feature, likely post-v1.

15. **major — Core Audio has no universal “real output volume.”** Some HDMI, USB, aggregate and digital devices expose no settable master volume or mute; others expose per-channel controls. Apple explicitly says not every device supports master or channel volume. [Apple Core Audio note](https://developer.apple.com/library/archive/qa/qa1016/_index.html).  
    **Fix:** Probe virtual-main, main and channel controls for settable state; subscribe to device and property changes; disable the slider with an explanation when unsupported. Define whether Ferry changes default output, system-effects output, or both.

16. **major — the lock/sleep implementation chooses weaker mechanisms than available APIs.** `pmset` is an external CLI. macOS exposes `IOPMSleepSystem` for the console user and IOPM assertions for keep-awake. A lock shortcut is synthetic and needs verification; restart/shutdown through System Events adds Automation permission and can encounter unsaved-document UI. [IOPMSleepSystem](https://developer.apple.com/documentation/iokit/1557121-iopmsleepsystem).  
    **Fix:** Use `IOPMSleepSystem` for system sleep and IOPM assertions for awake state. Keep display sleep and lock behind tested adapters. Define success only after observing the resulting workspace/session state.

17. **major — the Shortcuts CLI exists, but SC-1 overpromises it.** Input is file-based, output may be text or another type, and a shortcut that asks for input pauses waiting for Mac UI. Apple recommends command-line shortcuts that do not show alerts or ask for input. [Apple Shortcuts CLI guide](https://support.apple.com/en-au/guide/shortcuts-mac/apd455c82f02/mac).  
    **Fix:** List with stable identifiers, not names; support only noninteractive shortcuts; run with a timeout and cancellation; cap input/output; return typed file output or a structured error.

18. **blocker — the free-signing analysis is incomplete.** A Personal Team is limited to ten App IDs, three devices, three apps per device and seven-day profiles. It cannot distribute through the App Store or notarize a Mac product. Managed VNC/virtual-HID capabilities are also not a free-account plan. [Apple account limits](https://developer.apple.com/help/account/basics/about-your-developer-account).  
    **Fix:** State clearly that free signing supports only a personal prototype. A shippable Ferry requires paid membership, iOS App Store/TestFlight distribution, Developer ID signing and notarization for the Mac host.

19. **minor — Local Network “live check” is not generally available.** macOS Local Network privacy begins at macOS 15, not 14, and Apple does not provide a simple overall authorization-status API. Bonjour failures must drive the UI. [TN3179](https://developer.apple.com/documentation/Technotes/tn3179-understanding-local-network-privacy?changes=l__4_5&language=objc).  
    **Fix:** Make this onboarding step conditional on OS version and show observed states such as browsing, policy-denied, empty and functioning—not a fabricated permission checkbox.

## 2. Security holes in pairing and sessions

20. **blocker — pairing has no explicit Mac-side approval.** A phone asks, the Mac displays a code, and possession of the code completes pairing. That does not prove the owner approved that specific phone; the phone name is attacker-controlled.  
    **Fix:** Require an explicit Mac click showing the phone name, device key fingerprint and requested capabilities. Require final confirmation on both devices after cryptographic key confirmation.

21. **major — the retry policy is trivially resettable.** “Five wrong codes end the attempt” says nothing about starting another attempt, parallel attempts or distributed attempts. It also permits pairing-window spam.  
    **Fix:** Pairing must be disabled by default, activated locally for 60–120 seconds, limited globally and per source, and protected by exponential cooldown persisted across relaunches.

codex
I’ve finished the document crosswalk. The biggest remaining risks are not the choice of Noise itself; they’re lifecycle details around secondary-channel tokens/lock transitions and a data-loss edge in the new shadow-buffer typing model. I’m validating those against the protocol and platform contracts now.
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:noiseprotocol.org Noise Protocol Framework IK handshake forward secrecy first message test vectors ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:noiseprotocol.org noise test vectors official json IK 25519 ChaChaPoly SHA256 ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: Noise-C test vectors cacophony.txt GitHub noise protocol official ...
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba docs/PRD.md | sed -n '105,175p;338,384p;398,480p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   105	Tiers: **L** is Launch, built in this build and blocks Ferry's first version. **1.x** follows Launch. **Later** is planned beyond that.
   106	
   107	### 6.1 Pairing, trust and permissions
   108	
   109	| ID | Requirement | Tier |
   110	|---|---|---|
   111	| PAIR-1 | Ferry Host advertises itself by Bonjour only while running; it lists nothing about paired phones. The phone lists nearby Macs by computer name. | L |
   112	| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
   113	| PAIR-3 | The phone scans the QR, connects, proves it holds the token, and sends its name and public key. The Mac then shows "Eight wants to control this Mac" with the phone's key fingerprint and the permission switches (PAIR-6). Nothing is trusted until the owner clicks Allow at the Mac and the phone then answers with an encrypted confirmation, which proves it holds the session keys (a replayed first message cannot). | L |
   114	| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
   115	| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
   116	| PAIR-6 | Per-phone permissions, set at Allow time and changed in Settings: Pointer and keyboard (always on), Screen, Clipboard, Files, Shortcuts, Power (lock, sleep, restart, shut down), Apps (launch and quit). | L |
   117	| PAIR-7 | Connection history on the Mac: phone, start, end, permissions used. Kept for 30 days. | L |
   118	| PAIR-8 | A phone can be paired with several Macs and switch between them. | L |
   119	| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used. | 1.x |
   120	
   121	### 6.2 Connection and sessions
   122	
   123	| ID | Requirement | Tier |
   124	|---|---|---|
   125	| CONN-1 | Bonjour discovery and direct connection on the local network, including Personal Hotspot. | L |
   126	| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
   127	| CONN-3 | Reconnect within 2 s without a tap after the cases in section 4. | L |
   128	| CONN-4 | Heartbeat every 100 ms carrying the phone's full held-input state. Ferry Host releases everything a session holds 1 s after the last heartbeat, re-presses keys still held when a stalled link recovers, and releases at once when the app leaves the foreground. | L |
   129	| CONN-5 | One phone in control at a time. A second paired phone asks to take over; the Mac shows the handoff in the pill. Each session releases only its own held input. | L |
   130	| CONN-6 | Link quality from measured round trip and loss, shown as the shape of the connection dot (solid, ring, rust diamond) with a word next to it when not good. Diagnostics shows the numbers. | L |
   131	| CONN-7 | When the Mac locks, logs out or switches user: Ferry Host releases input, stops the screen stream and refuses everything except media keys, volume, display sleep and sleep. The phone shows "Mac is locked". | L |
   132	| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
   133	| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
   134	| CONN-10 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
   135	| CONN-11 | USB cable transport. | Later (experiment) |
   136	
   137	### 6.3 Trackpad
   138	
   139	| ID | Requirement | Tier |
   140	|---|---|---|
   141	| PAD-1 | One finger moves the pointer with an acceleration curve; speed adjustable. | L |
   142	| PAD-2 | Tap to click; two-finger tap to right click; tap then hold and move to drag; drag lock option. Ferry Host sets click counts itself so double and triple clicks select words and lines. | L |
   143	| PAD-3 | Two-finger scroll in pixels with scroll phases and momentum after release, following the Mac's natural scrolling setting. Horizontal scroll must not trigger Safari's back swipe by accident (tested). | L |
   144	| PAD-4 | **Gesture shortcuts**: three-finger swipe up opens Mission Control, down App Exposé, left and right change Space. They are sent as the matching shortcuts or by opening Mission Control directly, can be turned off, and have buttons as a fallback. | L |
   145	| PAD-5 | Pinch sends ⌘+ and ⌘− (app zoom). | 1.x |
   146	| PAD-6 | Click and right-click buttons along the bottom of the pad (setting). | L |
   147	| PAD-7 | Modifier keys (⌘ ⌥ ⌃ ⇧) at the top of the pad for ⌘-click and ⇧-click. | L |
   148	| PAD-8 | Haptic tick on click and on drag start. | L |
   149	| PAD-9 | **Relative pointer mode** for games and 3D apps that read normal mouse events: motion deltas without a cursor limit, with optional cursor recentring. Games that read raw hardware input are out of reach and listed as such. | L |
   150	| PAD-10 | Landscape: the pad fills the screen and the mode bar becomes a rail on the trailing edge. | L |
   151	| PAD-11 | The bottom screen edge defers system gestures, and three-finger iOS editing gestures are disabled on the pad, so iOS never steals a swipe. | L |
   152	
   153	### 6.4 Keyboard
   154	
   155	| ID | Requirement | Tier |
   156	|---|---|---|
   157	| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it has typed and sends only the difference, so autocorrect becomes backspaces plus the corrected word. Text being composed (marked text, dictation still revising) is sent only once committed. | L |
   158	| KEY-2 | Three insertion paths, chosen per character and per app: key codes for characters on the Mac's current keyboard layout (best for Terminal and games); Unicode events for everything else (Arabic, emoji); and a paste path (pasteboard then ⌘V, previous clipboard restored) that the user can turn on for apps that ignore Unicode events. The app matrix in section 13 records which path each tested app needs. | L |
   159	| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
   160	| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
   161	| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
   162	| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
   163	| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
   164	| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
   165	| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |
   166	
   167	### 6.5 Screen
   168	
   169	| ID | Requirement | Tier |
   170	|---|---|---|
   171	| SCR-1 | Live view of a Mac display: captured with ScreenCaptureKit, hardware encoded (H.264, no B-frames, low-latency rate control; HEVC if measured better), scaled before encoding to the phone's needs. | L |
   172	| SCR-2 | iPhone portrait default: the picture above a trackpad that drives the pointer on it. Landscape and iPad: the picture fills the screen. | L |
   173	| SCR-3 | **Touch mode**: tap clicks at that point, long press right clicks, drag drags, two fingers scroll. Default on iPad. | L |
   174	| SCR-4 | Zoom: pinch to zoom the picture; the zoomed region follows the pointer and is captured at full resolution for that region, so text stays sharp. | L |
   175	| SCR-5 | Display picker for more than one display. Each stream announces the display's global bounds, scale factor and content rectangle, so touches map exactly on mixed and arranged displays. | L |
   338	## 9. Architecture
   339	
   340	```
   341	iPhone / iPad                                       Mac
   342	┌───────────────────────────┐                       ┌──────────────────────────────┐
   343	│ Ferry (SwiftUI)           │  control: TCP + Noise │ Ferry Host (SwiftUI + AppKit)│
   344	│  Modes, Layouts, Intents  │ ◀───────────────────▶ │  Sessions, Pairing, Policy   │
   345	│  Input engine, text diff  │  video: TCP + Noise   │  Injector (CGEvent)          │
   346	│  Video decoder            │ ◀──────────────────── │  Focus watcher (AX)          │
   347	│                           │  bulk: TCP + Noise    │  Capture + encoder           │
   348	│ FerryKit (shared package) │ ────────────────────▶ │  Media, Apps, System,        │
   349	└───────────────────────────┘                       │  Shortcuts, Clipboard, Files │
   350	                                                    │ FerryKit (shared package)    │
   351	                                                    └──────────────────────────────┘
   352	```
   353	
   354	**FerryKit** is one local Swift package used by both apps: wire schema, framing, the Noise handshake and transport, pairing, the layout model, the text diff engine, and an in-memory transport with a fault injector for tests.
   355	
   356	**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.
   357	
   358	**Security.**
   359	- Each device has a long-term Curve25519 key pair (CryptoKit) in the Keychain, this-device-only, non-synchronising.
   360	- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. That gives mutual authentication, forward secrecy and encrypted frames, built from CryptoKit's X25519, ChaChaPoly, SHA-256 and HKDF. The implementation must pass the published Noise test vectors before anything uses it.
   361	- **Pairing** uses the same handshake with the Mac key from the QR code; the first payload carries the one-time token, the phone's name and model. The token is checked in constant time, used once, and expires in 2 minutes; the Mac still requires Allow.
   362	- **Channel binding.** After the control handshake, Ferry Host issues a random 32-byte session token over the encrypted channel. The video and bulk handshakes carry it in their first payload, with their role, so they are bound to that session.
   363	- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
   364	- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs.
   365	
   366	**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
   367	
   368	**Input injection.** CGEvent through a private event source: pointer moves with deltas, buttons with click state, scroll in pixels with phases and momentum, keys by code with host-generated repeat, Unicode text events, media and brightness through system-defined events. Volume and output through Core Audio, after probing what the device exposes.
   369	
   370	**Focus watcher.** One Accessibility observer per front app, recreated on every app switch with an immediate query; debounced; calls time out; roles and subroles classified; secure fields excluded. Chrome and Electron apps may need their accessibility switched on; tested in the matrix.
   371	
   372	**Screen.** ScreenCaptureKit stream of the chosen display (or a region of it while zoomed), at most two frames in flight with the phone acknowledging each, frames dropped before encoding when the phone falls behind, a keyframe on request or after loss, parameter sets sent with every keyframe. The phone decodes into `AVSampleBufferDisplayLayer`.
   373	
   374	**Apps.** `NSWorkspace` for running and installed apps and their icons.
   375	
   376	**System.** Lock by the system lock shortcut, confirmed by reading the session state; display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.
   377	
   378	**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.
   379	
   380	**Local input wins.** Ferry Host watches seconds since the last hardware input event (no extra permission needed) and pauses phone input for 2 s after local activity.
   381	
   382	**On the phone.** Paired Macs and keys in the Keychain; layouts as JSON in Documents; settings in `UserDefaults`.
   383	
   384	## 10. Quality bar
   398	| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |
   399	| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
   400	| Accessibility in browsers and Electron | Follow focus may not see their fields | Matrix tests; Ask mode and the Keys button always work. |
   401	| Now Playing on recent macOS | The system Now Playing interface is closed to third-party apps | Media keys everywhere; Music and Spotify details through their scripting. |
   402	| Secure input on the Mac | Password fields turn on secure input | Follow focus ignores secure fields; whether typing reaches them is tested and documented. |
   403	| Testing drives the real Mac | Automated input moves Hatim's real pointer and keyboard | Input tests run in short, announced windows against the probe app. |
   404	| Own Noise implementation | A crypto mistake would undo pairing and sessions | Only standard primitives from CryptoKit; must pass published test vectors; fuzzed; reviewed by Codex. |
   405	
   406	## 12. Milestones
   407	
   408	Every milestone ends with a run on the real apps, the iPhone included from M1, my review and a Codex review of the code.
   409	
   410	| # | Scope | Exit test |
   411	|---|---|---|
   412	| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (test vectors), schema, framing, in-memory transport, fault injector; tokens, fonts and the mark in both apps; `make build test` | Both apps build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors and fuzzing |
   413	| M1 | Bonjour, QR pairing with Allow, sessions with heartbeat and release, reconnect, policy; the Pad (PAD rows), Ferry Host menu, pill, pause hotkey, local input wins | Simulator and iPhone each pair with the real Ferry Host; swipes move the real pointer by the expected amount; clicks, double clicks and scrolls arrive at the probe; every release case in section 13 passes |
   414	| M2 | Keyboard (KEY L rows), Follow focus | Typed English, Arabic, emoji and a dictated sentence arrive intact at the probe's text view and web page; the app matrix is filled in; focus opens the phone keyboard in the matrix apps |
   415	| M3 | Media, apps, system, Shortcuts, clipboard, files, App Intents | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state, a test Shortcut's output, the pasteboard, the received file's bytes |
   416	| M4 | Screen (SCR L rows) | The phone shows the Mac display; touches hit known targets in the probe on each display arrangement available; frame rate and pipeline latency recorded |
   417	| M5 | Layouts (LAY L rows), starter layouts, import and export | Five held controls at once arrive as five held keys in the probe; joystick diagonals, tilt, repeat and per-app switching verified |
   418	| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
   419	| Release phase | Paid account, Developer ID signing and notarisation, host updates, TestFlight, persistent-capture entitlement request, pricing | Decided with Hatim |
   420	| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |
   421	
   422	## 13. Test plan
   423	
   424	- **Real apps, real devices.** End-to-end runs use the built Ferry Host and the built iOS app, in the simulator and on the iPhone from M1.
   425	- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
   426	- **Ferry Probe** (a Mac test app, never shipped) records what really arrives: an AppKit text view with input methods, a web page logging keydown, input and wheel events with phases, click targets with coordinates, a GameController mouse reader, and a key-hold log. It is the independent witness.
   427	- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
   428	- **App matrix** for typing and Follow focus: TextEdit, Notes, Safari (address bar and a web form), Chrome, Terminal, Xcode, VS Code or Slack, Spotlight, Finder rename, a password field. Recorded: insertion path needed, Follow focus hit, false opens.
   429	- **Simulator** driven with idb (`describe-all`, `tap`, `swipe`, `text`). It cannot do multi-touch, gyroscope, dictation, haptics or real Wi-Fi, so those run on the iPhone.
   430	
   431	## 14. Open questions for Hatim
   432	
   433	1. **Distribution.** Personal first, App Store later? This sets when the paid account is worth it.
   434	2. **Desktop folder colour.** Teal (personal) or red (commercial venture).
   435	3. **The mark.** Two woven squares joined by one thread (sketch), or another direction.
   436	
   437	## Appendix A. Review log
   438	
   439	### Round 1 (2026-10-10): Claude, a fresh-eyes reviewer, Codex
   440	
   441	Raw reviews: `docs/reviews/round1-codex.md`, `docs/reviews/round1-fresh.md`.
   442	
   443	**Accepted and changed**
   444	- Pairing could be broken offline because a six-digit code became the key (all three reviewers). Now QR pairing with a 128-bit one-time token and the Mac's public key, plus Allow at the Mac; code comparison moved to 1.x.
   445	- Plain TLS-PSK lacked forward secrecy and is a legacy corner of Network.framework (fresh, Codex). Now Noise IK with long-term keys per device.
   446	- Control and video connections were not bound to one session (Codex). Session token in every secondary handshake.
   447	- No Mac-side approval, no per-phone permissions, sessions survived lock, destructive commands could replay, concurrent phones undefined (Codex). PAIR-3, PAIR-6, CONN-5, CONN-7, CONN-9.
   448	- Keychain lifecycle undefined (Codex). PAIR-4.
   449	- Indicator optional and hotkey P1, while the menu bar cannot be clicked when someone else drives the pointer (fresh, Codex). Pill always on, hotkey at Launch, local input wins.
   450	- usbmuxd is private and iKontroller's cable mode is likely plain networking (fresh, Codex). USB moved to an experiment; Personal Hotspot covered as a normal network.
   451	- Unicode events are ignored by some apps; autocorrect and dictation revise text (fresh, Codex). Shadow buffer diff, committed text only, three insertion paths, an app matrix.
   452	- Follow focus too optimistic (fresh, Codex). Explicit rules, matrix tests, per-app off.
   453	- Relative mode overclaimed for games; key repeat and click counts missing (fresh, Codex). PAD-9 scoped, KEY-7, PAD-2.
   454	- "Real trackpad gestures" was untrue (Codex). Renamed gesture shortcuts with buttons as fallback.
   455	- Dropping encoded frames breaks the stream; zoom on a downscaled stream blurs; coordinates across displays undefined (fresh, Codex). Drop before encoding, acknowledgements, keyframes on request, region capture while zoomed, display geometry in each stream, multi-display at Launch.
   456	- Portrait screen too small to tap (fresh). Picture above a trackpad by default on iPhone.
   457	- Heartbeat at 500 ms would release a held key during ordinary Wi-Fi stalls (fresh). 100 ms heartbeat with full held state, 1 s release, re-press on recovery, immediate release on background.
   458	- Volume and brightness are not universal; sleep via `pmset` weaker than the power call; Shortcuts CLI needs timeouts and identifiers (fresh, Codex). Probing, honest disabled states, MED-2, MED-3, SYS-2, SC-1.
   459	- Free account limits incomplete; distribution undecided; Mac App Store impossible for this host (Codex). Section 11, HOST-9, Release phase.
   460	- P0 and P1 both shipped, so the tiers meant nothing; security items were P1 (Codex). Tiers are now Launch, 1.x, Later; QR, history, hotkey and pill are Launch.
   461	- The daily couch and helper flow needed Siri and fewer taps (fresh). App Intents at Launch; Control Center and Live Activity in 1.x after the extension check.
   462	- Mode bar put the keyboard at the top; landscape undefined; layouts had no way out; modifiers missing for ⌘-click (fresh). Keys key in the bottom bar, landscape rail, floating exit button at Launch, PAD-7, PAD-11.
   463	- Night contrast failures and a colour-only connection dot (fresh). Paper on rust, inked key edges, shaped dot states.
   464	- Competitor table stale and overclaiming (Codex). Rewritten from the saved pages, with TouchNow's full list.
   465	- Measures were proxies (fresh, Codex). Clock-synchronised input latency, capture-to-display pipeline latency, longest stall, named reconnect triggers, idle cost split by state.
   466	- Simulator-only exit tests would miss multi-touch, dictation, gyroscope and real Wi-Fi (fresh). The iPhone joins from M1.
   467	- Tests need determinism (Codex). In-memory transport, fault injector, fuzzing, alongside the real-app runs.
   468	- Layout parity was a list of nouns (Codex). Chording, dead zones, diagonals, repeat, undo, duplicate, locking, starter layouts, per-app switching all at Launch.
   469	- Edit on phone could destroy content (Codex). Moved to 1.x with plain-field and revision rules.
   470	- Deployment matrix too wide to test (fresh, Codex). Targets iOS 18 and macOS 15, tested on 26.5 only, stated plainly.
   471	
   472	**Disagreed, with reasons**
   473	- *Codex: use mutual TLS 1.3 with certificates instead of a custom handshake.* Generating and importing self-signed identities on iOS without third-party code is heavy and easy to get wrong. Noise IK is a published, widely deployed protocol (WireGuard and WhatsApp use the Noise framework) built from three CryptoKit primitives, and its correctness can be checked against published test vectors. The risk is our own implementation; the vectors, fuzzing and code review address it.
   474	- *Codex: use a PAKE for code pairing.* CryptoKit has none, and adding one means third-party crypto. QR pairing carries a high-entropy secret and needs no PAKE; code comparison at 1.x uses a commit-then-reveal exchange and asks the user to compare on both screens.
   475	- *Codex: cut apps, Shortcuts, clipboard pull, manual address, keep awake and Ferry actions from Launch.* Hatim asked for the whole Mac from the phone, and these are among the cheapest features to build (`NSWorkspace`, the `shortcuts` tool, the pasteboard). They are also what separates Ferry from iKontroller. They stay, behind per-phone permissions.
   476	- *Codex: split Ferry Host into a sandboxed network broker and a privileged service over XPC.* Right for a public product, too heavy for this build. The decoder is bounded and fuzzed, and every command passes one policy check. The split is listed for the release phase.
   477	- *Codex: require Mac-side confirmation at first use of screen, clipboard, files, Shortcuts and power.* With per-phone permission switches granted at Allow time and the control pill naming what is in use, a second confirmation per feature adds friction for the owner without adding much safety. Kept as a possible setting.
   478	- *Codex: 10,000 fault-injection cycles and named Intel hardware.* The fault injector runs thousands of cycles in unit tests cheaply; on-device runs use the named cases in section 13. There is no Intel Mac to test on.
   479	- *Fresh reviewer: default Follow focus to Ask.* The automatic keyboard is the feature iKontroller's users asked for. The rules in KEY-4 (focus changes only, debounce, never reopen for the same field, per-app off) handle editors that keep a field focused. If the matrix shows a high false-open rate, the default changes.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "stat -f '%Sm %z %N' -t '%Y-%m-%d %H:%M:%S' docs/PRD.md && git status --short docs/PRD.md docs/reviews/round1-codex.md && git diff -- docs/PRD.md | sed -n '1,220p'" in /Users/hatim/Desktop/ferry
 exited 128 in 1231ms:
2026-10-10 21:40:19 48635 docs/PRD.md
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-QB2QflBN' (errno=Operation not permitted)
2026-10-10 21:40:23.840 xcodebuild[73645:358555]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:40:23.952 xcodebuild[73645:358554] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-hrxlM236' (errno=Operation not permitted)
2026-10-10 21:40:24.312 xcodebuild[73651:358588]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:40:24.422 xcodebuild[73651:358587] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
fatal: not a git repository (or any of the parent directories): .git

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "shasum -a 256 docs/PRD.md && sed -n '107,135p' docs/PRD.md && sed -n '354,367p' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
213d99803f101bf28149ea41ac196d60f8fa7b74c2122365b6e3a0aa33e0aef1  docs/PRD.md
### 6.1 Pairing, trust and permissions

| ID | Requirement | Tier |
|---|---|---|
| PAIR-1 | Ferry Host advertises itself by Bonjour only while running; it lists nothing about paired phones. The phone lists nearby Macs by computer name. | L |
| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
| PAIR-3 | The phone scans the QR, connects, proves it holds the token, and sends its name and public key. The Mac then shows "Eight wants to control this Mac" with the phone's key fingerprint and the permission switches (PAIR-6). Nothing is trusted until the owner clicks Allow at the Mac and the phone then answers with an encrypted confirmation, which proves it holds the session keys (a replayed first message cannot). | L |
| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
| PAIR-6 | Per-phone permissions, set at Allow time and changed in Settings: Pointer and keyboard (always on), Screen, Clipboard, Files, Shortcuts, Power (lock, sleep, restart, shut down), Apps (launch and quit). | L |
| PAIR-7 | Connection history on the Mac: phone, start, end, permissions used. Kept for 30 days. | L |
| PAIR-8 | A phone can be paired with several Macs and switch between them. | L |
| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used. | 1.x |

### 6.2 Connection and sessions

| ID | Requirement | Tier |
|---|---|---|
| CONN-1 | Bonjour discovery and direct connection on the local network, including Personal Hotspot. | L |
| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
| CONN-3 | Reconnect within 2 s without a tap after the cases in section 4. | L |
| CONN-4 | Heartbeat every 100 ms carrying the phone's full held-input state. Ferry Host releases everything a session holds 1 s after the last heartbeat, re-presses keys still held when a stalled link recovers, and releases at once when the app leaves the foreground. | L |
| CONN-5 | One phone in control at a time. A second paired phone asks to take over; the Mac shows the handoff in the pill. Each session releases only its own held input. | L |
| CONN-6 | Link quality from measured round trip and loss, shown as the shape of the connection dot (solid, ring, rust diamond) with a word next to it when not good. Diagnostics shows the numbers. | L |
| CONN-7 | When the Mac locks, logs out or switches user: Ferry Host releases input, stops the screen stream and refuses everything except media keys, volume, display sleep and sleep. The phone shows "Mac is locked". | L |
| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
| CONN-10 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
| CONN-11 | USB cable transport. | Later (experiment) |
**FerryKit** is one local Swift package used by both apps: wire schema, framing, the Noise handshake and transport, pairing, the layout model, the text diff engine, and an in-memory transport with a fault injector for tests.

**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.

**Security.**
- Each device has a long-term Curve25519 key pair (CryptoKit) in the Keychain, this-device-only, non-synchronising.
- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. That gives mutual authentication, forward secrecy and encrypted frames, built from CryptoKit's X25519, ChaChaPoly, SHA-256 and HKDF. The implementation must pass the published Noise test vectors before anything uses it.
- **Pairing** uses the same handshake with the Mac key from the QR code; the first payload carries the one-time token, the phone's name and model. The token is checked in constant time, used once, and expires in 2 minutes; the Mac still requires Allow.
- **Channel binding.** After the control handshake, Ferry Host issues a random 32-byte session token over the encrypted channel. The video and bulk handshakes carry it in their first payload, with their role, so they are bound to that session.
- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs.

**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.


codex
v0.2 is substantially stronger and suitable for the stated personal-prototype scope once the issues below are specified.

## Round-1 blockers

| Round-1 blocker | Status | Reason |
|---|---|---|
| #2 six-digit PIN used as key | **Resolved** | Launch pairing now uses a 128-bit one-time QR secret and pinned Mac key. |
| #8 dropping encoded H.264 frames | **Resolved** | Frames are dropped before encoding; GOP recovery and parameter-set delivery are defined. |
| #11 unsupported `usbmuxd` transport | **Resolved** | USB is explicitly experimental and post-launch. |
| #18 free-signing/distribution assumptions | **Resolved** | The build is clearly a seven-day personal prototype; paid distribution is separate. |
| #20 no Mac-side approval | **Resolved** | PAIR-3 now requires Allow at the Mac and an encrypted phone confirmation. |
| #24 unbound secondary connections | **Partly resolved** | The random session token is a viable binding mechanism, but identity, role, expiry, consumption and invalidation rules remain unspecified. |
| #27 sessions survive lock/user switch | **Partly resolved** | Input and capture stop, but the session and secondary tokens survive; post-unlock restoration and console-user binding are undefined. |
| #28 undifferentiated authority | **Partly resolved** | Grants exist, but pointer/keyboard are mandatory, media has no grant, Power is overly broad, and defaults are absent. |
| #41 meaningless priorities | **Resolved** | Launch/1.x/Later now have distinct meanings. |
| #43 security features not launch blockers | **Resolved** | QR pairing, history, pill and kill hotkey are Launch requirements. |
| #56 distribution undecided | **Resolved for this prototype** | Direct public distribution is correctly deferred to a paid release phase. |
| #57 identity-based transport | **Resolved in substance** | Noise IK provides pinned device identities and authenticated encryption; mTLS is not uniquely required. |

## Recorded disagreements

- **Noise instead of mTLS: accept the conclusion, not the assurance claim.** Noise IK is reasonable here. Test vectors and fuzzing demonstrate conformance and parser robustness, not overall cryptographic correctness. Public release still needs an audited implementation or independent review.
- **No PAKE for QR: accept.** A random 128-bit QR token does not need a PAKE. The future six-digit method needs ephemeral DH plus a transcript-derived short authentication string, explicit comparison/confirmation on both devices, and abort-on-mismatch; “commit-then-reveal” alone is underspecified.
- **Keep the broad Launch scope: accept as an owner decision.** Apps, Shortcuts and pasteboard integration are cheap to call, but not cheap to secure and test; milestones should reflect that.
- **Defer the XPC broker: accept for the personal prototype.** However, Appendix A says it is in the release phase while milestone “Release phase” does not include it. Add it explicitly as a public-release security gate.
- **No repeated first-use confirmations: accept conditionally.** Explicit Mac-side grants can replace repeated prompts if sensitive grants default off and remain independently revocable. The current permission model does not yet meet that condition.
- **No Intel/10,000-device test requirement: accept no Intel testing.** Do not accept the claim that fault injection runs “thousands” until the test plan specifies count, seeds and pass criteria.
- **Automatic Follow Focus: accept for this prototype**, provided a measurable false-open gate is added before treating Automatic as validated.

## Current findings

1. **Blocker — NEW: KEY-1 can delete unrelated Mac text.** The shadow assumes the Mac caret remains after Ferry’s last insertion. A local click, arrow, selection change, undo, app-driven caret move or reconnect can make autocorrection backspaces erase other content.  
   **Fix:** Define a typing epoch. Invalidate composition/shadow state on focus or selection change, any navigation/pointer action, local input, reconnect and keyboard dismissal. Permit retroactive deletion only while the caret invariant is confirmed; otherwise switch to append-only insertion. Add concurrent-caret tests.

2. **Major — NEW: pasteboard restoration is racy.** Restoring immediately can happen before the target processes ⌘V, while restoring later can overwrite a clipboard change made by the user or another app. AppKit exposes `changeCount` specifically for checking continued ownership.  
   **Fix:** Preserve all pasteboard items, record ownership/change count, restore only if Ferry still owns it, and test a bounded handoff delay per supported app. Never overwrite a subsequent change. [Apple NSPasteboard documentation](https://developer.apple.com/documentation/appkit/nspasteboard/changecount)

3. **Major — secondary-channel lifecycle remains incomplete.**  
   **Fix:** Associate tokens with the control peer’s exact static key and handshake hash; issue distinct single-use video/bulk tokens bound to role and protocol version; expire them quickly; consume atomically; invalidate them on control closure, lock, revocation and handoff. Put version/role/session ID in the Noise prologue.

4. **Major — the Noise forward-secrecy claim is too broad.** IK’s first initiator payload lacks forward secrecy against later responder-static-key compromise, and responder transport initially has weaker guarantees until it receives initiator transport.  
   **Fix:** Say precisely what is protected, require the phone’s encrypted confirmation/hello before the Mac sends session secrets, and test replayed first messages. The Noise specification also recommends its handshake hash for channel binding. [Noise specification](https://noiseprotocol.org/noise.html)

5. **Major — lock policy and permissions disagree.** CONN-7 permits media, volume, display sleep and sleep while locked, but media has no permission and Power is bundled.  
   **Fix:** Add separate Input, Media and narrowly divided Power grants; default sensitive grants off; enforce grants even for locked-state exceptions; require a fresh control handshake after unlock or bind resumption to the same console session.

6. **Major — KEY-2 remains underdefined.** Character-to-keycode mapping must cover dead keys, modifiers and layout changes; mixing paths within a word can change semantics. Apple confirms apps may ignore Unicode event strings.  
   **Fix:** Define the mapping algorithm, modifier isolation, grapheme/normalization rules, and stable per-app fallback order. [Apple CGEvent documentation](https://developer.apple.com/documentation/coregraphics/cgevent/keyboardsetunicodestring%28stringlength%3Aunicodestring%3A%29)

7. **Major — still untestable.** Missing quantified criteria include Follow Focus false-open rate and field identity/reset rules; security cases for wrong/expired/replayed/cross-role tokens; permission revocation mid-operation; lock/switch/unlock transitions; duplicate request IDs across host restart; handshake flooding; and deterministic fault-test counts/seeds. Add these to section 13.

**Verdict: approve after listed changes.**
hook: Stop
hook: Stop Completed
tokens used
77,559
v0.2 is substantially stronger and suitable for the stated personal-prototype scope once the issues below are specified.

## Round-1 blockers

| Round-1 blocker | Status | Reason |
|---|---|---|
| #2 six-digit PIN used as key | **Resolved** | Launch pairing now uses a 128-bit one-time QR secret and pinned Mac key. |
| #8 dropping encoded H.264 frames | **Resolved** | Frames are dropped before encoding; GOP recovery and parameter-set delivery are defined. |
| #11 unsupported `usbmuxd` transport | **Resolved** | USB is explicitly experimental and post-launch. |
| #18 free-signing/distribution assumptions | **Resolved** | The build is clearly a seven-day personal prototype; paid distribution is separate. |
| #20 no Mac-side approval | **Resolved** | PAIR-3 now requires Allow at the Mac and an encrypted phone confirmation. |
| #24 unbound secondary connections | **Partly resolved** | The random session token is a viable binding mechanism, but identity, role, expiry, consumption and invalidation rules remain unspecified. |
| #27 sessions survive lock/user switch | **Partly resolved** | Input and capture stop, but the session and secondary tokens survive; post-unlock restoration and console-user binding are undefined. |
| #28 undifferentiated authority | **Partly resolved** | Grants exist, but pointer/keyboard are mandatory, media has no grant, Power is overly broad, and defaults are absent. |
| #41 meaningless priorities | **Resolved** | Launch/1.x/Later now have distinct meanings. |
| #43 security features not launch blockers | **Resolved** | QR pairing, history, pill and kill hotkey are Launch requirements. |
| #56 distribution undecided | **Resolved for this prototype** | Direct public distribution is correctly deferred to a paid release phase. |
| #57 identity-based transport | **Resolved in substance** | Noise IK provides pinned device identities and authenticated encryption; mTLS is not uniquely required. |

## Recorded disagreements

- **Noise instead of mTLS: accept the conclusion, not the assurance claim.** Noise IK is reasonable here. Test vectors and fuzzing demonstrate conformance and parser robustness, not overall cryptographic correctness. Public release still needs an audited implementation or independent review.
- **No PAKE for QR: accept.** A random 128-bit QR token does not need a PAKE. The future six-digit method needs ephemeral DH plus a transcript-derived short authentication string, explicit comparison/confirmation on both devices, and abort-on-mismatch; “commit-then-reveal” alone is underspecified.
- **Keep the broad Launch scope: accept as an owner decision.** Apps, Shortcuts and pasteboard integration are cheap to call, but not cheap to secure and test; milestones should reflect that.
- **Defer the XPC broker: accept for the personal prototype.** However, Appendix A says it is in the release phase while milestone “Release phase” does not include it. Add it explicitly as a public-release security gate.
- **No repeated first-use confirmations: accept conditionally.** Explicit Mac-side grants can replace repeated prompts if sensitive grants default off and remain independently revocable. The current permission model does not yet meet that condition.
- **No Intel/10,000-device test requirement: accept no Intel testing.** Do not accept the claim that fault injection runs “thousands” until the test plan specifies count, seeds and pass criteria.
- **Automatic Follow Focus: accept for this prototype**, provided a measurable false-open gate is added before treating Automatic as validated.

## Current findings

1. **Blocker — NEW: KEY-1 can delete unrelated Mac text.** The shadow assumes the Mac caret remains after Ferry’s last insertion. A local click, arrow, selection change, undo, app-driven caret move or reconnect can make autocorrection backspaces erase other content.  
   **Fix:** Define a typing epoch. Invalidate composition/shadow state on focus or selection change, any navigation/pointer action, local input, reconnect and keyboard dismissal. Permit retroactive deletion only while the caret invariant is confirmed; otherwise switch to append-only insertion. Add concurrent-caret tests.

2. **Major — NEW: pasteboard restoration is racy.** Restoring immediately can happen before the target processes ⌘V, while restoring later can overwrite a clipboard change made by the user or another app. AppKit exposes `changeCount` specifically for checking continued ownership.  
   **Fix:** Preserve all pasteboard items, record ownership/change count, restore only if Ferry still owns it, and test a bounded handoff delay per supported app. Never overwrite a subsequent change. [Apple NSPasteboard documentation](https://developer.apple.com/documentation/appkit/nspasteboard/changecount)

3. **Major — secondary-channel lifecycle remains incomplete.**  
   **Fix:** Associate tokens with the control peer’s exact static key and handshake hash; issue distinct single-use video/bulk tokens bound to role and protocol version; expire them quickly; consume atomically; invalidate them on control closure, lock, revocation and handoff. Put version/role/session ID in the Noise prologue.

4. **Major — the Noise forward-secrecy claim is too broad.** IK’s first initiator payload lacks forward secrecy against later responder-static-key compromise, and responder transport initially has weaker guarantees until it receives initiator transport.  
   **Fix:** Say precisely what is protected, require the phone’s encrypted confirmation/hello before the Mac sends session secrets, and test replayed first messages. The Noise specification also recommends its handshake hash for channel binding. [Noise specification](https://noiseprotocol.org/noise.html)

5. **Major — lock policy and permissions disagree.** CONN-7 permits media, volume, display sleep and sleep while locked, but media has no permission and Power is bundled.  
   **Fix:** Add separate Input, Media and narrowly divided Power grants; default sensitive grants off; enforce grants even for locked-state exceptions; require a fresh control handshake after unlock or bind resumption to the same console session.

6. **Major — KEY-2 remains underdefined.** Character-to-keycode mapping must cover dead keys, modifiers and layout changes; mixing paths within a word can change semantics. Apple confirms apps may ignore Unicode event strings.  
   **Fix:** Define the mapping algorithm, modifier isolation, grapheme/normalization rules, and stable per-app fallback order. [Apple CGEvent documentation](https://developer.apple.com/documentation/coregraphics/cgevent/keyboardsetunicodestring%28stringlength%3Aunicodestring%3A%29)

7. **Major — still untestable.** Missing quantified criteria include Follow Focus false-open rate and field identity/reset rules; security cases for wrong/expired/replayed/cross-role tokens; permission revocation mid-operation; lock/switch/unlock transitions; duplicate request IDs across host restart; handshake flooding; and deterministic fault-test counts/seeds. Add these to section 13.

**Verdict: approve after listed changes.**
exit 0
