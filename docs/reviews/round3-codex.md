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
session id: 01a12728-37ce-73c2-bf85-1c4291f56426
--------
user
Round 3 sign-off review. docs/PRD.md is now v0.4. Your round-2 review is docs/reviews/round2-codex-final.md and a second reviewer's round-2 review is docs/reviews/round2-fresh.md. Appendix A of the PRD records how every round-2 finding was handled. Check, briefly: (1) each of your round-2 findings 1-7 and the second reviewer's findings 1-12: addressed, partly, or not, one line each; (2) any contradiction inside the PRD introduced by the v0.3/v0.4 edits (e.g. between PAIR-1 neutral Bonjour names and other sections, CONN numbering references, milestone S/M3a/M3b and the test plan, PAIR-6 defaults vs the lock policy CONN-7, KEY-1 epochs vs KEY-2 paths); (3) whether docs/design/screens.src.html (the sketch source) now matches the PRD for pairing (Scan, Check the code, Pair a phone, Allow), keyboard, media, menu, pill, first run and the locked state. Only report problems that would cause wrong behaviour or a build-blocking ambiguity; skip style. Under 600 words. End with exactly one of: APPROVE, or APPROVE AFTER: <list>, or REJECT: <reasons>.
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
hook: SessionStart
hook: SessionStart Completed
hook: UserPromptSubmit
hook: UserPromptSubmit Completed
codex
I’ll trace every round-2 item through Appendix A and the normative PRD text, then cross-check the sketch’s visible states and interaction wording. I’ll keep the sign-off limited to behavior or implementation blockers.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "wc -l docs/PRD.md docs/reviews/round2-codex-final.md docs/reviews/round2-fresh.md docs/design/screens.src.html && sed -n '1,240p' docs/reviews/round2-codex-final.md && sed -n '1,300p' docs/reviews/round2-fresh.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     526 docs/PRD.md
      54 docs/reviews/round2-codex-final.md
      18 docs/reviews/round2-fresh.md
     965 docs/design/screens.src.html
    1563 total
# Round 2, Codex, on PRD v0.2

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
# Round 2, second fresh-eyes reviewer (Claude subagent), on PRD v0.2

Verdict: approve after listed changes. Noise IK with a QR-carried Mac key plus Allow is a good fit. Findings 1, 2, 3, 5, 7 and 12 before M0; the rest during M0.

1. Major, HOST-5. A zero-distance move posted at the HID tap reset the HID idle counter (107 s to 0.07 s). Tag injected events and use a listen-only HID tap; secure input hides keystrokes from taps.
2. Major, IK message 1 is replayable. The token itself is safe (a replayer cannot derive message 2 keys), but side effects remain: a second Allow sheet, a burnt token, a history row, or dropping the live session. Act on nothing in message 1; move tokens to the first transport message; prologue `ferry/1` plus role; note message 1 lacks forward secrecy against later Mac-key theft.
3. Major, PAIR-2/3. A photographed or screen-shared QR lets someone race the real phone; a Mac-only fingerprint has nothing to compare with. Show a 6-digit handshake-derived code on both screens; cancel pending Allow on token reuse; exclude the pairing window from capture (`sharingType = .none`).
4. Major, PAIR-6. With pointer and keyboard always on, a phone can open Terminal and run anything. Say so on the Allow sheet; make Input a switch.
5. Major, PAIR-4 and INT-1. Intents run while the phone is locked: use after-first-unlock keychain access. On macOS `kSecAttrAccessible` applies only with the data-protection keychain, which needs an application-identifier entitlement and so a provisioning profile; check the personal team can issue one. Define the intent session (control only, cached address, no takeover, no held input, time budget, authentication policy per intent). iOS 26 deprecates `openAppWhenRun` for `supportedModes`; iOS 18 needs both.
6. Minor, Noise on CryptoKit (each run here): 12-byte nonce as 4 zero bytes plus little-endian counter; send ciphertext plus tag, never `combined`; HKDF with ck as salt reproduces Noise's HKDF including empty-input Split; the 32-byte protocol name is used raw; CryptoKit throws on low-order points (test separately); close on first AEAD failure; 2-byte length per message on TCP; no rekey needed.
7. Major, milestones. Riskiest work last; about 95 Launch rows for one builder. Start with a device spike: capture to encode to decode latency with live `sourceRect`; synthetic lock, Spaces, brightness, display off, `IOPMSleepSystem`; an Action-button intent on a locked phone; AX focus in Chrome, VS Code, Slack; the HOST-5 fix. Move the mark to M6, split M3, add a daily-driver checkpoint, name what may slip.
8. Major, private interfaces. `CGSSessionScreenIsLocked` is not in CGSession.h; brightness on Apple silicon may need DisplayServices. Allow private interfaces in the personal build behind adapters with fallbacks, listed for release.
9. Minor, Local Network (TN3179). Bonjour registration needs it on macOS 15+, accepting TCP does not; Terminal-launched programs are exempt, so test the Host as an app; resetting the grant arrived after 26.5, so denial needs a second account; the phone needs its usage strings and off states; list the apple-events entitlement.
10. Major, KEY-1. No reset rule: reset on click, focus change, arrow, Tab, Return; cap backspaces at characters typed since reset.
11. Major, first week: the Mac idles to sleep or locks mid-film; the build expires on day 7 and the Action button fails silently; run the Host from /Applications; Bonjour advertises the owner's name on public Wi-Fi.
12. Major, sketch contradicts the PRD: code entry pairing (PAIR-9 is 1.x) with no Allow; the Mac pair window says "type this code" and knows the phone's name early; no Scan or Waiting for Allow screen; Edit on phone and phone volume buttons shown though 1.x; "reaches whatever is playing" overclaims; first run lacks Local Network while the menu shows it as a live state; the pill does not say what is in use; no Mac is locked screen.

Verified here: CryptoKit nonce size, combined layout, HKDF equivalence, low-order rejection (Swift runs); HID idle reset by posting; listen-only tap sees pid and user data; CGSession.h keys and the live session dictionary; SCStream.h `sourceRect` and `updateConfiguration`; IOPMLib.h console-user sleep; SecItem.h data-protection rule; AppIntents 26.5 `authenticationPolicy` and `supportedModes` deprecation; NSWindow.h `sharingType`; TN3179 text. Not verified (would disturb the Mac): synthetic lock, Spaces, built-in brightness keys on M4, `pmset displaysleepnow`, a personal-team Mac profile, low-order behaviour on iOS 18, `sharingType` against ScreenCaptureKit.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '1,220p' docs/PRD.md && sed -n '221,440p' docs/PRD.md && sed -n '441,560p' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
# Ferry: product requirements

| | |
|---|---|
| Product | Ferry, an iPhone and iPad app that controls a Mac, plus Ferry Host, the Mac app it talks to |
| Owner | Hatim Alshehri |
| Status | v0.4, 2026-10-10. Revised after review rounds 1 and 2 (Claude, two fresh-eyes reviewers, Codex). |
| Design source | Loom's UI contract (`~/Desktop/Loom/loom-site/docs/DESIGN.md`), applied to native iOS and macOS. Sketch: `docs/design/ferry-screens.html` |
| Benchmark | iKontroller 2.3 (iOS app plus iKontroller Desktop for Mac) |

## 0. Two-minute read

| Question | Answer |
|---|---|
| What is it | Your iPhone becomes the trackpad, keyboard, screen, remote and game controller for your Mac. Ferry Host sits in the Mac's menu bar and carries out what the phone asks. |
| Why it beats iKontroller | iKontroller is a layout builder for gaming-style control. Ferry matches every iKontroller control, then adds a keyboard with Mac keys that opens by itself when you click into a text field on the Mac (iKontroller's top review asks for exactly this), a live screen, media and volume, app switching, lock and sleep, Mac Shortcuts, clipboard, Siri, and layouts that switch with the app in front. |
| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
| How it pairs | Scan a QR code on the Mac, check that both screens show the same six digits, click Allow on the Mac and choose what that phone may do. After that the two devices recognise each other with keys stored in their Keychains, and every byte between them is encrypted. |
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
| PAIR-1 | Ferry Host advertises itself by Bonjour under a neutral name (`Ferry` plus a short random ID) and lists nothing about paired phones, so a public Wi-Fi does not learn the owner's name from Ferry. A paired phone shows the Mac's real name, learned at pairing; an unpaired phone shows "A Mac with Ferry". | L |
| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
| PAIR-3 | The phone scans the QR, completes the handshake and sends its first encrypted message; only then does the Mac show the Allow sheet. Both screens show the same **6-digit match code** derived from the handshake hash, so the owner can see that the phone in hand is the one asking (someone who photographed the QR would show a different code). The Allow sheet names the phone, shows the code and the permission switches (PAIR-6), and says plainly that Input lets a phone do anything a person at the keyboard can. Nothing is trusted until the owner clicks Allow. A used token presented again cancels any pending Allow and warns on both screens. The pairing window is excluded from screen capture and screen sharing. | L |
| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced: on iOS readable after first unlock (so Siri and the Action button work while the phone is locked); on macOS in the data-protection keychain if the personal team can provision Ferry Host with an application identifier (checked in M0), otherwise in the login keychain restricted to Ferry Host. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
| PAIR-6 | Per-phone permissions, set on the Allow sheet and changed any time in Settings, each revocable on its own. **On by default:** Input (pointer and keyboard), Media (transport, volume, output, brightness), Apps (switch, launch, hide, quit), Lock and display off, Sleep and keep awake. **Off by default:** Screen, Clipboard, Files, Shortcuts, Restart and shut down. The Allow sheet shows every switch, so the owner turns on what that phone needs in the same step. A phone with Input off works as a media remote only. Revoking a permission stops anything using it within 1 s. | L |
| PAIR-7 | Connection history on the Mac: phone, start, end, permissions used. Kept for 30 days. | L |
| PAIR-8 | A phone can be paired with several Macs and switch between them. | L |
| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used: an ephemeral key exchange in which the phone commits to its key before seeing the Mac's, a code derived from the whole transcript, the user confirming the match on both devices, and an abort on mismatch. Specified in full before it is built. | 1.x |

### 6.2 Connection and sessions

| ID | Requirement | Tier |
|---|---|---|
| CONN-1 | Bonjour discovery and direct connection on the local network, including Personal Hotspot. | L |
| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
| CONN-3 | Reconnect within 2 s without a tap after the cases in section 4. | L |
| CONN-4 | Heartbeat every 100 ms carrying the phone's full held-input state. Ferry Host releases everything a session holds 1 s after the last heartbeat, re-presses keys still held when a stalled link recovers, and releases at once when the app leaves the foreground. | L |
| CONN-5 | One phone in control at a time. A second paired phone asks to take over; the Mac shows the handoff in the pill. Each session releases only its own held input. | L |
| CONN-6 | Link quality from measured round trip and loss, shown as the shape of the connection dot (solid, ring, rust diamond) with a word next to it when not good. Diagnostics shows the numbers. | L |
| CONN-7 | **Locked Mac.** When the screen locks, Ferry Host releases input, closes the video and bulk channels, invalidates their tokens, and keeps the control session in a Locked state that allows only what the phone is granted among: media, volume, display off, sleep. The phone shows "Mac is locked". On unlock, Ferry Host closes that session and the phone reconnects with a fresh handshake (within 2 s). Logging out or switching user closes every session; each Mac user runs their own Ferry Host. | L |
| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
| CONN-10 | **Phone-side permissions.** Ferry declares its Bonjour service, Local Network and camera reasons. When Local Network is off it says so and offers Add by address; when the camera is off, Scan says how to turn it on. | L |
| CONN-11 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
| CONN-12 | USB cable transport. | Later (experiment) |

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
| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it typed and sends only the difference, so an autocorrection becomes backspaces plus the corrected word. Text still being composed (marked text, dictation still revising) is sent only once committed. **Typing epochs** keep corrections from deleting anything else: an epoch ends on a Mac focus or selection change (where Accessibility reports it), any pointer action, navigation key, Tab or Return from the phone, any local input on the Mac, an app switch, a reconnect, and closing the keyboard. A correction may delete back only through text Ferry typed in the current epoch; in fields that do not report their selection, at most through the current word. When an edit would cross the epoch start, Ferry sends the new text without deleting. | L |
| KEY-2 | **Insertion paths.** Text is NFC-normalised and sent one grapheme cluster at a time, each cluster through one path only. (1) *Key codes:* when the Mac's current input source can produce the cluster with one key plus at most Shift and Option and no dead key, Ferry Host sends that key with exactly those modifiers and no others. The map is built from the input source's key layout and rebuilt when the input source changes. (2) *Unicode event* for everything else (Arabic, emoji, accented text that needs dead keys). (3) *Paste* for apps that ignore Unicode events, turned on per app: Ferry Host saves every pasteboard item, writes the text, sends ⌘V, waits a per-app handoff delay (300 ms default), and restores the saved items only if the pasteboard change count shows nobody else wrote to it meanwhile. Per-app order defaults to 1 then 2; the app matrix in section 13 records what each tested app needs. Sticky modifiers on the key row never apply to typed text. | L |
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
| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
| INT-2 | The phone stays awake in Screen and Layouts, and in Media while something plays. | L |
| INT-4 | **Build expiry.** Ferry reads its own provisioning expiry, shows the days left in Settings, and warns 48 hours ahead, so a free-account build never fails silently on day 7. | L |
| INT-5 | **Mac stays reachable.** Optional Ferry Host setting: keep the Mac awake while a phone is connected and the Mac is on power. When the Mac is asleep or locked anyway, the phone says to wake it at the Mac. | L |
| INT-3 | Control Center controls and a Live Activity with media controls. | 1.x (needs an extension; checked against the free account's limits first) |

### 6.13 Ferry Host (Mac)

| ID | Requirement | Tier |
|---|---|---|
| HOST-1 | Menu bar app with no Dock icon: status, Pair a phone, Pause control, phones, permissions, Settings, Quit. | L |
| HOST-2 | First run walks through Accessibility (checked two ways: posting events and reading other apps), Screen Recording, and Automation for System Events, Music and Spotify, each with its live state. Local Network has no status call, so Ferry Host reports what it observes: advertising works, or advertising was refused (Bonjour registration needs Local Network access on macOS 15 and later, while accepting connections does not, so a manual address still works). Revoked permissions are noticed and shown. | L |
| HOST-3 | **Control pill**, shown for as long as a phone is connected, over every Space and full-screen app at the top centre. Full size (phone name, what it is using, Stop) while input arrives and for 3 s after, and the whole time Screen is streaming; between inputs it shrinks to the Ferry mark at half opacity, so a movie on the couch is not covered. It never disappears while a session is open. | L |
| HOST-4 | **Pause hotkey** ⌃⌥⌘P pauses and resumes control from the Mac keyboard. | L |
| HOST-5 | **Local input wins.** When the Mac's own keyboard, mouse or trackpad is used, phone input pauses for 2 s. | L |
| HOST-6 | Start at login. | L |
| HOST-7 | Settings: phones (permissions, forget, block), history, start at login, pointer speed. | L |
| HOST-8 | Sends the front app's identity to the phone when it changes (for LAY-18 and KEY-4). | L |
| HOST-9 | Hardened runtime with the Apple Events entitlement, outside the App Sandbox (the sandbox forbids controlling other apps). Installed in /Applications so the login item and permission grants stay attached to one copy. Signed with the same Apple Development identity on every build, so macOS keeps its grants across rebuilds. | L |
| HOST-10 | **Private interfaces** are allowed in this personal build only behind an adapter with a public fallback and an honest "not available" state, and each is listed for the release phase. Known so far: the locked-session key in the session dictionary (undocumented), and possibly DisplayServices for built-in brightness if synthetic brightness keys do nothing on Apple silicon. | L |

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
- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. Built from CryptoKit's X25519, ChaChaPoly and SHA-256 (Noise's HMAC-based key derivation written out directly), it must pass the published Noise test vectors before anything uses it. Vectors and fuzzing prove conformance and robust parsing; an independent review of the implementation is a release-phase gate.
- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model, plus the pairing token when pairing (single-use and expired within 2 minutes, so a later theft gains nothing). Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
- **CryptoKit details**, each covered by a test: the ChaChaPoly nonce is 4 zero bytes then the 64-bit counter little-endian; messages carry ciphertext plus tag (never CryptoKit's combined form, which prepends the nonce); the protocol name is exactly 32 bytes, so the initial hash is the name itself; CryptoKit's HKDF with the chaining key as salt and empty info reproduces Noise's HKDF, including the empty input of Split; a low-order public key makes CryptoKit throw, which ends the handshake (not covered by the published vectors, so tested separately); the first decryption failure closes the connection; each Noise message on TCP has a 2-byte length prefix; no rekey, since every connection starts a new handshake.
- **Prologue.** Every handshake's prologue is `ferry/1` plus the channel role (pair, control, video, bulk), so a handshake for one role can never be accepted as another.
- **Pairing** uses the same handshake with the Mac key from the QR code. The token is compared in constant time and consumed on first use; the Mac still requires Allow and the phone's encrypted confirmation (PAIR-3).
- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key and carry the token and the control session ID in its first payload. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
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

**Local input wins.** Ferry Host watches seconds since the last hardware input event (`CGEventSource.secondsSinceLastEventType` on the HID state, which needs no extra permission; read on this Mac 2026-10-10) and pauses phone input for 2 s after local activity. Measured on this Mac: events posted at the HID tap reset that counter, events posted at the session tap do not. So Ferry Host posts at the session tap, and also treats activity as local only when the counter is younger than its own last injection. M1 confirms that session-tap events move the pointer and reach every probe target.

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

**What may slip from Launch to 1.x if time runs short**, in this order: SCR-4 region zoom (fallback: zoom the full-resolution stream), SCR-5 mixed-display mapping beyond one display, LAY-12 layout files, LAY-15 editor extras, the iPad layout. Everything else holds.

| # | Scope | Exit test |
|---|---|---|
| S | **Spikes first, on the real devices**, each a throwaway that answers one question: (a) ScreenCaptureKit to VideoToolbox to the phone's decoder, latency measured, with the capture region changed live as zoom follows the pointer; (b) lock by shortcut, Space switching by shortcut, brightness keys on the built-in display, display off, system sleep; (c) an Action button intent from a locked iPhone; (d) Accessibility focus in Chrome, VS Code and Slack; (e) a Mac provisioning profile for Ferry Host from the personal team | Each question answered yes or no with evidence in `docs/spikes/`; the PRD updated where an answer is no |
| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (vectors and the CryptoKit detail tests), schema, framing, in-memory transport, fault injector; tokens and fonts in both apps; `make build test` | All three build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors, fuzzing and seeded fault runs |
| M1 | Bonjour, QR pairing with match code and Allow, sessions with heartbeat and release, reconnect, policy and permissions; the Pad (PAD rows); Ferry Host menu, pill, pause hotkey, local input wins | Simulator and iPhone each pair with the real Ferry Host; swipes move the real pointer by the expected amount; clicks, double clicks and scrolls arrive at the probe; every release case and the pairing security cases in section 13 pass |
| M2 | Keyboard (KEY L rows), Follow focus | Typed English, Arabic, emoji and a dictated sentence arrive intact at the probe's text view and web page; typing safety cases pass; the app matrix is filled in; the Follow focus gate is measured |
| M3a | Media, apps, system (MED, APP, SYS L rows) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes, an intent run from the locked phone |
| Daily driver | Hatim uses Ferry for a few days on the couch and at the desk | His notes become the next fixes before M4 |
| M4 | Screen (SCR L rows) | The phone shows the Mac display; touches hit known targets in the probe on each display arrangement available; frame rate and pipeline latency recorded |
| M5 | Layouts (LAY L rows), starter layouts, import and export | Five held controls at once arrive as five held keys in the probe; joystick diagonals, tilt, repeat and per-app switching verified |
| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish, final app icons and mark | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
| Release phase | Paid account, Developer ID signing and notarisation, host updates, TestFlight, persistent-capture entitlement request, pricing. Security gates: an independent review of the Noise and pairing code, and Ferry Host split into a sandboxed network process and a control process over XPC | Decided with Hatim |
| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |

## 13. Test plan

- **Real apps, real devices.** End-to-end runs use the built Ferry Host and the built iOS app, in the simulator and on the iPhone from M1.
- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
- **Ferry Probe** (a Mac test app, never shipped) records what really arrives: an AppKit text view with input methods, a web page logging keydown, input and wheel events with phases, click targets with coordinates, a GameController mouse reader, and a key-hold log. It is the independent witness.
- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
- **App matrix** for typing and Follow focus: TextEdit, Notes, Safari (address bar and a web form), Chrome, Terminal, Xcode, VS Code or Slack, Spotlight, Finder rename, a password field. Recorded: insertion path needed, Follow focus hit, false opens. A field is identified by app process, Accessibility element and role; closing the keyboard suppresses that field until focus leaves it.
- **Follow focus gate.** Automatic stays the default only if, across the matrix, it opens for at least 9 of 10 deliberate focus changes into text fields, and in a 30-minute session of normal use in each editor (Xcode, VS Code or Slack, Terminal) it opens unasked at most once. Otherwise the default becomes Ask.
- **Typing safety cases.** Type, then before the next word: click elsewhere on the Mac, press an arrow on the Mac, undo on the Mac, switch apps, drop the connection. In every case an autocorrection on the phone must not delete text Ferry did not type in that epoch. Paste path: change the clipboard during the handoff delay; Ferry must not overwrite the change.
- **Security cases** (automated where the in-memory transport allows, else on the real apps): wrong token, expired token, reused token, replayed first handshake message, replayed transport message, a video token used for bulk, a token presented by a different phone key, a token after its control session closed, a revoked phone mid-session (closed within 1 s), a permission revoked mid-stream (stopped within 1 s), lock then unlock, user switch, handshake flooding beyond the limits, Ferry Host restart with a command in flight (never run twice).
- **Fault runs.** The in-memory transport runs 2,000 seeded sessions per test pass (seeds fixed in the repo and printed on failure) across 0.5, 2 and 5 percent loss, 50 and 200 ms jitter, 1 s and 5 s stalls and half-open links. Pass: no input held past the release target, no crash, and the session either recovers or reports lost.
- **Test environment as found on 2026-10-10.** The MacBook Air runs with its lid closed on a 4K TV ("Beyond TV", 1920 × 1080 points at 2×) over HDMI, which is the couch case: screen capture must scale a 3840 × 2160 source, brightness keys have no effect, and HDMI volume is likely absent, so MED-2 and MED-3 must show their honest states here. Multi-display mapping is tested when the built-in display is open as a second screen.
- **How Ferry Host is launched for tests.** Programs started from Terminal inherit its privacy grants and are exempt from Local Network checks, so unit-style runs may launch the binary from the shell, but every milestone's exit run launches Ferry Host as an app from /Applications. Testing a refused Local Network grant needs a second user account on macOS 26.5; until then the refused state is tested on the phone only.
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
- *Fresh reviewer: default Follow focus to Ask.* The automatic keyboard is the feature iKontroller's users asked for. The rules in KEY-4 (focus changes only, debounce, never reopen for the same field, per-app off) handle editors that keep a field focused. If the matrix shows a high false-open rate, the default changes (gate in section 13).

### Round 2 (2026-10-10): Codex, a second fresh reviewer, Claude

Raw reviews: `docs/reviews/round2-codex-final.md`, `docs/reviews/round2-fresh.md`. Codex's verdict: approve after listed changes; it accepted the recorded disagreements, some with conditions that are now met.

**Accepted and changed**
- Autocorrect backspaces could delete unrelated text after the Mac's caret moved (Codex, blocker). Typing epochs in KEY-1, typing safety cases in section 13.
- Clipboard restore in the paste path was racy (Codex). Save all items, restore only if the change count is still Ferry's.
- Secondary-channel tokens lacked lifecycle rules (Codex). Per-role, single-use, 10 s tokens bound to the phone key and the control handshake hash, role prologues, invalidation on close, lock, revocation and handoff.
- The forward-secrecy claim was too broad for IK's first message (Codex). Section 9 now says exactly what the first message carries and that nothing secret is sent before the phone's first transport message.
- Lock policy and permissions disagreed; Media had no permission; Power was one switch; no defaults (Codex). Permissions split and defaulted in PAIR-6, enforced in the locked state, fresh handshake after unlock.
- Key code mapping underdefined (Codex). KEY-2 now defines the map, one path per grapheme cluster, modifier isolation, rebuild on input source change.
- Missing quantified tests (Codex). Follow focus gate, security cases, seeded fault runs in section 13.
- The XPC split appeared in the log but not in the release milestone (Codex). Added as a release gate with an independent crypto review.
- Six-digit code pairing underspecified (Codex). PAIR-9 now names the commitment, transcript code, two-sided confirmation and abort.
- Someone who photographed the QR could race the real phone, and the fingerprint on the Mac had nothing to compare with (fresh 2). A match code from the handshake hash on both screens; a reused token cancels a pending Allow; the pairing window is hidden from capture.
- Ferry Host must act on nothing in the first handshake message (fresh 2). Allow, session replacement, channel attach and history wait for the first transport message.
- Input makes the other permissions advisory (fresh 2). The Allow sheet says so, and Input is its own switch, so a media-only phone exists.
- Keychain classes and intent sessions undefined (fresh 2). After-first-unlock on iOS, data-protection keychain on macOS if the personal team can provision it, a defined intent session in INT-1.
- CryptoKit pitfalls for Noise (fresh 2, each checked by running Swift here). Listed in section 9 and tested.
- The riskiest work came last; M3 overloaded; no checkpoint (fresh 2). Spikes first, M3 split, a daily-driver checkpoint, and a named list of what may slip.
- Private interfaces used without a rule (fresh 2). HOST-10.
- Local Network rules on macOS 15 and later; tests run from Terminal skip them (fresh 2, from Apple's TN3179). HOST-2, CONN-10, and exit runs launch Ferry Host as an app.
- First-week gaps: the Mac idling to sleep mid-film, the free build expiring silently, the host's install location, the owner's name on public Wi-Fi (fresh 2). INT-5, INT-4, HOST-9, PAIR-1.
- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
- *Fresh 2 suggested a listen-only event tap to tell local input from Ferry's.* Not needed: measured here, events posted at the session tap leave the hardware idle counter alone, and Ferry Host also compares that counter with its own injection times. The tap stays in reserve if a target only accepts HID-tap events.
- My own: pairing finalises only after the phone's encrypted confirmation; the control pill shrinks to the mark between inputs so it does not cover a film; posted events reset the hardware idle counter at the HID tap but not at the session tap (measured), so Ferry posts at the session tap and checks against its own injection times; the Mac currently runs lid-closed on a 4K TV, which section 13 now uses.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n '"'^## |''^### |PAIR-|CONN-|KEY-|HOST-|INT-|MED-|PILL|pill|first run|First run|locked|Locked|secondary|token|Noise|prologue|milestone|M3|sketch'"' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
11:## 0. Two-minute read
20:| How it is proven | Real apps on real devices. The iPhone joins testing from milestone 1. A probe app on the Mac records what actually arrives. |
22:## 1. Summary
30:## 2. Who it is for and the jobs
38:## 3. Competition
56:| Mac-side safety | Pairing code, block list | QR or PIN, red banner, history | Not listed | QR plus Mac approval, per-phone permissions, control pill, kill hotkey, history |
64:## 4. Goals, non-goals and measures
94:## 5. Principles
98:3. **The Mac decides.** Pairing approval, per-phone permissions, the pause hotkey and the control pill all live on the Mac. Local input always wins.
99:4. **Honest states.** When something cannot work here (no software volume on this output, a field that hides from Accessibility, Mac locked), Ferry says so and disables the control.
103:## 6. Features
107:### 6.1 Pairing, trust and permissions
111:| PAIR-1 | Ferry Host advertises itself by Bonjour under a neutral name (`Ferry` plus a short random ID) and lists nothing about paired phones, so a public Wi-Fi does not learn the owner's name from Ferry. A paired phone shows the Mac's real name, learned at pairing; an unpaired phone shows "A Mac with Ferry". | L |
112:| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
113:| PAIR-3 | The phone scans the QR, completes the handshake and sends its first encrypted message; only then does the Mac show the Allow sheet. Both screens show the same **6-digit match code** derived from the handshake hash, so the owner can see that the phone in hand is the one asking (someone who photographed the QR would show a different code). The Allow sheet names the phone, shows the code and the permission switches (PAIR-6), and says plainly that Input lets a phone do anything a person at the keyboard can. Nothing is trusted until the owner clicks Allow. A used token presented again cancels any pending Allow and warns on both screens. The pairing window is excluded from screen capture and screen sharing. | L |
114:| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced: on iOS readable after first unlock (so Siri and the Action button work while the phone is locked); on macOS in the data-protection keychain if the personal team can provision Ferry Host with an application identifier (checked in M0), otherwise in the login keychain restricted to Ferry Host. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
115:| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
116:| PAIR-6 | Per-phone permissions, set on the Allow sheet and changed any time in Settings, each revocable on its own. **On by default:** Input (pointer and keyboard), Media (transport, volume, output, brightness), Apps (switch, launch, hide, quit), Lock and display off, Sleep and keep awake. **Off by default:** Screen, Clipboard, Files, Shortcuts, Restart and shut down. The Allow sheet shows every switch, so the owner turns on what that phone needs in the same step. A phone with Input off works as a media remote only. Revoking a permission stops anything using it within 1 s. | L |
117:| PAIR-7 | Connection history on the Mac: phone, start, end, permissions used. Kept for 30 days. | L |
118:| PAIR-8 | A phone can be paired with several Macs and switch between them. | L |
119:| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used: an ephemeral key exchange in which the phone commits to its key before seeing the Mac's, a code derived from the whole transcript, the user confirming the match on both devices, and an abort on mismatch. Specified in full before it is built. | 1.x |
121:### 6.2 Connection and sessions
125:| CONN-1 | Bonjour discovery and direct connection on the local network, including Personal Hotspot. | L |
126:| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
127:| CONN-3 | Reconnect within 2 s without a tap after the cases in section 4. | L |
128:| CONN-4 | Heartbeat every 100 ms carrying the phone's full held-input state. Ferry Host releases everything a session holds 1 s after the last heartbeat, re-presses keys still held when a stalled link recovers, and releases at once when the app leaves the foreground. | L |
129:| CONN-5 | One phone in control at a time. A second paired phone asks to take over; the Mac shows the handoff in the pill. Each session releases only its own held input. | L |
130:| CONN-6 | Link quality from measured round trip and loss, shown as the shape of the connection dot (solid, ring, rust diamond) with a word next to it when not good. Diagnostics shows the numbers. | L |
131:| CONN-7 | **Locked Mac.** When the screen locks, Ferry Host releases input, closes the video and bulk channels, invalidates their tokens, and keeps the control session in a Locked state that allows only what the phone is granted among: media, volume, display off, sleep. The phone shows "Mac is locked". On unlock, Ferry Host closes that session and the phone reconnects with a fresh handshake (within 2 s). Logging out or switching user closes every session; each Mac user runs their own Ferry Host. | L |
132:| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
133:| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
134:| CONN-10 | **Phone-side permissions.** Ferry declares its Bonjour service, Local Network and camera reasons. When Local Network is off it says so and offers Add by address; when the camera is off, Scan says how to turn it on. | L |
135:| CONN-11 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
136:| CONN-12 | USB cable transport. | Later (experiment) |
138:### 6.3 Trackpad
154:### 6.4 Keyboard
158:| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it typed and sends only the difference, so an autocorrection becomes backspaces plus the corrected word. Text still being composed (marked text, dictation still revising) is sent only once committed. **Typing epochs** keep corrections from deleting anything else: an epoch ends on a Mac focus or selection change (where Accessibility reports it), any pointer action, navigation key, Tab or Return from the phone, any local input on the Mac, an app switch, a reconnect, and closing the keyboard. A correction may delete back only through text Ferry typed in the current epoch; in fields that do not report their selection, at most through the current word. When an edit would cross the epoch start, Ferry sends the new text without deleting. | L |
159:| KEY-2 | **Insertion paths.** Text is NFC-normalised and sent one grapheme cluster at a time, each cluster through one path only. (1) *Key codes:* when the Mac's current input source can produce the cluster with one key plus at most Shift and Option and no dead key, Ferry Host sends that key with exactly those modifiers and no others. The map is built from the input source's key layout and rebuilt when the input source changes. (2) *Unicode event* for everything else (Arabic, emoji, accented text that needs dead keys). (3) *Paste* for apps that ignore Unicode events, turned on per app: Ferry Host saves every pasteboard item, writes the text, sends ⌘V, waits a per-app handoff delay (300 ms default), and restores the saved items only if the pasteboard change count shows nobody else wrote to it meanwhile. Per-app order defaults to 1 then 2; the app matrix in section 13 records what each tested app needs. Sticky modifiers on the key row never apply to typed text. | L |
160:| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
161:| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
162:| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
163:| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
164:| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
165:| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
166:| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |
168:### 6.5 Screen
182:### 6.6 Media and sound
186:| MED-1 | Play or pause, next, previous through the Mac's media keys. Tested in Music, Spotify and Safari (YouTube); other apps best effort. | L |
187:| MED-2 | Volume slider and mute on the current output. Ferry Host checks which controls the output exposes (main, per channel, mute) and disables the slider with a reason when there are none (most HDMI TVs). The slider follows changes made on the Mac. | L |
188:| MED-3 | Brightness up and down for built-in and Apple displays; other displays show "not available". | L |
189:| MED-4 | Output picker (speakers, AirPods, display). | L |
190:| MED-5 | Now Playing title, artist and artwork for Music and Spotify, through their scripting support (asks for Automation on first run). | L |
191:| MED-6 | A Video starter layout: ← and → seek, J K L, Space, F, M. | L |
192:| MED-7 | Phone volume buttons set the Mac's volume while Ferry is open. | 1.x |
193:| MED-8 | Seek bar and playback position for Music and Spotify. | 1.x |
195:### 6.7 Apps and windows
205:### 6.8 System
209:| SYS-1 | Lock the Mac. Success is reported only once the session reads as locked. | L |
210:| SYS-2 | Turn the display off. Sleep the Mac (power management call, then CONN-8). | L |
217:### 6.9 Mac Shortcuts
224:### 6.10 Clipboard and files
233:### 6.11 Layouts
262:| LAY-19 | Starter layouts: Presentation (Keynote, PowerPoint, Google Slides: next, back, black screen, start from here, a timer), Video (MED-6), Game (WASD). | L |
265:### 6.12 Siri and the system
269:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
270:| INT-2 | The phone stays awake in Screen and Layouts, and in Media while something plays. | L |
271:| INT-4 | **Build expiry.** Ferry reads its own provisioning expiry, shows the days left in Settings, and warns 48 hours ahead, so a free-account build never fails silently on day 7. | L |
272:| INT-5 | **Mac stays reachable.** Optional Ferry Host setting: keep the Mac awake while a phone is connected and the Mac is on power. When the Mac is asleep or locked anyway, the phone says to wake it at the Mac. | L |
273:| INT-3 | Control Center controls and a Live Activity with media controls. | 1.x (needs an extension; checked against the free account's limits first) |
275:### 6.13 Ferry Host (Mac)
279:| HOST-1 | Menu bar app with no Dock icon: status, Pair a phone, Pause control, phones, permissions, Settings, Quit. | L |
280:| HOST-2 | First run walks through Accessibility (checked two ways: posting events and reading other apps), Screen Recording, and Automation for System Events, Music and Spotify, each with its live state. Local Network has no status call, so Ferry Host reports what it observes: advertising works, or advertising was refused (Bonjour registration needs Local Network access on macOS 15 and later, while accepting connections does not, so a manual address still works). Revoked permissions are noticed and shown. | L |
281:| HOST-3 | **Control pill**, shown for as long as a phone is connected, over every Space and full-screen app at the top centre. Full size (phone name, what it is using, Stop) while input arrives and for 3 s after, and the whole time Screen is streaming; between inputs it shrinks to the Ferry mark at half opacity, so a movie on the couch is not covered. It never disappears while a session is open. | L |
282:| HOST-4 | **Pause hotkey** ⌃⌥⌘P pauses and resumes control from the Mac keyboard. | L |
283:| HOST-5 | **Local input wins.** When the Mac's own keyboard, mouse or trackpad is used, phone input pauses for 2 s. | L |
284:| HOST-6 | Start at login. | L |
285:| HOST-7 | Settings: phones (permissions, forget, block), history, start at login, pointer speed. | L |
286:| HOST-8 | Sends the front app's identity to the phone when it changes (for LAY-18 and KEY-4). | L |
287:| HOST-9 | Hardened runtime with the Apple Events entitlement, outside the App Sandbox (the sandbox forbids controlling other apps). Installed in /Applications so the login item and permission grants stay attached to one copy. Signed with the same Apple Development identity on every build, so macOS keeps its grants across rebuilds. | L |
288:| HOST-10 | **Private interfaces** are allowed in this personal build only behind an adapter with a public fallback and an honest "not available" state, and each is listed for the release phase. Known so far: the locked-session key in the session dictionary (undocumented), and possibly DisplayServices for built-in brightness if synthetic brightness keys do nothing on Apple silicon. | L |
290:### 6.14 Ferry on the phone: settings
294:## 7. Screens
317:2. Control pill.
319:4. First run.
322:## 8. Design: Loom's contract on native
331:- **Calm.** Connection state only in the top band (phone) and the menu bar mark and pill (Mac). One pill per row. Secondary controls stay quiet.
336:- **Night**, built only from tokens: ground `ink-2`, raised surfaces `ink`, text `paper`, quiet text `sage`, lines paper at 14 percent. Failures are paper text on a rust fill (contrast 5.5:1), because rust text on ink-2 is unreadable.
342:## 9. Architecture
347:│ Ferry (SwiftUI)           │  control: TCP + Noise │ Ferry Host (SwiftUI + AppKit)│
349:│  Input engine, text diff  │  video: TCP + Noise   │  Injector (CGEvent)          │
351:│                           │  bulk: TCP + Noise    │  Capture + encoder           │
358:**FerryKit** is one local Swift package used by both apps: wire schema, framing, the Noise handshake and transport, pairing, the layout model, the text diff engine, and an in-memory transport with a fault injector for tests.
364:- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. Built from CryptoKit's X25519, ChaChaPoly and SHA-256 (Noise's HMAC-based key derivation written out directly), it must pass the published Noise test vectors before anything uses it. Vectors and fuzzing prove conformance and robust parsing; an independent review of the implementation is a release-phase gate.
365:- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model, plus the pairing token when pairing (single-use and expired within 2 minutes, so a later theft gains nothing). Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
366:- **CryptoKit details**, each covered by a test: the ChaChaPoly nonce is 4 zero bytes then the 64-bit counter little-endian; messages carry ciphertext plus tag (never CryptoKit's combined form, which prepends the nonce); the protocol name is exactly 32 bytes, so the initial hash is the name itself; CryptoKit's HKDF with the chaining key as salt and empty info reproduces Noise's HKDF, including the empty input of Split; a low-order public key makes CryptoKit throw, which ends the handshake (not covered by the published vectors, so tested separately); the first decryption failure closes the connection; each Noise message on TCP has a 2-byte length prefix; no rekey, since every connection starts a new handshake.
367:- **Prologue.** Every handshake's prologue is `ferry/1` plus the channel role (pair, control, video, bulk), so a handshake for one role can never be accepted as another.
368:- **Pairing** uses the same handshake with the Mac key from the QR code. The token is compared in constant time and consumed on first use; the Mac still requires Allow and the phone's encrypted confirmation (PAIR-3).
369:- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key and carry the token and the control session ID in its first payload. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
370:- **Flooding.** Unauthenticated handshakes are limited to 10 per second overall and 3 per second per source address; failed pairing tokens back off exponentially, and the backoff survives a restart of Ferry Host.
372:- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs, including the commands allowed while locked.
375:**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
385:**System.** Lock by the system lock shortcut, confirmed by reading the session state (`CGSessionCopyCurrentDictionary` carries `CGSSessionScreenIsLocked` only while locked; checked on this Mac 2026-10-10); display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.
393:## 10. Quality bar
401:## 11. Constraints and risks
406:| macOS permissions | Ferry Host can do nothing until Accessibility and Screen Recording are granted | First run with live checks; same signing identity on every build so grants survive. Hatim grants them once. |
407:| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |
413:| Own Noise implementation | A crypto mistake would undo pairing and sessions | Only standard primitives from CryptoKit; must pass published test vectors; fuzzed; reviewed by Codex. |
415:## 12. Milestones
417:Every milestone ends with a run on the real apps, the iPhone included from M1, my review and a Codex review of the code.
423:| S | **Spikes first, on the real devices**, each a throwaway that answers one question: (a) ScreenCaptureKit to VideoToolbox to the phone's decoder, latency measured, with the capture region changed live as zoom follows the pointer; (b) lock by shortcut, Space switching by shortcut, brightness keys on the built-in display, display off, system sleep; (c) an Action button intent from a locked iPhone; (d) Accessibility focus in Chrome, VS Code and Slack; (e) a Mac provisioning profile for Ferry Host from the personal team | Each question answered yes or no with evidence in `docs/spikes/`; the PRD updated where an answer is no |
424:| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (vectors and the CryptoKit detail tests), schema, framing, in-memory transport, fault injector; tokens and fonts in both apps; `make build test` | All three build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors, fuzzing and seeded fault runs |
425:| M1 | Bonjour, QR pairing with match code and Allow, sessions with heartbeat and release, reconnect, policy and permissions; the Pad (PAD rows); Ferry Host menu, pill, pause hotkey, local input wins | Simulator and iPhone each pair with the real Ferry Host; swipes move the real pointer by the expected amount; clicks, double clicks and scrolls arrive at the probe; every release case and the pairing security cases in section 13 pass |
427:| M3a | Media, apps, system (MED, APP, SYS L rows) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
428:| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes, an intent run from the locked phone |
432:| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish, final app icons and mark | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
433:| Release phase | Paid account, Developer ID signing and notarisation, host updates, TestFlight, persistent-capture entitlement request, pricing. Security gates: an independent review of the Noise and pairing code, and Ferry Host split into a sandboxed network process and a control process over XPC | Decided with Hatim |
436:## 13. Test plan
439:- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
441:- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
445:- **Security cases** (automated where the in-memory transport allows, else on the real apps): wrong token, expired token, reused token, replayed first handshake message, replayed transport message, a video token used for bulk, a token presented by a different phone key, a token after its control session closed, a revoked phone mid-session (closed within 1 s), a permission revoked mid-stream (stopped within 1 s), lock then unlock, user switch, handshake flooding beyond the limits, Ferry Host restart with a command in flight (never run twice).
447:- **Test environment as found on 2026-10-10.** The MacBook Air runs with its lid closed on a 4K TV ("Beyond TV", 1920 × 1080 points at 2×) over HDMI, which is the couch case: screen capture must scale a 3840 × 2160 source, brightness keys have no effect, and HDMI volume is likely absent, so MED-2 and MED-3 must show their honest states here. Multi-display mapping is tested when the built-in display is open as a second screen.
448:- **How Ferry Host is launched for tests.** Programs started from Terminal inherit its privacy grants and are exempt from Local Network checks, so unit-style runs may launch the binary from the shell, but every milestone's exit run launches Ferry Host as an app from /Applications. Testing a refused Local Network grant needs a second user account on macOS 26.5; until then the refused state is tested on the phone only.
451:## 14. Open questions for Hatim
455:3. **The mark.** Two woven squares joined by one thread (sketch), or another direction.
457:## Appendix A. Review log
459:### Round 1 (2026-10-10): Claude, a fresh-eyes reviewer, Codex
464:- Pairing could be broken offline because a six-digit code became the key (all three reviewers). Now QR pairing with a 128-bit one-time token and the Mac's public key, plus Allow at the Mac; code comparison moved to 1.x.
465:- Plain TLS-PSK lacked forward secrecy and is a legacy corner of Network.framework (fresh, Codex). Now Noise IK with long-term keys per device.
466:- Control and video connections were not bound to one session (Codex). Session token in every secondary handshake.
467:- No Mac-side approval, no per-phone permissions, sessions survived lock, destructive commands could replay, concurrent phones undefined (Codex). PAIR-3, PAIR-6, CONN-5, CONN-7, CONN-9.
468:- Keychain lifecycle undefined (Codex). PAIR-4.
473:- Relative mode overclaimed for games; key repeat and click counts missing (fresh, Codex). PAD-9 scoped, KEY-7, PAD-2.
478:- Volume and brightness are not universal; sleep via `pmset` weaker than the power call; Shortcuts CLI needs timeouts and identifiers (fresh, Codex). Probing, honest disabled states, MED-2, MED-3, SYS-2, SC-1.
479:- Free account limits incomplete; distribution undecided; Mac App Store impossible for this host (Codex). Section 11, HOST-9, Release phase.
480:- P0 and P1 both shipped, so the tiers meant nothing; security items were P1 (Codex). Tiers are now Launch, 1.x, Later; QR, history, hotkey and pill are Launch.
493:- *Codex: use mutual TLS 1.3 with certificates instead of a custom handshake.* Generating and importing self-signed identities on iOS without third-party code is heavy and easy to get wrong. Noise IK is a published, widely deployed protocol (WireGuard and WhatsApp use the Noise framework) built from three CryptoKit primitives, and its correctness can be checked against published test vectors. The risk is our own implementation; the vectors, fuzzing and code review address it.
497:- *Codex: require Mac-side confirmation at first use of screen, clipboard, files, Shortcuts and power.* With per-phone permission switches granted at Allow time and the control pill naming what is in use, a second confirmation per feature adds friction for the owner without adding much safety. Kept as a possible setting.
499:- *Fresh reviewer: default Follow focus to Ask.* The automatic keyboard is the feature iKontroller's users asked for. The rules in KEY-4 (focus changes only, debounce, never reopen for the same field, per-app off) handle editors that keep a field focused. If the matrix shows a high false-open rate, the default changes (gate in section 13).
501:### Round 2 (2026-10-10): Codex, a second fresh reviewer, Claude
506:- Autocorrect backspaces could delete unrelated text after the Mac's caret moved (Codex, blocker). Typing epochs in KEY-1, typing safety cases in section 13.
508:- Secondary-channel tokens lacked lifecycle rules (Codex). Per-role, single-use, 10 s tokens bound to the phone key and the control handshake hash, role prologues, invalidation on close, lock, revocation and handoff.
510:- Lock policy and permissions disagreed; Media had no permission; Power was one switch; no defaults (Codex). Permissions split and defaulted in PAIR-6, enforced in the locked state, fresh handshake after unlock.
511:- Key code mapping underdefined (Codex). KEY-2 now defines the map, one path per grapheme cluster, modifier isolation, rebuild on input source change.
513:- The XPC split appeared in the log but not in the release milestone (Codex). Added as a release gate with an independent crypto review.
514:- Six-digit code pairing underspecified (Codex). PAIR-9 now names the commitment, transcript code, two-sided confirmation and abort.
515:- Someone who photographed the QR could race the real phone, and the fingerprint on the Mac had nothing to compare with (fresh 2). A match code from the handshake hash on both screens; a reused token cancels a pending Allow; the pairing window is hidden from capture.
518:- Keychain classes and intent sessions undefined (fresh 2). After-first-unlock on iOS, data-protection keychain on macOS if the personal team can provision it, a defined intent session in INT-1.
519:- CryptoKit pitfalls for Noise (fresh 2, each checked by running Swift here). Listed in section 9 and tested.
520:- The riskiest work came last; M3 overloaded; no checkpoint (fresh 2). Spikes first, M3 split, a daily-driver checkpoint, and a named list of what may slip.
521:- Private interfaces used without a rule (fresh 2). HOST-10.
522:- Local Network rules on macOS 15 and later; tests run from Terminal skip them (fresh 2, from Apple's TN3179). HOST-2, CONN-10, and exit runs launch Ferry Host as an app.
523:- First-week gaps: the Mac idling to sleep mid-film, the free build expiring silently, the host's install location, the owner's name on public Wi-Fi (fresh 2). INT-5, INT-4, HOST-9, PAIR-1.
524:- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
526:- My own: pairing finalises only after the phone's encrypted confirmation; the control pill shrinks to the mark between inputs so it does not cover a film; posted events reset the hardware idle counter at the HID tap but not at the session tap (measured), so Ferry posts at the session tap and checks against its own injection times; the Mac currently runs lid-closed on a 4K TV, which section 13 now uses.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '154,340p' docs/PRD.md && sed -n '342,415p' docs/PRD.md" in /Users/hatim/Desktop/ferry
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
| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
| INT-2 | The phone stays awake in Screen and Layouts, and in Media while something plays. | L |
| INT-4 | **Build expiry.** Ferry reads its own provisioning expiry, shows the days left in Settings, and warns 48 hours ahead, so a free-account build never fails silently on day 7. | L |
| INT-5 | **Mac stays reachable.** Optional Ferry Host setting: keep the Mac awake while a phone is connected and the Mac is on power. When the Mac is asleep or locked anyway, the phone says to wake it at the Mac. | L |
| INT-3 | Control Center controls and a Live Activity with media controls. | 1.x (needs an extension; checked against the free account's limits first) |

### 6.13 Ferry Host (Mac)

| ID | Requirement | Tier |
|---|---|---|
| HOST-1 | Menu bar app with no Dock icon: status, Pair a phone, Pause control, phones, permissions, Settings, Quit. | L |
| HOST-2 | First run walks through Accessibility (checked two ways: posting events and reading other apps), Screen Recording, and Automation for System Events, Music and Spotify, each with its live state. Local Network has no status call, so Ferry Host reports what it observes: advertising works, or advertising was refused (Bonjour registration needs Local Network access on macOS 15 and later, while accepting connections does not, so a manual address still works). Revoked permissions are noticed and shown. | L |
| HOST-3 | **Control pill**, shown for as long as a phone is connected, over every Space and full-screen app at the top centre. Full size (phone name, what it is using, Stop) while input arrives and for 3 s after, and the whole time Screen is streaming; between inputs it shrinks to the Ferry mark at half opacity, so a movie on the couch is not covered. It never disappears while a session is open. | L |
| HOST-4 | **Pause hotkey** ⌃⌥⌘P pauses and resumes control from the Mac keyboard. | L |
| HOST-5 | **Local input wins.** When the Mac's own keyboard, mouse or trackpad is used, phone input pauses for 2 s. | L |
| HOST-6 | Start at login. | L |
| HOST-7 | Settings: phones (permissions, forget, block), history, start at login, pointer speed. | L |
| HOST-8 | Sends the front app's identity to the phone when it changes (for LAY-18 and KEY-4). | L |
| HOST-9 | Hardened runtime with the Apple Events entitlement, outside the App Sandbox (the sandbox forbids controlling other apps). Installed in /Applications so the login item and permission grants stay attached to one copy. Signed with the same Apple Development identity on every build, so macOS keeps its grants across rebuilds. | L |
| HOST-10 | **Private interfaces** are allowed in this personal build only behind an adapter with a public fallback and an honest "not available" state, and each is listed for the release phase. Known so far: the locked-session key in the session dictionary (undocumented), and possibly DisplayServices for built-in brightness if synthetic brightness keys do nothing on Apple silicon. | L |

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
- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. Built from CryptoKit's X25519, ChaChaPoly and SHA-256 (Noise's HMAC-based key derivation written out directly), it must pass the published Noise test vectors before anything uses it. Vectors and fuzzing prove conformance and robust parsing; an independent review of the implementation is a release-phase gate.
- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model, plus the pairing token when pairing (single-use and expired within 2 minutes, so a later theft gains nothing). Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
- **CryptoKit details**, each covered by a test: the ChaChaPoly nonce is 4 zero bytes then the 64-bit counter little-endian; messages carry ciphertext plus tag (never CryptoKit's combined form, which prepends the nonce); the protocol name is exactly 32 bytes, so the initial hash is the name itself; CryptoKit's HKDF with the chaining key as salt and empty info reproduces Noise's HKDF, including the empty input of Split; a low-order public key makes CryptoKit throw, which ends the handshake (not covered by the published vectors, so tested separately); the first decryption failure closes the connection; each Noise message on TCP has a 2-byte length prefix; no rekey, since every connection starts a new handshake.
- **Prologue.** Every handshake's prologue is `ferry/1` plus the channel role (pair, control, video, bulk), so a handshake for one role can never be accepted as another.
- **Pairing** uses the same handshake with the Mac key from the QR code. The token is compared in constant time and consumed on first use; the Mac still requires Allow and the phone's encrypted confirmation (PAIR-3).
- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key and carry the token and the control session ID in its first payload. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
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

**Local input wins.** Ferry Host watches seconds since the last hardware input event (`CGEventSource.secondsSinceLastEventType` on the HID state, which needs no extra permission; read on this Mac 2026-10-10) and pauses phone input for 2 s after local activity. Measured on this Mac: events posted at the HID tap reset that counter, events posted at the session tap do not. So Ferry Host posts at the session tap, and also treats activity as local only when the counter is younger than its own last injection. M1 confirms that session-tap events move the pointer and reach every probe target.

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

codex
The normative text resolves most security findings. I’m now checking the handful of cross-section seams where implementation could still fork—especially discovery identity, lock-time authorization, milestone ownership, and the pairing confirmation sequence.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n -i 'scan|check the code|pair a phone|allow|waiting|bonjour|nearby|macbook|eight|keyboard|typing into|function|forward delete|media|volume|phone volume|menu|pause control|pill|using|first run|accessibility|screen recording|automation|local network|locked|lock|edit on phone|reach|playing|connected|permission|input|clipboard|shortcuts|screen|restart|shutdown|sleep|keep awake' docs/design/screens.src.html" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
6:<title>Ferry screen sketch</title>
16:  --dots: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='44' height='44'%3E%3Cg fill='none' stroke='%23284734' stroke-opacity='.13' stroke-width='1.3' stroke-linecap='round'%3E%3Cpath d='M8.5 11h5M33 8.5v5M11 30.5v5M30.5 33h5'/%3E%3C/g%3E%3C/svg%3E");
17:  --dots-night: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='44' height='44'%3E%3Cg fill='none' stroke='%23F6F3EB' stroke-opacity='.09' stroke-width='1.3' stroke-linecap='round'%3E%3Cpath d='M8.5 11h5M33 8.5v5M11 30.5v5M30.5 33h5'/%3E%3C/g%3E%3C/svg%3E");
25:svg { display: block; }
26:.ic { width: 22px; height: 22px; fill: none; stroke: currentColor; stroke-width: 1.6; stroke-linecap: round; stroke-linejoin: round; }
27:.ic.sm { width: 18px; height: 18px; }
28:.ic.xs { width: 14px; height: 14px; stroke-width: 1.8; }
33:.hero .mark { width: 128px; height: 55px; color: var(--ink); }
47:figure > figcaption { max-width: 312px; font-size: 13px; line-height: 1.5; color: var(--ink-2); }
48:figure > figcaption em { font-style: normal; color: var(--ink); font-weight: 500; }
52:.phone { width: 390px; height: 844px; border-radius: 58px; background: var(--ink-2); padding: 11px; box-shadow: 0 30px 60px -30px rgba(40, 71, 52, .45); flex: none; }
53:.phone.land { width: 844px; height: 390px; }
54:.scr { position: relative; width: 100%; height: 100%; border-radius: 47px; overflow: hidden; background: var(--paper) var(--dots); background-size: 44px 44px; color: var(--text); }
55:.status { position: absolute; top: 0; left: 0; right: 0; height: 50px; display: flex; align-items: center; justify-content: space-between; padding: 6px 34px 0 40px; font: 500 15px var(--sans); color: var(--ink-2); z-index: 30; }
56:.status .isl { position: absolute; left: 50%; top: 11px; width: 120px; height: 34px; margin-left: -60px; background: #000; border-radius: 20px; }
58:.bat { width: 25px; height: 12px; border: 1.2px solid currentColor; border-radius: 3px; position: relative; opacity: .9; }
60:.homebar { position: absolute; bottom: 8px; left: 50%; width: 134px; height: 5px; margin-left: -67px; border-radius: 3px; background: var(--ink-2); opacity: .85; z-index: 30; }
65:.band { position: absolute; top: 54px; left: 12px; right: 12px; height: 46px; display: flex; align-items: center; gap: 8px; z-index: 20; }
66:.chip { display: flex; align-items: center; gap: 9px; height: 40px; padding: 0 12px 0 12px; background: var(--glass); backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px); border: 1px solid var(--line); border-radius: 2px; font: 500 14px var(--sans); color: var(--head); }
67:.chip .sub { font-weight: 400; font-size: 12.5px; color: var(--quiet); }
68:.chip .ic { width: 16px; height: 16px; color: var(--quiet); }
70:.ibtn { width: 40px; height: 40px; display: grid; place-items: center; background: var(--glass); backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px); border: 1px solid var(--line); border-radius: 2px; color: var(--head); }
73:.dot { width: 9px; height: 9px; border-radius: 50%; background: var(--ink); flex: none; }
75:.dot.lost { background: var(--rust); border-radius: 1px; transform: rotate(45deg); width: 8px; height: 8px; }
79:.modebar { position: absolute; left: 12px; right: 12px; bottom: 26px; height: 64px; display: grid; grid-template-columns: repeat(5, 1fr) 62px; background: var(--glass); backdrop-filter: blur(8px); -webkit-backdrop-filter: blur(8px); border: 1px solid var(--line); border-radius: 2px; padding: 4px; gap: 2px; z-index: 20; }
81:.mode .ic { width: 22px; height: 22px; }
89:.mods span, .krow span { min-width: 38px; height: 34px; padding: 0 8px; display: grid; place-items: center; background: var(--paper-2); border: 1px solid rgba(40, 71, 52, .45); border-radius: 2px; font: 500 14px var(--sans); color: var(--ink); }
92:.hint b { display: block; font: 300 28px/1.15 var(--serif); color: var(--ink); }
94:.touch { position: absolute; width: 64px; height: 64px; border-radius: 50%; background: rgba(40, 71, 52, .08); border: 1.5px solid rgba(40, 71, 52, .35); }
95:.trail { position: absolute; height: 2px; background: linear-gradient(90deg, rgba(40, 71, 52, 0), rgba(40, 71, 52, .28)); transform-origin: right center; border-radius: 2px; }
96:.clicks { position: absolute; left: 0; right: 0; bottom: 0; height: 58px; display: grid; grid-template-columns: 1fr 1fr; border-top: 1px solid var(--line); }
105:.btn { height: 50px; display: flex; align-items: center; justify-content: center; gap: 8px; border-radius: 2px; font: 500 15px var(--sans); }
110:.li { display: flex; align-items: center; gap: 12px; min-height: 58px; border-bottom: 1px solid var(--line); padding: 8px 0; }
113:.li .ic.chev { width: 16px; height: 16px; color: var(--quiet); margin-left: auto; }
114:.li .lead { width: 36px; height: 36px; display: grid; place-items: center; color: var(--ink); background: var(--tint-1); border-radius: 2px; flex: none; }
115:.pill { font: 500 10px var(--sans); letter-spacing: .12em; text-transform: uppercase; padding: 4px 7px; border: 1px solid var(--line); border-radius: 2px; color: var(--ink); }
117:.toggle { width: 46px; height: 28px; border-radius: 14px; background: var(--tint-3); position: relative; flex: none; margin-left: auto; }
118:.toggle::after { content: ""; position: absolute; top: 3px; left: 3px; width: 22px; height: 22px; border-radius: 50%; background: var(--paper-2); box-shadow: 0 1px 2px rgba(31, 51, 40, .3); }
128:@media (prefers-reduced-motion: reduce) { .weave line { animation: none; stroke-dasharray: none; stroke-dashoffset: 0; } }
132:.code span { height: 64px; display: grid; place-items: center; border-bottom: 1.5px solid var(--tint-3); font: 300 40px var(--serif); color: var(--ink); }
134:.code i { align-self: center; height: 1.5px; background: var(--tint-3); }
136:/* keyboard */
137:.typing { position: absolute; left: 12px; right: 12px; top: 354px; height: 24px; white-space: nowrap; display: flex; align-items: center; gap: 8px; font-size: 12.5px; color: var(--ink-2); }
138:.typing b { font-weight: 500; color: var(--ink); }
143:.srow span { flex: none; height: 32px; padding: 0 11px; display: flex; align-items: center; gap: 6px; border: 1px solid var(--line); border-radius: 2px; font: 500 12.5px var(--sans); color: var(--ink); background: var(--glass); }
144:.srow span small { font-size: 11px; color: var(--sage); font-weight: 500; }
145:.ioskb { position: absolute; left: 0; right: 0; bottom: 0; height: 336px; background: #D1D4DB; padding: 10px 3px 0; }
147:.ioskb .k { height: 44px; flex: 1; max-width: 34px; background: #FFFFFF; border-radius: 6px; box-shadow: 0 1px 0 rgba(0, 0, 0, .3); display: grid; place-items: center; font: 400 22px -apple-system, sans-serif; color: #000; }
151:.ioskb .sug { display: flex; height: 38px; margin: -4px 0 8px; font: 400 16px -apple-system, sans-serif; color: #000; }
155:/* mac screen picture */
157:.macshot .mb { position: absolute; top: 0; left: 0; right: 0; height: 7%; background: rgba(246, 243, 235, .55); backdrop-filter: blur(6px); display: flex; align-items: center; gap: 4%; padding: 0 2.4%; font: 500 7.5px -apple-system, sans-serif; color: #1F3328; }
158:.macshot .win { position: absolute; left: 12%; top: 14%; width: 62%; height: 64%; background: #FBF9F4; border-radius: 6px; box-shadow: 0 8px 22px rgba(0, 0, 0, .3); overflow: hidden; display: grid; grid-template-columns: 30% 1fr; }
160:.macshot .win .side i, .macshot .win .body i { display: block; height: 5px; border-radius: 2px; background: #C9C4B6; margin-bottom: 8px; }
162:.macshot .win .body i.h { height: 9px; width: 60%; background: #3B3B3B; margin-bottom: 12px; }
164:.macshot .win .tl b { width: 6px; height: 6px; border-radius: 50%; background: #E0645A; }
166:.macshot .win2 { position: absolute; right: 6%; top: 22%; width: 30%; height: 40%; background: #FBF9F4; border-radius: 6px; box-shadow: 0 8px 22px rgba(0, 0, 0, .3); }
167:.macshot .dock { position: absolute; bottom: 3%; left: 50%; transform: translateX(-50%); height: 9%; width: 46%; background: rgba(246, 243, 235, .45); border-radius: 8px; display: flex; gap: 6%; align-items: center; justify-content: center; }
168:.macshot .dock b { height: 64%; aspect-ratio: 1; border-radius: 22%; background: #F6F3EB; opacity: .9; }
169:.macshot .cursor { position: absolute; width: 11px; height: 16px; }
170:.screenwrap { position: absolute; top: 108px; left: 12px; right: 12px; height: 264px; border: 1px solid var(--line); border-radius: 2px; overflow: hidden; }
176:/* media */
180:.transport .b { display: grid; place-items: center; height: 56px; color: var(--ink); }
181:.transport .b.main { height: 76px; background: var(--ink); color: var(--paper); border-radius: 2px; }
182:.transport .ic { width: 28px; height: 28px; }
183:.slider { position: relative; height: 4px; border-radius: 2px; background: var(--tint-3); margin: 14px 0; }
185:.slider i { position: absolute; top: 50%; width: 22px; height: 22px; margin: -11px 0 0 -11px; border-radius: 50%; background: var(--paper-2); border: 1px solid var(--rule); box-shadow: 0 2px 6px rgba(31, 51, 40, .25); }
191:.search { margin-top: 16px; display: flex; align-items: center; gap: 10px; height: 44px; border-bottom: 1.5px solid var(--tint-3); color: var(--quiet); font-size: 16px; }
192:.appi { width: 36px; height: 36px; border-radius: 9px; flex: none; position: relative; overflow: hidden; box-shadow: 0 1px 2px rgba(0, 0, 0, .18); }
194:.appi.safari::after { content: ""; position: absolute; left: 50%; top: 18%; width: 3px; height: 64%; margin-left: -1.5px; background: linear-gradient(#E5484D 50%, #FFFFFF 50%); transform: rotate(45deg); }
196:.appi.notes::after { content: ""; position: absolute; left: 18%; right: 18%; top: 44%; height: 30%; background: repeating-linear-gradient(#D9D4C5 0 1.5px, transparent 1.5px 6px); }
200:.appi.xcode::after { content: ""; position: absolute; left: 30%; top: 22%; width: 40%; height: 56%; border: 3px solid #fff; border-radius: 3px; transform: rotate(-20deg); }
214:.grid4 .appi { width: 52px; height: 52px; border-radius: 12px; }
218:.fab { position: absolute; left: 22px; top: 18px; width: 44px; height: 44px; border-radius: 2px; border: 1px solid rgba(246, 243, 235, .2); display: grid; place-items: center; color: var(--paper); opacity: .55; }
219:.stick { position: absolute; left: 70px; top: 120px; width: 180px; height: 180px; border-radius: 50%; border: 1.5px solid rgba(246, 243, 235, .28); background: rgba(246, 243, 235, .04); }
220:.stick .knob { position: absolute; left: 50%; top: 50%; width: 70px; height: 70px; margin: -35px 0 0 -35px; border-radius: 50%; background: rgba(246, 243, 235, .9); transform: translate(18px, -26px); }
222:.gbtn { position: absolute; width: 74px; height: 74px; border-radius: 50%; border: 1.5px solid rgba(246, 243, 235, .35); display: grid; place-items: center; font: 500 13px var(--sans); color: var(--paper); text-align: center; line-height: 1.1; }
224:.region { position: absolute; left: 300px; top: 70px; width: 250px; height: 230px; border: 1px dashed rgba(246, 243, 235, .25); border-radius: 2px; display: grid; place-items: center; color: rgba(246, 243, 235, .55); font: 500 11px var(--sans); letter-spacing: .14em; text-transform: uppercase; }
226:.lchip span { height: 32px; padding: 0 10px; display: flex; align-items: center; gap: 6px; border: 1px solid rgba(246, 243, 235, .22); border-radius: 2px; color: var(--paper); font: 500 12.5px var(--sans); }
227:.edgrid { position: absolute; top: 108px; left: 12px; right: 12px; height: 370px; border: 1px solid var(--line); border-radius: 2px; background-image: radial-gradient(circle, rgba(40, 71, 52, .28) 1.1px, transparent 1.3px); background-size: 22px 22px; background-position: 11px 11px; }
228:.ctl { position: absolute; border: 1px solid rgba(40, 71, 52, .45); background: var(--paper-2); border-radius: 2px; display: grid; place-items: center; font: 500 14px var(--sans); color: var(--ink); text-align: center; line-height: 1.2; }
229:.ctl small { display: block; font-size: 11px; color: var(--sage); font-weight: 500; letter-spacing: .08em; }
231:.ctl.sel::before, .ctl.sel::after { content: ""; position: absolute; width: 9px; height: 9px; background: var(--paper-2); border: 2px solid var(--ink); }
233:.inspector { position: absolute; left: 0; right: 0; bottom: 0; height: 300px; background: var(--paper-2); border-top: 1px solid var(--line); border-radius: 14px 14px 0 0; padding: 12px 22px 0; box-shadow: 0 -10px 30px -18px rgba(40, 71, 52, .45); z-index: 25; }
234:.inspector .grab { width: 36px; height: 5px; border-radius: 3px; background: var(--tint-3); margin: 0 auto 14px; }
235:.field { display: flex; align-items: center; justify-content: space-between; min-height: 46px; border-bottom: 1px solid var(--line); font-size: 15px; }
237:.field b { font-weight: 500; color: var(--ink); display: flex; align-items: center; gap: 8px; }
238:.keycap { min-width: 30px; height: 28px; padding: 0 7px; display: inline-grid; place-items: center; border: 1px solid rgba(40, 71, 52, .45); border-radius: 2px; background: var(--paper); font: 500 13px var(--sans); }
242:.tile { height: 84px; border: 1px solid var(--line); border-radius: 2px; background: var(--paper-2); padding: 12px; display: flex; flex-direction: column; justify-content: space-between; color: var(--ink); font: 500 13px var(--sans); }
271:.macbar { height: 26px; background: rgba(246, 243, 235, .78); display: flex; align-items: center; padding: 0 12px; gap: 16px; font: 500 12.5px -apple-system, sans-serif; color: #1F3328; }
274:.wall { position: relative; height: 560px; background: linear-gradient(160deg, #2E5240 0%, #284734 45%, #8FA394 100%); }
275:.menu { position: absolute; right: 70px; top: 6px; width: 318px; background: var(--glass); backdrop-filter: blur(10px); -webkit-backdrop-filter: blur(10px); border: 1px solid var(--rule); border-radius: 10px; padding: 14px 14px 8px; box-shadow: 0 18px 40px -16px rgba(31, 51, 40, .55); font-size: 13.5px; color: var(--ink-2); }
276:.menu .hd { display: flex; align-items: center; gap: 10px; }
277:.menu .hd .mark { width: 34px; height: 15px; color: var(--ink); }
278:.menu .hd b { font: 300 21px var(--serif); color: var(--ink); }
279:.menu .st { display: flex; align-items: center; gap: 8px; margin: 10px 0 10px; font-weight: 500; color: var(--ink); }
280:.menu .mi { display: flex; align-items: center; gap: 10px; height: 32px; padding: 0 6px; margin: 0 -6px; border-radius: 4px; }
281:.menu .mi.hl { background: var(--tint-1); }
282:.menu .mi .k { margin-left: auto; font-size: 12px; color: var(--sage); }
283:.menu .sep { height: 1px; background: var(--rule); margin: 6px 0; }
284:.menu .eyebrow { margin: 8px 0 4px; }
285:.menu .ok { width: 16px; height: 16px; border-radius: 50%; background: var(--ink); color: var(--paper); display: grid; place-items: center; flex: none; }
286:.menu .ok .ic { width: 10px; height: 10px; stroke-width: 2.4; }
287:.menu .wait { width: 16px; height: 16px; border-radius: 50%; border: 1.5px solid var(--tint-3); flex: none; }
288:.ctlpill { position: absolute; left: 50%; top: 14px; transform: translateX(-50%); display: flex; align-items: center; gap: 10px; height: 38px; padding: 0 6px 0 14px; background: var(--glass); backdrop-filter: blur(10px); -webkit-backdrop-filter: blur(10px); border: 1px solid var(--rule); border-radius: 19px; font: 500 13px var(--sans); color: var(--ink); box-shadow: 0 10px 24px -12px rgba(31, 51, 40, .6); white-space: nowrap; }
289:.ctlpill .stop { height: 28px; padding: 0 12px; border-radius: 14px; background: var(--ink); color: var(--paper); display: grid; place-items: center; }
290:.ctlpill .k { color: var(--sage); font-size: 12px; }
292:.macwin .tb { height: 38px; display: flex; align-items: center; gap: 7px; padding: 0 14px; }
293:.macwin .tb b { width: 12px; height: 12px; border-radius: 50%; background: #E0645A; }
297:.qr { width: 150px; height: 150px; background: var(--paper-2); border: 1px solid var(--rule); border-radius: 2px; padding: 10px; }
303:.btn.sm { height: 34px; padding: 0 14px; font-size: 13px; }
306:.viewfinder { position: absolute; left: 50%; top: 290px; width: 250px; height: 250px; margin-left: -125px; display: grid; place-items: center; }
307:.viewfinder .vc { position: absolute; width: 40px; height: 40px; border: 3px solid var(--paper); }
311:.perms div { display: flex; align-items: center; justify-content: space-between; height: 40px; border-bottom: 1px solid var(--rule); font-size: 13.5px; color: var(--ink-2); }
312:.toggle.sm { width: 36px; height: 22px; } .toggle.sm::after { width: 16px; height: 16px; } .toggle.sm.on::after { left: 17px; }
317:@media (max-width: 760px) { .page { padding: 32px 16px 80px; } .zoom { zoom: .62; } .hero h1 { font-size: 48px; } }
321:<svg width="0" height="0" style="position:absolute" aria-hidden="true">
324:    <symbol id="i-pad" viewBox="0 0 24 24"><rect x="3.5" y="5" width="17" height="14" rx="1.5"/><path d="M3.5 15.5h17M12 15.5V19"/></symbol>
325:    <symbol id="i-screen" viewBox="0 0 24 24"><rect x="3" y="4.5" width="18" height="12" rx="1.5"/><path d="M9 20h6M12 16.5V20"/></symbol>
326:    <symbol id="i-media" viewBox="0 0 24 24"><path d="M9 18V6l11-2v12"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="17.5" cy="16" r="2.5"/></symbol>
327:    <symbol id="i-apps" viewBox="0 0 24 24"><rect x="4" y="4" width="6.5" height="6.5" rx="1"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1"/></symbol>
329:    <symbol id="i-key" viewBox="0 0 24 24"><rect x="2.5" y="6" width="19" height="12" rx="1.5"/><path d="M6 9.5h.01M9 9.5h.01M12 9.5h.01M15 9.5h.01M18 9.5h.01M6 12h.01M9 12h.01M12 12h.01M15 12h.01M18 12h.01M8 15h8"/></symbol>
333:    <symbol id="i-lock" viewBox="0 0 24 24"><rect x="5" y="10.5" width="14" height="10" rx="1.5"/><path d="M8 10.5V7.5a4 4 0 0 1 8 0v3"/></symbol>
335:    <symbol id="i-dim" viewBox="0 0 24 24"><rect x="3" y="4.5" width="18" height="12" rx="1.5"/><path d="M9 20h6M14.5 9.5a3 3 0 1 1-3-3 2.4 2.4 0 0 0 3 3z"/></symbol>
337:    <symbol id="i-restart" viewBox="0 0 24 24"><path d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3M4.5 4v4.5H9"/></symbol>
346:    <symbol id="i-qr" viewBox="0 0 24 24"><rect x="4" y="4" width="6" height="6"/><rect x="14" y="4" width="6" height="6"/><rect x="4" y="14" width="6" height="6"/><path d="M14 14h2v2h-2zM18 18h2v2h-2zM18 14h2M14 18v2"/></symbol>
349:    <symbol id="i-clip" viewBox="0 0 24 24"><rect x="6" y="5" width="12" height="16" rx="1.5"/><path d="M9 5V3.5h6V5M9 11h6M9 15h4"/></symbol>
354:    <symbol id="i-tilt" viewBox="0 0 24 24"><rect x="7" y="3.5" width="10" height="17" rx="2" transform="rotate(18 12 12)"/><path d="M3 18.5a9 9 0 0 1 2-4M21 5.5a9 9 0 0 1-2 4"/></symbol>
355:    <symbol id="i-display" viewBox="0 0 24 24"><rect x="3" y="4.5" width="18" height="12" rx="1.5"/><path d="M9 20h6"/></symbol>
365:      <div class="eyebrow">Screen sketch · v0.4 · 10 Oct 2026</div>
368:    <p>Your iPhone becomes the trackpad, keyboard, screen, remote and controller for your Mac. These sketches set the look and the layout before the native build. They follow Loom's design contract: paper and deep green, Thmanyah type, the weave, calm screens.</p>
374:      <p style="display:flex;gap:18px;align-items:center;margin-top:10px"><span style="display:flex;gap:7px;align-items:center"><i class="dot"></i>Good</span><span style="display:flex;gap:7px;align-items:center"><i class="dot fair"></i>Fair</span><span style="display:flex;gap:7px;align-items:center"><i class="dot lost"></i>Lost</span><span style="display:flex;gap:7px;align-items:center"><i class="dot idle"></i>Asleep</span></p></div>
375:    <div><div class="eyebrow">Thumb reach</div><p>Everything used often sits in the bottom bar: five modes and the keyboard key. The Mac name and More live up top, because they are used least.</p></div>
380:    <header><h2>Pair once</h2><p>Scan the code on the Mac, check that both screens show the same digits, click Allow. Once per Mac.</p></header>
387:            <svg viewBox="0 0 168 72" style="width:176px;height:76px;color:var(--ink)"><g class="mark weave"><line pathLength="1" x1="15" y1="24" x2="33" y2="24" style="animation-delay:0s"/><line pathLength="1" x1="48" y1="15" x2="48" y2="33" style="animation-delay:0.12s"/><line pathLength="1" x1="24" y1="39" x2="24" y2="57" style="animation-delay:0.12s"/><line pathLength="1" x1="39" y1="48" x2="57" y2="48" style="animation-delay:0.24s"/><line class="long" pathLength="1" x1="66" y1="36" x2="102" y2="36" style="animation-delay:0.3s"/><line pathLength="1" x1="111" y1="24" x2="129" y2="24" style="animation-delay:0.36s"/><line pathLength="1" x1="144" y1="15" x2="144" y2="33" style="animation-delay:0.48s"/><line pathLength="1" x1="120" y1="39" x2="120" y2="57" style="animation-delay:0.48s"/><line pathLength="1" x1="135" y1="48" x2="153" y2="48" style="animation-delay:0.6s"/></g></svg>
389:            <p class="para" style="margin-top:14px">Control your Mac from here: trackpad, keyboard, screen, sound and apps.</p>
406:            <p class="para">Macs running Ferry Host on this Wi-Fi. A new Mac pairs by scanning its code.</p>
408:              <svg viewBox="0 0 168 72" style="width:32px;height:14px;color:var(--ink)"><g class="mark weave" style="stroke-width:9"><line pathLength="1" x1="15" y1="24" x2="33" y2="24" style="animation-delay:0s;stroke-width:10"/><line pathLength="1" x1="48" y1="15" x2="48" y2="33" style="animation-delay:0.12s;stroke-width:10"/><line pathLength="1" x1="24" y1="39" x2="24" y2="57" style="animation-delay:0.12s;stroke-width:10"/><line pathLength="1" x1="39" y1="48" x2="57" y2="48" style="animation-delay:0.24s;stroke-width:10"/><line class="long" pathLength="1" x1="66" y1="36" x2="102" y2="36" style="animation-delay:0.3s;stroke-width:10"/><line pathLength="1" x1="111" y1="24" x2="129" y2="24" style="animation-delay:0.36s;stroke-width:10"/><line pathLength="1" x1="144" y1="15" x2="144" y2="33" style="animation-delay:0.48s;stroke-width:10"/><line pathLength="1" x1="120" y1="39" x2="120" y2="57" style="animation-delay:0.48s;stroke-width:10"/><line pathLength="1" x1="135" y1="48" x2="153" y2="48" style="animation-delay:0.6s;stroke-width:10"/></g></svg>
412:              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-display"/></svg></span><div><div class="t">Hatim's MacBook Air</div><div class="s">Paired · this Wi-Fi</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
413:              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-display"/></svg></span><div><div class="t">A Mac with Ferry</div><div class="s">Not paired · scan its code</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
416:              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-qr"/></svg></span><div><div class="t">Scan the code on the Mac</div><div class="s">Pairs with no typing</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
417:              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-plus"/></svg></span><div><div class="t">Add by address</div><div class="s">For Tailscale or blocked networks</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
426:        <div class="cap"><span class="eyebrow">03</span><b>Scan the code</b></div>
432:            <p style="margin-top:8px;font-size:14px;opacity:.8">In the Ferry menu: Pair a phone.</p>
435:            <div class="qr" style="width:170px;height:170px;opacity:.9;transform:rotate(-4deg)"><svg viewBox="0 0 29 29" style="width:100%;height:100%" shape-rendering="crispEdges"><path fill="#284734" d="M0 0h7v7H0zM1 1v5h5V1zM2 2h3v3H2zM22 0h7v7h-7zM23 1v5h5V1zM24 2h3v3h-3zM0 22h7v7H0zM1 23v5h5v-5zM2 24h3v3H2zM9 0h2v2H9zM12 1h3v1h-3zM16 0h2v3h-2zM19 2h2v2h-2zM9 4h1v3H9zM11 3h2v2h-2zM14 4h3v2h-3zM9 9h3v2H9zM13 8h2v3h-2zM17 9h4v1h-4zM22 9h2v2h-2zM25 8h4v2h-4zM0 9h2v2H0zM3 10h3v1H3zM1 13h2v3H1zM4 12h4v2H4zM9 13h1v4H9zM11 12h3v2h-3zM15 13h2v2h-2zM18 12h3v3h-3zM22 13h3v1h-3zM26 12h3v3h-3zM5 16h3v2H5zM11 16h2v3h-2zM14 17h3v1h-3zM19 17h2v2h-2zM23 16h2v4h-2zM27 17h2v2h-2zM0 18h3v2H0zM9 20h4v2H9zM14 19h1v3h-1zM16 21h3v2h-3zM21 21h1v2h-1zM24 22h3v2h-3zM9 24h2v3H9zM12 25h3v1h-3zM16 25h2v4h-2zM20 24h3v2h-3zM25 26h4v1h-4zM12 27h3v2h-3zM21 27h3v2h-3zM27 23h2v2h-2z"/></svg></div>
447:        <div class="cap"><span class="eyebrow">04</span><b>Check the code</b></div>
451:            <div class="title">Check the code</div>
452:            <p class="para">Hatim's MacBook Air is asking you to confirm. It should show the same six digits.</p>
454:            <div style="display:flex;align-items:center;gap:10px;margin-top:40px"><svg viewBox="0 0 168 72" style="width:32px;height:14px;color:var(--ink)"><g class="mark weave" style="stroke-width:9"><line pathLength="1" x1="15" y1="24" x2="33" y2="24" style="animation-delay:0s;stroke-width:10"/><line pathLength="1" x1="48" y1="15" x2="48" y2="33" style="animation-delay:0.12s;stroke-width:10"/><line pathLength="1" x1="24" y1="39" x2="24" y2="57" style="animation-delay:0.12s;stroke-width:10"/><line pathLength="1" x1="39" y1="48" x2="57" y2="48" style="animation-delay:0.24s;stroke-width:10"/><line class="long" pathLength="1" x1="66" y1="36" x2="102" y2="36" style="animation-delay:0.3s;stroke-width:10"/><line pathLength="1" x1="111" y1="24" x2="129" y2="24" style="animation-delay:0.36s;stroke-width:10"/><line pathLength="1" x1="144" y1="15" x2="144" y2="33" style="animation-delay:0.48s;stroke-width:10"/><line pathLength="1" x1="120" y1="39" x2="120" y2="57" style="animation-delay:0.48s;stroke-width:10"/><line pathLength="1" x1="135" y1="48" x2="153" y2="48" style="animation-delay:0.6s;stroke-width:10"/></g></svg><span style="font-size:14px;color:var(--ink-2)">Waiting for Allow on the Mac</span></div>
460:        <figcaption>Both screens show a code worked out from the encrypted handshake. Matching digits prove the phone in your hand is the one asking.</figcaption>
467:    <header><h2>Control</h2><p>The trackpad is home. The keyboard key is always one thumb away.</p></header>
474:            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
487:            <div class="mode"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
488:            <div class="mode"><svg class="ic"><use href="#i-media"/></svg>Media</div>
499:        <div class="cap"><span class="eyebrow">06</span><b>Keyboard, following focus</b></div>
503:            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
507:          <div class="pad" style="bottom:auto;height:236px">
510:          <div class="typing"><span class="appi notes" style="width:18px;height:18px;border-radius:5px"></span>Typing into <b>Notes</b> · new note</div>
522:        <figcaption>When a text field gets focus on the Mac, the keyboard opens and <em>names where you are typing</em>. ⌘ is held here (one tap sends one press, a double tap locks it). Words go over as text, so Arabic, emoji and dictation work. Closing the keyboard keeps it closed for that field.</figcaption>
526:        <div class="cap"><span class="eyebrow">07</span><b>Screen</b></div>
530:            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
534:          <div class="screenwrap">
535:            <div class="macshot" style="position:absolute;left:-150px;top:-60px;width:666px;height:416px">
540:              <svg class="cursor" style="left:356px;top:150px;width:16px;height:24px" viewBox="0 0 12 18"><use href="#i-cursor"/></svg>
556:            <div class="mode on"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
557:            <div class="mode"><svg class="ic"><use href="#i-media"/></svg>Media</div>
564:        <figcaption>On iPhone in portrait the picture sits above a trackpad, because a Mac screen at phone size makes menus too small to tap. <em>Zoom follows the pointer</em> and is sent at full resolution. Turn the phone sideways for edge to edge; Touch mode taps exactly where you point, and is the iPad default.</figcaption>
568:        <div class="cap"><span class="eyebrow">08</span><b>Media</b></div>
572:            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
577:            <div class="eyebrow">Now playing in Music</div>
591:              <div class="eyebrow">Volume</div>
595:              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-vol"/></svg></span><div><div class="t">MacBook Air speakers</div><div class="s">Output</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
596:              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-sun"/></svg></span><div><div class="t">Brightness</div><div class="s">Built-in display</div></div><div style="margin-left:auto;display:flex;gap:6px"><span class="keycap" style="width:44px;height:36px">−</span><span class="keycap" style="width:44px;height:36px">+</span></div></div>
601:            <div class="mode"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
602:            <div class="mode on"><svg class="ic"><use href="#i-media"/></svg>Media</div>
609:        <figcaption>The transport works in Music, Spotify and Safari, and in most other players. Volume is the real output level and moves when the Mac changes it; an output with no software volume, like most TVs, shows that instead of a dead slider. Arabic titles keep their own direction.</figcaption>
617:            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
626:              <div class="li"><span class="appi safari"></span><div><div class="t">Safari</div><div class="s">3 windows</div></div><span class="pill" style="margin-left:auto">In front</span></div>
628:              <div class="li"><span class="appi music"></span><div><div class="t">Music</div><div class="s">Playing</div></div></div>
638:            <div class="mode"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
639:            <div class="mode"><svg class="ic"><use href="#i-media"/></svg>Media</div>
646:        <figcaption>Tap a row to bring it forward. Swipe for Hide and Quit; Force quit asks first. Search launches anything installed. One pill per row at most.</figcaption>
656:        <div class="cap"><span class="eyebrow">10</span><b>Playing a layout</b></div>
659:            <div class="fab"><svg viewBox="0 0 168 72" style="width:30px;height:13px"><g class="mark" style="stroke-width:9"><use href="#ferry"/></g></svg></div>
668:            <div class="gbtn" style="right:200px;top:150px;width:60px;height:60px;font-size:12px">⇧<br>Run</div>
686:            <div class="ctl sel" style="left:22px;top:22px;width:308px;height:154px"><div>Next slide<small>→</small></div></div>
687:            <div class="ctl" style="left:22px;top:198px;width:143px;height:66px"><div>Back<small>←</small></div></div>
688:            <div class="ctl" style="left:187px;top:198px;width:143px;height:66px"><div>Black screen<small>B</small></div></div>
689:            <div class="ctl" style="left:22px;top:286px;width:308px;height:66px"><div>Start from here<small>⌥⌘P</small></div></div>
710:            <div style="display:flex;align-items:center"><span class="eyebrow">macOS 26.5 · 84% charging</span><span class="grow"></span><span class="chip" style="height:32px">Close</span></div>
711:            <div class="title" style="margin-top:8px">Hatim's MacBook Air</div>
713:              <div class="tile"><svg class="ic"><use href="#i-lock"/></svg>Lock</div>
714:              <div class="tile"><svg class="ic"><use href="#i-dim"/></svg>Screen off</div>
715:              <div class="tile"><svg class="ic"><use href="#i-moon"/></svg>Sleep</div>
716:              <div class="tile on"><svg class="ic"><use href="#i-cup"/></svg>Keep awake</div>
717:              <div class="tile"><svg class="ic"><use href="#i-restart"/></svg>Restart</div>
720:            <div class="eyebrow" style="margin-top:22px">Shortcuts</div>
722:              <div class="li" style="min-height:50px"><span class="lead"><svg class="ic sm"><use href="#i-bolt"/></svg></span><div class="t">Morning setup</div></div>
723:              <div class="li" style="min-height:50px"><span class="lead"><svg class="ic sm"><use href="#i-bolt"/></svg></span><div class="t">Start a focus block</div></div>
724:              <div class="li" style="min-height:50px"><div class="t" style="padding-left:48px">All 42 shortcuts</div><svg class="ic chev"><use href="#i-chev"/></svg></div>
726:            <div class="eyebrow" style="margin-top:22px">Clipboard and files</div>
728:              <div class="btn line" style="height:46px;font-size:14px"><svg class="ic sm"><use href="#i-clip"/></svg>Paste to Mac</div>
729:              <div class="btn line" style="height:46px;font-size:14px"><svg class="ic sm"><use href="#i-clip"/></svg>Copy from Mac</div>
730:              <div class="btn line" style="height:46px;font-size:14px;grid-column:span 2"><svg class="ic sm"><use href="#i-up"/></svg>Send photos or files to Mac</div>
732:            <div class="list" style="margin-top:14px"><div class="li" style="min-height:50px"><span class="lead"><svg class="ic sm"><use href="#i-gear"/></svg></span><div class="t">Settings</div><svg class="ic chev"><use href="#i-chev"/></svg></div></div>
736:        <figcaption>Everything used less often, in a sheet from the top band. Restart and Shut down ask first. Any Mac Shortcut can run from here and be pinned to a layout.</figcaption>
750:            <div class="chip"><i class="dot fair"></i>Hatim's MacBook Air<span class="sub">Fair link</span></div>
763:            <div class="mode"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
764:            <div class="mode"><svg class="ic"><use href="#i-media"/></svg>Media</div>
775:        <div class="cap"><span class="eyebrow">14</span><b style="color:var(--ink)">Media at night, Mac lost</b></div>
779:            <div class="chip"><i class="dot lost"></i>Hatim's MacBook Air<span class="sub">Reconnecting</span></div>
785:            <div class="eyebrow" style="margin-top:22px">Now playing in Spotify</div>
796:              <div class="eyebrow">Volume</div>
802:            <div class="mode"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
803:            <div class="mode on"><svg class="ic"><use href="#i-media"/></svg>Media</div>
810:        <figcaption>The only rust on any screen, and only because something failed. Controls dim until the Mac is back. It also says that nothing is left held down on the Mac.</figcaption>
814:        <div class="cap"><span class="eyebrow">15</span><b style="color:var(--ink)">Mac is locked</b></div>
818:            <div class="chip"><i class="dot idle"></i>Hatim's MacBook Air<span class="sub">Locked</span></div>
822:            <svg class="ic" style="width:34px;height:34px;color:var(--paper)"><use href="#i-lock"/></svg>
823:            <div class="title" style="margin-top:14px">Mac is locked</div>
824:            <p class="para" style="opacity:.85">Music, volume and sleep still work from here. Unlock it at the Mac to do the rest.</p>
831:              <div class="eyebrow">Volume</div>
835:              <div class="tile" style="background:var(--ink);border-color:var(--line);color:var(--paper)"><svg class="ic"><use href="#i-dim"/></svg>Screen off</div>
836:              <div class="tile" style="background:var(--ink);border-color:var(--line);color:var(--paper)"><svg class="ic"><use href="#i-moon"/></svg>Sleep</div>
841:        <figcaption>When the Mac locks, the pointer, screen and files stop at once. Only what this phone is allowed while locked stays: media, volume, screen off, sleep.</figcaption>
848:    <header><h2>On the Mac</h2><p>Ferry Host lives in the menu bar. The Mac always shows when a phone is in control.</p></header>
851:        <div class="cap"><span class="eyebrow">16</span><b>Menu</b></div>
854:            <span class="r"><span class="me"><svg viewBox="0 0 168 72" style="width:26px;height:11px;color:#1F3328"><g class="mark" style="stroke-width:11"><use href="#ferry"/></g></svg></span><svg class="ic xs" style="color:#1F3328"><use href="#i-wifi"/></svg><span>Sat 10 Oct 21:40</span></span></div>
856:            <div class="menu">
858:              <div class="st"><i class="dot"></i>Eight is in control</div>
859:              <div class="mi hl"><svg class="ic sm"><use href="#i-plus"/></svg>Pair a phone…</div>
860:              <div class="mi"><svg class="ic sm"><use href="#i-pause"/></svg>Pause control<span class="k">⌃⌥⌘P</span></div>
863:              <div class="mi"><i class="dot"></i>Eight<span class="k">iPhone 15 Pro · Wi-Fi</span></div>
866:              <div class="eyebrow">Permissions</div>
867:              <div class="mi"><span class="ok"><svg class="ic"><use href="#i-check"/></svg></span>Accessibility</div>
868:              <div class="mi"><span class="ok"><svg class="ic"><use href="#i-check"/></svg></span>Screen Recording</div>
869:              <div class="mi"><span class="ok"><svg class="ic"><use href="#i-check"/></svg></span>Local Network<span class="k">Advertising</span></div>
870:              <div class="mi"><span class="wait"></span>Automation<span class="k">Allow now</span></div>
877:        <figcaption>Status, pairing and the pause switch first; phones and permissions below. Every permission shows its live state.</figcaption>
881:        <div class="cap"><span class="eyebrow">17</span><b>Control pill</b></div>
883:          <div class="wall" style="height:300px">
885:              <div class="win" style="left:6%;top:16%;width:88%;height:78%"><div class="tl"><b></b><b></b><b></b></div><div class="side"><i></i><i style="width:70%"></i><i style="width:80%"></i></div><div class="body"><i class="h"></i><i></i><i style="width:90%"></i><i style="width:75%"></i></div></div>
887:            <div class="ctlpill"><i class="dot"></i>Eight is controlling this Mac<span class="k">Pointer, screen · ⌃⌥⌘P pauses</span><span class="stop">Stop</span></div>
890:        <figcaption>Full size while input arrives and while Screen streams, naming what is in use; between inputs it shrinks to the mark, so a film is not covered. Stop ends the session. Typing or touching the Mac itself pauses the phone for a moment, so the person at the Mac always wins.</figcaption>
894:        <div class="cap"><span class="eyebrow">18</span><b>Pair a phone</b></div>
898:            <div class="qr" style="width:210px;height:210px;flex:none"><svg viewBox="0 0 29 29" style="width:100%;height:100%" shape-rendering="crispEdges"><path fill="#284734" d="M0 0h7v7H0zM1 1v5h5V1zM2 2h3v3H2zM22 0h7v7h-7zM23 1v5h5V1zM24 2h3v3h-3zM0 22h7v7H0zM1 23v5h5v-5zM2 24h3v3H2zM9 0h2v2H9zM12 1h3v1h-3zM16 0h2v3h-2zM19 2h2v2h-2zM9 4h1v3H9zM11 3h2v2h-2zM14 4h3v2h-3zM9 9h3v2H9zM13 8h2v3h-2zM17 9h4v1h-4zM22 9h2v2h-2zM25 8h4v2h-4zM0 9h2v2H0zM3 10h3v1H3zM1 13h2v3H1zM4 12h4v2H4zM9 13h1v4H9zM11 12h3v2h-3zM15 13h2v2h-2zM18 12h3v3h-3zM22 13h3v1h-3zM26 12h3v3h-3zM5 16h3v2H5zM11 16h2v3h-2zM14 17h3v1h-3zM19 17h2v2h-2zM23 16h2v4h-2zM27 17h2v2h-2zM0 18h3v2H0zM9 20h4v2H9zM14 19h1v3h-1zM16 21h3v2h-3zM21 21h1v2h-1zM24 22h3v2h-3zM9 24h2v3H9zM12 25h3v1h-3zM16 25h2v4h-2zM20 24h3v2h-3zM25 26h4v1h-4zM12 27h3v2h-3zM21 27h3v2h-3zM27 23h2v2h-2z"/></svg></div>
900:              <div class="title">Pair a phone</div>
901:              <p class="para">Open Ferry on your phone and scan this code.</p>
902:              <p style="font-size:13px;color:var(--ink-2);margin-top:14px">It works once and ends in 2 minutes. This window never shows up in screen sharing or recordings.</p>
907:        <figcaption>Pairing always starts at the Mac, from the menu. Nothing on the network can start it.</figcaption>
911:        <div class="cap"><span class="eyebrow">19</span><b>Allow</b></div>
915:            <div class="eyebrow">Eight · iPhone 15 Pro</div>
916:            <div class="title" style="margin-top:4px">Eight wants to control this Mac</div>
919:              <div><span>Pointer and keyboard</span><i class="toggle on sm"></i></div>
920:              <div><span>Screen</span><i class="toggle sm"></i></div>
921:              <div><span>Media and volume</span><i class="toggle on sm"></i></div>
922:              <div><span>Clipboard</span><i class="toggle sm"></i></div>
925:              <div><span>Lock and display off</span><i class="toggle on sm"></i></div>
926:              <div><span>Shortcuts</span><i class="toggle sm"></i></div>
927:              <div><span>Sleep and keep awake</span><i class="toggle on sm"></i></div>
928:              <div><span>Restart and shut down</span><i class="toggle sm"></i></div>
930:            <p style="font-size:13px;color:var(--ink-2);margin-top:12px">Pointer and keyboard let this phone do anything a person at this keyboard can.</p>
931:            <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:18px"><div class="btn line sm">Decline</div><div class="btn ink sm">Allow</div></div>
938:        <div class="cap"><span class="eyebrow">20</span><b>First run</b></div>
945:              <div class="step"><span class="n">1</span><div><div class="t">Accessibility</div><div class="s">Lets Ferry move the pointer, click and type.</div></div><div class="end"><span class="ok" style="width:18px;height:18px;border-radius:50%;background:var(--ink);color:var(--paper);display:grid;place-items:center"><svg class="ic" style="width:11px;height:11px;stroke-width:2.4"><use href="#i-check"/></svg></span>Allowed</div></div>
946:              <div class="step"><span class="n">2</span><div><div class="t">Screen Recording</div><div class="s">Lets your phone show this screen. Only while Screen is open.</div></div><div class="end"><div class="btn ink sm">Open Settings</div></div></div>
947:              <div class="step"><span class="n">3</span><div><div class="t">Local Network</div><div class="s">Lets your phone find this Mac. Without it, add the Mac by address.</div></div><div class="end"><span class="ok" style="width:18px;height:18px;border-radius:50%;background:var(--ink);color:var(--paper);display:grid;place-items:center"><svg class="ic" style="width:11px;height:11px;stroke-width:2.4"><use href="#i-check"/></svg></span>Advertising</div></div>
948:              <div class="step"><span class="n">4</span><div><div class="t">Automation</div><div class="s">Lets Ferry lock, restart, and read what Music and Spotify are playing.</div></div><div class="end"><div class="btn line sm">Allow now</div></div></div>
953:        <figcaption>Each switch checks itself live. Automation is asked here, while someone is at the Mac, so a remote Restart never waits on a dialog nobody can see.</figcaption>
959:    <div><h3>Taken from Loom's contract</h3><ul><li>Every colour is a Loom token, including Night.</li><li>Thmanyah Serif Display Light for titles and the pairing code; Thmanyah Sans for the rest.</li><li>2-point corners, the weave ground, glass floating panels, one pill per row.</li><li>The weave draw is the only working motion; Reduce Motion shows the mark whole.</li></ul></div>
960:    <div><h3>Where Ferry goes past it</h3><ul><li>Night, from tokens only, because a remote is used in the dark.</li><li>A Ferry mark, so Ferry is never mistaken for Loom.</li><li>Key caps get an ink edge at 45 percent, so keys have edges you can hit.</li><li>iOS draws its own keyboard and sheet corners.</li></ul></div>

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '378,466p' docs/design/screens.src.html && sed -n '490,612p' docs/design/screens.src.html && sed -n '812,955p' docs/design/screens.src.html" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
  <!-- PAIR -->
  <section class="group">
    <header><h2>Pair once</h2><p>Scan the code on the Mac, check that both screens show the same digits, click Allow. Once per Mac.</p></header>
    <div class="row zoom">
      <figure>
        <div class="cap"><span class="eyebrow">01</span><b>Welcome</b></div>
        <div class="phone"><div class="scr">
          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
          <div style="position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:0 40px">
            <svg viewBox="0 0 168 72" style="width:176px;height:76px;color:var(--ink)"><g class="mark weave"><line pathLength="1" x1="15" y1="24" x2="33" y2="24" style="animation-delay:0s"/><line pathLength="1" x1="48" y1="15" x2="48" y2="33" style="animation-delay:0.12s"/><line pathLength="1" x1="24" y1="39" x2="24" y2="57" style="animation-delay:0.12s"/><line pathLength="1" x1="39" y1="48" x2="57" y2="48" style="animation-delay:0.24s"/><line class="long" pathLength="1" x1="66" y1="36" x2="102" y2="36" style="animation-delay:0.3s"/><line pathLength="1" x1="111" y1="24" x2="129" y2="24" style="animation-delay:0.36s"/><line pathLength="1" x1="144" y1="15" x2="144" y2="33" style="animation-delay:0.48s"/><line pathLength="1" x1="120" y1="39" x2="120" y2="57" style="animation-delay:0.48s"/><line pathLength="1" x1="135" y1="48" x2="153" y2="48" style="animation-delay:0.6s"/></g></svg>
            <div style="font:300 54px/1 var(--serif);color:var(--ink);margin-top:30px">Ferry</div>
            <p class="para" style="margin-top:14px">Control your Mac from here: trackpad, keyboard, screen, sound and apps.</p>
          </div>
          <div style="position:absolute;left:22px;right:22px;bottom:46px">
            <div class="btn ink">Find your Mac</div>
            <p style="text-align:center;margin-top:14px;font-size:12.5px;color:var(--ink-2);opacity:.8">Ferry Host needs to be running on the Mac.</p>
          </div>
          <i class="homebar"></i>
        </div></div>
        <figcaption>The mark draws itself once, then holds. One action.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">02</span><b>Find your Mac</b></div>
        <div class="phone"><div class="scr">
          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
          <div class="content" style="top:70px">
            <div class="title">Find your Mac</div>
            <p class="para">Macs running Ferry Host on this Wi-Fi. A new Mac pairs by scanning its code.</p>
            <div style="display:flex;align-items:center;gap:10px;margin-top:26px">
              <svg viewBox="0 0 168 72" style="width:32px;height:14px;color:var(--ink)"><g class="mark weave" style="stroke-width:9"><line pathLength="1" x1="15" y1="24" x2="33" y2="24" style="animation-delay:0s;stroke-width:10"/><line pathLength="1" x1="48" y1="15" x2="48" y2="33" style="animation-delay:0.12s;stroke-width:10"/><line pathLength="1" x1="24" y1="39" x2="24" y2="57" style="animation-delay:0.12s;stroke-width:10"/><line pathLength="1" x1="39" y1="48" x2="57" y2="48" style="animation-delay:0.24s;stroke-width:10"/><line class="long" pathLength="1" x1="66" y1="36" x2="102" y2="36" style="animation-delay:0.3s;stroke-width:10"/><line pathLength="1" x1="111" y1="24" x2="129" y2="24" style="animation-delay:0.36s;stroke-width:10"/><line pathLength="1" x1="144" y1="15" x2="144" y2="33" style="animation-delay:0.48s;stroke-width:10"/><line pathLength="1" x1="120" y1="39" x2="120" y2="57" style="animation-delay:0.48s;stroke-width:10"/><line pathLength="1" x1="135" y1="48" x2="153" y2="48" style="animation-delay:0.6s;stroke-width:10"/></g></svg>
              <span class="eyebrow" style="color:var(--ink-2)">Looking</span>
            </div>
            <div class="list">
              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-display"/></svg></span><div><div class="t">Hatim's MacBook Air</div><div class="s">Paired · this Wi-Fi</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-display"/></svg></span><div><div class="t">A Mac with Ferry</div><div class="s">Not paired · scan its code</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
            </div>
            <div class="list" style="margin-top:34px">
              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-qr"/></svg></span><div><div class="t">Scan the code on the Mac</div><div class="s">Pairs with no typing</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-plus"/></svg></span><div><div class="t">Add by address</div><div class="s">For Tailscale or blocked networks</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
            </div>
          </div>
          <i class="homebar"></i>
        </div></div>
        <figcaption>Searching shows as the small mark drawing, never a spinner. A Mac shows its real name only to phones it has paired with.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">03</span><b>Scan the code</b></div>
        <div class="phone"><div class="scr" style="background:#151E19">
          <div class="status" style="color:var(--paper)"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
          <div style="position:absolute;inset:0;background:radial-gradient(circle at 50% 46%, #3a4a41 0%, #151E19 70%)"></div>
          <div style="position:absolute;left:0;right:0;top:92px;text-align:center;color:var(--paper)">
            <div style="font:300 30px/1.1 var(--serif)">Point at the code on your Mac</div>
            <p style="margin-top:8px;font-size:14px;opacity:.8">In the Ferry menu: Pair a phone.</p>
          </div>
          <div class="viewfinder">
            <div class="qr" style="width:170px;height:170px;opacity:.9;transform:rotate(-4deg)"><svg viewBox="0 0 29 29" style="width:100%;height:100%" shape-rendering="crispEdges"><path fill="#284734" d="M0 0h7v7H0zM1 1v5h5V1zM2 2h3v3H2zM22 0h7v7h-7zM23 1v5h5V1zM24 2h3v3h-3zM0 22h7v7H0zM1 23v5h5v-5zM2 24h3v3H2zM9 0h2v2H9zM12 1h3v1h-3zM16 0h2v3h-2zM19 2h2v2h-2zM9 4h1v3H9zM11 3h2v2h-2zM14 4h3v2h-3zM9 9h3v2H9zM13 8h2v3h-2zM17 9h4v1h-4zM22 9h2v2h-2zM25 8h4v2h-4zM0 9h2v2H0zM3 10h3v1H3zM1 13h2v3H1zM4 12h4v2H4zM9 13h1v4H9zM11 12h3v2h-3zM15 13h2v2h-2zM18 12h3v3h-3zM22 13h3v1h-3zM26 12h3v3h-3zM5 16h3v2H5zM11 16h2v3h-2zM14 17h3v1h-3zM19 17h2v2h-2zM23 16h2v4h-2zM27 17h2v2h-2zM0 18h3v2H0zM9 20h4v2H9zM14 19h1v3h-1zM16 21h3v2h-3zM21 21h1v2h-1zM24 22h3v2h-3zM9 24h2v3H9zM12 25h3v1h-3zM16 25h2v4h-2zM20 24h3v2h-3zM25 26h4v1h-4zM12 27h3v2h-3zM21 27h3v2h-3zM27 23h2v2h-2z"/></svg></div>
            <i class="vc tl"></i><i class="vc tr"></i><i class="vc bl"></i><i class="vc br"></i>
          </div>
          <div style="position:absolute;left:22px;right:22px;bottom:46px">
            <div class="btn line" style="border-color:rgba(246,243,235,.5);color:var(--paper)">Add by address instead</div>
          </div>
          <i class="homebar" style="background:var(--paper)"></i>
        </div></div>
        <figcaption>The camera opens straight away. The QR carries the Mac's key and a one-time secret, so there is nothing to type and nothing to guess.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">04</span><b>Check the code</b></div>
        <div class="phone"><div class="scr">
          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
          <div class="content" style="top:70px">
            <div class="title">Check the code</div>
            <p class="para">Hatim's MacBook Air is asking you to confirm. It should show the same six digits.</p>
            <div style="font:300 64px/1 var(--serif);color:var(--ink);letter-spacing:.04em;margin-top:40px">418 207</div>
            <div style="display:flex;align-items:center;gap:10px;margin-top:40px"><svg viewBox="0 0 168 72" style="width:32px;height:14px;color:var(--ink)"><g class="mark weave" style="stroke-width:9"><line pathLength="1" x1="15" y1="24" x2="33" y2="24" style="animation-delay:0s;stroke-width:10"/><line pathLength="1" x1="48" y1="15" x2="48" y2="33" style="animation-delay:0.12s;stroke-width:10"/><line pathLength="1" x1="24" y1="39" x2="24" y2="57" style="animation-delay:0.12s;stroke-width:10"/><line pathLength="1" x1="39" y1="48" x2="57" y2="48" style="animation-delay:0.24s;stroke-width:10"/><line class="long" pathLength="1" x1="66" y1="36" x2="102" y2="36" style="animation-delay:0.3s;stroke-width:10"/><line pathLength="1" x1="111" y1="24" x2="129" y2="24" style="animation-delay:0.36s;stroke-width:10"/><line pathLength="1" x1="144" y1="15" x2="144" y2="33" style="animation-delay:0.48s;stroke-width:10"/><line pathLength="1" x1="120" y1="39" x2="120" y2="57" style="animation-delay:0.48s;stroke-width:10"/><line pathLength="1" x1="135" y1="48" x2="153" y2="48" style="animation-delay:0.6s;stroke-width:10"/></g></svg><span style="font-size:14px;color:var(--ink-2)">Waiting for Allow on the Mac</span></div>
            <p style="margin-top:14px;font-size:13px;color:var(--ink-2)">If the Mac shows different digits, click Decline there. Someone else may be trying to pair.</p>
          </div>
          <div style="position:absolute;left:22px;right:22px;bottom:46px"><div class="btn quiet">Cancel</div></div>
          <i class="homebar"></i>
        </div></div>
        <figcaption>Both screens show a code worked out from the encrypted handshake. Matching digits prove the phone in your hand is the one asking.</figcaption>
      </figure>
    </div>
  </section>

  <!-- CONTROL -->
  <section class="group">
            <div class="mode"><svg class="ic"><use href="#i-layout"/></svg>Layouts</div>
            <div class="mode key"><svg class="ic"><use href="#i-key"/></svg>Keys</div>
          </div>
          <i class="homebar"></i>
        </div></div>
        <figcaption>The weave is the touch surface. <em>Modifier keys</em> sit at the top for ⌘-click and ⇧-click. The hint fades after the first glide. The bottom edge is held back so iOS gestures never fire mid-drag.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">06</span><b>Keyboard, following focus</b></div>
        <div class="phone"><div class="scr">
          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
          <div class="band">
            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
            <div class="grow"></div>
            <div class="ibtn"><svg class="ic"><use href="#i-more"/></svg></div>
          </div>
          <div class="pad" style="bottom:auto;height:236px">
            <div class="hint" style="top:36%"><p style="opacity:.75">The trackpad keeps working above the keys.</p></div>
          </div>
          <div class="typing"><span class="appi notes" style="width:18px;height:18px;border-radius:5px"></span>Typing into <b>Notes</b> · new note</div>
          <div class="krow"><span>esc</span><span class="wide">tab</span><span class="on">⌘</span><span>⌥</span><span>⌃</span><span>⇧</span><span>←</span><span>↑</span><span>↓</span><span>→</span><span>fn</span></div>
          <div class="srow"><span>Copy <small>⌘C</small></span><span>Paste <small>⌘V</small></span><span>Undo <small>⌘Z</small></span><span>Select all</span><span>Find</span><span>Spotlight</span></div>
          <div class="ioskb">
            <div class="sug"><div>"Ferry"</div><div>Ferries</div><div>Ferrying</div></div>
            <div class="r"><div class="k">q</div><div class="k">w</div><div class="k">e</div><div class="k">r</div><div class="k">t</div><div class="k">y</div><div class="k">u</div><div class="k">i</div><div class="k">o</div><div class="k">p</div></div>
            <div class="r" style="padding:0 20px"><div class="k">a</div><div class="k">s</div><div class="k">d</div><div class="k">f</div><div class="k">g</div><div class="k">h</div><div class="k">j</div><div class="k">k</div><div class="k">l</div></div>
            <div class="r"><div class="k f">⇧</div><div style="width:8px"></div><div class="k">z</div><div class="k">x</div><div class="k">c</div><div class="k">v</div><div class="k">b</div><div class="k">n</div><div class="k">m</div><div style="width:8px"></div><div class="k f">⌫</div></div>
            <div class="r"><div class="k f" style="font-size:15px">123</div><div class="k f" style="font-size:18px">🌐</div><div class="k sp">space</div><div class="k rt">return</div></div>
          </div>
          <i class="homebar"></i>
        </div></div>
        <figcaption>When a text field gets focus on the Mac, the keyboard opens and <em>names where you are typing</em>. ⌘ is held here (one tap sends one press, a double tap locks it). Words go over as text, so Arabic, emoji and dictation work. Closing the keyboard keeps it closed for that field.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">07</span><b>Screen</b></div>
        <div class="phone"><div class="scr">
          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
          <div class="band">
            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
            <div class="grow"></div>
            <div class="ibtn"><svg class="ic"><use href="#i-more"/></svg></div>
          </div>
          <div class="screenwrap">
            <div class="macshot" style="position:absolute;left:-150px;top:-60px;width:666px;height:416px">
              <div class="mb"><b>&#63743;</b><b>Notes</b><span>File</span><span>Edit</span><span>Format</span><span>View</span><span style="margin-left:auto">Sat 10 Oct 21:40</span></div>
              <div class="win"><div class="tl"><b></b><b></b><b></b></div><div class="side"><i></i><i style="width:70%"></i><i style="width:80%"></i><i style="width:60%"></i></div><div class="body"><i class="h"></i><i></i><i style="width:90%"></i><i style="width:75%"></i><i style="width:84%"></i></div></div>
              <div class="win2"></div>
              <div class="dock"><b></b><b></b><b></b><b></b><b></b><b></b><b></b></div>
              <svg class="cursor" style="left:356px;top:150px;width:16px;height:24px" viewBox="0 0 12 18"><use href="#i-cursor"/></svg>
            </div>
            <div class="zoomchip seg"><span>2×</span></div>
          </div>
          <div style="position:absolute;top:382px;left:12px;right:12px;display:flex;align-items:center;gap:8px">
            <div class="seg"><span class="on">Trackpad</span><span>Touch</span></div>
            <span class="grow"></span>
            <span style="font-size:12.5px;color:var(--ink-2)">Balanced · 60 fps</span>
          </div>
          <div class="pad" style="top:424px">
            <div class="hint" style="top:30%"><p>Glide to move the pointer on the picture.<br>Pinch the picture to zoom, it follows the pointer.</p></div>
            <div class="touch" style="left:160px;top:96px"></div>
            <div class="clicks"><div class="eyebrow" style="color:var(--ink-2)">Click</div><div class="eyebrow" style="color:var(--ink-2)">Right click</div></div>
          </div>
          <div class="modebar">
            <div class="mode"><svg class="ic"><use href="#i-pad"/></svg>Pad</div>
            <div class="mode on"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
            <div class="mode"><svg class="ic"><use href="#i-media"/></svg>Media</div>
            <div class="mode"><svg class="ic"><use href="#i-apps"/></svg>Apps</div>
            <div class="mode"><svg class="ic"><use href="#i-layout"/></svg>Layouts</div>
            <div class="mode key"><svg class="ic"><use href="#i-key"/></svg>Keys</div>
          </div>
          <i class="homebar"></i>
        </div></div>
        <figcaption>On iPhone in portrait the picture sits above a trackpad, because a Mac screen at phone size makes menus too small to tap. <em>Zoom follows the pointer</em> and is sent at full resolution. Turn the phone sideways for edge to edge; Touch mode taps exactly where you point, and is the iPad default.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">08</span><b>Media</b></div>
        <div class="phone"><div class="scr">
          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
          <div class="band">
            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
            <div class="grow"></div>
            <div class="ibtn"><svg class="ic"><use href="#i-more"/></svg></div>
          </div>
          <div class="content">
            <div class="eyebrow">Now playing in Music</div>
            <div style="display:flex;gap:16px;align-items:center;margin-top:12px">
              <div class="art" style="width:112px;flex:none"><svg class="mark" viewBox="0 0 168 72"><use href="#ferry"/></svg></div>
              <div style="min-width:0">
                <div dir="rtl" style="font:300 30px/1.1 var(--serif);color:var(--ink);text-align:left">الأماكن</div>
                <div dir="rtl" style="font-size:15px;color:var(--ink-2);margin-top:4px;text-align:left">محمد عبده</div>
              </div>
            </div>
            <div class="transport">
              <div class="b"><svg class="ic"><use href="#i-prev"/></svg></div>
              <div class="b main"><svg class="ic"><use href="#i-pause"/></svg></div>
              <div class="b"><svg class="ic"><use href="#i-next"/></svg></div>
            </div>
            <div class="sect">
              <div class="eyebrow">Volume</div>
              <div class="vol"><svg class="ic sm" style="color:var(--ink)"><use href="#i-vol"/></svg><div class="slider"><b style="width:62%"></b><i style="left:62%"></i></div><span class="n">62</span></div>
            </div>
            <div class="list" style="margin-top:4px">
              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-vol"/></svg></span><div><div class="t">MacBook Air speakers</div><div class="s">Output</div></div><svg class="ic chev"><use href="#i-chev"/></svg></div>
              <div class="li"><span class="lead"><svg class="ic sm"><use href="#i-sun"/></svg></span><div><div class="t">Brightness</div><div class="s">Built-in display</div></div><div style="margin-left:auto;display:flex;gap:6px"><span class="keycap" style="width:44px;height:36px">−</span><span class="keycap" style="width:44px;height:36px">+</span></div></div>
            </div>
          </div>
          <div class="modebar">
            <div class="mode"><svg class="ic"><use href="#i-pad"/></svg>Pad</div>
            <div class="mode"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
            <div class="mode on"><svg class="ic"><use href="#i-media"/></svg>Media</div>
            <div class="mode"><svg class="ic"><use href="#i-apps"/></svg>Apps</div>
            <div class="mode"><svg class="ic"><use href="#i-layout"/></svg>Layouts</div>
            <div class="mode key"><svg class="ic"><use href="#i-key"/></svg>Keys</div>
          </div>
          <i class="homebar"></i>
        </div></div>
        <figcaption>The transport works in Music, Spotify and Safari, and in most other players. Volume is the real output level and moves when the Mac changes it; an output with no software volume, like most TVs, shows that instead of a dead slider. Arabic titles keep their own direction.</figcaption>
      </figure>

      <figure>

      <figure>
        <div class="cap"><span class="eyebrow">15</span><b style="color:var(--ink)">Mac is locked</b></div>
        <div class="phone"><div class="scr">
          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
          <div class="band">
            <div class="chip"><i class="dot idle"></i>Hatim's MacBook Air<span class="sub">Locked</span></div>
            <div class="grow"></div>
          </div>
          <div class="content">
            <svg class="ic" style="width:34px;height:34px;color:var(--paper)"><use href="#i-lock"/></svg>
            <div class="title" style="margin-top:14px">Mac is locked</div>
            <p class="para" style="opacity:.85">Music, volume and sleep still work from here. Unlock it at the Mac to do the rest.</p>
            <div class="transport" style="margin-top:26px">
              <div class="b"><svg class="ic"><use href="#i-prev"/></svg></div>
              <div class="b main"><svg class="ic"><use href="#i-pause"/></svg></div>
              <div class="b"><svg class="ic"><use href="#i-next"/></svg></div>
            </div>
            <div class="sect">
              <div class="eyebrow">Volume</div>
              <div class="vol"><svg class="ic sm" style="color:var(--paper)"><use href="#i-vol"/></svg><div class="slider"><b style="width:45%"></b><i style="left:45%"></i></div><span class="n">45</span></div>
            </div>
            <div class="tiles" style="grid-template-columns:1fr 1fr;margin-top:18px">
              <div class="tile" style="background:var(--ink);border-color:var(--line);color:var(--paper)"><svg class="ic"><use href="#i-dim"/></svg>Screen off</div>
              <div class="tile" style="background:var(--ink);border-color:var(--line);color:var(--paper)"><svg class="ic"><use href="#i-moon"/></svg>Sleep</div>
            </div>
          </div>
          <i class="homebar"></i>
        </div></div>
        <figcaption>When the Mac locks, the pointer, screen and files stop at once. Only what this phone is allowed while locked stays: media, volume, screen off, sleep.</figcaption>
      </figure>
    </div>
  </section>

  <!-- MAC -->
  <section class="group">
    <header><h2>On the Mac</h2><p>Ferry Host lives in the menu bar. The Mac always shows when a phone is in control.</p></header>
    <div class="row" style="gap:40px">
      <figure>
        <div class="cap"><span class="eyebrow">16</span><b>Menu</b></div>
        <div class="macdesk">
          <div class="macbar"><b>&#63743;</b><b>Notes</b><span>File</span><span>Edit</span><span>View</span>
            <span class="r"><span class="me"><svg viewBox="0 0 168 72" style="width:26px;height:11px;color:#1F3328"><g class="mark" style="stroke-width:11"><use href="#ferry"/></g></svg></span><svg class="ic xs" style="color:#1F3328"><use href="#i-wifi"/></svg><span>Sat 10 Oct 21:40</span></span></div>
          <div class="wall">
            <div class="menu">
              <div class="hd"><svg class="mark" viewBox="0 0 168 72"><use href="#ferry"/></svg><b>Ferry Host</b></div>
              <div class="st"><i class="dot"></i>Eight is in control</div>
              <div class="mi hl"><svg class="ic sm"><use href="#i-plus"/></svg>Pair a phone…</div>
              <div class="mi"><svg class="ic sm"><use href="#i-pause"/></svg>Pause control<span class="k">⌃⌥⌘P</span></div>
              <div class="sep"></div>
              <div class="eyebrow">Phones</div>
              <div class="mi"><i class="dot"></i>Eight<span class="k">iPhone 15 Pro · Wi-Fi</span></div>
              <div class="mi"><i class="dot idle"></i>Abdulelah's iPhone<span class="k">Yesterday</span></div>
              <div class="sep"></div>
              <div class="eyebrow">Permissions</div>
              <div class="mi"><span class="ok"><svg class="ic"><use href="#i-check"/></svg></span>Accessibility</div>
              <div class="mi"><span class="ok"><svg class="ic"><use href="#i-check"/></svg></span>Screen Recording</div>
              <div class="mi"><span class="ok"><svg class="ic"><use href="#i-check"/></svg></span>Local Network<span class="k">Advertising</span></div>
              <div class="mi"><span class="wait"></span>Automation<span class="k">Allow now</span></div>
              <div class="sep"></div>
              <div class="mi">Settings…<span class="k">⌘,</span></div>
              <div class="mi">Quit Ferry Host<span class="k">⌘Q</span></div>
            </div>
          </div>
        </div>
        <figcaption>Status, pairing and the pause switch first; phones and permissions below. Every permission shows its live state.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">17</span><b>Control pill</b></div>
        <div class="macdesk" style="width:640px">
          <div class="wall" style="height:300px">
            <div class="macshot" style="position:absolute;inset:0">
              <div class="win" style="left:6%;top:16%;width:88%;height:78%"><div class="tl"><b></b><b></b><b></b></div><div class="side"><i></i><i style="width:70%"></i><i style="width:80%"></i></div><div class="body"><i class="h"></i><i></i><i style="width:90%"></i><i style="width:75%"></i></div></div>
            </div>
            <div class="ctlpill"><i class="dot"></i>Eight is controlling this Mac<span class="k">Pointer, screen · ⌃⌥⌘P pauses</span><span class="stop">Stop</span></div>
          </div>
        </div>
        <figcaption>Full size while input arrives and while Screen streams, naming what is in use; between inputs it shrinks to the mark, so a film is not covered. Stop ends the session. Typing or touching the Mac itself pauses the phone for a moment, so the person at the Mac always wins.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">18</span><b>Pair a phone</b></div>
        <div class="macwin">
          <div class="tb"><b></b><b></b><b></b></div>
          <div class="in" style="display:flex;gap:36px;align-items:center">
            <div class="qr" style="width:210px;height:210px;flex:none"><svg viewBox="0 0 29 29" style="width:100%;height:100%" shape-rendering="crispEdges"><path fill="#284734" d="M0 0h7v7H0zM1 1v5h5V1zM2 2h3v3H2zM22 0h7v7h-7zM23 1v5h5V1zM24 2h3v3h-3zM0 22h7v7H0zM1 23v5h5v-5zM2 24h3v3H2zM9 0h2v2H9zM12 1h3v1h-3zM16 0h2v3h-2zM19 2h2v2h-2zM9 4h1v3H9zM11 3h2v2h-2zM14 4h3v2h-3zM9 9h3v2H9zM13 8h2v3h-2zM17 9h4v1h-4zM22 9h2v2h-2zM25 8h4v2h-4zM0 9h2v2H0zM3 10h3v1H3zM1 13h2v3H1zM4 12h4v2H4zM9 13h1v4H9zM11 12h3v2h-3zM15 13h2v2h-2zM18 12h3v3h-3zM22 13h3v1h-3zM26 12h3v3h-3zM5 16h3v2H5zM11 16h2v3h-2zM14 17h3v1h-3zM19 17h2v2h-2zM23 16h2v4h-2zM27 17h2v2h-2zM0 18h3v2H0zM9 20h4v2H9zM14 19h1v3h-1zM16 21h3v2h-3zM21 21h1v2h-1zM24 22h3v2h-3zM9 24h2v3H9zM12 25h3v1h-3zM16 25h2v4h-2zM20 24h3v2h-3zM25 26h4v1h-4zM12 27h3v2h-3zM21 27h3v2h-3zM27 23h2v2h-2z"/></svg></div>
            <div style="flex:1">
              <div class="title">Pair a phone</div>
              <p class="para">Open Ferry on your phone and scan this code.</p>
              <p style="font-size:13px;color:var(--ink-2);margin-top:14px">It works once and ends in 2 minutes. This window never shows up in screen sharing or recordings.</p>
              <div style="display:flex;gap:10px;margin-top:22px"><div class="btn line sm">Cancel</div></div>
            </div>
          </div>
        </div>
        <figcaption>Pairing always starts at the Mac, from the menu. Nothing on the network can start it.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">19</span><b>Allow</b></div>
        <div class="macwin">
          <div class="tb"><b></b><b></b><b></b></div>
          <div class="in">
            <div class="eyebrow">Eight · iPhone 15 Pro</div>
            <div class="title" style="margin-top:4px">Eight wants to control this Mac</div>
            <div style="display:flex;align-items:baseline;gap:14px;margin-top:12px"><span style="font:300 40px/1 var(--serif);color:var(--ink);letter-spacing:.04em">418 207</span><span style="font-size:13.5px;color:var(--ink-2)">Check that the phone shows the same code.</span></div>
            <div class="perms">
              <div><span>Pointer and keyboard</span><i class="toggle on sm"></i></div>
              <div><span>Screen</span><i class="toggle sm"></i></div>
              <div><span>Media and volume</span><i class="toggle on sm"></i></div>
              <div><span>Clipboard</span><i class="toggle sm"></i></div>
              <div><span>Apps</span><i class="toggle on sm"></i></div>
              <div><span>Files</span><i class="toggle sm"></i></div>
              <div><span>Lock and display off</span><i class="toggle on sm"></i></div>
              <div><span>Shortcuts</span><i class="toggle sm"></i></div>
              <div><span>Sleep and keep awake</span><i class="toggle on sm"></i></div>
              <div><span>Restart and shut down</span><i class="toggle sm"></i></div>
            </div>
            <p style="font-size:13px;color:var(--ink-2);margin-top:12px">Pointer and keyboard let this phone do anything a person at this keyboard can.</p>
            <div style="display:flex;justify-content:flex-end;gap:10px;margin-top:18px"><div class="btn line sm">Decline</div><div class="btn ink sm">Allow</div></div>
          </div>
        </div>
        <figcaption>The only place a phone becomes trusted. Sensitive switches start off; each can change later in Settings.</figcaption>
      </figure>

      <figure>
        <div class="cap"><span class="eyebrow">20</span><b>First run</b></div>
        <div class="macwin">
          <div class="tb"><b></b><b></b><b></b></div>
          <div class="in">
            <div class="eyebrow">Ferry Host · set up</div>
            <div class="title" style="margin-top:4px">A few switches, then you are done</div>
            <div style="margin-top:14px;border-top:1px solid var(--rule)">
              <div class="step"><span class="n">1</span><div><div class="t">Accessibility</div><div class="s">Lets Ferry move the pointer, click and type.</div></div><div class="end"><span class="ok" style="width:18px;height:18px;border-radius:50%;background:var(--ink);color:var(--paper);display:grid;place-items:center"><svg class="ic" style="width:11px;height:11px;stroke-width:2.4"><use href="#i-check"/></svg></span>Allowed</div></div>
              <div class="step"><span class="n">2</span><div><div class="t">Screen Recording</div><div class="s">Lets your phone show this screen. Only while Screen is open.</div></div><div class="end"><div class="btn ink sm">Open Settings</div></div></div>
              <div class="step"><span class="n">3</span><div><div class="t">Local Network</div><div class="s">Lets your phone find this Mac. Without it, add the Mac by address.</div></div><div class="end"><span class="ok" style="width:18px;height:18px;border-radius:50%;background:var(--ink);color:var(--paper);display:grid;place-items:center"><svg class="ic" style="width:11px;height:11px;stroke-width:2.4"><use href="#i-check"/></svg></span>Advertising</div></div>
              <div class="step"><span class="n">4</span><div><div class="t">Automation</div><div class="s">Lets Ferry lock, restart, and read what Music and Spotify are playing.</div></div><div class="end"><div class="btn line sm">Allow now</div></div></div>
            </div>
            <div style="display:flex;justify-content:flex-end;margin-top:20px"><div class="btn ink sm" style="opacity:.4">Done</div></div>
          </div>
        </div>
        <figcaption>Each switch checks itself live. Automation is asked here, while someone is at the Mac, so a remote Restart never waits on a dialog nobody can see.</figcaption>
      </figure>
    </div>

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "ls -l docs/design && rg -n 'CONN-[0-9]+|PAIR-[0-9]+|KEY-[0-9]+|M3a|M3b|M0|Milestone|milestone|S\\b' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
total 2248
-rw-r--r--@ 1 hatim  staff     1161 Oct 10 21:13 build_mock.py
-rw-r--r--@ 1 hatim  staff  1053194 Oct 10 21:51 ferry-screens.html
-rw-r--r--@ 1 hatim  staff    87631 Oct 10 21:51 screens.src.html
8:| Design source | Loom's UI contract (`~/Desktop/Loom/loom-site/docs/DESIGN.md`), applied to native iOS and macOS. Sketch: `docs/design/ferry-screens.html` |
9:| Benchmark | iKontroller 2.3 (iOS app plus iKontroller Desktop for Mac) |
17:| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
20:| How it is proven | Real apps on real devices. The iPhone joins testing from milestone 1. A probe app on the Mac records what actually arrives. |
111:| PAIR-1 | Ferry Host advertises itself by Bonjour under a neutral name (`Ferry` plus a short random ID) and lists nothing about paired phones, so a public Wi-Fi does not learn the owner's name from Ferry. A paired phone shows the Mac's real name, learned at pairing; an unpaired phone shows "A Mac with Ferry". | L |
112:| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
113:| PAIR-3 | The phone scans the QR, completes the handshake and sends its first encrypted message; only then does the Mac show the Allow sheet. Both screens show the same **6-digit match code** derived from the handshake hash, so the owner can see that the phone in hand is the one asking (someone who photographed the QR would show a different code). The Allow sheet names the phone, shows the code and the permission switches (PAIR-6), and says plainly that Input lets a phone do anything a person at the keyboard can. Nothing is trusted until the owner clicks Allow. A used token presented again cancels any pending Allow and warns on both screens. The pairing window is excluded from screen capture and screen sharing. | L |
114:| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced: on iOS readable after first unlock (so Siri and the Action button work while the phone is locked); on macOS in the data-protection keychain if the personal team can provision Ferry Host with an application identifier (checked in M0), otherwise in the login keychain restricted to Ferry Host. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
115:| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
116:| PAIR-6 | Per-phone permissions, set on the Allow sheet and changed any time in Settings, each revocable on its own. **On by default:** Input (pointer and keyboard), Media (transport, volume, output, brightness), Apps (switch, launch, hide, quit), Lock and display off, Sleep and keep awake. **Off by default:** Screen, Clipboard, Files, Shortcuts, Restart and shut down. The Allow sheet shows every switch, so the owner turns on what that phone needs in the same step. A phone with Input off works as a media remote only. Revoking a permission stops anything using it within 1 s. | L |
117:| PAIR-7 | Connection history on the Mac: phone, start, end, permissions used. Kept for 30 days. | L |
118:| PAIR-8 | A phone can be paired with several Macs and switch between them. | L |
119:| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used: an ephemeral key exchange in which the phone commits to its key before seeing the Mac's, a code derived from the whole transcript, the user confirming the match on both devices, and an abort on mismatch. Specified in full before it is built. | 1.x |
125:| CONN-1 | Bonjour discovery and direct connection on the local network, including Personal Hotspot. | L |
126:| CONN-2 | Manual address (IP or hostname plus port) for networks that block discovery and for Tailscale. Unknown keys are refused there exactly as on Bonjour. | L |
127:| CONN-3 | Reconnect within 2 s without a tap after the cases in section 4. | L |
128:| CONN-4 | Heartbeat every 100 ms carrying the phone's full held-input state. Ferry Host releases everything a session holds 1 s after the last heartbeat, re-presses keys still held when a stalled link recovers, and releases at once when the app leaves the foreground. | L |
129:| CONN-5 | One phone in control at a time. A second paired phone asks to take over; the Mac shows the handoff in the pill. Each session releases only its own held input. | L |
130:| CONN-6 | Link quality from measured round trip and loss, shown as the shape of the connection dot (solid, ring, rust diamond) with a word next to it when not good. Diagnostics shows the numbers. | L |
131:| CONN-7 | **Locked Mac.** When the screen locks, Ferry Host releases input, closes the video and bulk channels, invalidates their tokens, and keeps the control session in a Locked state that allows only what the phone is granted among: media, volume, display off, sleep. The phone shows "Mac is locked". On unlock, Ferry Host closes that session and the phone reconnects with a fresh handshake (within 2 s). Logging out or switching user closes every session; each Mac user runs their own Ferry Host. | L |
132:| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
133:| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
134:| CONN-10 | **Phone-side permissions.** Ferry declares its Bonjour service, Local Network and camera reasons. When Local Network is off it says so and offers Add by address; when the camera is off, Scan says how to turn it on. | L |
135:| CONN-11 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
136:| CONN-12 | USB cable transport. | Later (experiment) |
152:| PAD-11 | The bottom screen edge defers system gestures, and three-finger iOS editing gestures are disabled on the pad, so iOS never steals a swipe. | L |
158:| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it typed and sends only the difference, so an autocorrection becomes backspaces plus the corrected word. Text still being composed (marked text, dictation still revising) is sent only once committed. **Typing epochs** keep corrections from deleting anything else: an epoch ends on a Mac focus or selection change (where Accessibility reports it), any pointer action, navigation key, Tab or Return from the phone, any local input on the Mac, an app switch, a reconnect, and closing the keyboard. A correction may delete back only through text Ferry typed in the current epoch; in fields that do not report their selection, at most through the current word. When an edit would cross the epoch start, Ferry sends the new text without deleting. | L |
159:| KEY-2 | **Insertion paths.** Text is NFC-normalised and sent one grapheme cluster at a time, each cluster through one path only. (1) *Key codes:* when the Mac's current input source can produce the cluster with one key plus at most Shift and Option and no dead key, Ferry Host sends that key with exactly those modifiers and no others. The map is built from the input source's key layout and rebuilt when the input source changes. (2) *Unicode event* for everything else (Arabic, emoji, accented text that needs dead keys). (3) *Paste* for apps that ignore Unicode events, turned on per app: Ferry Host saves every pasteboard item, writes the text, sends ⌘V, waits a per-app handoff delay (300 ms default), and restores the saved items only if the pasteboard change count shows nobody else wrote to it meanwhile. Per-app order defaults to 1 then 2; the app matrix in section 13 records what each tested app needs. Sticky modifiers on the key row never apply to typed text. | L |
160:| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
161:| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
162:| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
163:| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
164:| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
165:| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
166:| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |
209:| SYS-1 | Lock the Mac. Success is reported only once the session reads as locked. | L |
210:| SYS-2 | Turn the display off. Sleep the Mac (power management call, then CONN-8). | L |
211:| SYS-3 | Restart and shut down, each confirmed on the phone; open documents may still stop it on the Mac, and the phone says so. | L |
212:| SYS-4 | Keep the Mac awake while a switch is on (power assertion, released when the session ends). | L |
213:| SYS-5 | Battery level and charging state for laptops. | L |
214:| SYS-6 | Light and dark appearance switch. | 1.x |
215:| SYS-7 | Screenshot of the Mac sent to the phone. | 1.x |
228:| CLIP-1 | Paste to Mac: the phone's clipboard (text, link, image) through the system paste button, so iOS never shows a paste prompt. | L |
249:| LAY-11 | Keys map by physical position, so a layout works under any Mac input source; tested with US, Arabic and French AZERTY sources active. | All keyboard layouts (2.3) | L |
269:| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
280:| HOST-2 | First run walks through Accessibility (checked two ways: posting events and reading other apps), Screen Recording, and Automation for System Events, Music and Spotify, each with its live state. Local Network has no status call, so Ferry Host reports what it observes: advertising works, or advertising was refused (Bonjour registration needs Local Network access on macOS 15 and later, while accepting connections does not, so a manual address still works). Revoked permissions are noticed and shown. | L |
286:| HOST-8 | Sends the front app's identity to the phone when it changes (for LAY-18 and KEY-4). | L |
287:| HOST-9 | Hardened runtime with the Apple Events entitlement, outside the App Sandbox (the sandbox forbids controlling other apps). Installed in /Applications so the login item and permission grants stay attached to one copy. Signed with the same Apple Development identity on every build, so macOS keeps its grants across rebuilds. | L |
303:5. Keyboard: key row pages and shortcut strip over the iOS keyboard, with "Typing into Notes · new note".
340:- **iOS's own glass** shows on the system keyboard and sheets; Ferry's own bars and panels use Loom's glass.
368:- **Pairing** uses the same handshake with the Mac key from the QR code. The token is compared in constant time and consumed on first use; the Mac still requires Allow and the phone's encrypted confirmation (PAIR-3).
372:- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs, including the commands allowed while locked.
399:- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
406:| macOS permissions | Ferry Host can do nothing until Accessibility and Screen Recording are granted | First run with live checks; same signing identity on every build so grants survive. Hatim grants them once. |
407:| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |
410:| Now Playing on recent macOS | The system Now Playing interface is closed to third-party apps | Media keys everywhere; Music and Spotify details through their scripting. |
415:## 12. Milestones
417:Every milestone ends with a run on the real apps, the iPhone included from M1, my review and a Codex review of the code.
423:| S | **Spikes first, on the real devices**, each a throwaway that answers one question: (a) ScreenCaptureKit to VideoToolbox to the phone's decoder, latency measured, with the capture region changed live as zoom follows the pointer; (b) lock by shortcut, Space switching by shortcut, brightness keys on the built-in display, display off, system sleep; (c) an Action button intent from a locked iPhone; (d) Accessibility focus in Chrome, VS Code and Slack; (e) a Mac provisioning profile for Ferry Host from the personal team | Each question answered yes or no with evidence in `docs/spikes/`; the PRD updated where an answer is no |
424:| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (vectors and the CryptoKit detail tests), schema, framing, in-memory transport, fault injector; tokens and fonts in both apps; `make build test` | All three build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors, fuzzing and seeded fault runs |
427:| M3a | Media, apps, system (MED, APP, SYS L rows) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
428:| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes, an intent run from the locked phone |
438:- **Real apps, real devices.** End-to-end runs use the built Ferry Host and the built iOS app, in the simulator and on the iPhone from M1.
442:- **App matrix** for typing and Follow focus: TextEdit, Notes, Safari (address bar and a web form), Chrome, Terminal, Xcode, VS Code or Slack, Spotlight, Finder rename, a password field. Recorded: insertion path needed, Follow focus hit, false opens. A field is identified by app process, Accessibility element and role; closing the keyboard suppresses that field until focus leaves it.
443:- **Follow focus gate.** Automatic stays the default only if, across the matrix, it opens for at least 9 of 10 deliberate focus changes into text fields, and in a 30-minute session of normal use in each editor (Xcode, VS Code or Slack, Terminal) it opens unasked at most once. Otherwise the default becomes Ask.
448:- **How Ferry Host is launched for tests.** Programs started from Terminal inherit its privacy grants and are exempt from Local Network checks, so unit-style runs may launch the binary from the shell, but every milestone's exit run launches Ferry Host as an app from /Applications. Testing a refused Local Network grant needs a second user account on macOS 26.5; until then the refused state is tested on the phone only.
465:- Plain TLS-PSK lacked forward secrecy and is a legacy corner of Network.framework (fresh, Codex). Now Noise IK with long-term keys per device.
467:- No Mac-side approval, no per-phone permissions, sessions survived lock, destructive commands could replay, concurrent phones undefined (Codex). PAIR-3, PAIR-6, CONN-5, CONN-7, CONN-9.
468:- Keychain lifecycle undefined (Codex). PAIR-4.
473:- Relative mode overclaimed for games; key repeat and click counts missing (fresh, Codex). PAD-9 scoped, KEY-7, PAD-2.
478:- Volume and brightness are not universal; sleep via `pmset` weaker than the power call; Shortcuts CLI needs timeouts and identifiers (fresh, Codex). Probing, honest disabled states, MED-2, MED-3, SYS-2, SC-1.
490:- Deployment matrix too wide to test (fresh, Codex). Targets iOS 18 and macOS 15, tested on 26.5 only, stated plainly.
493:- *Codex: use mutual TLS 1.3 with certificates instead of a custom handshake.* Generating and importing self-signed identities on iOS without third-party code is heavy and easy to get wrong. Noise IK is a published, widely deployed protocol (WireGuard and WhatsApp use the Noise framework) built from three CryptoKit primitives, and its correctness can be checked against published test vectors. The risk is our own implementation; the vectors, fuzzing and code review address it.
499:- *Fresh reviewer: default Follow focus to Ask.* The automatic keyboard is the feature iKontroller's users asked for. The rules in KEY-4 (focus changes only, debounce, never reopen for the same field, per-app off) handle editors that keep a field focused. If the matrix shows a high false-open rate, the default changes (gate in section 13).
506:- Autocorrect backspaces could delete unrelated text after the Mac's caret moved (Codex, blocker). Typing epochs in KEY-1, typing safety cases in section 13.
510:- Lock policy and permissions disagreed; Media had no permission; Power was one switch; no defaults (Codex). Permissions split and defaulted in PAIR-6, enforced in the locked state, fresh handshake after unlock.
511:- Key code mapping underdefined (Codex). KEY-2 now defines the map, one path per grapheme cluster, modifier isolation, rebuild on input source change.
513:- The XPC split appeared in the log but not in the release milestone (Codex). Added as a release gate with an independent crypto review.
514:- Six-digit code pairing underspecified (Codex). PAIR-9 now names the commitment, transcript code, two-sided confirmation and abort.
518:- Keychain classes and intent sessions undefined (fresh 2). After-first-unlock on iOS, data-protection keychain on macOS if the personal team can provision it, a defined intent session in INT-1.
522:- Local Network rules on macOS 15 and later; tests run from Terminal skip them (fresh 2, from Apple's TN3179). HOST-2, CONN-10, and exit runs launch Ferry Host as an app.
523:- First-week gaps: the Mac idling to sleep mid-film, the free build expiring silently, the host's install location, the owner's name on public Wi-Fi (fresh 2). INT-5, INT-4, HOST-9, PAIR-1.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba docs/design/screens.src.html | sed -n '600,625p;800,850p' && nl -ba docs/PRD.md | sed -n '105,170p;260,295p;342,378p;415,450p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   600	            <div class="mode"><svg class="ic"><use href="#i-pad"/></svg>Pad</div>
   601	            <div class="mode"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
   602	            <div class="mode on"><svg class="ic"><use href="#i-media"/></svg>Media</div>
   603	            <div class="mode"><svg class="ic"><use href="#i-apps"/></svg>Apps</div>
   604	            <div class="mode"><svg class="ic"><use href="#i-layout"/></svg>Layouts</div>
   605	            <div class="mode key"><svg class="ic"><use href="#i-key"/></svg>Keys</div>
   606	          </div>
   607	          <i class="homebar"></i>
   608	        </div></div>
   609	        <figcaption>The transport works in Music, Spotify and Safari, and in most other players. Volume is the real output level and moves when the Mac changes it; an output with no software volume, like most TVs, shows that instead of a dead slider. Arabic titles keep their own direction.</figcaption>
   610	      </figure>
   611	
   612	      <figure>
   613	        <div class="cap"><span class="eyebrow">09</span><b>Apps</b></div>
   614	        <div class="phone"><div class="scr">
   615	          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
   616	          <div class="band">
   617	            <div class="chip"><i class="dot"></i>Hatim's MacBook Air<svg class="ic"><use href="#i-down"/></svg></div>
   618	            <div class="grow"></div>
   619	            <div class="ibtn"><svg class="ic"><use href="#i-more"/></svg></div>
   620	          </div>
   621	          <div class="content">
   622	            <div class="title md">Apps</div>
   623	            <div class="search"><svg class="ic sm"><use href="#i-search"/></svg>Open an app</div>
   624	            <div class="eyebrow" style="margin-top:20px">Open now</div>
   625	            <div class="list" style="margin-top:8px">
   800	          <div class="modebar">
   801	            <div class="mode"><svg class="ic"><use href="#i-pad"/></svg>Pad</div>
   802	            <div class="mode"><svg class="ic"><use href="#i-screen"/></svg>Screen</div>
   803	            <div class="mode on"><svg class="ic"><use href="#i-media"/></svg>Media</div>
   804	            <div class="mode"><svg class="ic"><use href="#i-apps"/></svg>Apps</div>
   805	            <div class="mode"><svg class="ic"><use href="#i-layout"/></svg>Layouts</div>
   806	            <div class="mode key"><svg class="ic"><use href="#i-key"/></svg>Keys</div>
   807	          </div>
   808	          <i class="homebar"></i>
   809	        </div></div>
   810	        <figcaption>The only rust on any screen, and only because something failed. Controls dim until the Mac is back. It also says that nothing is left held down on the Mac.</figcaption>
   811	      </figure>
   812	
   813	      <figure>
   814	        <div class="cap"><span class="eyebrow">15</span><b style="color:var(--ink)">Mac is locked</b></div>
   815	        <div class="phone"><div class="scr">
   816	          <div class="status"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs"><use href="#i-wifi"/></svg><i class="bat"></i></span></div>
   817	          <div class="band">
   818	            <div class="chip"><i class="dot idle"></i>Hatim's MacBook Air<span class="sub">Locked</span></div>
   819	            <div class="grow"></div>
   820	          </div>
   821	          <div class="content">
   822	            <svg class="ic" style="width:34px;height:34px;color:var(--paper)"><use href="#i-lock"/></svg>
   823	            <div class="title" style="margin-top:14px">Mac is locked</div>
   824	            <p class="para" style="opacity:.85">Music, volume and sleep still work from here. Unlock it at the Mac to do the rest.</p>
   825	            <div class="transport" style="margin-top:26px">
   826	              <div class="b"><svg class="ic"><use href="#i-prev"/></svg></div>
   827	              <div class="b main"><svg class="ic"><use href="#i-pause"/></svg></div>
   828	              <div class="b"><svg class="ic"><use href="#i-next"/></svg></div>
   829	            </div>
   830	            <div class="sect">
   831	              <div class="eyebrow">Volume</div>
   832	              <div class="vol"><svg class="ic sm" style="color:var(--paper)"><use href="#i-vol"/></svg><div class="slider"><b style="width:45%"></b><i style="left:45%"></i></div><span class="n">45</span></div>
   833	            </div>
   834	            <div class="tiles" style="grid-template-columns:1fr 1fr;margin-top:18px">
   835	              <div class="tile" style="background:var(--ink);border-color:var(--line);color:var(--paper)"><svg class="ic"><use href="#i-dim"/></svg>Screen off</div>
   836	              <div class="tile" style="background:var(--ink);border-color:var(--line);color:var(--paper)"><svg class="ic"><use href="#i-moon"/></svg>Sleep</div>
   837	            </div>
   838	          </div>
   839	          <i class="homebar"></i>
   840	        </div></div>
   841	        <figcaption>When the Mac locks, the pointer, screen and files stop at once. Only what this phone is allowed while locked stays: media, volume, screen off, sleep.</figcaption>
   842	      </figure>
   843	    </div>
   844	  </section>
   845	
   846	  <!-- MAC -->
   847	  <section class="group">
   848	    <header><h2>On the Mac</h2><p>Ferry Host lives in the menu bar. The Mac always shows when a phone is in control.</p></header>
   849	    <div class="row" style="gap:40px">
   850	      <figure>
   105	Tiers: **L** is Launch, built in this build and blocks Ferry's first version. **1.x** follows Launch. **Later** is planned beyond that.
   106	
   107	### 6.1 Pairing, trust and permissions
   108	
   109	| ID | Requirement | Tier |
   110	|---|---|---|
   111	| PAIR-1 | Ferry Host advertises itself by Bonjour under a neutral name (`Ferry` plus a short random ID) and lists nothing about paired phones, so a public Wi-Fi does not learn the owner's name from Ferry. A paired phone shows the Mac's real name, learned at pairing; an unpaired phone shows "A Mac with Ferry". | L |
   112	| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
   113	| PAIR-3 | The phone scans the QR, completes the handshake and sends its first encrypted message; only then does the Mac show the Allow sheet. Both screens show the same **6-digit match code** derived from the handshake hash, so the owner can see that the phone in hand is the one asking (someone who photographed the QR would show a different code). The Allow sheet names the phone, shows the code and the permission switches (PAIR-6), and says plainly that Input lets a phone do anything a person at the keyboard can. Nothing is trusted until the owner clicks Allow. A used token presented again cancels any pending Allow and warns on both screens. The pairing window is excluded from screen capture and screen sharing. | L |
   114	| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced: on iOS readable after first unlock (so Siri and the Action button work while the phone is locked); on macOS in the data-protection keychain if the personal team can provision Ferry Host with an application identifier (checked in M0), otherwise in the login keychain restricted to Ferry Host. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
   115	| PAIR-5 | Forgetting a phone deletes its key on the Mac. Blocking keeps its key on a block list so that key is refused at once. (A reset phone has a new key, so blocking cannot follow it; it can still only pair through a new QR at the Mac.) | L |
   116	| PAIR-6 | Per-phone permissions, set on the Allow sheet and changed any time in Settings, each revocable on its own. **On by default:** Input (pointer and keyboard), Media (transport, volume, output, brightness), Apps (switch, launch, hide, quit), Lock and display off, Sleep and keep awake. **Off by default:** Screen, Clipboard, Files, Shortcuts, Restart and shut down. The Allow sheet shows every switch, so the owner turns on what that phone needs in the same step. A phone with Input off works as a media remote only. Revoking a permission stops anything using it within 1 s. | L |
   117	| PAIR-7 | Connection history on the Mac: phone, start, end, permissions used. Kept for 30 days. | L |
   118	| PAIR-8 | A phone can be paired with several Macs and switch between them. | L |
   119	| PAIR-9 | Pairing by comparing a six-digit code shown on both screens, for when the camera cannot be used: an ephemeral key exchange in which the phone commits to its key before seeing the Mac's, a code derived from the whole transcript, the user confirming the match on both devices, and an abort on mismatch. Specified in full before it is built. | 1.x |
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
   131	| CONN-7 | **Locked Mac.** When the screen locks, Ferry Host releases input, closes the video and bulk channels, invalidates their tokens, and keeps the control session in a Locked state that allows only what the phone is granted among: media, volume, display off, sleep. The phone shows "Mac is locked". On unlock, Ferry Host closes that session and the phone reconnects with a fresh handshake (within 2 s). Logging out or switching user closes every session; each Mac user runs their own Ferry Host. | L |
   132	| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
   133	| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
   134	| CONN-10 | **Phone-side permissions.** Ferry declares its Bonjour service, Local Network and camera reasons. When Local Network is off it says so and offers Add by address; when the camera is off, Scan says how to turn it on. | L |
   135	| CONN-11 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
   136	| CONN-12 | USB cable transport. | Later (experiment) |
   137	
   138	### 6.3 Trackpad
   139	
   140	| ID | Requirement | Tier |
   141	|---|---|---|
   142	| PAD-1 | One finger moves the pointer with an acceleration curve; speed adjustable. | L |
   143	| PAD-2 | Tap to click; two-finger tap to right click; tap then hold and move to drag; drag lock option. Ferry Host sets click counts itself so double and triple clicks select words and lines. | L |
   144	| PAD-3 | Two-finger scroll in pixels with scroll phases and momentum after release, following the Mac's natural scrolling setting. Horizontal scroll must not trigger Safari's back swipe by accident (tested). | L |
   145	| PAD-4 | **Gesture shortcuts**: three-finger swipe up opens Mission Control, down App Exposé, left and right change Space. They are sent as the matching shortcuts or by opening Mission Control directly, can be turned off, and have buttons as a fallback. | L |
   146	| PAD-5 | Pinch sends ⌘+ and ⌘− (app zoom). | 1.x |
   147	| PAD-6 | Click and right-click buttons along the bottom of the pad (setting). | L |
   148	| PAD-7 | Modifier keys (⌘ ⌥ ⌃ ⇧) at the top of the pad for ⌘-click and ⇧-click. | L |
   149	| PAD-8 | Haptic tick on click and on drag start. | L |
   150	| PAD-9 | **Relative pointer mode** for games and 3D apps that read normal mouse events: motion deltas without a cursor limit, with optional cursor recentring. Games that read raw hardware input are out of reach and listed as such. | L |
   151	| PAD-10 | Landscape: the pad fills the screen and the mode bar becomes a rail on the trailing edge. | L |
   152	| PAD-11 | The bottom screen edge defers system gestures, and three-finger iOS editing gestures are disabled on the pad, so iOS never steals a swipe. | L |
   153	
   154	### 6.4 Keyboard
   155	
   156	| ID | Requirement | Tier |
   157	|---|---|---|
   158	| KEY-1 | The iOS keyboard types into the Mac. Ferry keeps a shadow of what it typed and sends only the difference, so an autocorrection becomes backspaces plus the corrected word. Text still being composed (marked text, dictation still revising) is sent only once committed. **Typing epochs** keep corrections from deleting anything else: an epoch ends on a Mac focus or selection change (where Accessibility reports it), any pointer action, navigation key, Tab or Return from the phone, any local input on the Mac, an app switch, a reconnect, and closing the keyboard. A correction may delete back only through text Ferry typed in the current epoch; in fields that do not report their selection, at most through the current word. When an edit would cross the epoch start, Ferry sends the new text without deleting. | L |
   159	| KEY-2 | **Insertion paths.** Text is NFC-normalised and sent one grapheme cluster at a time, each cluster through one path only. (1) *Key codes:* when the Mac's current input source can produce the cluster with one key plus at most Shift and Option and no dead key, Ferry Host sends that key with exactly those modifiers and no others. The map is built from the input source's key layout and rebuilt when the input source changes. (2) *Unicode event* for everything else (Arabic, emoji, accented text that needs dead keys). (3) *Paste* for apps that ignore Unicode events, turned on per app: Ferry Host saves every pasteboard item, writes the text, sends ⌘V, waits a per-app handoff delay (300 ms default), and restores the saved items only if the pasteboard change count shows nobody else wrote to it meanwhile. Per-app order defaults to 1 then 2; the app matrix in section 13 records what each tested app needs. Sticky modifiers on the key row never apply to typed text. | L |
   160	| KEY-3 | Mac key row above the keyboard, in pages: **Keys** (Esc, Tab, ⌘ ⌥ ⌃ ⇧, arrows, forward delete) and **Function** (F1 to F12, Home, End, Page Up, Page Down). Modifiers: tap for one press, double tap to lock. | L |
   161	| KEY-4 | **Follow focus.** When focus moves into a text field on the Mac, the phone opens the keyboard and names the app and field. Rules: only on a focus change, after 250 ms of stable focus, only while the phone shows Pad or Screen, never again for the same field after the user closes it, never for secure fields, and off per app on request. Setting: Automatic (default), Ask (a small Keyboard chip), Off. | L |
   162	| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | L |
   163	| KEY-6 | Autocorrect and auto-capitalisation switch off for code or passwords. | L |
   164	| KEY-7 | Host-generated key repeat for held keys (games, arrows), at the Mac's repeat rate. | L |
   165	| KEY-8 | **Edit on phone**: pull a plain text field's value into a phone editor and send it back, only for plain text fields and approved text areas, with a revision check so a field that changed meanwhile is not overwritten. | 1.x |
   166	| KEY-9 | A full Mac-layout keyboard drawn by Ferry. | 1.x |
   167	
   168	### 6.5 Screen
   169	
   170	| ID | Requirement | Tier |
   260	| LAY-17 | Slider control bound to volume, brightness or scroll. | L |
   261	| LAY-18 | Link a layout to Mac apps; it opens by itself when that app comes to the front. | L |
   262	| LAY-19 | Starter layouts: Presentation (Keynote, PowerPoint, Google Slides: next, back, black screen, start from here, a timer), Video (MED-6), Game (WASD). | L |
   263	| LAY-20 | Physical game controller on the phone mapped to keys. | 1.x |
   264	
   265	### 6.12 Siri and the system
   266	
   267	| ID | Requirement | Tier |
   268	|---|---|---|
   269	| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Running a Mac Shortcut requires the phone to be unlocked; media and lock do not. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
   270	| INT-2 | The phone stays awake in Screen and Layouts, and in Media while something plays. | L |
   271	| INT-4 | **Build expiry.** Ferry reads its own provisioning expiry, shows the days left in Settings, and warns 48 hours ahead, so a free-account build never fails silently on day 7. | L |
   272	| INT-5 | **Mac stays reachable.** Optional Ferry Host setting: keep the Mac awake while a phone is connected and the Mac is on power. When the Mac is asleep or locked anyway, the phone says to wake it at the Mac. | L |
   273	| INT-3 | Control Center controls and a Live Activity with media controls. | 1.x (needs an extension; checked against the free account's limits first) |
   274	
   275	### 6.13 Ferry Host (Mac)
   276	
   277	| ID | Requirement | Tier |
   278	|---|---|---|
   279	| HOST-1 | Menu bar app with no Dock icon: status, Pair a phone, Pause control, phones, permissions, Settings, Quit. | L |
   280	| HOST-2 | First run walks through Accessibility (checked two ways: posting events and reading other apps), Screen Recording, and Automation for System Events, Music and Spotify, each with its live state. Local Network has no status call, so Ferry Host reports what it observes: advertising works, or advertising was refused (Bonjour registration needs Local Network access on macOS 15 and later, while accepting connections does not, so a manual address still works). Revoked permissions are noticed and shown. | L |
   281	| HOST-3 | **Control pill**, shown for as long as a phone is connected, over every Space and full-screen app at the top centre. Full size (phone name, what it is using, Stop) while input arrives and for 3 s after, and the whole time Screen is streaming; between inputs it shrinks to the Ferry mark at half opacity, so a movie on the couch is not covered. It never disappears while a session is open. | L |
   282	| HOST-4 | **Pause hotkey** ⌃⌥⌘P pauses and resumes control from the Mac keyboard. | L |
   283	| HOST-5 | **Local input wins.** When the Mac's own keyboard, mouse or trackpad is used, phone input pauses for 2 s. | L |
   284	| HOST-6 | Start at login. | L |
   285	| HOST-7 | Settings: phones (permissions, forget, block), history, start at login, pointer speed. | L |
   286	| HOST-8 | Sends the front app's identity to the phone when it changes (for LAY-18 and KEY-4). | L |
   287	| HOST-9 | Hardened runtime with the Apple Events entitlement, outside the App Sandbox (the sandbox forbids controlling other apps). Installed in /Applications so the login item and permission grants stay attached to one copy. Signed with the same Apple Development identity on every build, so macOS keeps its grants across rebuilds. | L |
   288	| HOST-10 | **Private interfaces** are allowed in this personal build only behind an adapter with a public fallback and an honest "not available" state, and each is listed for the release phase. Known so far: the locked-session key in the session dictionary (undocumented), and possibly DisplayServices for built-in brightness if synthetic brightness keys do nothing on Apple silicon. | L |
   289	
   290	### 6.14 Ferry on the phone: settings
   291	
   292	Pointer speed, scroll speed, tap to click, drag lock, haptics, gesture shortcuts on or off, Follow focus mode and per-app list, autocorrect, paste path per app, screen quality, appearance (Paper, Night, follow system), paired Macs (rename, forget), Diagnostics (round trip, loss, input latency, frame rate, log export), About. Tier L.
   293	
   294	## 7. Screens
   295	
   342	## 9. Architecture
   343	
   344	```
   345	iPhone / iPad                                       Mac
   346	┌───────────────────────────┐                       ┌──────────────────────────────┐
   347	│ Ferry (SwiftUI)           │  control: TCP + Noise │ Ferry Host (SwiftUI + AppKit)│
   348	│  Modes, Layouts, Intents  │ ◀───────────────────▶ │  Sessions, Pairing, Policy   │
   349	│  Input engine, text diff  │  video: TCP + Noise   │  Injector (CGEvent)          │
   350	│  Video decoder            │ ◀──────────────────── │  Focus watcher (AX)          │
   351	│                           │  bulk: TCP + Noise    │  Capture + encoder           │
   352	│ FerryKit (shared package) │ ────────────────────▶ │  Media, Apps, System,        │
   353	└───────────────────────────┘                       │  Shortcuts, Clipboard, Files │
   354	                                                    │ FerryKit (shared package)    │
   355	                                                    └──────────────────────────────┘
   356	```
   357	
   358	**FerryKit** is one local Swift package used by both apps: wire schema, framing, the Noise handshake and transport, pairing, the layout model, the text diff engine, and an in-memory transport with a fault injector for tests.
   359	
   360	**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.
   361	
   362	**Security.**
   363	- Each device has a long-term Curve25519 key pair (CryptoKit) in the Keychain, this-device-only, non-synchronising.
   364	- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. Built from CryptoKit's X25519, ChaChaPoly and SHA-256 (Noise's HMAC-based key derivation written out directly), it must pass the published Noise test vectors before anything uses it. Vectors and fuzzing prove conformance and robust parsing; an independent review of the implementation is a release-phase gate.
   365	- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model, plus the pairing token when pairing (single-use and expired within 2 minutes, so a later theft gains nothing). Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
   366	- **CryptoKit details**, each covered by a test: the ChaChaPoly nonce is 4 zero bytes then the 64-bit counter little-endian; messages carry ciphertext plus tag (never CryptoKit's combined form, which prepends the nonce); the protocol name is exactly 32 bytes, so the initial hash is the name itself; CryptoKit's HKDF with the chaining key as salt and empty info reproduces Noise's HKDF, including the empty input of Split; a low-order public key makes CryptoKit throw, which ends the handshake (not covered by the published vectors, so tested separately); the first decryption failure closes the connection; each Noise message on TCP has a 2-byte length prefix; no rekey, since every connection starts a new handshake.
   367	- **Prologue.** Every handshake's prologue is `ferry/1` plus the channel role (pair, control, video, bulk), so a handshake for one role can never be accepted as another.
   368	- **Pairing** uses the same handshake with the Mac key from the QR code. The token is compared in constant time and consumed on first use; the Mac still requires Allow and the phone's encrypted confirmation (PAIR-3).
   369	- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key and carry the token and the control session ID in its first payload. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
   370	- **Flooding.** Unauthenticated handshakes are limited to 10 per second overall and 3 per second per source address; failed pairing tokens back off exponentially, and the backoff survives a restart of Ferry Host.
   371	- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
   372	- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs, including the commands allowed while locked.
   373	- **Request IDs** are scoped to one control session. A restart of Ferry Host ends every session, and the phone never resends a state-changing command on its own, so an old request cannot run again.
   374	
   375	**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
   376	
   377	**Input injection.** CGEvent through a private event source: pointer moves with deltas, buttons with click state, scroll in pixels with phases and momentum, keys by code with host-generated repeat, Unicode text events, media and brightness through system-defined events. Volume and output through Core Audio, after probing what the device exposes.
   378	
   415	## 12. Milestones
   416	
   417	Every milestone ends with a run on the real apps, the iPhone included from M1, my review and a Codex review of the code.
   418	
   419	**What may slip from Launch to 1.x if time runs short**, in this order: SCR-4 region zoom (fallback: zoom the full-resolution stream), SCR-5 mixed-display mapping beyond one display, LAY-12 layout files, LAY-15 editor extras, the iPad layout. Everything else holds.
   420	
   421	| # | Scope | Exit test |
   422	|---|---|---|
   423	| S | **Spikes first, on the real devices**, each a throwaway that answers one question: (a) ScreenCaptureKit to VideoToolbox to the phone's decoder, latency measured, with the capture region changed live as zoom follows the pointer; (b) lock by shortcut, Space switching by shortcut, brightness keys on the built-in display, display off, system sleep; (c) an Action button intent from a locked iPhone; (d) Accessibility focus in Chrome, VS Code and Slack; (e) a Mac provisioning profile for Ferry Host from the personal team | Each question answered yes or no with evidence in `docs/spikes/`; the PRD updated where an answer is no |
   424	| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (vectors and the CryptoKit detail tests), schema, framing, in-memory transport, fault injector; tokens and fonts in both apps; `make build test` | All three build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors, fuzzing and seeded fault runs |
   425	| M1 | Bonjour, QR pairing with match code and Allow, sessions with heartbeat and release, reconnect, policy and permissions; the Pad (PAD rows); Ferry Host menu, pill, pause hotkey, local input wins | Simulator and iPhone each pair with the real Ferry Host; swipes move the real pointer by the expected amount; clicks, double clicks and scrolls arrive at the probe; every release case and the pairing security cases in section 13 pass |
   426	| M2 | Keyboard (KEY L rows), Follow focus | Typed English, Arabic, emoji and a dictated sentence arrive intact at the probe's text view and web page; typing safety cases pass; the app matrix is filled in; the Follow focus gate is measured |
   427	| M3a | Media, apps, system (MED, APP, SYS L rows) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
   428	| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes, an intent run from the locked phone |
   429	| Daily driver | Hatim uses Ferry for a few days on the couch and at the desk | His notes become the next fixes before M4 |
   430	| M4 | Screen (SCR L rows) | The phone shows the Mac display; touches hit known targets in the probe on each display arrangement available; frame rate and pipeline latency recorded |
   431	| M5 | Layouts (LAY L rows), starter layouts, import and export | Five held controls at once arrive as five held keys in the probe; joystick diagonals, tilt, repeat and per-app switching verified |
   432	| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish, final app icons and mark | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
   433	| Release phase | Paid account, Developer ID signing and notarisation, host updates, TestFlight, persistent-capture entitlement request, pricing. Security gates: an independent review of the Noise and pairing code, and Ferry Host split into a sandboxed network process and a control process over XPC | Decided with Hatim |
   434	| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |
   435	
   436	## 13. Test plan
   437	
   438	- **Real apps, real devices.** End-to-end runs use the built Ferry Host and the built iOS app, in the simulator and on the iPhone from M1.
   439	- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
   440	- **Ferry Probe** (a Mac test app, never shipped) records what really arrives: an AppKit text view with input methods, a web page logging keydown, input and wheel events with phases, click targets with coordinates, a GameController mouse reader, and a key-hold log. It is the independent witness.
   441	- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
   442	- **App matrix** for typing and Follow focus: TextEdit, Notes, Safari (address bar and a web form), Chrome, Terminal, Xcode, VS Code or Slack, Spotlight, Finder rename, a password field. Recorded: insertion path needed, Follow focus hit, false opens. A field is identified by app process, Accessibility element and role; closing the keyboard suppresses that field until focus leaves it.
   443	- **Follow focus gate.** Automatic stays the default only if, across the matrix, it opens for at least 9 of 10 deliberate focus changes into text fields, and in a 30-minute session of normal use in each editor (Xcode, VS Code or Slack, Terminal) it opens unasked at most once. Otherwise the default becomes Ask.
   444	- **Typing safety cases.** Type, then before the next word: click elsewhere on the Mac, press an arrow on the Mac, undo on the Mac, switch apps, drop the connection. In every case an autocorrection on the phone must not delete text Ferry did not type in that epoch. Paste path: change the clipboard during the handoff delay; Ferry must not overwrite the change.
   445	- **Security cases** (automated where the in-memory transport allows, else on the real apps): wrong token, expired token, reused token, replayed first handshake message, replayed transport message, a video token used for bulk, a token presented by a different phone key, a token after its control session closed, a revoked phone mid-session (closed within 1 s), a permission revoked mid-stream (stopped within 1 s), lock then unlock, user switch, handshake flooding beyond the limits, Ferry Host restart with a command in flight (never run twice).
   446	- **Fault runs.** The in-memory transport runs 2,000 seeded sessions per test pass (seeds fixed in the repo and printed on failure) across 0.5, 2 and 5 percent loss, 50 and 200 ms jitter, 1 s and 5 s stalls and half-open links. Pass: no input held past the release target, no crash, and the session either recovers or reports lost.
   447	- **Test environment as found on 2026-10-10.** The MacBook Air runs with its lid closed on a 4K TV ("Beyond TV", 1920 × 1080 points at 2×) over HDMI, which is the couch case: screen capture must scale a 3840 × 2160 source, brightness keys have no effect, and HDMI volume is likely absent, so MED-2 and MED-3 must show their honest states here. Multi-display mapping is tested when the built-in display is open as a second screen.
   448	- **How Ferry Host is launched for tests.** Programs started from Terminal inherit its privacy grants and are exempt from Local Network checks, so unit-style runs may launch the binary from the shell, but every milestone's exit run launches Ferry Host as an app from /Applications. Testing a refused Local Network grant needs a second user account on macOS 26.5; until then the refused state is tested on the phone only.
   449	- **Simulator** driven with idb (`describe-all`, `tap`, `swipe`, `text`). It cannot do multi-touch, gyroscope, dictation, haptics or real Wi-Fi, so those run on the iPhone.
   450	

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'git status --short && git log --oneline --decorate -8 -- docs/PRD.md docs/design/screens.src.html docs/reviews/round2-codex-final.md docs/reviews/round2-fresh.md' in /Users/hatim/Desktop/ferry
 exited 128 in 1257ms:
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-KZwew3Md' (errno=Operation not permitted)
2026-10-10 21:54:23.724 xcodebuild[78104:377951]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:54:23.858 xcodebuild[78104:377950] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-WoXteshF' (errno=Operation not permitted)
2026-10-10 21:54:24.210 xcodebuild[78107:377969]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:54:24.318 xcodebuild[78107:377968] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
fatal: not a git repository (or any of the parent directories): .git

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg --files docs | sort | sed -n '1,200p' && rg -n 'v0\\.3|v0\\.4' docs" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
docs/BUILD.md
docs/PRD.md
docs/design/build_mock.py
docs/design/ferry-screens.html
docs/design/screens.src.html
docs/research/id629019487.html
docs/research/id6740011610.html
docs/research/id6790185433.html
docs/research/ik_ios.html
docs/research/noise/cacophony.json
docs/reviews/round1-codex.md
docs/reviews/round1-fresh.md
docs/reviews/round2-codex-final.md
docs/reviews/round2-codex.md
docs/reviews/round2-fresh.md
docs/reviews/round3-codex.md
docs/PRD.md:7:| Status | v0.4, 2026-10-10. Revised after review rounds 1 and 2 (Claude, two fresh-eyes reviewers, Codex). |
docs/PRD.md:524:- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
docs/design/ferry-screens.html:367:      <div class="eyebrow">Screen sketch · v0.4 · 10 Oct 2026</div>
docs/design/screens.src.html:365:      <div class="eyebrow">Screen sketch · v0.4 · 10 Oct 2026</div>
docs/reviews/round3-codex.md:14:Round 3 sign-off review. docs/PRD.md is now v0.4. Your round-2 review is docs/reviews/round2-codex-final.md and a second reviewer's round-2 review is docs/reviews/round2-fresh.md. Appendix A of the PRD records how every round-2 finding was handled. Check, briefly: (1) each of your round-2 findings 1-7 and the second reviewer's findings 1-12: addressed, partly, or not, one line each; (2) any contradiction inside the PRD introduced by the v0.3/v0.4 edits (e.g. between PAIR-1 neutral Bonjour names and other sections, CONN numbering references, milestone S/M3a/M3b and the test plan, PAIR-6 defaults vs the lock policy CONN-7, KEY-1 epochs vs KEY-2 paths); (3) whether docs/design/screens.src.html (the sketch source) now matches the PRD for pairing (Scan, Check the code, Pair a phone, Allow), keyboard, media, menu, pill, first run and the locked state. Only report problems that would cause wrong behaviour or a build-blocking ambiguity; skip style. Under 600 words. End with exactly one of: APPROVE, or APPROVE AFTER: <list>, or REJECT: <reasons>.
docs/reviews/round3-codex.md:118:| Status | v0.4, 2026-10-10. Revised after review rounds 1 and 2 (Claude, two fresh-eyes reviewers, Codex). |
docs/reviews/round3-codex.md:635:- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
docs/reviews/round3-codex.md:796:524:- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
docs/reviews/round3-codex.md:1201:365:      <div class="eyebrow">Screen sketch · v0.4 · 10 Oct 2026</div>

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '1,80p' docs/reviews/round3-codex.md && tail -80 docs/reviews/round3-codex.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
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
session id: 01a12728-37ce-73c2-bf85-1c4291f56426
--------
user
Round 3 sign-off review. docs/PRD.md is now v0.4. Your round-2 review is docs/reviews/round2-codex-final.md and a second reviewer's round-2 review is docs/reviews/round2-fresh.md. Appendix A of the PRD records how every round-2 finding was handled. Check, briefly: (1) each of your round-2 findings 1-7 and the second reviewer's findings 1-12: addressed, partly, or not, one line each; (2) any contradiction inside the PRD introduced by the v0.3/v0.4 edits (e.g. between PAIR-1 neutral Bonjour names and other sections, CONN numbering references, milestone S/M3a/M3b and the test plan, PAIR-6 defaults vs the lock policy CONN-7, KEY-1 epochs vs KEY-2 paths); (3) whether docs/design/screens.src.html (the sketch source) now matches the PRD for pairing (Scan, Check the code, Pair a phone, Allow), keyboard, media, menu, pill, first run and the locked state. Only report problems that would cause wrong behaviour or a build-blocking ambiguity; skip style. Under 600 words. End with exactly one of: APPROVE, or APPROVE AFTER: <list>, or REJECT: <reasons>.
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
hook: SessionStart
hook: SessionStart Completed
hook: UserPromptSubmit
hook: UserPromptSubmit Completed
codex
I’ll trace every round-2 item through Appendix A and the normative PRD text, then cross-check the sketch’s visible states and interaction wording. I’ll keep the sign-off limited to behavior or implementation blockers.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "wc -l docs/PRD.md docs/reviews/round2-codex-final.md docs/reviews/round2-fresh.md docs/design/screens.src.html && sed -n '1,240p' docs/reviews/round2-codex-final.md && sed -n '1,300p' docs/reviews/round2-fresh.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     526 docs/PRD.md
      54 docs/reviews/round2-codex-final.md
      18 docs/reviews/round2-fresh.md
     965 docs/design/screens.src.html
    1563 total
# Round 2, Codex, on PRD v0.2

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
   420	
   421	| # | Scope | Exit test |
   422	|---|---|---|
   423	| S | **Spikes first, on the real devices**, each a throwaway that answers one question: (a) ScreenCaptureKit to VideoToolbox to the phone's decoder, latency measured, with the capture region changed live as zoom follows the pointer; (b) lock by shortcut, Space switching by shortcut, brightness keys on the built-in display, display off, system sleep; (c) an Action button intent from a locked iPhone; (d) Accessibility focus in Chrome, VS Code and Slack; (e) a Mac provisioning profile for Ferry Host from the personal team | Each question answered yes or no with evidence in `docs/spikes/`; the PRD updated where an answer is no |
   424	| M0 | Repo, XcodeGen project (Ferry, Ferry Host, Ferry Probe), FerryKit with Noise (vectors and the CryptoKit detail tests), schema, framing, in-memory transport, fault injector; tokens and fonts in both apps; `make build test` | All three build for simulator, device and Mac; FerryKit tests pass, including the Noise vectors, fuzzing and seeded fault runs |
   425	| M1 | Bonjour, QR pairing with match code and Allow, sessions with heartbeat and release, reconnect, policy and permissions; the Pad (PAD rows); Ferry Host menu, pill, pause hotkey, local input wins | Simulator and iPhone each pair with the real Ferry Host; swipes move the real pointer by the expected amount; clicks, double clicks and scrolls arrive at the probe; every release case and the pairing security cases in section 13 pass |
   426	| M2 | Keyboard (KEY L rows), Follow focus | Typed English, Arabic, emoji and a dictated sentence arrive intact at the probe's text view and web page; typing safety cases pass; the app matrix is filled in; the Follow focus gate is measured |
   427	| M3a | Media, apps, system (MED, APP, SYS L rows) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
   428	| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes, an intent run from the locked phone |
   429	| Daily driver | Hatim uses Ferry for a few days on the couch and at the desk | His notes become the next fixes before M4 |
   430	| M4 | Screen (SCR L rows) | The phone shows the Mac display; touches hit known targets in the probe on each display arrangement available; frame rate and pipeline latency recorded |
   431	| M5 | Layouts (LAY L rows), starter layouts, import and export | Five held controls at once arrive as five held keys in the probe; joystick diagonals, tilt, repeat and per-app switching verified |
   432	| M6 | Night, Arabic, iPad layout, settings, Diagnostics, first run polish, final app icons and mark | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |
   433	| Release phase | Paid account, Developer ID signing and notarisation, host updates, TestFlight, persistent-capture entitlement request, pricing. Security gates: an independent review of the Noise and pairing code, and Ferry Host split into a sandboxed network process and a control process over XPC | Decided with Hatim |
   434	| Experiment | USB transport through the system's device multiplexer | Pass only if it survives lock, reconnect and a phone without Xcode attached |
   435	
   436	## 13. Test plan
   437	
   438	- **Real apps, real devices.** End-to-end runs use the built Ferry Host and the built iOS app, in the simulator and on the iPhone from M1.
   439	- **FerryKit unit tests**: framing, every message round trip, Noise against the published vectors, pairing token rules, policy decisions, the text diff engine (autocorrect, marked text, emoji clusters, Arabic), layout encoding; decoder fuzzing; the in-memory transport with the fault injector for loss, reordering, stalls and half-open links.
   440	- **Ferry Probe** (a Mac test app, never shipped) records what really arrives: an AppKit text view with input methods, a web page logging keydown, input and wheel events with phases, click targets with coordinates, a GameController mouse reader, and a key-hold log. It is the independent witness.
   441	- **Release cases** for held input: app killed, phone locked, Wi-Fi off, router unplugged (half-open link), app sent to the background, Mac locked. The probe must see key-up and button-up within the section 4 targets.
   442	- **App matrix** for typing and Follow focus: TextEdit, Notes, Safari (address bar and a web form), Chrome, Terminal, Xcode, VS Code or Slack, Spotlight, Finder rename, a password field. Recorded: insertion path needed, Follow focus hit, false opens. A field is identified by app process, Accessibility element and role; closing the keyboard suppresses that field until focus leaves it.
   443	- **Follow focus gate.** Automatic stays the default only if, across the matrix, it opens for at least 9 of 10 deliberate focus changes into text fields, and in a 30-minute session of normal use in each editor (Xcode, VS Code or Slack, Terminal) it opens unasked at most once. Otherwise the default becomes Ask.
   444	- **Typing safety cases.** Type, then before the next word: click elsewhere on the Mac, press an arrow on the Mac, undo on the Mac, switch apps, drop the connection. In every case an autocorrection on the phone must not delete text Ferry did not type in that epoch. Paste path: change the clipboard during the handoff delay; Ferry must not overwrite the change.
   445	- **Security cases** (automated where the in-memory transport allows, else on the real apps): wrong token, expired token, reused token, replayed first handshake message, replayed transport message, a video token used for bulk, a token presented by a different phone key, a token after its control session closed, a revoked phone mid-session (closed within 1 s), a permission revoked mid-stream (stopped within 1 s), lock then unlock, user switch, handshake flooding beyond the limits, Ferry Host restart with a command in flight (never run twice).
   446	- **Fault runs.** The in-memory transport runs 2,000 seeded sessions per test pass (seeds fixed in the repo and printed on failure) across 0.5, 2 and 5 percent loss, 50 and 200 ms jitter, 1 s and 5 s stalls and half-open links. Pass: no input held past the release target, no crash, and the session either recovers or reports lost.
   447	- **Test environment as found on 2026-10-10.** The MacBook Air runs with its lid closed on a 4K TV ("Beyond TV", 1920 × 1080 points at 2×) over HDMI, which is the couch case: screen capture must scale a 3840 × 2160 source, brightness keys have no effect, and HDMI volume is likely absent, so MED-2 and MED-3 must show their honest states here. Multi-display mapping is tested when the built-in display is open as a second screen.
   448	- **How Ferry Host is launched for tests.** Programs started from Terminal inherit its privacy grants and are exempt from Local Network checks, so unit-style runs may launch the binary from the shell, but every milestone's exit run launches Ferry Host as an app from /Applications. Testing a refused Local Network grant needs a second user account on macOS 26.5; until then the refused state is tested on the phone only.
   449	- **Simulator** driven with idb (`describe-all`, `tap`, `swipe`, `text`). It cannot do multi-touch, gyroscope, dictation, haptics or real Wi-Fi, so those run on the iPhone.
   450	

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'git status --short && git log --oneline --decorate -8 -- docs/PRD.md docs/design/screens.src.html docs/reviews/round2-codex-final.md docs/reviews/round2-fresh.md' in /Users/hatim/Desktop/ferry
 exited 128 in 1257ms:
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-KZwew3Md' (errno=Operation not permitted)
2026-10-10 21:54:23.724 xcodebuild[78104:377951]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:54:23.858 xcodebuild[78104:377950] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-WoXteshF' (errno=Operation not permitted)
2026-10-10 21:54:24.210 xcodebuild[78107:377969]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:54:24.318 xcodebuild[78107:377968] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
fatal: not a git repository (or any of the parent directories): .git

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg --files docs | sort | sed -n '1,200p' && rg -n 'v0\\.3|v0\\.4' docs" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
docs/BUILD.md
docs/PRD.md
docs/design/build_mock.py
docs/design/ferry-screens.html
docs/design/screens.src.html
docs/research/id629019487.html
docs/research/id6740011610.html
docs/research/id6790185433.html
docs/research/ik_ios.html
docs/research/noise/cacophony.json
docs/reviews/round1-codex.md
docs/reviews/round1-fresh.md
docs/reviews/round2-codex-final.md
docs/reviews/round2-codex.md
docs/reviews/round2-fresh.md
docs/reviews/round3-codex.md
docs/PRD.md:7:| Status | v0.4, 2026-10-10. Revised after review rounds 1 and 2 (Claude, two fresh-eyes reviewers, Codex). |
docs/PRD.md:524:- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
docs/design/ferry-screens.html:367:      <div class="eyebrow">Screen sketch · v0.4 · 10 Oct 2026</div>
docs/design/screens.src.html:365:      <div class="eyebrow">Screen sketch · v0.4 · 10 Oct 2026</div>
docs/reviews/round3-codex.md:14:Round 3 sign-off review. docs/PRD.md is now v0.4. Your round-2 review is docs/reviews/round2-codex-final.md and a second reviewer's round-2 review is docs/reviews/round2-fresh.md. Appendix A of the PRD records how every round-2 finding was handled. Check, briefly: (1) each of your round-2 findings 1-7 and the second reviewer's findings 1-12: addressed, partly, or not, one line each; (2) any contradiction inside the PRD introduced by the v0.3/v0.4 edits (e.g. between PAIR-1 neutral Bonjour names and other sections, CONN numbering references, milestone S/M3a/M3b and the test plan, PAIR-6 defaults vs the lock policy CONN-7, KEY-1 epochs vs KEY-2 paths); (3) whether docs/design/screens.src.html (the sketch source) now matches the PRD for pairing (Scan, Check the code, Pair a phone, Allow), keyboard, media, menu, pill, first run and the locked state. Only report problems that would cause wrong behaviour or a build-blocking ambiguity; skip style. Under 600 words. End with exactly one of: APPROVE, or APPROVE AFTER: <list>, or REJECT: <reasons>.
docs/reviews/round3-codex.md:118:| Status | v0.4, 2026-10-10. Revised after review rounds 1 and 2 (Claude, two fresh-eyes reviewers, Codex). |
docs/reviews/round3-codex.md:635:- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
docs/reviews/round3-codex.md:796:524:- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
docs/reviews/round3-codex.md:1201:365:      <div class="eyebrow">Screen sketch · v0.4 · 10 Oct 2026</div>

hook: PreToolUse
hook: PreToolUse Completed

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '132,146p' docs/design/screens.src.html && sed -n '294,321p' docs/PRD.md && sed -n '1,220p' docs/BUILD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
.code span { height: 64px; display: grid; place-items: center; border-bottom: 1.5px solid var(--tint-3); font: 300 40px var(--serif); color: var(--ink); }
.code span.cur { border-bottom-color: var(--ink); }
.code i { align-self: center; height: 1.5px; background: var(--tint-3); }

/* keyboard */
.typing { position: absolute; left: 12px; right: 12px; top: 354px; height: 24px; white-space: nowrap; display: flex; align-items: center; gap: 8px; font-size: 12.5px; color: var(--ink-2); }
.typing b { font-weight: 500; color: var(--ink); }
.krow { position: absolute; left: 0; right: 0; top: 386px; display: flex; gap: 6px; padding: 0 12px; overflow: hidden; }
.krow span { flex: none; }
.krow span.wide { min-width: 52px; }
.srow { position: absolute; left: 0; right: 0; top: 428px; display: flex; gap: 6px; padding: 0 12px; overflow: hidden; }
.srow span { flex: none; height: 32px; padding: 0 11px; display: flex; align-items: center; gap: 6px; border: 1px solid var(--line); border-radius: 2px; font: 500 12.5px var(--sans); color: var(--ink); background: var(--glass); }
.srow span small { font-size: 11px; color: var(--sage); font-weight: 500; }
.ioskb { position: absolute; left: 0; right: 0; bottom: 0; height: 336px; background: #D1D4DB; padding: 10px 3px 0; }
.ioskb .r { display: flex; justify-content: center; gap: 6px; margin-bottom: 11px; padding: 0 3px; }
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

# Ferry: how the code is laid out and built

Read with `docs/PRD.md`. This file is the working map for the build.

## Layout

```
ferry/
  project.yml              XcodeGen spec: Ferry (iOS), FerryHost (macOS), FerryProbe (macOS)
  Makefile                 gen, build, test, host, sim, device, probe
  FerryKit/                shared Swift package (no UI)
    Sources/FerryKit/
      Noise/               CipherState, SymmetricState, HandshakeState (IK), transport
      Wire/                frame codec, message schema, hot input encoding
      Session/             channel over NWConnection, heartbeat, session states, clock sync
      Pairing/             QR payload, token rules
      Text/                shadow-buffer text diff
      Layout/              layout model and file format
      Testing/             in-memory transport, fault injector
    Tests/FerryKitTests/   unit tests, Noise vectors, fuzzing
  Ferry/                   iOS app
    App/ Design/ Connection/ Modes/{Pad,Keys,Screen,Media,Apps,Layouts,More} Intents/ Resources/
  FerryHost/               macOS host
    App/ Session/ Policy/ Input/ Focus/ Screen/ Media/ Apps/ System/ Shortcuts/ Clipboard/ Files/ UI/
  FerryProbe/              macOS test witness, never shipped
  Shared/Fonts Shared/Brand
  docs/
```

## Conventions

- Swift 6 language mode with complete concurrency checking in every target.
- Design tokens live in one file per app (`Design/Tokens.swift`), mirroring PRD section 8; no colour literals anywhere else.
- Bundle IDs: `com.hatim.ferry` (iOS), `com.hatim.ferry.host` (macOS), `com.hatim.ferry.probe`.
- Signing: Apple Development identity of team `94CUPX29LJ` for all targets, automatic provisioning for iOS. Same identity on every Mac build so permission grants survive.
- The Xcode project is generated (`make gen`) and never committed.
- No third-party dependencies.

## Commands

| Command | Does |
|---|---|
| `make gen` | Generate `Ferry.xcodeproj` from `project.yml` |
| `make test` | FerryKit unit tests (`swift test`) |
| `make build` | Build all three targets (simulator, device, macOS) |
| `make host` | Build and launch Ferry Host from the shell, logging to `build/logs/host.log` |
| `make probe` | Build and launch Ferry Probe, logging to `build/logs/probe.jsonl` |
| `make sim` | Build, install and launch Ferry on the iPhone 17 Pro simulator |
| `make device` | Build and install Ferry on the iPhone "Eight" over the cable |

## Test runs on this Mac

- Launching Ferry Host's binary directly from the shell makes macOS attribute permission checks to the terminal, which already holds Accessibility and Screen Recording. Normal use (`open`, login item) needs Ferry Host's own grants once.
- Input tests move the real pointer and keyboard. Run them only when the Mac is idle (`secondsSinceLastEventType` over 60 s) and keep them short.

codex
### Round-2 findings

**Codex**

1. Addressed — KEY-1 defines typing epochs, deletion bounds, reset events, and safety tests.
2. Addressed — KEY-2 preserves all items, delays restoration, checks ownership, and tests races.
3. Partly — lifecycle binding exists, but token placement/consumption conflicts with the no-side-effects rule.
4. Addressed — IK limitations, transport-message gating, channel binding, and replay testing are explicit.
5. Partly — grants/defaults and fresh unlock handshake exist, but CONN-7’s whitelist remains ambiguous.
6. Addressed — KEY-2 specifies mapping, normalization, modifier isolation, and per-app paths.
7. Addressed — the requested quantitative security, focus, lock, restart, and fault tests exist.

**Second reviewer**

1. Addressed — session-tap injection plus hardware-idle correlation is a validated alternative.
2. Partly — the PRD promises no message-1 side effects yet places and apparently consumes tokens there.
3. Addressed — both screens show a handshake-derived code; reuse cancels Allow; capture is excluded.
4. Addressed — Input is independently switchable and its authority is disclosed.
5. Partly — Keychain and intent sessions are defined, but authentication is unspecified for display-off/open-mode intents.
6. Addressed — all listed CryptoKit/Noise details and tests are present.
7. Addressed — spikes, split M3, daily-driver checkpoint, and slip order are present.
8. Addressed — private interfaces require adapters, fallbacks, and release review.
9. Addressed — Local Network behavior, app-launched tests, usage strings, and entitlement are covered.
10. Addressed — KEY-1 contains the requested resets and deletion cap.
11. Addressed — keep-awake, expiry warning, `/Applications`, and neutral discovery names are covered.
12. Addressed — the cited v0.2 sketch conflicts are removed; new sketch discrepancies remain below.

### Remaining blockers

- Security says pairing tokens are carried and consumed on first handshake use while also claiming message 1 causes no action. Secondary-token “first payload” is similarly ambiguous. Consumption must occur only after the authenticated first transport message.
- CONN-7 must say exactly whether the Media grant permits only transport/volume while locked or also output/brightness.
- Section 7 still calls the Allow value a “key fingerprint”; PAIR-3 and the sketch require the handshake match code.
- PAIR-4 assigns provisioning verification to M0, while milestone S assigns it to S. INT-5 belongs to no milestone, and M3b does not test every intent’s lock/authentication policy.
- The sketch’s Keys page omits forward delete; its Automation explanation incorrectly says Automation enables Lock; its “Media and volume” grant fails to disclose output and brightness.
- Neutral Bonjour naming, CONN references, and KEY-1/KEY-2 otherwise have no blocking contradiction.

APPROVE AFTER: resolve token timing, lock whitelist, match-code terminology, milestone ownership and intent tests, and the three sketch mismatches.
hook: Stop
hook: Stop Completed
tokens used
110,463
### Round-2 findings

**Codex**

1. Addressed — KEY-1 defines typing epochs, deletion bounds, reset events, and safety tests.
2. Addressed — KEY-2 preserves all items, delays restoration, checks ownership, and tests races.
3. Partly — lifecycle binding exists, but token placement/consumption conflicts with the no-side-effects rule.
4. Addressed — IK limitations, transport-message gating, channel binding, and replay testing are explicit.
5. Partly — grants/defaults and fresh unlock handshake exist, but CONN-7’s whitelist remains ambiguous.
6. Addressed — KEY-2 specifies mapping, normalization, modifier isolation, and per-app paths.
7. Addressed — the requested quantitative security, focus, lock, restart, and fault tests exist.

**Second reviewer**

1. Addressed — session-tap injection plus hardware-idle correlation is a validated alternative.
2. Partly — the PRD promises no message-1 side effects yet places and apparently consumes tokens there.
3. Addressed — both screens show a handshake-derived code; reuse cancels Allow; capture is excluded.
4. Addressed — Input is independently switchable and its authority is disclosed.
5. Partly — Keychain and intent sessions are defined, but authentication is unspecified for display-off/open-mode intents.
6. Addressed — all listed CryptoKit/Noise details and tests are present.
7. Addressed — spikes, split M3, daily-driver checkpoint, and slip order are present.
8. Addressed — private interfaces require adapters, fallbacks, and release review.
9. Addressed — Local Network behavior, app-launched tests, usage strings, and entitlement are covered.
10. Addressed — KEY-1 contains the requested resets and deletion cap.
11. Addressed — keep-awake, expiry warning, `/Applications`, and neutral discovery names are covered.
12. Addressed — the cited v0.2 sketch conflicts are removed; new sketch discrepancies remain below.

### Remaining blockers

- Security says pairing tokens are carried and consumed on first handshake use while also claiming message 1 causes no action. Secondary-token “first payload” is similarly ambiguous. Consumption must occur only after the authenticated first transport message.
- CONN-7 must say exactly whether the Media grant permits only transport/volume while locked or also output/brightness.
- Section 7 still calls the Allow value a “key fingerprint”; PAIR-3 and the sketch require the handshake match code.
- PAIR-4 assigns provisioning verification to M0, while milestone S assigns it to S. INT-5 belongs to no milestone, and M3b does not test every intent’s lock/authentication policy.
- The sketch’s Keys page omits forward delete; its Automation explanation incorrectly says Automation enables Lock; its “Media and volume” grant fails to disclose output and brightness.
- Neutral Bonjour naming, CONN references, and KEY-1/KEY-2 otherwise have no blocking contradiction.

APPROVE AFTER: resolve token timing, lock whitelist, match-code terminology, milestone ownership and intent tests, and the three sketch mismatches.
exit 0
