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
session id: 01a12751-5005-7280-bc19-4f636cf4d9df
--------
user
Code review of milestone M1 of Ferry (read docs/PRD.md sections 6.1 to 6.4, 9 and 12 for intent; docs/BUILD.md for layout). Review these files for correctness bugs, security holes against the PRD's security design, concurrency/data-race issues under Swift 6, deadlocks, and resource leaks: FerryKit/Sources/FerryKit/Session/SecureChannel.swift, FerryKit/Sources/FerryKit/Session/HeldInput.swift, FerryKit/Sources/FerryKit/Text/TypingShadow.swift, FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift, FerryKit/Sources/FerryKit/Wire/*.swift, FerryHost/Session/*.swift, FerryHost/Input/*.swift, FerryHost/System/Monitors.swift, FerryHost/Focus/FocusWatcher.swift, Ferry/Connection/*.swift, Ferry/Modes/Pad.swift, Ferry/Modes/Keyboard.swift. The Noise implementation under FerryKit/Sources/FerryKit/Noise is already reviewed and tested; only check how it is used. Context: Mac host is an unsandboxed menu bar app; phone is SwiftUI. Report only real problems with file:line, severity (blocker/major/minor), a concrete failure scenario, and the fix. Skip style. Under 1200 words.
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
hook: SessionStart
hook: SessionStart Completed
hook: UserPromptSubmit
hook: UserPromptSubmit Completed
codex
I’ll trace the specified PRD guarantees into the milestone code, then validate only concrete correctness, security, concurrency, and lifecycle failures. I’ll keep the final review prioritized and under 1,200 words.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "pwd && rg --files -g 'AGENTS.md' -g 'docs/PRD.md' -g 'docs/BUILD.md' -g 'FerryKit/Sources/FerryKit/Session/SecureChannel.swift' -g 'FerryKit/Sources/FerryKit/Session/HeldInput.swift' -g 'FerryKit/Sources/FerryKit/Text/TypingShadow.swift' -g 'FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift' -g 'FerryKit/Sources/FerryKit/Wire/*.swift' -g 'FerryHost/Session/*.swift' -g 'FerryHost/Input/*.swift' -g 'FerryHost/System/Monitors.swift' -g 'FerryHost/Focus/FocusWatcher.swift' -g 'Ferry/Connection/*.swift' -g 'Ferry/Modes/Pad.swift' -g 'Ferry/Modes/Keyboard.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
/Users/hatim/Desktop/ferry
FerryKit/Sources/FerryKit/Session/HeldInput.swift
FerryKit/Sources/FerryKit/Session/SecureChannel.swift
FerryKit/Sources/FerryKit/Text/TypingShadow.swift
FerryKit/Sources/FerryKit/Wire/Bytes.swift
FerryKit/Sources/FerryKit/Wire/Input.swift
FerryKit/Sources/FerryKit/Wire/Frame.swift
FerryKit/Sources/FerryKit/Wire/Commands.swift
FerryKit/Sources/FerryKit/Wire/KeyCodes.swift
FerryKit/Sources/FerryKit/Wire/Messages.swift
FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift
docs/BUILD.md
docs/PRD.md
FerryHost/Session/PairSession.swift
FerryHost/Session/HostServer.swift
FerryHost/Session/TrustStore.swift
FerryHost/Session/HostCore.swift
FerryHost/Session/ControlSession.swift
FerryHost/Session/CommandRouter.swift
FerryHost/Session/Identity.swift
FerryHost/System/Monitors.swift
FerryHost/Focus/FocusWatcher.swift
FerryHost/Input/KeyboardLayoutMap.swift
FerryHost/Input/Injector.swift
Ferry/Connection/PairingFlow.swift
Ferry/Connection/Store.swift
Ferry/Connection/Discovery.swift
Ferry/Connection/MacConnection.swift
Ferry/Modes/Keyboard.swift
Ferry/Modes/Pad.swift

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba docs/PRD.md | sed -n '1,320p'
nl -ba docs/BUILD.md | sed -n '1,320p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	# Ferry: product requirements
     2	
     3	| | |
     4	|---|---|
     5	| Product | Ferry, an iPhone and iPad app that controls a Mac, plus Ferry Host, the Mac app it talks to |
     6	| Owner | Hatim Alshehri |
     7	| Status | **v1.0, approved 2026-10-10** after three review rounds (Claude, two fresh-eyes reviewers, Codex three times). Changes from here on are logged in Appendix A. |
     8	| Design source | Loom's UI contract (`~/Desktop/Loom/loom-site/docs/DESIGN.md`), applied to native iOS and macOS. Sketch: `docs/design/ferry-screens.html` |
     9	| Benchmark | iKontroller 2.3 (iOS app plus iKontroller Desktop for Mac) |
    10	
    11	## 0. Two-minute read
    12	
    13	| Question | Answer |
    14	|---|---|
    15	| What is it | Your iPhone becomes the trackpad, keyboard, screen, remote and game controller for your Mac. Ferry Host sits in the Mac's menu bar and carries out what the phone asks. |
    16	| Why it beats iKontroller | iKontroller is a layout builder for gaming-style control. Ferry matches every iKontroller control, then adds a keyboard with Mac keys that opens by itself when you click into a text field on the Mac (iKontroller's top review asks for exactly this), a live screen, media and volume, app switching, lock and sleep, Mac Shortcuts, clipboard, Siri, and layouts that switch with the app in front. |
    17	| Who first | Hatim, on his MacBook Air (macOS 26.5) and iPhone 15 Pro "Eight" (iOS 26.5), signed with his free Apple developer account. A public release is a later phase that needs the paid account. |
    18	| How it pairs | Scan a QR code on the Mac, check that both screens show the same six digits, click Allow on the Mac and choose what that phone may do. After that the two devices recognise each other with keys stored in their Keychains, and every byte between them is encrypted. |
    19	| What the build covers | The Launch scope in section 6: pairing, trackpad, keyboard, screen, media, apps, system, Shortcuts, clipboard, layouts, Siri, Ferry Host. |
    20	| How it is proven | Real apps on real devices. The iPhone joins testing from milestone 1. A probe app on the Mac records what actually arrives. |
    21	
    22	## 1. Summary
    23	
    24	Ferry gives an iPhone or iPad everyday control of a Mac on the same network: trackpad, keyboard, live screen, media and sound, apps, system actions, Mac Shortcuts, clipboard and files, and custom controller layouts for games and presentations. Ferry Host, a menu bar app on the Mac, pairs once by QR code and then does what the phone asks, within the permissions the Mac's owner grants to that phone.
    25	
    26	The look is Loom's: paper and deep green, Thmanyah type, the weave as texture and as the only working indicator, calm screens with one place per signal.
    27	
    28	**What Ferry does not promise.** It cannot unlock the login screen or FileVault, type into admin password sheets, capture protected video, control apps that hide from Accessibility, or drive games that read raw hardware input. Brightness works on built-in and Apple displays only, and volume works on outputs that expose a software volume. Each of these shows as a clear "not available here" state.
    29	
    30	## 2. Who it is for and the jobs
    31	
    32	1. **The couch.** The Mac is on the TV or across the room. Play, pause, volume, seek in the video, type a search, pick an app.
    33	2. **The presenter.** Next slide, previous slide, black screen, see the screen, without touching the laptop.
    34	3. **The desk.** The phone as an extra trackpad, macro pad or shortcut deck beside the keyboard.
    35	4. **The player.** WASD on a joystick, buttons, tilt to steer, a touch region for camera look.
    36	5. **The helper.** From another room: lock the Mac, put it to sleep, see what is on the screen, send it a photo, run a Shortcut. Siri and the Action button do the common ones without opening the app.
    37	
    38	## 3. Competition
    39	
    40	Facts from the App Store pages read on 2026-10-10 (saved in `docs/research/`) and from the iKontroller Desktop 2.3 bundle on this Mac. "Not listed" means the store page does not mention it.
    41	
    42	| | iKontroller 2.3 | TouchNow Remote | Remote, Mouse and Keyboard | **Ferry at launch** |
    43	|---|---|---|---|---|
    44	| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
    45	| Controller layouts | Buttons, joystick, gyrostick, grid editor, layout store | Customisable gamepad, physical controllers | Custom panels | Buttons, joystick, tilt stick, regions, sliders, grid editor, starter layouts, file sharing |
    46	| Mac keys (Esc, F-keys, modifiers) | Single mapped keys | Full Mac keyboard, sticky modifiers | Keyboard | Key row with sticky modifiers, F-keys page |
    47	| Keyboard opens on Mac text focus | No (top review asks for it) | Not listed | Not listed | **Yes** |
    48	| Live screen | No | 1080p60 HEVC, single window, second display, PiP | Live screen view | Screen with zoom that follows the pointer, multi-display |
    49	| Media and volume | Through mapped keys | Audio streaming | Volume, playback | Transport, volume, output, Now Playing for Music and Spotify |
    50	| Apps | No | No | Launch or quit apps | Switch, launch, hide, quit |
    51	| Mac Shortcuts | No | No | Shortcuts and scripts | Whole library, pin to layouts |
    52	| Clipboard and files | No | Clipboard sync | Not listed | Clipboard both ways, send files to Mac |
    53	| Siri, widgets, Live Activity | Not listed | Siri, Home Screen widget, Live Activity | Not listed | Siri and Action button at launch; Control Center and Live Activity in 1.x |
    54	| Layout follows front app | No | Yes | Not listed | Yes |
    55	| Away from home | Wi-Fi, cellular, USB cable | Paid relay | Same Wi-Fi only | Same network, Personal Hotspot, or a Tailscale address |
    56	| Mac-side safety | Pairing code, block list | QR or PIN, red banner, history | Not listed | QR plus Mac approval, per-phone permissions, control pill, kill hotkey, history |
    57	| Price | Free, Gold $14.99 or $0.99/month | Free locally, relay $2.99 or $19.99 | Free, Pro up to $39.99 | Decided at the release phase |
    58	
    59	What this says:
    60	- Ferry beats iKontroller outright. Its layout builder is matched control for control (section 6.11) and everything else is added.
    61	- TouchNow is the strongest all-rounder and leads on streaming (single window, second display, audio). Ferry's edge over it is focus-following text input, apps, Shortcuts, per-phone permissions, and Ferry actions inside layouts. Streaming parity is 1.x work.
    62	- Ferry types Unicode text, so Arabic, emoji and dictation work in apps that accept it; section 6.4 says which paths cover which apps.
    63	
    64	## 4. Goals, non-goals and measures
    65	
    66	**Goals**
    67	1. Match every iKontroller 2.3 control (section 6.11), with tests.
    68	2. Cover the everyday Mac beyond iKontroller: keyboard, screen, media, apps, system, Shortcuts, clipboard, Siri.
    69	3. Feel local on the same Wi-Fi (targets below).
    70	4. Safe by default: nothing controls the Mac without a pairing the owner approved at the Mac; each phone gets only the permissions the owner grants; the Mac always shows when it is being controlled, and the person at the Mac can always take over.
    71	5. Loom-grade design on both apps.
    72	
    73	**Non-goals for this build**
    74	- Our own relay for reaching the Mac from outside the network.
    75	- USB cable transport (kept as a later experiment, section 12).
    76	- Windows, Linux, Android.
    77	- Unlocking the login screen; typing into secure system sheets.
    78	- A public layout store with accounts.
    79	- Audio streaming, single-window streaming, phone as a second display.
    80	- App Store or notarised distribution (the release phase, section 12).
    81	
    82	**Measures.** Measured on the iPhone 15 Pro and the MacBook Air M4 on the home 5 GHz Wi-Fi, 3 m from the router, 10-minute runs.
    83	
    84	| Measure | Target | Method |
    85	|---|---|---|
    86	| Input latency: touch timestamp on the phone to injection on the Mac | p50 ≤ 12 ms, p95 ≤ 30 ms | Phone and Mac clocks synchronised over the control channel (offset from round trips); each input carries its touch timestamp; Ferry Host logs injection time. Spot-checked once with a 240 fps video of the phone and the Mac screen. |
    87	| Longest stall in a 10-minute run | ≤ 250 ms | Same log, with Continuity and AirDrop left on |
    88	| Screen pipeline: capture on the Mac to display on the phone | p50 ≤ 80 ms, p95 ≤ 150 ms at 30 fps | Capture timestamps travel with frames; the phone records display time on the synchronised clock |
    89	| Screen frame rate | 30 fps sustained; 60 fps when the link allows | Phone frame counter |
    90	| Reconnect | ≤ 2 s after: phone unlock, app back to foreground, Wi-Fi off and on, Mac IP change, Mac wake | Timed in the device pass, 10 trials each |
    91	| Held input released when the phone goes away | ≤ 1 s after the last heartbeat (configurable); at once when the app leaves the foreground | Probe app records key-up and button-up for each case in section 13 |
    92	| Ferry Host idle cost | No phone: < 0.5% CPU. Phone connected, idle: < 1.5% CPU. Physical footprint < 80 MB. | Instruments, 30 minutes per state |
    93	
    94	## 5. Principles
    95	
    96	1. **The trackpad is home.** Everything else is one tap away and never under a moving finger.
    97	2. **Typing sends characters.** Words arrive as text, so any language works where the app accepts it. Key codes are used for keys without a character and for games.
    98	3. **The Mac decides.** Pairing approval, per-phone permissions, the pause hotkey and the control pill all live on the Mac. Local input always wins.
    99	4. **Honest states.** When something cannot work here (no software volume on this output, a field that hides from Accessibility, Mac locked), Ferry says so and disables the control.
   100	5. **One place per signal.** Connection state lives in one spot on each app. Rust appears only when something failed.
   101	6. **Nothing leaves the room.** No accounts, no analytics, no cloud. Every byte between the devices is encrypted and authenticated.
   102	
   103	## 6. Features
   104	
   105	Tiers: **L** is Launch, built in this build and blocks Ferry's first version. **1.x** follows Launch. **Later** is planned beyond that.
   106	
   107	### 6.1 Pairing, trust and permissions
   108	
   109	| ID | Requirement | Tier |
   110	|---|---|---|
   111	| PAIR-1 | Ferry Host advertises itself by Bonjour under a neutral name (`Ferry` plus a short random ID) and lists nothing about paired phones, so a public Wi-Fi does not learn the owner's name from Ferry. A paired phone shows the Mac's real name, learned at pairing; an unpaired phone shows "A Mac with Ferry". | L |
   112	| PAIR-2 | Pairing starts on the Mac (menu: Pair a phone). The window shows a QR code carrying the Mac's public key, a one-time 128-bit token and its addresses. The token works once and expires after 2 minutes; the window closes after that. | L |
   113	| PAIR-3 | The phone scans the QR, completes the handshake and sends the token in its first encrypted message; only when that token checks out does the Mac show the Allow sheet. Both screens show the same **6-digit match code** derived from the handshake hash, so the owner can see that the phone in hand is the one asking (someone who photographed the QR would show a different code). The Allow sheet names the phone, shows the code and the permission switches (PAIR-6), and says plainly that Input lets a phone do anything a person at the keyboard can. Nothing is trusted until the owner clicks Allow. A used token presented again in a later, separately authenticated session means someone else has the QR: it cancels any pending Allow and warns on both screens. The pairing window is excluded from screen capture and screen sharing. | L |
   114	| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced: on iOS readable after first unlock (so Siri and the Action button work while the phone is locked); on macOS in the data-protection keychain if the personal team can provision Ferry Host with an application identifier (checked in spike S), otherwise in the login keychain restricted to Ferry Host. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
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
   131	| CONN-7 | **Locked Mac.** When the screen locks, Ferry Host releases input, closes the video and bulk channels, invalidates their tokens, and keeps the control session in a Locked state that allows exactly these, each only if the phone holds the grant: play or pause, next, previous, volume and mute (Media; output and brightness are refused while locked); display off (Lock and display off); sleep (Sleep and keep awake). The phone shows "Mac is locked". On unlock, Ferry Host closes that session and the phone reconnects with a fresh handshake (within 2 s). Logging out or switching user closes every session; each Mac user runs their own Ferry Host. | L |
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
   171	|---|---|---|
   172	| SCR-1 | Live view of a Mac display: captured with ScreenCaptureKit, hardware encoded (H.264, no B-frames, low-latency rate control; HEVC if measured better), scaled before encoding to the phone's needs. | L |
   173	| SCR-2 | iPhone portrait default: the picture above a trackpad that drives the pointer on it. Landscape and iPad: the picture fills the screen. | L |
   174	| SCR-3 | **Touch mode**: tap clicks at that point, long press right clicks, drag drags, two fingers scroll. Default on iPad. | L |
   175	| SCR-4 | Zoom: pinch to zoom the picture; the zoomed region follows the pointer and is captured at full resolution for that region, so text stays sharp. | L |
   176	| SCR-5 | Display picker for more than one display. Each stream announces the display's global bounds, scale factor and content rectangle, so touches map exactly on mixed and arranged displays. | L |
   177	| SCR-6 | Quality: Automatic, or Saver, Balanced, Sharp. | L |
   178	| SCR-7 | The key row and keyboard work over the screen. | L |
   179	| SCR-8 | Streaming runs only while Screen is open and the app is in front; the phone keeps its display awake while it runs. | L |
   180	| SCR-9 | Single-window streaming; phone as a second display; audio. | Later |
   181	
   182	### 6.6 Media and sound
   183	
   184	| ID | Requirement | Tier |
   185	|---|---|---|
   186	| MED-1 | Play or pause, next, previous through the Mac's media keys. Tested in Music, Spotify and Safari (YouTube); other apps best effort. | L |
   187	| MED-2 | Volume slider and mute on the current output. Ferry Host checks which controls the output exposes (main, per channel, mute) and disables the slider with a reason when there are none (most HDMI TVs). The slider follows changes made on the Mac. | L |
   188	| MED-3 | Brightness up and down for built-in and Apple displays; other displays show "not available". | L |
   189	| MED-4 | Output picker (speakers, AirPods, display). | L |
   190	| MED-5 | Now Playing title, artist and artwork for Music and Spotify, through their scripting support (asks for Automation on first run). | L |
   191	| MED-6 | A Video starter layout: ← and → seek, J K L, Space, F, M. | L |
   192	| MED-7 | Phone volume buttons set the Mac's volume while Ferry is open. | 1.x |
   193	| MED-8 | Seek bar and playback position for Music and Spotify. | 1.x |
   194	
   195	### 6.7 Apps and windows
   196	
   197	| ID | Requirement | Tier |
   198	|---|---|---|
   199	| APP-1 | Running apps with icons, front app first; tap to switch; hide; quit; force quit with confirmation on the phone. | L |
   200	| APP-2 | Launch any installed app, with search and pinned favourites. | L |
   201	| APP-3 | Open a link on the Mac: http and https open directly; other schemes ask on the Mac first. | L |
   202	| APP-4 | Mission Control, App Exposé, Show Desktop and Space switching as buttons. | L |
   203	| APP-5 | Windows of the front app: bring forward, minimise, close, full screen; tile left, right, full. | 1.x |
   204	
   205	### 6.8 System
   206	
   207	| ID | Requirement | Tier |
   208	|---|---|---|
   209	| SYS-1 | Lock the Mac. Success is reported only once the session reads as locked. | L |
   210	| SYS-2 | Turn the display off. Sleep the Mac (power management call, then CONN-8). | L |
   211	| SYS-3 | Restart and shut down, each confirmed on the phone; open documents may still stop it on the Mac, and the phone says so. | L |
   212	| SYS-4 | Keep the Mac awake while a switch is on (power assertion, released when the session ends). | L |
   213	| SYS-5 | Battery level and charging state for laptops. | L |
   214	| SYS-6 | Light and dark appearance switch. | 1.x |
   215	| SYS-7 | Screenshot of the Mac sent to the phone. | 1.x |
   216	
   217	### 6.9 Mac Shortcuts
   218	
   219	| ID | Requirement | Tier |
   220	|---|---|---|
   221	| SC-1 | List the Shortcuts library by stable identifier, run a shortcut with optional text input, show its text output. Shortcuts that wait for Mac-side input time out after 60 s and say so; the phone can cancel. Input and output are size-capped. | L |
   222	| SC-2 | Pin shortcuts; pinned shortcuts can be placed on layouts. | L |
   223	
   224	### 6.10 Clipboard and files
   225	
   226	| ID | Requirement | Tier |
   227	|---|---|---|
   228	| CLIP-1 | Paste to Mac: the phone's clipboard (text, link, image) through the system paste button, so iOS never shows a paste prompt. | L |
   229	| CLIP-2 | Copy from Mac: the Mac's clipboard to the phone. | L |
   230	| FILE-1 | Send photos and files to the Mac's Downloads folder with progress, on a separate bulk channel; names sanitised, never overwriting, marked as downloaded from elsewhere, size-capped by a setting (default 2 GB). | L |
   231	| FILE-2 | Browse Mac folders and fetch a file. | Later |
   232	
   233	### 6.11 Layouts
   234	
   235	iKontroller parity, matched to its 2.3 store description and release notes:
   236	
   237	| ID | Requirement | iKontroller | Tier |
   238	|---|---|---|---|
   239	| LAY-1 | Touch region, relative or absolute. | Touchpad, relative and absolute | L |
   240	| LAY-2 | Left and right click regions with single, double, triple click and long press; combined region. | Left, right, combined regions | L |
   241	| LAY-3 | Scroll region, vertical or horizontal. | Scroll region | L |
   242	| LAY-4 | Button sends a key while held (key down on touch, key up on release). | Button | L |
   243	| LAY-5 | Joystick to four keys, with dead zone and 4-way or 8-way diagonals. | Joystick | L |
   244	| LAY-6 | Tilt stick (gyroscope) to four keys, with sensitivity, dead zone and recentre. | Gyrostick | L |
   245	| LAY-7 | Editor: snap grid, position, size, width and height per control. | Grid, size (2.2) | L |
   246	| LAY-8 | Layout background from the Ferry palette (Paper, Night, tints). | Background colour (2.0) | L |
   247	| LAY-9 | Floating exit button with size, fade delay and resting opacity. | FAB settings (2.3) | L |
   248	| LAY-10 | Layouts adapt to other iPhone and iPad sizes by relative position. | Adaptation (2.3) | L |
   249	| LAY-11 | Keys map by physical position, so a layout works under any Mac input source; tested with US, Arabic and French AZERTY sources active. | All keyboard layouts (2.3) | L |
   250	| LAY-12 | Share and import layouts as `.ferrylayout` files. | Layout store (2.0) | L |
   251	
   252	Beyond iKontroller:
   253	
   254	| ID | Requirement | Tier |
   255	|---|---|---|
   256	| LAY-13 | At least five controls held at once (chording), each tracked by its own touch. | L |
   257	| LAY-14 | A button can send a combination, a sequence (with delays), or a Ferry action: media, volume, app, Shortcut, lock, sleep. | L |
   258	| LAY-15 | Key repeat per button; labels and icons per control; lock a layout against edits; undo, redo and duplicate in the editor; orientation per layout. | L |
   259	| LAY-16 | Joystick and tilt stick can drive the pointer instead of keys. | L |
   260	| LAY-17 | Slider control bound to volume, brightness or scroll. | L |
   261	| LAY-18 | Link a layout to Mac apps; it opens by itself when that app comes to the front. | L |
   262	| LAY-19 | Starter layouts: Presentation (Keynote, PowerPoint, Google Slides: next, back, black screen, start from here, a timer), Video (MED-6), Game (WASD). | L |
   263	| LAY-20 | Physical game controller on the phone mapped to keys. | 1.x |
   264	
   265	### 6.12 Siri and the system
   266	
   267	| ID | Requirement | Tier |
   268	|---|---|---|
   269	| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Authentication per intent: play or pause, volume, mute, lock the Mac and display off run with the phone locked; running a Mac Shortcut requires the phone to be unlocked; opening Ferry on a mode opens the app, so iOS asks for unlock itself. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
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
   296	Sketched in `docs/design/ferry-screens.html`.
   297	
   298	**iPhone and iPad**
   299	1. Welcome.
   300	2. Find your Mac: nearby Macs, Scan the code, Add by address.
   301	3. Scan: camera with the QR frame; then "Waiting for Allow on the Mac".
   302	4. Pad: the weave as the touch surface, modifier keys on top, click buttons at the bottom.
   303	5. Keyboard: key row pages and shortcut strip over the iOS keyboard, with "Typing into Notes · new note".
   304	6. Screen: picture above a trackpad in portrait; full screen in landscape; Touch or Trackpad switch; zoom; display and quality.
   305	7. Media: Now Playing, transport, volume, output, brightness.
   306	8. Apps: search, open now (swipe for Hide and Quit), pinned.
   307	9. Layouts: play (with the floating exit button), list, editor with inspector.
   308	10. More (sheet from the top band): system tiles, Shortcuts, clipboard and files, Settings.
   309	11. Mac switcher (from the Mac name).
   310	
   311	**Bottom bar.** Pad, Screen, Media, Apps, Layouts, and the Keys key at the end. It is a custom bar in Ferry's style (not the system tab bar). In landscape it becomes a rail on the trailing edge; in a playing layout it hides behind the floating exit button.
   312	
   313	**Top band.** The Mac name with the connection dot (opens the Mac switcher) and More.
   314	
   315	**Mac**
   316	1. Menu.
   317	2. Control pill.
   318	3. Pair a phone: QR, then the Allow sheet with the phone's name, the 6-digit match code and the permission switches.
   319	4. First run.
   320	5. Settings: phones, history, general.
     1	# Ferry: how the code is laid out and built
     2	
     3	Read with `docs/PRD.md`. This file is the working map for the build.
     4	
     5	## Layout
     6	
     7	```
     8	ferry/
     9	  project.yml              XcodeGen spec: Ferry (iOS), FerryHost (macOS), FerryProbe (macOS)
    10	  Makefile                 gen, build, test, host, sim, device, probe
    11	  FerryKit/                shared Swift package (no UI)
    12	    Sources/FerryKit/
    13	      Noise/               CipherState, SymmetricState, HandshakeState (IK), transport
    14	      Wire/                frame codec, message schema, hot input encoding
    15	      Session/             channel over NWConnection, heartbeat, session states, clock sync
    16	      Pairing/             QR payload, token rules
    17	      Text/                shadow-buffer text diff
    18	      Layout/              layout model and file format
    19	      Testing/             in-memory transport, fault injector
    20	    Tests/FerryKitTests/   unit tests, Noise vectors, fuzzing
    21	  Ferry/                   iOS app
    22	    App/ Design/ Connection/ Modes/{Pad,Keys,Screen,Media,Apps,Layouts,More} Intents/ Resources/
    23	  FerryHost/               macOS host
    24	    App/ Session/ Policy/ Input/ Focus/ Screen/ Media/ Apps/ System/ Shortcuts/ Clipboard/ Files/ UI/
    25	  FerryProbe/              macOS test witness, never shipped
    26	  Shared/Fonts Shared/Brand
    27	  docs/
    28	```
    29	
    30	## Conventions
    31	
    32	- Swift 6 language mode with complete concurrency checking in every target.
    33	- Design tokens live in one file per app (`Design/Tokens.swift`), mirroring PRD section 8; no colour literals anywhere else.
    34	- Bundle IDs: `com.hatim.ferry` (iOS), `com.hatim.ferry.host` (macOS), `com.hatim.ferry.probe`.
    35	- Signing: Apple Development identity of team `2U8YZJV343` (free Personal Team; 94CUPX29LJ is only the certificate's personal ID) for all targets, automatic provisioning for iOS. Same identity on every Mac build so permission grants survive.
    36	- The Xcode project is generated (`make gen`) and never committed.
    37	- No third-party dependencies.
    38	
    39	## Commands
    40	
    41	| Command | Does |
    42	|---|---|
    43	| `make gen` | Generate `Ferry.xcodeproj` from `project.yml` |
    44	| `make test` | FerryKit unit tests (`swift test`) |
    45	| `make build` | Build all three targets (simulator, device, macOS) |
    46	| `make host` | Build and launch Ferry Host from the shell, logging to `build/logs/host.log` |
    47	| `make probe` | Build and launch Ferry Probe, logging to `build/logs/probe.jsonl` |
    48	| `make sim` | Build, install and launch Ferry on the iPhone 17 Pro simulator |
    49	| `make device` | Build and install Ferry on the iPhone "Eight" over the cable |
    50	
    51	## Test runs on this Mac
    52	
    53	- Launching Ferry Host's binary directly from the shell makes macOS attribute permission checks to the terminal, which already holds Accessibility and Screen Recording. Normal use (`open`, login item) needs Ferry Host's own grants once.
    54	- Input tests move the real pointer and keyboard. Run them only when the Mac is idle (`secondsSinceLastEventType` over 60 s) and keep them short.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n '"'^## (9|12)'"\\.' docs/PRD.md
nl -ba docs/PRD.md | sed -n '360,560p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
342:## 9. Architecture
415:## 12. Milestones
   360	**Transport.** Network.framework TCP with no delay, Bonjour service `_ferry._tcp`. Three connections per session: **control** (input, commands, events), **video** (screen frames), **bulk** (files, artwork, icons). The control channel is never delayed by the other two.
   361	
   362	**Security.**
   363	- Each device has a long-term Curve25519 key pair (CryptoKit) in the Keychain, this-device-only, non-synchronising.
   364	- Every connection runs a **Noise IK** handshake (`Noise_IK_25519_ChaChaPoly_SHA256`): the phone already knows the Mac's public key; the Mac checks the phone's key against its trusted list. Built from CryptoKit's X25519, ChaChaPoly and SHA-256 (Noise's HMAC-based key derivation written out directly), it must pass the published Noise test vectors before anything uses it. Vectors and fuzzing prove conformance and robust parsing; an independent review of the implementation is a release-phase gate.
   365	- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model. Every token (the pairing token, the secondary-channel tokens) travels in the phone's first transport message instead, and is checked and consumed only there. Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
   366	- **CryptoKit details**, each covered by a test: the ChaChaPoly nonce is 4 zero bytes then the 64-bit counter little-endian; messages carry ciphertext plus tag (never CryptoKit's combined form, which prepends the nonce); the protocol name is exactly 32 bytes, so the initial hash is the name itself; CryptoKit's HKDF with the chaining key as salt and empty info reproduces Noise's HKDF, including the empty input of Split; a low-order public key makes CryptoKit throw, which ends the handshake (not covered by the published vectors, so tested separately); the first decryption failure closes the connection; each Noise message on TCP has a 2-byte length prefix; no rekey, since every connection starts a new handshake.
   367	- **Prologue.** Every handshake's prologue is `ferry/1` plus the channel role (pair, control, video, bulk), so a handshake for one role can never be accepted as another.
   368	- **Pairing** uses the same handshake with the Mac key from the QR code; while the pairing window is open, Ferry Host accepts a pair-role handshake from a key it does not know yet. The token arrives in the phone's first transport message, is compared in constant time and consumed there; only then does the Allow sheet appear (PAIR-3).
   369	- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key, and its first transport message must carry the token and the control session ID; the channel is attached only after that message checks out. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
   370	- **Flooding.** Unauthenticated handshakes are limited to 10 per second overall and 3 per second per source address; failed pairing tokens back off exponentially, and the backoff survives a restart of Ferry Host.
   371	- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
   372	- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs, including the commands allowed while locked.
   373	- **Request IDs** are scoped to one control session. A restart of Ferry Host ends every session, and the phone never resends a state-changing command on its own, so an old request cannot run again.
   374	
   375	**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
   376	
   377	**Input injection.** CGEvent through a private event source: pointer moves with deltas, buttons with click state, scroll in pixels with phases and momentum, keys by code with host-generated repeat, Unicode text events, media and brightness through system-defined events. Volume and output through Core Audio, after probing what the device exposes.
   378	
   379	**Focus watcher.** One Accessibility observer per front app, recreated on every app switch with an immediate query; debounced; calls time out; roles and subroles classified; secure fields excluded. Chrome and Electron apps may need their accessibility switched on; tested in the matrix.
   380	
   381	**Screen.** ScreenCaptureKit stream of the chosen display (or a region of it while zoomed), at most two frames in flight with the phone acknowledging each, frames dropped before encoding when the phone falls behind, a keyframe on request or after loss, parameter sets sent with every keyframe. The phone decodes into `AVSampleBufferDisplayLayer`.
   382	
   383	**Apps.** `NSWorkspace` for running and installed apps and their icons.
   384	
   385	**System.** Lock by the system lock shortcut, confirmed by reading the session state (`CGSessionCopyCurrentDictionary` carries `CGSSessionScreenIsLocked` only while locked; checked on this Mac 2026-10-10); display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.
   386	
   387	**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.
   388	
   389	**Local input wins.** Ferry Host watches seconds since the last hardware input event (`CGEventSource.secondsSinceLastEventType` on the HID state, which needs no extra permission; read on this Mac 2026-10-10) and pauses phone input for 2 s after local activity. Measured on this Mac: events posted at the HID tap reset the counters; events posted at the session tap that move the pointer reset the "any event" counter but none of the per-type counters (mouse moved, button down, drag, scroll, key down, modifier change). So Ferry Host posts at the session tap and watches only the per-type counters. (A first measurement with a zero-distance move missed the any-event reset; the M1 run caught it on 2026-10-10 when phone input paused itself.)
   390	
   391	**On the phone.** Paired Macs and keys in the Keychain; layouts as JSON in Documents; settings in `UserDefaults`.
   392	
   393	## 10. Quality bar
   394	
   395	- Latency, frame rate, reconnect and release targets in section 4.
   396	- **Privacy.** No accounts, analytics or third-party SDKs.
   397	- **Accessibility.** VoiceOver labels on every control, Dynamic Type on list and text screens, Reduce Motion honoured.
   398	- **Languages.** English and Arabic. Arabic mirrors lists, menus and text; the pad, key row and layouts keep their physical geometry.
   399	- **Devices and versions.** Deployment targets iOS 18 and macOS 15. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4); iPad is checked in the simulator only. Older versions and Intel Macs are untested until someone has the hardware.
   400	
   401	## 11. Constraints and risks
   402	
   403	| Risk | Effect | Plan |
   404	|---|---|---|
   405	| Free developer account | iPhone builds expire after 7 days; 10 App IDs a week; 3 apps per device; no App Store, no notarisation | Ferry uses one App ID and no extensions at Launch. Reinstall by cable when it expires. Public release needs the paid account (section 12). |
   406	| macOS permissions | Ferry Host can do nothing until Accessibility and Screen Recording are granted | First run with live checks; same signing identity on every build so grants survive. Hatim grants them once. |
   407	| Screen Recording reminders | macOS asks users to reconfirm screen recording periodically for apps that capture without the system picker | Explain it in first run; Screen shows a clear message when the grant is missing. The persistent-capture entitlement for remote-control apps is requested at the release phase. |
   408	| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
   409	| Accessibility in browsers and Electron | Follow focus may not see their fields | Matrix tests; Ask mode and the Keys button always work. |
   410	| Now Playing on recent macOS | The system Now Playing interface is closed to third-party apps | Media keys everywhere; Music and Spotify details through their scripting. |
   411	| Secure input on the Mac | Password fields turn on secure input | Follow focus ignores secure fields; whether typing reaches them is tested and documented. |
   412	| Testing drives the real Mac | Automated input moves Hatim's real pointer and keyboard | Input tests run in short, announced windows against the probe app. |
   413	| Own Noise implementation | A crypto mistake would undo pairing and sessions | Only standard primitives from CryptoKit; must pass published test vectors; fuzzed; reviewed by Codex. |
   414	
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
   427	| M3a | Media, apps, system (MED, APP, SYS L rows), keep-awake while connected (INT-5) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
   428	| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning (INT-4) | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes; every intent run once with the phone locked and once unlocked, each behaving as its INT-1 authentication rule says; the expiry warning shown for a profile set to expire within 48 hours |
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
   451	## 14. Open questions for Hatim
   452	
   453	1. **Distribution.** Personal first, App Store later? This sets when the paid account is worth it.
   454	2. **Desktop folder colour.** Teal (personal) or red (commercial venture).
   455	3. **The mark.** Two woven squares joined by one thread (sketch), or another direction.
   456	
   457	## Appendix A. Review log
   458	
   459	### Round 1 (2026-10-10): Claude, a fresh-eyes reviewer, Codex
   460	
   461	Raw reviews: `docs/reviews/round1-codex.md`, `docs/reviews/round1-fresh.md`.
   462	
   463	**Accepted and changed**
   464	- Pairing could be broken offline because a six-digit code became the key (all three reviewers). Now QR pairing with a 128-bit one-time token and the Mac's public key, plus Allow at the Mac; code comparison moved to 1.x.
   465	- Plain TLS-PSK lacked forward secrecy and is a legacy corner of Network.framework (fresh, Codex). Now Noise IK with long-term keys per device.
   466	- Control and video connections were not bound to one session (Codex). Session token in every secondary handshake.
   467	- No Mac-side approval, no per-phone permissions, sessions survived lock, destructive commands could replay, concurrent phones undefined (Codex). PAIR-3, PAIR-6, CONN-5, CONN-7, CONN-9.
   468	- Keychain lifecycle undefined (Codex). PAIR-4.
   469	- Indicator optional and hotkey P1, while the menu bar cannot be clicked when someone else drives the pointer (fresh, Codex). Pill always on, hotkey at Launch, local input wins.
   470	- usbmuxd is private and iKontroller's cable mode is likely plain networking (fresh, Codex). USB moved to an experiment; Personal Hotspot covered as a normal network.
   471	- Unicode events are ignored by some apps; autocorrect and dictation revise text (fresh, Codex). Shadow buffer diff, committed text only, three insertion paths, an app matrix.
   472	- Follow focus too optimistic (fresh, Codex). Explicit rules, matrix tests, per-app off.
   473	- Relative mode overclaimed for games; key repeat and click counts missing (fresh, Codex). PAD-9 scoped, KEY-7, PAD-2.
   474	- "Real trackpad gestures" was untrue (Codex). Renamed gesture shortcuts with buttons as fallback.
   475	- Dropping encoded frames breaks the stream; zoom on a downscaled stream blurs; coordinates across displays undefined (fresh, Codex). Drop before encoding, acknowledgements, keyframes on request, region capture while zoomed, display geometry in each stream, multi-display at Launch.
   476	- Portrait screen too small to tap (fresh). Picture above a trackpad by default on iPhone.
   477	- Heartbeat at 500 ms would release a held key during ordinary Wi-Fi stalls (fresh). 100 ms heartbeat with full held state, 1 s release, re-press on recovery, immediate release on background.
   478	- Volume and brightness are not universal; sleep via `pmset` weaker than the power call; Shortcuts CLI needs timeouts and identifiers (fresh, Codex). Probing, honest disabled states, MED-2, MED-3, SYS-2, SC-1.
   479	- Free account limits incomplete; distribution undecided; Mac App Store impossible for this host (Codex). Section 11, HOST-9, Release phase.
   480	- P0 and P1 both shipped, so the tiers meant nothing; security items were P1 (Codex). Tiers are now Launch, 1.x, Later; QR, history, hotkey and pill are Launch.
   481	- The daily couch and helper flow needed Siri and fewer taps (fresh). App Intents at Launch; Control Center and Live Activity in 1.x after the extension check.
   482	- Mode bar put the keyboard at the top; landscape undefined; layouts had no way out; modifiers missing for ⌘-click (fresh). Keys key in the bottom bar, landscape rail, floating exit button at Launch, PAD-7, PAD-11.
   483	- Night contrast failures and a colour-only connection dot (fresh). Paper on rust, inked key edges, shaped dot states.
   484	- Competitor table stale and overclaiming (Codex). Rewritten from the saved pages, with TouchNow's full list.
   485	- Measures were proxies (fresh, Codex). Clock-synchronised input latency, capture-to-display pipeline latency, longest stall, named reconnect triggers, idle cost split by state.
   486	- Simulator-only exit tests would miss multi-touch, dictation, gyroscope and real Wi-Fi (fresh). The iPhone joins from M1.
   487	- Tests need determinism (Codex). In-memory transport, fault injector, fuzzing, alongside the real-app runs.
   488	- Layout parity was a list of nouns (Codex). Chording, dead zones, diagonals, repeat, undo, duplicate, locking, starter layouts, per-app switching all at Launch.
   489	- Edit on phone could destroy content (Codex). Moved to 1.x with plain-field and revision rules.
   490	- Deployment matrix too wide to test (fresh, Codex). Targets iOS 18 and macOS 15, tested on 26.5 only, stated plainly.
   491	
   492	**Disagreed, with reasons**
   493	- *Codex: use mutual TLS 1.3 with certificates instead of a custom handshake.* Generating and importing self-signed identities on iOS without third-party code is heavy and easy to get wrong. Noise IK is a published, widely deployed protocol (WireGuard and WhatsApp use the Noise framework) built from three CryptoKit primitives, and its correctness can be checked against published test vectors. The risk is our own implementation; the vectors, fuzzing and code review address it.
   494	- *Codex: use a PAKE for code pairing.* CryptoKit has none, and adding one means third-party crypto. QR pairing carries a high-entropy secret and needs no PAKE; code comparison at 1.x uses a commit-then-reveal exchange and asks the user to compare on both screens.
   495	- *Codex: cut apps, Shortcuts, clipboard pull, manual address, keep awake and Ferry actions from Launch.* Hatim asked for the whole Mac from the phone, and these are among the cheapest features to build (`NSWorkspace`, the `shortcuts` tool, the pasteboard). They are also what separates Ferry from iKontroller. They stay, behind per-phone permissions.
   496	- *Codex: split Ferry Host into a sandboxed network broker and a privileged service over XPC.* Right for a public product, too heavy for this build. The decoder is bounded and fuzzed, and every command passes one policy check. The split is listed for the release phase.
   497	- *Codex: require Mac-side confirmation at first use of screen, clipboard, files, Shortcuts and power.* With per-phone permission switches granted at Allow time and the control pill naming what is in use, a second confirmation per feature adds friction for the owner without adding much safety. Kept as a possible setting.
   498	- *Codex: 10,000 fault-injection cycles and named Intel hardware.* The fault injector runs thousands of cycles in unit tests cheaply; on-device runs use the named cases in section 13. There is no Intel Mac to test on.
   499	- *Fresh reviewer: default Follow focus to Ask.* The automatic keyboard is the feature iKontroller's users asked for. The rules in KEY-4 (focus changes only, debounce, never reopen for the same field, per-app off) handle editors that keep a field focused. If the matrix shows a high false-open rate, the default changes (gate in section 13).
   500	
   501	### Round 2 (2026-10-10): Codex, a second fresh reviewer, Claude
   502	
   503	Raw reviews: `docs/reviews/round2-codex-final.md`, `docs/reviews/round2-fresh.md`. Codex's verdict: approve after listed changes; it accepted the recorded disagreements, some with conditions that are now met.
   504	
   505	**Accepted and changed**
   506	- Autocorrect backspaces could delete unrelated text after the Mac's caret moved (Codex, blocker). Typing epochs in KEY-1, typing safety cases in section 13.
   507	- Clipboard restore in the paste path was racy (Codex). Save all items, restore only if the change count is still Ferry's.
   508	- Secondary-channel tokens lacked lifecycle rules (Codex). Per-role, single-use, 10 s tokens bound to the phone key and the control handshake hash, role prologues, invalidation on close, lock, revocation and handoff.
   509	- The forward-secrecy claim was too broad for IK's first message (Codex). Section 9 now says exactly what the first message carries and that nothing secret is sent before the phone's first transport message.
   510	- Lock policy and permissions disagreed; Media had no permission; Power was one switch; no defaults (Codex). Permissions split and defaulted in PAIR-6, enforced in the locked state, fresh handshake after unlock.
   511	- Key code mapping underdefined (Codex). KEY-2 now defines the map, one path per grapheme cluster, modifier isolation, rebuild on input source change.
   512	- Missing quantified tests (Codex). Follow focus gate, security cases, seeded fault runs in section 13.
   513	- The XPC split appeared in the log but not in the release milestone (Codex). Added as a release gate with an independent crypto review.
   514	- Six-digit code pairing underspecified (Codex). PAIR-9 now names the commitment, transcript code, two-sided confirmation and abort.
   515	- Someone who photographed the QR could race the real phone, and the fingerprint on the Mac had nothing to compare with (fresh 2). A match code from the handshake hash on both screens; a reused token cancels a pending Allow; the pairing window is hidden from capture.
   516	- Ferry Host must act on nothing in the first handshake message (fresh 2). Allow, session replacement, channel attach and history wait for the first transport message.
   517	- Input makes the other permissions advisory (fresh 2). The Allow sheet says so, and Input is its own switch, so a media-only phone exists.
   518	- Keychain classes and intent sessions undefined (fresh 2). After-first-unlock on iOS, data-protection keychain on macOS if the personal team can provision it, a defined intent session in INT-1.
   519	- CryptoKit pitfalls for Noise (fresh 2, each checked by running Swift here). Listed in section 9 and tested.
   520	- The riskiest work came last; M3 overloaded; no checkpoint (fresh 2). Spikes first, M3 split, a daily-driver checkpoint, and a named list of what may slip.
   521	- Private interfaces used without a rule (fresh 2). HOST-10.
   522	- Local Network rules on macOS 15 and later; tests run from Terminal skip them (fresh 2, from Apple's TN3179). HOST-2, CONN-10, and exit runs launch Ferry Host as an app.
   523	- First-week gaps: the Mac idling to sleep mid-film, the free build expiring silently, the host's install location, the owner's name on public Wi-Fi (fresh 2). INT-5, INT-4, HOST-9, PAIR-1.
   524	- The sketch contradicted the PRD in pairing, Edit on phone, volume buttons, the first-run list, the pill and the missing locked state (fresh 2). Sketch redrawn to match v0.4.
   525	- *Fresh 2 suggested a listen-only event tap to tell local input from Ferry's.* Not needed: measured here, events posted at the session tap leave the hardware idle counter alone, and Ferry Host also compares that counter with its own injection times. The tap stays in reserve if a target only accepts HID-tap events.
   526	- My own: pairing finalises only after the phone's encrypted confirmation; the control pill shrinks to the mark between inputs so it does not cover a film; posted events reset the hardware idle counter at the HID tap but not at the session tap (measured), so Ferry posts at the session tap and checks against its own injection times; the Mac currently runs lid-closed on a 4K TV, which section 13 now uses.
   527	
   528	### Round 3 (2026-10-10): Codex sign-off, Claude
   529	
   530	Raw review: `docs/reviews/round3-codex.md`. Codex's verdict: approve after five fixes, all made here.
   531	- Tokens were said to travel in the first handshake message while that message must cause nothing. Every token now travels in the first transport message and is consumed only there; a reused token is a signal only from a separately authenticated session.
   532	- The locked-state whitelist was ambiguous. CONN-7 now lists each allowed command and its grant; output and brightness are refused while locked.
   533	- Section 7 still said "key fingerprint". Now the match code.
   534	- The provisioning check sat in both M0 and the spike; INT-5 had no milestone; intents lacked lock tests. Check moved to spike S, INT-5 to M3a, INT-4 and per-intent lock tests to M3b, with each intent's authentication rule in INT-1.
   535	- Sketch: forward delete added to the Keys page; Automation no longer claims to enable Lock; the Media grant is named "Media, sound and brightness".
   536	- My own read: the two-minute summary now describes the match code and the permission choice.
   537	
   538	**Approved by Claude as v1.0.** Every blocker from three rounds is resolved, every remaining disagreement is recorded with its reason, and the riskiest unknowns are scheduled as spike S before M0.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba docs/PRD.md | sed -n '330,392p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   330	- **Motion.** Structural moves on `(.22, .8, .2, 1)` over 0.34 s; feedback 0.15 s. Reduce Motion stops all of it.
   331	- **Calm.** Connection state only in the top band (phone) and the menu bar mark and pill (Mac). One pill per row. Secondary controls stay quiet.
   332	- **Copy.** Short declarative sentences; buttons say the action; no exclamation marks, no em-dashes, no "AI".
   333	- **Accessibility.** A visible ink focus ring; every icon button labelled; `sage` never carries text someone must read to act.
   334	
   335	Where Ferry goes past the contract:
   336	- **Night**, built only from tokens: ground `ink-2`, raised surfaces `ink`, text `paper`, quiet text `sage`, lines paper at 14 percent. Failures are paper text on a rust fill (contrast 5.5:1), because rust text on ink-2 is unreadable.
   337	- **The Ferry mark**: two small woven squares, the phone and the Mac, joined by one thread. Loom's thread language, its own shape, so Ferry is never mistaken for Loom.
   338	- **Key caps** get an ink edge at 45 percent, because tint-on-paper caps have almost no contrast.
   339	- **The connection dot** carries its state in its shape (solid, ring, rust diamond, pale for asleep) with a word when not good, so colour is never the only signal.
   340	- **iOS's own glass** shows on the system keyboard and sheets; Ferry's own bars and panels use Loom's glass.
   341	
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
   365	- **What IK protects, precisely.** The phone's first message is encrypted to the Mac's long-term key only: it can be replayed, and it would be readable by someone who later steals the Mac's private key. So it carries only the protocol version, role, phone name and model. Every token (the pairing token, the secondary-channel tokens) travels in the phone's first transport message instead, and is checked and consumed only there. Everything after the handshake has forward secrecy. Ferry Host acts on nothing in the first message: showing the Allow sheet, replacing an existing session from the same phone, attaching a secondary channel, writing history and sending anything secret all wait for the phone's first transport message, which a replayed first message cannot produce. So a replay costs nothing but a dropped connection.
   366	- **CryptoKit details**, each covered by a test: the ChaChaPoly nonce is 4 zero bytes then the 64-bit counter little-endian; messages carry ciphertext plus tag (never CryptoKit's combined form, which prepends the nonce); the protocol name is exactly 32 bytes, so the initial hash is the name itself; CryptoKit's HKDF with the chaining key as salt and empty info reproduces Noise's HKDF, including the empty input of Split; a low-order public key makes CryptoKit throw, which ends the handshake (not covered by the published vectors, so tested separately); the first decryption failure closes the connection; each Noise message on TCP has a 2-byte length prefix; no rekey, since every connection starts a new handshake.
   367	- **Prologue.** Every handshake's prologue is `ferry/1` plus the channel role (pair, control, video, bulk), so a handshake for one role can never be accepted as another.
   368	- **Pairing** uses the same handshake with the Mac key from the QR code; while the pairing window is open, Ferry Host accepts a pair-role handshake from a key it does not know yet. The token arrives in the phone's first transport message, is compared in constant time and consumed there; only then does the Allow sheet appear (PAIR-3).
   369	- **Channel binding.** Once the control session is live, Ferry Host issues one token per secondary channel (video, bulk): 32 random bytes bound to the phone's long-term key, the control handshake hash, the role and the protocol version, valid for 10 s and consumed atomically on use. The secondary handshake must come from the same phone key, and its first transport message must carry the token and the control session ID; the channel is attached only after that message checks out. Closing the control session, locking the Mac, revoking the phone and a handoff to another phone all invalidate outstanding tokens and close the secondary channels.
   370	- **Flooding.** Unauthenticated handshakes are limited to 10 per second overall and 3 per second per source address; failed pairing tokens back off exponentially, and the backoff survives a restart of Ferry Host.
   371	- **Limits.** Every frame type has a maximum size checked before allocation; unknown message types are rejected; the decoder is fuzzed.
   372	- **Policy.** Every command is checked against the phone's permissions (PAIR-6) and the Mac's lock state (CONN-7) in one place before it runs, including the commands allowed while locked.
   373	- **Request IDs** are scoped to one control session. A restart of Ferry Host ends every session, and the phone never resends a state-changing command on its own, so an old request cannot run again.
   374	
   375	**Wire schema.** A frame is `u32 length · u8 type · payload`, inside the Noise transport (frames over 65,519 bytes are split across Noise messages). Hot input (pointer, scroll, key, button, heartbeat) is compact binary with a sequence number and touch timestamp. Everything else is versioned JSON through Codable with request IDs. Session states: hello (versions and capabilities), active, paused, locked, closing. Each side sends a capability map (which controls work here) and the phone disables what is missing.
   376	
   377	**Input injection.** CGEvent through a private event source: pointer moves with deltas, buttons with click state, scroll in pixels with phases and momentum, keys by code with host-generated repeat, Unicode text events, media and brightness through system-defined events. Volume and output through Core Audio, after probing what the device exposes.
   378	
   379	**Focus watcher.** One Accessibility observer per front app, recreated on every app switch with an immediate query; debounced; calls time out; roles and subroles classified; secure fields excluded. Chrome and Electron apps may need their accessibility switched on; tested in the matrix.
   380	
   381	**Screen.** ScreenCaptureKit stream of the chosen display (or a region of it while zoomed), at most two frames in flight with the phone acknowledging each, frames dropped before encoding when the phone falls behind, a keyframe on request or after loss, parameter sets sent with every keyframe. The phone decodes into `AVSampleBufferDisplayLayer`.
   382	
   383	**Apps.** `NSWorkspace` for running and installed apps and their icons.
   384	
   385	**System.** Lock by the system lock shortcut, confirmed by reading the session state (`CGSessionCopyCurrentDictionary` carries `CGSSessionScreenIsLocked` only while locked; checked on this Mac 2026-10-10); display off by `pmset displaysleepnow`; sleep by the power management call; restart and shut down through System Events; keep awake by a power assertion; battery from power sources.
   386	
   387	**Shortcuts.** The `shortcuts` command line tool, run with an argument array (never a shell string), input and output through temporary files, a 60 s timeout and cancellation.
   388	
   389	**Local input wins.** Ferry Host watches seconds since the last hardware input event (`CGEventSource.secondsSinceLastEventType` on the HID state, which needs no extra permission; read on this Mac 2026-10-10) and pauses phone input for 2 s after local activity. Measured on this Mac: events posted at the HID tap reset the counters; events posted at the session tap that move the pointer reset the "any event" counter but none of the per-type counters (mouse moved, button down, drag, scroll, key down, modifier change). So Ferry Host posts at the session tap and watches only the per-type counters. (A first measurement with a zero-distance move missed the any-event reset; the M1 run caught it on 2026-10-10 when phone input paused itself.)
   390	
   391	**On the phone.** Paired Macs and keys in the Keychain; layouts as JSON in Documents; settings in `UserDefaults`.
   392	

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'wc -l FerryKit/Sources/FerryKit/Session/SecureChannel.swift FerryKit/Sources/FerryKit/Session/HeldInput.swift FerryKit/Sources/FerryKit/Text/TypingShadow.swift FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift FerryKit/Sources/FerryKit/Wire/*.swift FerryHost/Session/*.swift FerryHost/Input/*.swift FerryHost/System/Monitors.swift FerryHost/Focus/FocusWatcher.swift Ferry/Connection/*.swift Ferry/Modes/Pad.swift Ferry/Modes/Keyboard.swift' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     263 FerryKit/Sources/FerryKit/Session/SecureChannel.swift
      69 FerryKit/Sources/FerryKit/Session/HeldInput.swift
      96 FerryKit/Sources/FerryKit/Text/TypingShadow.swift
      94 FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift
      90 FerryKit/Sources/FerryKit/Wire/Bytes.swift
     310 FerryKit/Sources/FerryKit/Wire/Commands.swift
      88 FerryKit/Sources/FerryKit/Wire/Frame.swift
     161 FerryKit/Sources/FerryKit/Wire/Input.swift
      65 FerryKit/Sources/FerryKit/Wire/KeyCodes.swift
     234 FerryKit/Sources/FerryKit/Wire/Messages.swift
     227 FerryHost/Session/CommandRouter.swift
     291 FerryHost/Session/ControlSession.swift
     389 FerryHost/Session/HostCore.swift
     111 FerryHost/Session/HostServer.swift
      89 FerryHost/Session/Identity.swift
      65 FerryHost/Session/PairSession.swift
     138 FerryHost/Session/TrustStore.swift
     325 FerryHost/Input/Injector.swift
     100 FerryHost/Input/KeyboardLayoutMap.swift
     101 FerryHost/System/Monitors.swift
     136 FerryHost/Focus/FocusWatcher.swift
      73 Ferry/Connection/Discovery.swift
     362 Ferry/Connection/MacConnection.swift
     112 Ferry/Connection/PairingFlow.swift
      95 Ferry/Connection/Store.swift
     427 Ferry/Modes/Pad.swift
     230 Ferry/Modes/Keyboard.swift
    4741 total

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'for f in FerryKit/Sources/FerryKit/Session/SecureChannel.swift FerryKit/Sources/FerryKit/Session/HeldInput.swift FerryKit/Sources/FerryKit/Text/TypingShadow.swift FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift FerryKit/Sources/FerryKit/Wire/Bytes.swift FerryKit/Sources/FerryKit/Wire/Frame.swift FerryKit/Sources/FerryKit/Wire/Input.swift FerryKit/Sources/FerryKit/Wire/KeyCodes.swift; do echo "FILE:$f"; nl -ba "$f"; done' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FILE:FerryKit/Sources/FerryKit/Session/SecureChannel.swift
     1	import Foundation
     2	
     3	/// Facts about a finished handshake.
     4	public struct ChannelInfo: Sendable, Equatable {
     5	    /// The Noise handshake hash: channel binding and the source of the pairing match code.
     6	    public var handshakeHash: Data
     7	    /// The other device's long-term public key, as proven by the handshake.
     8	    public var remoteStaticKey: Data
     9	}
    10	
    11	public enum ChannelError: Error, Equatable, Sendable {
    12	    case handshakeTimeout
    13	    case handshakeFailed(String)
    14	    case rejectedPeer
    15	    case notReady
    16	    case closed
    17	    case protocolError(String)
    18	}
    19	
    20	/// A Noise IK channel over a byte link: handshake, then encrypted, framed messages.
    21	///
    22	/// The initiator (the phone) knows the responder's (the Mac's) public key in advance. All state lives on one
    23	/// serial queue; callbacks run on that queue, in order.
    24	public final class SecureChannel: @unchecked Sendable {
    25	    /// The initiator knows its role and the responder's key; the responder learns the role from the first
    26	    /// byte (a cleartext role tag that the prologue then binds, so a changed tag breaks the handshake).
    27	    public enum Side: Sendable { case initiator(role: ChannelRole, remoteStatic: Data), responder(allowed: Set<ChannelRole>) }
    28	
    29	    public struct Handlers: Sendable {
    30	        /// Responder only: decide whether a proven peer key may continue in this role (for example, is it paired?).
    31	        public var authorize: @Sendable (ChannelRole, Data) -> Bool
    32	        public var ready: @Sendable (ChannelInfo) -> Void
    33	        public var frame: @Sendable (Frame) -> Void
    34	        public var closed: @Sendable (Error?) -> Void
    35	
    36	        public init(authorize: @escaping @Sendable (ChannelRole, Data) -> Bool = { _, _ in true },
    37	                    ready: @escaping @Sendable (ChannelInfo) -> Void = { _ in },
    38	                    frame: @escaping @Sendable (Frame) -> Void = { _ in },
    39	                    closed: @escaping @Sendable (Error?) -> Void = { _ in }) {
    40	            self.authorize = authorize
    41	            self.ready = ready
    42	            self.frame = frame
    43	            self.closed = closed
    44	        }
    45	    }
    46	
    47	    /// Largest plaintext in one Noise message.
    48	    public static let maxNoisePlaintext = 65_519
    49	
    50	    private(set) public var role: ChannelRole?
    51	    private let link: ByteLink
    52	    private let localStatic: NoiseKeyPair
    53	    private let queue: DispatchQueue
    54	    private let side: Side
    55	    private let handshakeTimeout: TimeInterval
    56	
    57	    private var handshake: NoiseHandshake?
    58	    private var transport: NoiseTransport?
    59	    private var streamDecoder = NoiseStreamDecoder()
    60	    private var frameDecoder = FrameDecoder()
    61	    private var handlers = Handlers()
    62	    private var frameSink: (@Sendable (Frame) -> Void)?
    63	    private var buffered: [Frame] = []
    64	    private var finished = false
    65	    private(set) public var info: ChannelInfo?
    66	
    67	    public init(link: ByteLink, side: Side, localStatic: NoiseKeyPair,
    68	                handshakeTimeout: TimeInterval = 5, label: String = "ferry.channel") throws {
    69	        self.link = link
    70	        self.side = side
    71	        self.localStatic = localStatic
    72	        self.handshakeTimeout = handshakeTimeout
    73	        self.queue = DispatchQueue(label: label)
    74	        if case let .initiator(role, remoteStatic) = side {
    75	            self.role = role
    76	            handshake = try NoiseHandshake(pattern: .IK, role: .initiator, prologue: role.prologue,
    77	                                           localStatic: localStatic, remoteStatic: remoteStatic)
    78	        }
    79	    }
    80	
    81	    /// One-byte cleartext role tags sent before the handshake.
    82	    static let roleTags: [ChannelRole: UInt8] = [.pair: 1, .control: 2, .video: 3, .bulk: 4]
    83	
    84	    public func start(_ handlers: Handlers) {
    85	        queue.async { [self] in
    86	            self.handlers = handlers
    87	            link.start(
    88	                onReceive: { [weak self] data in
    89	                    guard let self else { return }
    90	                    self.queue.async { self.received(data) }
    91	                },
    92	                onClose: { [weak self] error in
    93	                    guard let self else { return }
    94	                    self.queue.async { self.end(error ?? ChannelError.closed) }
    95	                }
    96	            )
    97	            if case let .initiator(role, _) = side {
    98	                do {
    99	                    let msg1 = try handshake!.writeMessage(payload: Data())
   100	                    var out = Data([SecureChannel.roleTags[role]!])
   101	                    out.append(NoiseFramer.frame(msg1))
   102	                    link.send(out)
   103	                } catch {
   104	                    end(ChannelError.handshakeFailed("\(error)"))
   105	                    return
   106	                }
   107	            }
   108	            queue.asyncAfter(deadline: .now() + handshakeTimeout) { [weak self] in
   109	                guard let self, self.transport == nil, !self.finished else { return }
   110	                self.end(ChannelError.handshakeTimeout)
   111	            }
   112	        }
   113	    }
   114	
   115	    /// Sends a frame, splitting it across Noise messages when it is larger than one.
   116	    public func send(_ frame: Frame) {
   117	        queue.async { [self] in
   118	            guard !finished else { return }
   119	            guard transport != nil else { end(ChannelError.notReady); return }
   120	            let bytes = frame.encoded()
   121	            var offset = 0
   122	            do {
   123	                var out = Data()
   124	                while offset < bytes.count {
   125	                    let end = min(offset + SecureChannel.maxNoisePlaintext, bytes.count)
   126	                    let sealed = try transport!.seal(bytes.subdata(in: offset..<end))
   127	                    out.append(NoiseFramer.frame(sealed))
   128	                    offset = end
   129	                }
   130	                link.send(out)
   131	            } catch {
   132	                self.end(ChannelError.protocolError("seal: \(error)"))
   133	            }
   134	        }
   135	    }
   136	
   137	    public func close() {
   138	        queue.async { [self] in end(nil) }
   139	    }
   140	
   141	    /// Sends a frame, then closes once it is on its way.
   142	    public func send(_ frame: Frame, thenClose: Bool) {
   143	        send(frame)
   144	        if thenClose { queue.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.end(nil) } }
   145	    }
   146	
   147	    /// Routes frames (and the close) to a new owner. Frames that arrived before this call are delivered first,
   148	    /// so a hello sent right after the handshake is never lost.
   149	    public func attach(frames: @escaping @Sendable (Frame) -> Void, closed: @escaping @Sendable (Error?) -> Void) {
   150	        queue.async { [self] in
   151	            handlers.closed = closed
   152	            frameSink = frames
   153	            let early = buffered
   154	            buffered = []
   155	            early.forEach(frames)
   156	            if finished { closed(ChannelError.closed) }
   157	        }
   158	    }
   159	
   160	    private func received(_ data: Data) {
   161	        guard !finished else { return }
   162	        var data = data
   163	        if handshake == nil, transport == nil, case let .responder(allowed) = side {
   164	            // The first byte names the role; build the handshake with that role's prologue.
   165	            guard let tag = data.first,
   166	                  let role = SecureChannel.roleTags.first(where: { $0.value == tag })?.key,
   167	                  allowed.contains(role) else {
   168	                end(ChannelError.rejectedPeer)
   169	                return
   170	            }
   171	            data = data.dropFirst()
   172	            self.role = role
   173	            do {
   174	                handshake = try NoiseHandshake(pattern: .IK, role: .responder, prologue: role.prologue,
   175	                                               localStatic: localStatic, remoteStatic: nil)
   176	            } catch {
   177	                end(ChannelError.handshakeFailed("\(error)"))
   178	                return
   179	            }
   180	            if data.isEmpty { return }
   181	        }
   182	        let messages: [Data]
   183	        do {
   184	            messages = try streamDecoder.append(Data(data))
   185	        } catch {
   186	            end(ChannelError.protocolError("stream: \(error)"))
   187	            return
   188	        }
   189	        for message in messages {
   190	            guard !finished else { return }
   191	            if transport == nil {
   192	                handshakeMessage(message)
   193	            } else {
   194	                transportMessage(message)
   195	            }
   196	        }
   197	    }
   198	
   199	    private func handshakeMessage(_ message: Data) {
   200	        guard let hs = handshake else { return }
   201	        do {
   202	            _ = try hs.readMessage(message)
   203	            if case .responder = side {
   204	                guard let peer = hs.remoteStaticKey, let role, handlers.authorize(role, peer) else {
   205	                    handshake = hs
   206	                    end(ChannelError.rejectedPeer)
   207	                    return
   208	                }
   209	                let msg2 = try hs.writeMessage(payload: Data())
   210	                link.send(NoiseFramer.frame(msg2))
   211	            }
   212	            guard hs.isComplete, let peer = hs.remoteStaticKey else {
   213	                handshake = hs
   214	                end(ChannelError.handshakeFailed("incomplete"))
   215	                return
   216	            }
   217	            let hash = hs.handshakeHash
   218	            transport = try hs.finish()
   219	            handshake = nil
   220	            let info = ChannelInfo(handshakeHash: hash, remoteStaticKey: peer)
   221	            self.info = info
   222	            handlers.ready(info)
   223	        } catch {
   224	            end(ChannelError.handshakeFailed("\(error)"))
   225	        }
   226	    }
   227	
   228	    private func transportMessage(_ message: Data) {
   229	        do {
   230	            let plain = try transport!.open(message)
   231	            for frame in try frameDecoder.append(plain) {
   232	                if let frameSink { frameSink(frame) } else if buffered.count < 64 { buffered.append(frame) } else {
   233	                    end(ChannelError.protocolError("too many frames before attach"))
   234	                }
   235	                handlers.frame(frame)
   236	                if finished { return }
   237	            }
   238	        } catch {
   239	            end(ChannelError.protocolError("\(error)"))
   240	        }
   241	    }
   242	
   243	    private func end(_ error: Error?) {
   244	        guard !finished else { return }
   245	        finished = true
   246	        transport = nil
   247	        handshake = nil
   248	        link.close()
   249	        handlers.closed(error)
   250	        handlers = Handlers()
   251	    }
   252	}
   253	
   254	extension SecureChannel {
   255	    /// Encodes a JSON frame and sends it.
   256	    public func send<T: Encodable>(_ type: FrameType, json value: T) {
   257	        do {
   258	            send(Frame(type, try WireJSON.encode(value)))
   259	        } catch {
   260	            close()
   261	        }
   262	    }
   263	}
FILE:FerryKit/Sources/FerryKit/Session/HeldInput.swift
     1	import Foundation
     2	
     3	/// Tracks the keys and buttons one session holds down on the Mac, so nothing is ever left stuck (PRD CONN-4).
     4	///
     5	/// The host feeds it every input event and heartbeat; it reports what to press or release.
     6	public struct HeldInput: Sendable, Equatable {
     7	    public private(set) var keys: Set<UInt16> = []
     8	    public private(set) var buttons: Set<MouseButton> = []
     9	
    10	    public init() {}
    11	
    12	    public enum Change: Sendable, Equatable {
    13	        case pressKey(UInt16)
    14	        case releaseKey(UInt16)
    15	        case pressButton(MouseButton)
    16	        case releaseButton(MouseButton)
    17	    }
    18	
    19	    /// Records a key or button event the host is about to inject.
    20	    public mutating func note(_ event: InputEvent) {
    21	        switch event {
    22	        case let .key(code, down, _):
    23	            if down { keys.insert(code) } else { keys.remove(code) }
    24	        case let .button(b, down, _):
    25	            if down { buttons.insert(b) } else { buttons.remove(b) }
    26	        default:
    27	            break
    28	        }
    29	    }
    30	
    31	    /// Brings host state in line with the phone's heartbeat: releases what the phone no longer holds and
    32	    /// re-presses what it still holds after a stall.
    33	    public mutating func reconcile(heldKeys: [UInt16], heldButtons: [MouseButton]) -> [Change] {
    34	        let wantKeys = Set(heldKeys), wantButtons = Set(heldButtons)
    35	        var changes: [Change] = []
    36	        for k in keys.subtracting(wantKeys).sorted() { changes.append(.releaseKey(k)) }
    37	        for b in buttons.subtracting(wantButtons).sorted(by: { $0.rawValue < $1.rawValue }) { changes.append(.releaseButton(b)) }
    38	        for k in wantKeys.subtracting(keys).sorted() { changes.append(.pressKey(k)) }
    39	        for b in wantButtons.subtracting(buttons).sorted(by: { $0.rawValue < $1.rawValue }) { changes.append(.pressButton(b)) }
    40	        keys = wantKeys
    41	        buttons = wantButtons
    42	        return changes
    43	    }
    44	
    45	    /// Everything to release now: link lost, app backgrounded, Mac locked or control paused.
    46	    public mutating func releaseAll() -> [Change] {
    47	        let changes = keys.sorted().map(Change.releaseKey) + buttons.sorted(by: { $0.rawValue < $1.rawValue }).map(Change.releaseButton)
    48	        keys = []
    49	        buttons = []
    50	        return changes
    51	    }
    52	
    53	    public var isEmpty: Bool { keys.isEmpty && buttons.isEmpty }
    54	}
    55	
    56	/// Decides when a silent phone must have its input released.
    57	public struct HeartbeatWatch: Sendable {
    58	    public var timeout: TimeInterval
    59	    public private(set) var lastHeard: TimeInterval
    60	
    61	    public init(timeout: TimeInterval = 1.0, now: TimeInterval) {
    62	        self.timeout = timeout
    63	        self.lastHeard = now
    64	    }
    65	
    66	    public mutating func heard(at now: TimeInterval) { lastHeard = now }
    67	
    68	    public func isSilent(at now: TimeInterval) -> Bool { now - lastHeard > timeout }
    69	}
FILE:FerryKit/Sources/FerryKit/Text/TypingShadow.swift
     1	import Foundation
     2	
     3	/// One typing edit for the Mac: delete characters Ferry typed earlier in this epoch, then insert text.
     4	public struct TextEdit: Sendable, Equatable {
     5	    public var epoch: UInt32
     6	    public var delete: Int
     7	    public var insert: String
     8	
     9	    public init(epoch: UInt32, delete: Int, insert: String) {
    10	        self.epoch = epoch
    11	        self.delete = delete
    12	        self.insert = insert
    13	    }
    14	
    15	    public var inputEvent: InputEvent { .text(epoch: epoch, delete: UInt16(clamping: delete), insert: insert) }
    16	}
    17	
    18	/// The phone's record of what Ferry typed in the current typing epoch (PRD KEY-1).
    19	///
    20	/// The phone's hidden text field always holds exactly `text`. Whenever the field changes (and no text is still
    21	/// being composed), `update(to:)` turns the change into edits: backspaces for what changed at the end, then the
    22	/// new characters. Deletes never reach past the start of the epoch, and in fields that do not report their
    23	/// selection, never past the start of the current word.
    24	public struct TypingShadow: Sendable, Equatable {
    25	    public private(set) var epoch: UInt32
    26	    public private(set) var text: String = ""
    27	    /// Set when the focused Mac field does not report its selection.
    28	    public var limitToCurrentWord: Bool
    29	
    30	    public init(epoch: UInt32 = 0, limitToCurrentWord: Bool = false) {
    31	        self.epoch = epoch
    32	        self.limitToCurrentWord = limitToCurrentWord
    33	    }
    34	
    35	    /// Starts a new epoch: the Mac's caret may have moved, so nothing typed before may be deleted.
    36	    public mutating func reset(epoch: UInt32) {
    37	        self.epoch = epoch
    38	        text = ""
    39	    }
    40	
    41	    /// Records a change the phone already sent another way (an explicit backspace key), without emitting edits.
    42	    public mutating func adopt(_ newText: String) {
    43	        text = newText
    44	    }
    45	
    46	    /// How many characters at the end of `text` may still be deleted.
    47	    public var deletableCount: Int {
    48	        guard limitToCurrentWord else { return text.count }
    49	        var n = 0
    50	        for ch in text.reversed() {
    51	            if ch.isWhitespace || ch.isNewline { break }
    52	            n += 1
    53	        }
    54	        return n
    55	    }
    56	
    57	    /// The field now reads `newText`. Returns the edits to send, in order (long inserts are split).
    58	    public mutating func update(to newText: String) -> [TextEdit] {
    59	        guard newText != text else { return [] }
    60	        let old = Array(text), new = Array(newText)
    61	        var p = 0
    62	        while p < old.count, p < new.count, old[p] == new[p] { p += 1 }
    63	        var delete = old.count - p
    64	        var insert = String(new[p...])
    65	        if delete > deletableCount {
    66	            // Would delete text that may not be Ferry's: send the new characters without deleting.
    67	            delete = 0
    68	            insert = String(new[p...])
    69	        }
    70	        text = newText
    71	        return TypingShadow.split(epoch: epoch, delete: delete, insert: insert)
    72	    }
    73	
    74	    /// Splits an insert into pieces that fit one input frame, on character boundaries.
    75	    static func split(epoch: UInt32, delete: Int, insert: String) -> [TextEdit] {
    76	        var edits: [TextEdit] = []
    77	        var current = ""
    78	        var bytes = 0
    79	        var first = true
    80	        for ch in insert {
    81	            let n = String(ch).utf8.count
    82	            if bytes + n > InputMessage.maxTextBytes, !current.isEmpty {
    83	                edits.append(TextEdit(epoch: epoch, delete: first ? delete : 0, insert: current))
    84	                first = false
    85	                current = ""
    86	                bytes = 0
    87	            }
    88	            current.append(ch)
    89	            bytes += n
    90	        }
    91	        if !current.isEmpty || first {
    92	            edits.append(TextEdit(epoch: epoch, delete: first ? delete : 0, insert: current))
    93	        }
    94	        return edits.filter { $0.delete > 0 || !$0.insert.isEmpty }
    95	    }
    96	}
FILE:FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift
     1	import Foundation
     2	import CryptoKit
     3	
     4	/// The host's rules for one-time pairing tokens (PRD PAIR-2, PAIR-3).
     5	///
     6	/// A token is shown in the QR code, works once, expires after `lifetime`, and is compared in constant time.
     7	public struct PairingWindow: Sendable {
     8	    public enum Check: Sendable, Equatable {
     9	        /// Valid and now consumed: show the Allow sheet.
    10	        case accepted
    11	        /// This window's token was already used by someone: cancel any pending Allow and warn.
    12	        case reused
    13	        case expired
    14	        case wrong
    15	        case closed
    16	    }
    17	
    18	    public let token: Data
    19	    public let openedAt: TimeInterval
    20	    public let lifetime: TimeInterval
    21	    public private(set) var consumed = false
    22	    public private(set) var isOpen = true
    23	
    24	    public init(now: TimeInterval, lifetime: TimeInterval = 120, token: Data? = nil) {
    25	        self.token = token ?? PairingWindow.randomToken()
    26	        self.openedAt = now
    27	        self.lifetime = lifetime
    28	    }
    29	
    30	    public static func randomToken() -> Data {
    31	        Data(SymmetricKey(size: .bits128).withUnsafeBytes { Array($0) })
    32	    }
    33	
    34	    public func isExpired(at now: TimeInterval) -> Bool { now - openedAt > lifetime }
    35	
    36	    /// Checks a token from a phone's first transport message and consumes it if valid.
    37	    public mutating func check(_ presented: Data, at now: TimeInterval) -> Check {
    38	        guard isOpen else { return .closed }
    39	        guard !isExpired(at: now) else { return .expired }
    40	        guard PairingWindow.constantTimeEqual(presented, token) else { return .wrong }
    41	        if consumed { return .reused }
    42	        consumed = true
    43	        return .accepted
    44	    }
    45	
    46	    public mutating func close() { isOpen = false }
    47	
    48	    public static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
    49	        guard a.count == b.count else { return false }
    50	        var diff: UInt8 = 0
    51	        for (x, y) in zip(a, b) { diff |= x ^ y }
    52	        return diff == 0
    53	    }
    54	}
    55	
    56	/// Exponential backoff for wrong pairing tokens, persisted by the host across restarts.
    57	public struct PairingBackoff: Codable, Sendable, Equatable {
    58	    public private(set) var failures = 0
    59	    public private(set) var blockedUntil: TimeInterval = 0
    60	
    61	    public init() {}
    62	
    63	    public func isBlocked(at now: TimeInterval) -> Bool { now < blockedUntil }
    64	
    65	    public mutating func failed(at now: TimeInterval) {
    66	        failures += 1
    67	        let delay = min(300, pow(2, Double(failures - 1)))
    68	        blockedUntil = now + delay
    69	    }
    70	
    71	    public mutating func succeeded() {
    72	        failures = 0
    73	        blockedUntil = 0
    74	    }
    75	}
    76	
    77	/// Limits unauthenticated handshakes: 10 per second overall, 3 per second per source (PRD section 9).
    78	public struct HandshakeLimiter: Sendable {
    79	    private var recent: [(time: TimeInterval, source: String)] = []
    80	    public let overall: Int
    81	    public let perSource: Int
    82	
    83	    public init(overall: Int = 10, perSource: Int = 3) {
    84	        self.overall = overall
    85	        self.perSource = perSource
    86	    }
    87	
    88	    public mutating func allow(source: String, at now: TimeInterval) -> Bool {
    89	        recent.removeAll { now - $0.time >= 1 }
    90	        guard recent.count < overall, recent.filter({ $0.source == source }).count < perSource else { return false }
    91	        recent.append((now, source))
    92	        return true
    93	    }
    94	}
FILE:FerryKit/Sources/FerryKit/Wire/Bytes.swift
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
FILE:FerryKit/Sources/FerryKit/Wire/Frame.swift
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
    69	
    70	    public init() {}
    71	
    72	    public mutating func append(_ bytes: Data) throws -> [Frame] {
    73	        buffer.append(bytes)
    74	        var frames: [Frame] = []
    75	        while buffer.count >= Frame.headerSize {
    76	            var r = ByteReader(buffer.prefix(Frame.headerSize))
    77	            let length = Int(try r.u32())
    78	            let rawType = try r.u8()
    79	            guard let type = FrameType(rawValue: rawType) else { throw WireError.unknownFrameType(rawType) }
    80	            guard length <= type.maxPayload else { throw WireError.frameTooLarge(type: rawType, length: length) }
    81	            guard buffer.count >= Frame.headerSize + length else { break }
    82	            let start = buffer.startIndex + Frame.headerSize
    83	            frames.append(Frame(type, Data(buffer[start..<(start + length)])))
    84	            buffer = Data(buffer[(start + length)...])
    85	        }
    86	        return frames
    87	    }
    88	}
FILE:FerryKit/Sources/FerryKit/Wire/Input.swift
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
FILE:FerryKit/Sources/FerryKit/Wire/KeyCodes.swift
     1	import Foundation
     2	
     3	/// Mac virtual key codes (the physical key positions from Carbon's `Events.h`), shared by the phone and the host.
     4	public enum KeyCode {
     5	    public static let a: UInt16 = 0x00, s: UInt16 = 0x01, d: UInt16 = 0x02, f: UInt16 = 0x03, h: UInt16 = 0x04
     6	    public static let g: UInt16 = 0x05, z: UInt16 = 0x06, x: UInt16 = 0x07, c: UInt16 = 0x08, v: UInt16 = 0x09
     7	    public static let b: UInt16 = 0x0B, q: UInt16 = 0x0C, w: UInt16 = 0x0D, e: UInt16 = 0x0E, r: UInt16 = 0x0F
     8	    public static let y: UInt16 = 0x10, t: UInt16 = 0x11, one: UInt16 = 0x12, two: UInt16 = 0x13, three: UInt16 = 0x14
     9	    public static let four: UInt16 = 0x15, six: UInt16 = 0x16, five: UInt16 = 0x17, equal: UInt16 = 0x18, nine: UInt16 = 0x19
    10	    public static let seven: UInt16 = 0x1A, minus: UInt16 = 0x1B, eight: UInt16 = 0x1C, zero: UInt16 = 0x1D
    11	    public static let rightBracket: UInt16 = 0x1E, o: UInt16 = 0x1F, u: UInt16 = 0x20, leftBracket: UInt16 = 0x21
    12	    public static let i: UInt16 = 0x22, p: UInt16 = 0x23, l: UInt16 = 0x25, j: UInt16 = 0x26, quote: UInt16 = 0x27
    13	    public static let k: UInt16 = 0x28, semicolon: UInt16 = 0x29, backslash: UInt16 = 0x2A, comma: UInt16 = 0x2B
    14	    public static let slash: UInt16 = 0x2C, n: UInt16 = 0x2D, m: UInt16 = 0x2E, period: UInt16 = 0x2F, grave: UInt16 = 0x32
    15	
    16	    public static let returnKey: UInt16 = 0x24, tab: UInt16 = 0x30, space: UInt16 = 0x31, delete: UInt16 = 0x33
    17	    public static let escape: UInt16 = 0x35, command: UInt16 = 0x37, shift: UInt16 = 0x38, capsLock: UInt16 = 0x39
    18	    public static let option: UInt16 = 0x3A, control: UInt16 = 0x3B, rightCommand: UInt16 = 0x36, rightShift: UInt16 = 0x3C
    19	    public static let rightOption: UInt16 = 0x3D, rightControl: UInt16 = 0x3E, function: UInt16 = 0x3F
    20	    public static let forwardDelete: UInt16 = 0x75, home: UInt16 = 0x73, end: UInt16 = 0x77
    21	    public static let pageUp: UInt16 = 0x74, pageDown: UInt16 = 0x79
    22	    public static let left: UInt16 = 0x7B, right: UInt16 = 0x7C, down: UInt16 = 0x7D, up: UInt16 = 0x7E
    23	
    24	    public static let f1: UInt16 = 0x7A, f2: UInt16 = 0x78, f3: UInt16 = 0x63, f4: UInt16 = 0x76, f5: UInt16 = 0x60
    25	    public static let f6: UInt16 = 0x61, f7: UInt16 = 0x62, f8: UInt16 = 0x64, f9: UInt16 = 0x65, f10: UInt16 = 0x6D
    26	    public static let f11: UInt16 = 0x67, f12: UInt16 = 0x6F
    27	
    28	    public static let functionKeys: [UInt16] = [f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12]
    29	
    30	    /// Keys that move the caret or leave a field: pressing one from the phone ends the typing epoch.
    31	    public static let navigation: Set<UInt16> = [returnKey, tab, escape, left, right, up, down, home, end, pageUp, pageDown]
    32	
    33	    /// Modifier key codes and the modifier each one holds.
    34	    public static let modifiers: [UInt16: ModifierKeys] = [
    35	        command: .command, rightCommand: .command, shift: .shift, rightShift: .shift,
    36	        option: .option, rightOption: .option, control: .control, rightControl: .control, function: .function,
    37	    ]
    38	
    39	    /// A short label for a key code, for layout buttons and the key row.
    40	    public static func label(for code: UInt16) -> String {
    41	        if let s = labels[code] { return s }
    42	        return String(format: "key %02X", code)
    43	    }
    44	
    45	    static let labels: [UInt16: String] = {
    46	        var out: [UInt16: String] = [
    47	            returnKey: "return", tab: "tab", space: "space", delete: "delete", escape: "esc",
    48	            command: "⌘", rightCommand: "⌘", shift: "⇧", rightShift: "⇧", option: "⌥", rightOption: "⌥",
    49	            control: "⌃", rightControl: "⌃", function: "fn", capsLock: "caps", forwardDelete: "⌦",
    50	            home: "home", end: "end", pageUp: "pg up", pageDown: "pg dn", left: "←", right: "→", up: "↑", down: "↓",
    51	            minus: "-", equal: "=", leftBracket: "[", rightBracket: "]", backslash: "\\", semicolon: ";",
    52	            quote: "'", comma: ",", period: ".", slash: "/", grave: "`",
    53	        ]
    54	        let letters: [(UInt16, String)] = [
    55	            (a, "A"), (b, "B"), (c, "C"), (d, "D"), (e, "E"), (f, "F"), (g, "G"), (h, "H"), (i, "I"), (j, "J"),
    56	            (k, "K"), (l, "L"), (m, "M"), (n, "N"), (o, "O"), (p, "P"), (q, "Q"), (r, "R"), (s, "S"), (t, "T"),
    57	            (u, "U"), (v, "V"), (w, "W"), (x, "X"), (y, "Y"), (z, "Z"),
    58	            (zero, "0"), (one, "1"), (two, "2"), (three, "3"), (four, "4"), (five, "5"), (six, "6"),
    59	            (seven, "7"), (eight, "8"), (nine, "9"),
    60	        ]
    61	        for (code, s) in letters { out[code] = s }
    62	        for (n, code) in functionKeys.enumerated() { out[code] = "F\(n + 1)" }
    63	        return out
    64	    }()
    65	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'nl -ba FerryKit/Sources/FerryKit/Text/TypingShadow.swift
nl -ba FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift
nl -ba FerryKit/Sources/FerryKit/Wire/Bytes.swift' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	
     3	/// One typing edit for the Mac: delete characters Ferry typed earlier in this epoch, then insert text.
     4	public struct TextEdit: Sendable, Equatable {
     5	    public var epoch: UInt32
     6	    public var delete: Int
     7	    public var insert: String
     8	
     9	    public init(epoch: UInt32, delete: Int, insert: String) {
    10	        self.epoch = epoch
    11	        self.delete = delete
    12	        self.insert = insert
    13	    }
    14	
    15	    public var inputEvent: InputEvent { .text(epoch: epoch, delete: UInt16(clamping: delete), insert: insert) }
    16	}
    17	
    18	/// The phone's record of what Ferry typed in the current typing epoch (PRD KEY-1).
    19	///
    20	/// The phone's hidden text field always holds exactly `text`. Whenever the field changes (and no text is still
    21	/// being composed), `update(to:)` turns the change into edits: backspaces for what changed at the end, then the
    22	/// new characters. Deletes never reach past the start of the epoch, and in fields that do not report their
    23	/// selection, never past the start of the current word.
    24	public struct TypingShadow: Sendable, Equatable {
    25	    public private(set) var epoch: UInt32
    26	    public private(set) var text: String = ""
    27	    /// Set when the focused Mac field does not report its selection.
    28	    public var limitToCurrentWord: Bool
    29	
    30	    public init(epoch: UInt32 = 0, limitToCurrentWord: Bool = false) {
    31	        self.epoch = epoch
    32	        self.limitToCurrentWord = limitToCurrentWord
    33	    }
    34	
    35	    /// Starts a new epoch: the Mac's caret may have moved, so nothing typed before may be deleted.
    36	    public mutating func reset(epoch: UInt32) {
    37	        self.epoch = epoch
    38	        text = ""
    39	    }
    40	
    41	    /// Records a change the phone already sent another way (an explicit backspace key), without emitting edits.
    42	    public mutating func adopt(_ newText: String) {
    43	        text = newText
    44	    }
    45	
    46	    /// How many characters at the end of `text` may still be deleted.
    47	    public var deletableCount: Int {
    48	        guard limitToCurrentWord else { return text.count }
    49	        var n = 0
    50	        for ch in text.reversed() {
    51	            if ch.isWhitespace || ch.isNewline { break }
    52	            n += 1
    53	        }
    54	        return n
    55	    }
    56	
    57	    /// The field now reads `newText`. Returns the edits to send, in order (long inserts are split).
    58	    public mutating func update(to newText: String) -> [TextEdit] {
    59	        guard newText != text else { return [] }
    60	        let old = Array(text), new = Array(newText)
    61	        var p = 0
    62	        while p < old.count, p < new.count, old[p] == new[p] { p += 1 }
    63	        var delete = old.count - p
    64	        var insert = String(new[p...])
    65	        if delete > deletableCount {
    66	            // Would delete text that may not be Ferry's: send the new characters without deleting.
    67	            delete = 0
    68	            insert = String(new[p...])
    69	        }
    70	        text = newText
    71	        return TypingShadow.split(epoch: epoch, delete: delete, insert: insert)
    72	    }
    73	
    74	    /// Splits an insert into pieces that fit one input frame, on character boundaries.
    75	    static func split(epoch: UInt32, delete: Int, insert: String) -> [TextEdit] {
    76	        var edits: [TextEdit] = []
    77	        var current = ""
    78	        var bytes = 0
    79	        var first = true
    80	        for ch in insert {
    81	            let n = String(ch).utf8.count
    82	            if bytes + n > InputMessage.maxTextBytes, !current.isEmpty {
    83	                edits.append(TextEdit(epoch: epoch, delete: first ? delete : 0, insert: current))
    84	                first = false
    85	                current = ""
    86	                bytes = 0
    87	            }
    88	            current.append(ch)
    89	            bytes += n
    90	        }
    91	        if !current.isEmpty || first {
    92	            edits.append(TextEdit(epoch: epoch, delete: first ? delete : 0, insert: current))
    93	        }
    94	        return edits.filter { $0.delete > 0 || !$0.insert.isEmpty }
    95	    }
    96	}
     1	import Foundation
     2	import CryptoKit
     3	
     4	/// The host's rules for one-time pairing tokens (PRD PAIR-2, PAIR-3).
     5	///
     6	/// A token is shown in the QR code, works once, expires after `lifetime`, and is compared in constant time.
     7	public struct PairingWindow: Sendable {
     8	    public enum Check: Sendable, Equatable {
     9	        /// Valid and now consumed: show the Allow sheet.
    10	        case accepted
    11	        /// This window's token was already used by someone: cancel any pending Allow and warn.
    12	        case reused
    13	        case expired
    14	        case wrong
    15	        case closed
    16	    }
    17	
    18	    public let token: Data
    19	    public let openedAt: TimeInterval
    20	    public let lifetime: TimeInterval
    21	    public private(set) var consumed = false
    22	    public private(set) var isOpen = true
    23	
    24	    public init(now: TimeInterval, lifetime: TimeInterval = 120, token: Data? = nil) {
    25	        self.token = token ?? PairingWindow.randomToken()
    26	        self.openedAt = now
    27	        self.lifetime = lifetime
    28	    }
    29	
    30	    public static func randomToken() -> Data {
    31	        Data(SymmetricKey(size: .bits128).withUnsafeBytes { Array($0) })
    32	    }
    33	
    34	    public func isExpired(at now: TimeInterval) -> Bool { now - openedAt > lifetime }
    35	
    36	    /// Checks a token from a phone's first transport message and consumes it if valid.
    37	    public mutating func check(_ presented: Data, at now: TimeInterval) -> Check {
    38	        guard isOpen else { return .closed }
    39	        guard !isExpired(at: now) else { return .expired }
    40	        guard PairingWindow.constantTimeEqual(presented, token) else { return .wrong }
    41	        if consumed { return .reused }
    42	        consumed = true
    43	        return .accepted
    44	    }
    45	
    46	    public mutating func close() { isOpen = false }
    47	
    48	    public static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
    49	        guard a.count == b.count else { return false }
    50	        var diff: UInt8 = 0
    51	        for (x, y) in zip(a, b) { diff |= x ^ y }
    52	        return diff == 0
    53	    }
    54	}
    55	
    56	/// Exponential backoff for wrong pairing tokens, persisted by the host across restarts.
    57	public struct PairingBackoff: Codable, Sendable, Equatable {
    58	    public private(set) var failures = 0
    59	    public private(set) var blockedUntil: TimeInterval = 0
    60	
    61	    public init() {}
    62	
    63	    public func isBlocked(at now: TimeInterval) -> Bool { now < blockedUntil }
    64	
    65	    public mutating func failed(at now: TimeInterval) {
    66	        failures += 1
    67	        let delay = min(300, pow(2, Double(failures - 1)))
    68	        blockedUntil = now + delay
    69	    }
    70	
    71	    public mutating func succeeded() {
    72	        failures = 0
    73	        blockedUntil = 0
    74	    }
    75	}
    76	
    77	/// Limits unauthenticated handshakes: 10 per second overall, 3 per second per source (PRD section 9).
    78	public struct HandshakeLimiter: Sendable {
    79	    private var recent: [(time: TimeInterval, source: String)] = []
    80	    public let overall: Int
    81	    public let perSource: Int
    82	
    83	    public init(overall: Int = 10, perSource: Int = 3) {
    84	        self.overall = overall
    85	        self.perSource = perSource
    86	    }
    87	
    88	    public mutating func allow(source: String, at now: TimeInterval) -> Bool {
    89	        recent.removeAll { now - $0.time >= 1 }
    90	        guard recent.count < overall, recent.filter({ $0.source == source }).count < perSource else { return false }
    91	        recent.append((now, source))
    92	        return true
    93	    }
    94	}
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
/bin/zsh -lc 'nl -ba FerryKit/Sources/FerryKit/Wire/Commands.swift
nl -ba FerryKit/Sources/FerryKit/Wire/Messages.swift' in /Users/hatim/Desktop/ferry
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
    44	    // Keyboard
    45	    case keyboardClosed(fieldID: String)
    46	    // Screen
    47	    case startScreen(ScreenRequest)
    48	    case updateScreen(ScreenRequest)
    49	    case stopScreen
    50	    case requestKeyframe
    51	    // Session
    52	    case takeOver
    53	
    54	    /// Commands that change something on the Mac; the phone never resends these after a reconnect.
    55	    public var changesState: Bool {
    56	        switch self {
    57	        case .getVolume, .listOutputDevices, .nowPlaying, .listRunningApps, .listInstalledApps, .appIcon, .systemStatus,
    58	             .listShortcuts, .copyFromMac, .requestKeyframe:
    59	            false
    60	        default:
    61	            true
    62	        }
    63	    }
    64	
    65	    /// The permission this command needs (PRD PAIR-6).
    66	    public var requiredPermission: Permissions {
    67	        switch self {
    68	        case .media, .getVolume, .setVolume, .stepVolume, .setMuted, .setOutputDevice, .listOutputDevices, .stepBrightness, .nowPlaying:
    69	            .media
    70	        case .listRunningApps, .listInstalledApps, .activateApp, .hideApp, .quitApp, .forceQuitApp, .launchApp, .appIcon, .openURL:
    71	            .apps
    72	        case .power(let a):
    73	            switch a {
    74	            case .lock, .displayOff: .lockAndDisplay
    75	            case .sleep: .sleep
    76	            case .restart, .shutDown: .restart
    77	            }
    78	        case .keepAwake: .sleep
    79	        case .systemStatus, .cancel, .takeOver, .keyboardClosed: []
    80	        case .listShortcuts, .runShortcut: .shortcuts
    81	        case .pasteToMac, .copyFromMac: .clipboard
    82	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe: .screen
    83	        }
    84	    }
    85	
    86	    /// Allowed while the Mac is locked (PRD CONN-7), still subject to `requiredPermission`.
    87	    public var allowedWhileLocked: Bool {
    88	        switch self {
    89	        case .media, .getVolume, .setVolume, .stepVolume, .setMuted, .systemStatus, .cancel:
    90	            true
    91	        case .power(let a):
    92	            a == .displayOff || a == .sleep
    93	        default:
    94	            false
    95	        }
    96	    }
    97	}
    98	
    99	public struct CommandEnvelope: Codable, Sendable, Equatable {
   100	    public var id: UInt32
   101	    public var command: Command
   102	    public init(id: UInt32, command: Command) { self.id = id; self.command = command }
   103	}
   104	
   105	public enum ClipboardItem: Codable, Sendable, Equatable {
   106	    case text(String)
   107	    case url(String)
   108	    case png(Data)
   109	}
   110	
   111	/// What the phone wants from the screen stream.
   112	public struct ScreenRequest: Codable, Sendable, Equatable {
   113	    public var display: UInt32
   114	    /// Region of the display to capture, normalised 0...1 (full screen when nil). Used for zoom.
   115	    public var region: NormalizedRect?
   116	    public var maxWidth: Int
   117	    public var maxHeight: Int
   118	    public var quality: Quality
   119	    public enum Quality: String, Codable, Sendable { case automatic, saver, balanced, sharp }
   120	
   121	    public init(display: UInt32, region: NormalizedRect? = nil, maxWidth: Int, maxHeight: Int, quality: Quality = .automatic) {
   122	        self.display = display; self.region = region; self.maxWidth = maxWidth; self.maxHeight = maxHeight; self.quality = quality
   123	    }
   124	}
   125	
   126	public struct NormalizedRect: Codable, Sendable, Equatable {
   127	    public var x: Double, y: Double, width: Double, height: Double
   128	    public init(x: Double, y: Double, width: Double, height: Double) {
   129	        self.x = x; self.y = y; self.width = width; self.height = height
   130	    }
   131	}
   132	
   133	// MARK: - Replies
   134	
   135	public struct RunningApp: Codable, Sendable, Equatable, Identifiable {
   136	    public var bundleID: String
   137	    public var name: String
   138	    public var isFrontmost: Bool
   139	    public var isHidden: Bool
   140	    public var windowCount: Int
   141	    public var id: String { bundleID }
   142	    public init(bundleID: String, name: String, isFrontmost: Bool, isHidden: Bool, windowCount: Int) {
   143	        self.bundleID = bundleID; self.name = name; self.isFrontmost = isFrontmost; self.isHidden = isHidden; self.windowCount = windowCount
   144	    }
   145	}
   146	
   147	public struct InstalledApp: Codable, Sendable, Equatable, Identifiable {
   148	    public var bundleID: String
   149	    public var name: String
   150	    public var id: String { bundleID }
   151	    public init(bundleID: String, name: String) { self.bundleID = bundleID; self.name = name }
   152	}
   153	
   154	public struct OutputDevice: Codable, Sendable, Equatable, Identifiable {
   155	    public var id: UInt32
   156	    public var name: String
   157	    public var isDefault: Bool
   158	    public var hasVolume: Bool
   159	    public init(id: UInt32, name: String, isDefault: Bool, hasVolume: Bool) {
   160	        self.id = id; self.name = name; self.isDefault = isDefault; self.hasVolume = hasVolume
   161	    }
   162	}
   163	
   164	public struct ShortcutInfo: Codable, Sendable, Equatable, Identifiable {
   165	    public var id: String
   166	    public var name: String
   167	    public init(id: String, name: String) { self.id = id; self.name = name }
   168	}
   169	
   170	public struct SystemStatus: Codable, Sendable, Equatable {
   171	    public var batteryPercent: Int?
   172	    public var charging: Bool?
   173	    public var onPower: Bool
   174	    public var keepingAwake: Bool
   175	    public var osVersion: String
   176	    public var model: String
   177	    public init(batteryPercent: Int?, charging: Bool?, onPower: Bool, keepingAwake: Bool, osVersion: String, model: String) {
   178	        self.batteryPercent = batteryPercent; self.charging = charging; self.onPower = onPower
   179	        self.keepingAwake = keepingAwake; self.osVersion = osVersion; self.model = model
   180	    }
   181	}
   182	
   183	public struct NowPlaying: Codable, Sendable, Equatable {
   184	    public var app: String
   185	    public var title: String
   186	    public var artist: String
   187	    public var isPlaying: Bool
   188	    public var artwork: Data?
   189	    public init(app: String, title: String, artist: String, isPlaying: Bool, artwork: Data?) {
   190	        self.app = app; self.title = title; self.artist = artist; self.isPlaying = isPlaying; self.artwork = artwork
   191	    }
   192	}
   193	
   194	public struct VolumeState: Codable, Sendable, Equatable {
   195	    /// 0...1, nil when this output has no software volume.
   196	    public var level: Float?
   197	    public var muted: Bool?
   198	    public var deviceName: String
   199	    public init(level: Float?, muted: Bool?, deviceName: String) { self.level = level; self.muted = muted; self.deviceName = deviceName }
   200	}
   201	
   202	/// Why a command did not happen, in words the phone can show.
   203	public struct CommandFailure: Codable, Sendable, Equatable, Error {
   204	    public enum Kind: String, Codable, Sendable {
   205	        case notPermitted, locked, unsupported, permissionMissing, notFound, timedOut, cancelled, failed, busy
   206	    }
   207	    public var kind: Kind
   208	    public var message: String
   209	    public init(_ kind: Kind, _ message: String) { self.kind = kind; self.message = message }
   210	}
   211	
   212	public enum ReplyValue: Codable, Sendable, Equatable {
   213	    case done
   214	    case runningApps([RunningApp])
   215	    case installedApps([InstalledApp])
   216	    case outputDevices([OutputDevice])
   217	    case icon(Data)
   218	    case shortcuts([ShortcutInfo])
   219	    case shortcutOutput(String)
   220	    case clipboard(ClipboardItem?)
   221	    case systemStatus(SystemStatus)
   222	    case nowPlaying(NowPlaying?)
   223	    case volume(VolumeState)
   224	    case screenStarted(channelToken: Data)
   225	}
   226	
   227	public struct Reply: Codable, Sendable, Equatable {
   228	    public var id: UInt32
   229	    public var result: Result<ReplyValue, CommandFailure>
   230	
   231	    public init(id: UInt32, result: Result<ReplyValue, CommandFailure>) { self.id = id; self.result = result }
   232	
   233	    private enum CodingKeys: String, CodingKey { case id, value, failure }
   234	
   235	    public init(from decoder: Decoder) throws {
   236	        let c = try decoder.container(keyedBy: CodingKeys.self)
   237	        id = try c.decode(UInt32.self, forKey: .id)
   238	        if let f = try c.decodeIfPresent(CommandFailure.self, forKey: .failure) {
   239	            result = .failure(f)
   240	        } else {
   241	            result = .success(try c.decode(ReplyValue.self, forKey: .value))
   242	        }
   243	    }
   244	
   245	    public func encode(to encoder: Encoder) throws {
   246	        var c = encoder.container(keyedBy: CodingKeys.self)
   247	        try c.encode(id, forKey: .id)
   248	        switch result {
   249	        case .success(let v): try c.encode(v, forKey: .value)
   250	        case .failure(let f): try c.encode(f, forKey: .failure)
   251	        }
   252	    }
   253	}
   254	
   255	// MARK: - Events
   256	
   257	/// What a focused Mac text field looks like to the phone.
   258	public struct FocusedField: Codable, Sendable, Equatable {
   259	    /// Stable for the life of the field: process, element and role.
   260	    public var id: String
   261	    public var appName: String
   262	    public var appBundleID: String
   263	    /// A short description such as "Search" or "new note".
   264	    public var label: String
   265	    public init(id: String, appName: String, appBundleID: String, label: String) {
   266	        self.id = id; self.appName = appName; self.appBundleID = appBundleID; self.label = label
   267	    }
   268	}
   269	
   270	/// Host to phone, unprompted.
   271	public enum HostEvent: Codable, Sendable, Equatable {
   272	    case frontApp(bundleID: String, name: String)
   273	    case focus(FocusedField?)
   274	    /// The host ended the typing epoch (local input, focus or selection change); the phone resets its shadow.
   275	    case typingEpoch(UInt32)
   276	    case volume(VolumeState)
   277	    case nowPlaying(NowPlaying?)
   278	    case locked(Bool)
   279	    case paused(Bool)
   280	    case goingToSleep
   281	    case permissions(Permissions)
   282	    case displays([DisplayInfo])
   283	    case capabilities(Capabilities)
   284	    case pairing(PairingStatus)
   285	    case localInput
   286	    /// Another phone is in control (its name), or nil when this phone is.
   287	    case controlledBy(String?)
   288	    /// Recent inputs with the host's injection time, for the phone's latency figures.
   289	    case inputTimings([InputTiming])
   290	}
   291	
   292	/// When one input reached the Mac: the phone computes latency as injected minus offset minus touchTime.
   293	public struct InputTiming: Codable, Sendable, Equatable {
   294	    public var seq: UInt32
   295	    public var touchTime: UInt64
   296	    public var injected: UInt64
   297	    public init(seq: UInt32, touchTime: UInt64, injected: UInt64) { self.seq = seq; self.touchTime = touchTime; self.injected = injected }
   298	}
   299	
   300	// MARK: - JSON helpers
   301	
   302	public enum WireJSON {
   303	    public static func encode<T: Encodable>(_ value: T) throws -> Data {
   304	        try JSONEncoder().encode(value)
   305	    }
   306	
   307	    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
   308	        try JSONDecoder().decode(type, from: data)
   309	    }
   310	}
     1	import Foundation
     2	
     3	/// The wire protocol version. Both sides refuse a different major version with a clear goodbye.
     4	public let ferryProtocolVersion = 1
     5	
     6	/// What a connection is for. It is also bound into the Noise prologue, so roles can never be swapped.
     7	public enum ChannelRole: String, Codable, Sendable, CaseIterable {
     8	    case pair, control, video, bulk
     9	
    10	    /// Noise prologue for this role: `ferry/1` plus the role.
    11	    public var prologue: Data { Data("ferry/\(ferryProtocolVersion) \(rawValue)".utf8) }
    12	}
    13	
    14	/// What a paired phone may do on the Mac (PRD PAIR-6).
    15	public struct Permissions: OptionSet, Sendable, Hashable {
    16	    public let rawValue: UInt32
    17	    public init(rawValue: UInt32) { self.rawValue = rawValue }
    18	
    19	    public static let input = Permissions(rawValue: 1 << 0)
    20	    public static let media = Permissions(rawValue: 1 << 1)
    21	    public static let apps = Permissions(rawValue: 1 << 2)
    22	    public static let lockAndDisplay = Permissions(rawValue: 1 << 3)
    23	    public static let sleep = Permissions(rawValue: 1 << 4)
    24	    public static let screen = Permissions(rawValue: 1 << 5)
    25	    public static let clipboard = Permissions(rawValue: 1 << 6)
    26	    public static let files = Permissions(rawValue: 1 << 7)
    27	    public static let shortcuts = Permissions(rawValue: 1 << 8)
    28	    public static let restart = Permissions(rawValue: 1 << 9)
    29	
    30	    /// Granted on the Allow sheet unless the owner switches them off.
    31	    public static let defaults: Permissions = [.input, .media, .apps, .lockAndDisplay, .sleep]
    32	    public static let all: Permissions = [.input, .media, .apps, .lockAndDisplay, .sleep, .screen, .clipboard, .files, .shortcuts, .restart]
    33	
    34	    public static let names: [(Permissions, String)] = [
    35	        (.input, "input"), (.media, "media"), (.apps, "apps"), (.lockAndDisplay, "lockAndDisplay"),
    36	        (.sleep, "sleep"), (.screen, "screen"), (.clipboard, "clipboard"), (.files, "files"),
    37	        (.shortcuts, "shortcuts"), (.restart, "restart"),
    38	    ]
    39	}
    40	
    41	extension Permissions: Codable {
    42	    public init(from decoder: Decoder) throws {
    43	        let list = try decoder.singleValueContainer().decode([String].self)
    44	        var p: Permissions = []
    45	        for (flag, name) in Permissions.names where list.contains(name) { p.insert(flag) }
    46	        self = p
    47	    }
    48	
    49	    public func encode(to encoder: Encoder) throws {
    50	        var c = encoder.singleValueContainer()
    51	        try c.encode(Permissions.names.filter { contains($0.0) }.map(\.1))
    52	    }
    53	}
    54	
    55	/// First transport message from the phone on every channel.
    56	public struct Hello: Codable, Sendable, Equatable {
    57	    public var protocolVersion: Int
    58	    public var role: ChannelRole
    59	    public var appVersion: String
    60	    public var deviceName: String
    61	    public var deviceModel: String
    62	    /// Pairing only: the one-time token from the QR code.
    63	    public var pairingToken: Data?
    64	    /// Video and bulk only: the control session this channel belongs to, and its single-use channel token.
    65	    public var sessionID: Data?
    66	    public var channelToken: Data?
    67	
    68	    public init(role: ChannelRole, appVersion: String, deviceName: String, deviceModel: String,
    69	                pairingToken: Data? = nil, sessionID: Data? = nil, channelToken: Data? = nil) {
    70	        self.protocolVersion = ferryProtocolVersion
    71	        self.role = role
    72	        self.appVersion = appVersion
    73	        self.deviceName = deviceName
    74	        self.deviceModel = deviceModel
    75	        self.pairingToken = pairingToken
    76	        self.sessionID = sessionID
    77	        self.channelToken = channelToken
    78	    }
    79	}
    80	
    81	/// A Mac display as the phone needs to know it. Bounds are in global points, top-left origin.
    82	public struct DisplayInfo: Codable, Sendable, Equatable, Identifiable {
    83	    public var id: UInt32
    84	    public var name: String
    85	    public var x: Double
    86	    public var y: Double
    87	    public var width: Double
    88	    public var height: Double
    89	    public var scale: Double
    90	    public var isMain: Bool
    91	
    92	    public init(id: UInt32, name: String, x: Double, y: Double, width: Double, height: Double, scale: Double, isMain: Bool) {
    93	        self.id = id; self.name = name; self.x = x; self.y = y
    94	        self.width = width; self.height = height; self.scale = scale; self.isMain = isMain
    95	    }
    96	}
    97	
    98	/// What works on this Mac right now, so the phone can disable what does not.
    99	public struct Capabilities: Codable, Sendable, Equatable {
   100	    public var canPostEvents: Bool
   101	    public var canReadAccessibility: Bool
   102	    public var canCaptureScreen: Bool
   103	    public var volumeAvailable: Bool
   104	    public var brightnessAvailable: Bool
   105	    public var hasBattery: Bool
   106	
   107	    public init(canPostEvents: Bool = false, canReadAccessibility: Bool = false, canCaptureScreen: Bool = false,
   108	                volumeAvailable: Bool = false, brightnessAvailable: Bool = false, hasBattery: Bool = false) {
   109	        self.canPostEvents = canPostEvents
   110	        self.canReadAccessibility = canReadAccessibility
   111	        self.canCaptureScreen = canCaptureScreen
   112	        self.volumeAvailable = volumeAvailable
   113	        self.brightnessAvailable = brightnessAvailable
   114	        self.hasBattery = hasBattery
   115	    }
   116	}
   117	
   118	/// The host's answer to a control hello.
   119	public struct Welcome: Codable, Sendable, Equatable {
   120	    public var protocolVersion: Int
   121	    public var hostID: String
   122	    public var hostName: String
   123	    public var hostModel: String
   124	    public var osVersion: String
   125	    public var sessionID: Data
   126	    public var permissions: Permissions
   127	    public var capabilities: Capabilities
   128	    public var locked: Bool
   129	    public var paused: Bool
   130	    public var displays: [DisplayInfo]
   131	    /// Single-use tokens for the secondary channels, valid for 10 s.
   132	    public var channelTokens: [String: Data]
   133	    /// Host monotonic clock (ns) when this was sent, for the first clock estimate.
   134	    public var hostTime: UInt64
   135	
   136	    public init(hostID: String, hostName: String, hostModel: String, osVersion: String, sessionID: Data,
   137	                permissions: Permissions, capabilities: Capabilities, locked: Bool, paused: Bool,
   138	                displays: [DisplayInfo], channelTokens: [String: Data], hostTime: UInt64) {
   139	        self.protocolVersion = ferryProtocolVersion
   140	        self.hostID = hostID; self.hostName = hostName; self.hostModel = hostModel; self.osVersion = osVersion
   141	        self.sessionID = sessionID; self.permissions = permissions; self.capabilities = capabilities
   142	        self.locked = locked; self.paused = paused; self.displays = displays
   143	        self.channelTokens = channelTokens; self.hostTime = hostTime
   144	    }
   145	}
   146	
   147	/// Why a channel is closing.
   148	public struct Goodbye: Codable, Sendable, Equatable {
   149	    public enum Reason: String, Codable, Sendable {
   150	        case versionMismatch, notPaired, blocked, declined, tokenInvalid, takenOver, revoked, locked, paused, hostQuitting, userStopped, protocolError
   151	    }
   152	    public var reason: Reason
   153	    public var message: String
   154	
   155	    public init(_ reason: Reason, _ message: String = "") {
   156	        self.reason = reason
   157	        self.message = message
   158	    }
   159	}
   160	
   161	// MARK: - Pairing
   162	
   163	/// Host to phone during pairing.
   164	public enum PairingStatus: Codable, Sendable, Equatable {
   165	    /// The Allow sheet is open on the Mac; both screens show the match code.
   166	    case waitingForAllow
   167	    case allowed(hostID: String, hostName: String, permissions: Permissions)
   168	    case declined
   169	    /// Someone else presented this QR's token: the pairing was cancelled.
   170	    case tokenReused
   171	}
   172	
   173	/// The 6-digit match code both screens show, derived from the Noise handshake hash.
   174	public enum MatchCode {
   175	    public static func from(handshakeHash: Data) -> String {
   176	        let prefix = handshakeHash.prefix(8)
   177	        let value = prefix.reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
   178	        let code = value % 1_000_000
   179	        let s = String(format: "%06llu", code)
   180	        return "\(s.prefix(3)) \(s.suffix(3))"
   181	    }
   182	}
   183	
   184	/// What the QR code on the Mac carries.
   185	public struct PairingInvite: Codable, Sendable, Equatable {
   186	    public var version: Int
   187	    public var hostPublicKey: Data
   188	    public var token: Data
   189	    public var port: UInt16
   190	    public var addresses: [String]
   191	    public var hostName: String
   192	
   193	    public init(hostPublicKey: Data, token: Data, port: UInt16, addresses: [String], hostName: String) {
   194	        self.version = ferryProtocolVersion
   195	        self.hostPublicKey = hostPublicKey
   196	        self.token = token
   197	        self.port = port
   198	        self.addresses = addresses
   199	        self.hostName = hostName
   200	    }
   201	
   202	    /// `ferry://pair?d=<base64url JSON>`
   203	    public func url() throws -> URL {
   204	        let json = try JSONEncoder().encode(self)
   205	        var c = URLComponents()
   206	        c.scheme = "ferry"
   207	        c.host = "pair"
   208	        c.queryItems = [URLQueryItem(name: "d", value: json.base64URLEncoded())]
   209	        guard let url = c.url else { throw WireError.invalidValue("invite url") }
   210	        return url
   211	    }
   212	
   213	    public init(url: URL) throws {
   214	        guard url.scheme == "ferry", url.host == "pair",
   215	              let d = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "d" })?.value,
   216	              let json = Data(base64URLEncoded: d)
   217	        else { throw WireError.invalidValue("not a Ferry pairing code") }
   218	        self = try JSONDecoder().decode(PairingInvite.self, from: json)
   219	        guard hostPublicKey.count == 32, token.count == 16 else { throw WireError.invalidValue("invite fields") }
   220	    }
   221	}
   222	
   223	extension Data {
   224	    public func base64URLEncoded() -> String {
   225	        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
   226	            .replacingOccurrences(of: "=", with: "")
   227	    }
   228	
   229	    public init?(base64URLEncoded s: String) {
   230	        var b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
   231	        while b.count % 4 != 0 { b.append("=") }
   232	        self.init(base64Encoded: b)
   233	    }
   234	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n '\\.(role|info)\\b|SecureChannel\\(' FerryKit FerryHost Ferry | head -200
rg -n 'ByteLink|final class NW|struct NW' FerryKit FerryHost Ferry" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:75:            self.role = role
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:172:            self.role = role
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:221:            self.info = info
FerryHost/Session/PairSession.swift:20:        self.info = info
FerryHost/Session/PairSession.swift:43:              hello.role == .pair, let token = hello.pairingToken else {
FerryKit/Sources/FerryKit/Noise/NoiseHandshakeState.swift:40:        self.role = role
FerryKit/Sources/FerryKit/Wire/Messages.swift:71:        self.role = role
FerryHost/Session/HostCore.swift:98:            channel = try SecureChannel(link: link, side: .responder(allowed: [.pair, .control]),
FerryHost/Session/HostCore.swift:110:                    switch channel.role {
FerryHost/Session/HostCore.swift:359:                                      matchCode: session.matchCode, publicKey: session.info.remoteStaticKey)))
FerryHost/Session/HostCore.swift:367:                let phone = PairedPhone(publicKey: s.info.remoteStaticKey, name: s.phoneName, model: s.phoneModel,
FerryHost/Session/ControlSession.swift:57:            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
Ferry/Connection/PairingFlow.swift:52:        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .pair, remoteStatic: invite.hostPublicKey),
Ferry/Connection/MacConnection.swift:95:        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
FerryKit/Sources/FerryKit/Session/Link.swift:5:public protocol ByteLink: AnyObject, Sendable {
FerryKit/Sources/FerryKit/Session/Link.swift:14:/// `ByteLink` over a Network.framework TCP connection.
FerryKit/Sources/FerryKit/Session/Link.swift:15:public final class TCPLink: ByteLink, @unchecked Sendable {
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:51:    private let link: ByteLink
FerryKit/Sources/FerryKit/Session/SecureChannel.swift:67:    public init(link: ByteLink, side: Side, localStatic: NoiseKeyPair,
FerryKit/Sources/FerryKit/Testing/MemoryLink.swift:41:public final class MemoryLink: ByteLink, @unchecked Sendable {

codex
The first pass has reached the trust boundary: I’m checking that authorization occurs only after the authenticated transport hello, that session takeover/lock transitions release input, and that queue/actor hops don’t introduce races or reordered lifecycle events.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'for f in FerryHost/Session/HostServer.swift FerryHost/Session/HostCore.swift FerryHost/Session/PairSession.swift FerryHost/Session/ControlSession.swift; do echo "FILE:$f"; nl -ba "$f"; done' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FILE:FerryHost/Session/HostServer.swift
     1	import Foundation
     2	import Network
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// Listens for phones: a TCP listener on a fixed port with a neutrally named Bonjour service (PRD PAIR-1).
     7	final class HostServer: @unchecked Sendable {
     8	    static let defaultPort: UInt16 = 47_800
     9	    static let serviceType = "_ferry._tcp"
    10	
    11	    enum Advertising: Equatable, Sendable { case starting, advertising, refused(String), failed(String) }
    12	
    13	    private let queue = DispatchQueue(label: "ferry.host.server")
    14	    private var listener: NWListener?
    15	    private var limiter = HandshakeLimiter()
    16	    private let identity: HostIdentity
    17	    private let onConnection: @Sendable (TCPLink) -> Void
    18	    private let onAdvertising: @Sendable (Advertising) -> Void
    19	    let serviceName: String
    20	    private(set) var port: UInt16 = 0
    21	
    22	    init(identity: HostIdentity, onConnection: @escaping @Sendable (TCPLink) -> Void,
    23	         onAdvertising: @escaping @Sendable (Advertising) -> Void) {
    24	        self.identity = identity
    25	        self.onConnection = onConnection
    26	        self.onAdvertising = onAdvertising
    27	        // Neutral name: "Ferry" plus a short ID derived from the host ID, never the computer's name.
    28	        self.serviceName = "Ferry-" + identity.hostID.prefix(4).uppercased()
    29	    }
    30	
    31	    func start() {
    32	        queue.async { [self] in
    33	            onAdvertising(.starting)
    34	            do {
    35	                let l: NWListener
    36	                if let p = NWEndpoint.Port(rawValue: HostServer.defaultPort), let fixed = try? NWListener(using: TCPLink.parameters(), on: p) {
    37	                    l = fixed
    38	                } else {
    39	                    l = try NWListener(using: TCPLink.parameters())
    40	                }
    41	                l.service = NWListener.Service(name: serviceName, type: HostServer.serviceType,
    42	                                               txtRecord: NWTXTRecord(["v": "\(ferryProtocolVersion)", "id": String(identity.hostID.prefix(8))]))
    43	                l.serviceRegistrationUpdateHandler = { [weak self] change in
    44	                    if case .add = change { self?.onAdvertising(.advertising) }
    45	                }
    46	                l.stateUpdateHandler = { [weak self] state in
    47	                    guard let self else { return }
    48	                    switch state {
    49	                    case .ready:
    50	                        self.port = l.port?.rawValue ?? 0
    51	                        self.onAdvertising(.advertising)
    52	                    case .waiting(let e):
    53	                        self.onAdvertising(.refused("\(e)"))
    54	                    case .failed(let e):
    55	                        self.onAdvertising(.failed("\(e)"))
    56	                        self.restart(after: 2)
    57	                    default:
    58	                        break
    59	                    }
    60	                }
    61	                l.newConnectionHandler = { [weak self] conn in self?.accept(conn) }
    62	                l.start(queue: queue)
    63	                listener = l
    64	            } catch {
    65	                onAdvertising(.failed("\(error)"))
    66	                restart(after: 2)
    67	            }
    68	        }
    69	    }
    70	
    71	    private func restart(after seconds: Double) {
    72	        queue.asyncAfter(deadline: .now() + seconds) { [self] in
    73	            listener?.cancel()
    74	            listener = nil
    75	            start()
    76	        }
    77	    }
    78	
    79	    private func accept(_ conn: NWConnection) {
    80	        let source: String
    81	        if case let .hostPort(host, _) = conn.endpoint { source = "\(host)" } else { source = "\(conn.endpoint)" }
    82	        guard limiter.allow(source: source, at: ProcessInfo.processInfo.systemUptime) else {
    83	            conn.cancel()
    84	            return
    85	        }
    86	        onConnection(TCPLink(connection: conn, label: "ferry.host.link"))
    87	    }
    88	
    89	    /// The Mac's addresses on active interfaces, for the pairing QR code.
    90	    static func localAddresses() -> [String] {
    91	        var out: [String] = []
    92	        var ifaddr: UnsafeMutablePointer<ifaddrs>?
    93	        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return [] }
    94	        defer { freeifaddrs(ifaddr) }
    95	        var p: UnsafeMutablePointer<ifaddrs>? = first
    96	        while let cur = p {
    97	            defer { p = cur.pointee.ifa_next }
    98	            let flags = Int32(cur.pointee.ifa_flags)
    99	            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0, let addr = cur.pointee.ifa_addr else { continue }
   100	            let name = String(cString: cur.pointee.ifa_name)
   101	            guard name.hasPrefix("en") || name.hasPrefix("bridge") || name.hasPrefix("utun") else { continue }
   102	            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
   103	            let family = addr.pointee.sa_family
   104	            guard family == UInt8(AF_INET) else { continue }
   105	            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
   106	                out.append(String(decoding: host.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self))
   107	            }
   108	        }
   109	        return out
   110	    }
   111	}
FILE:FerryHost/Session/HostCore.swift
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
    60	    private let ui: @Sendable (HostUIEvent) -> Void
    61	
    62	    init(identity: HostIdentity, supportDirectory: URL, ui: @escaping @Sendable (HostUIEvent) -> Void) {
    63	        self.identity = identity
    64	        self.trust = TrustStore(directory: supportDirectory)
    65	        self.history = History(directory: supportDirectory)
    66	        self.ui = ui
    67	        self.commands = CommandRouter()
    68	        if let d = UserDefaults.standard.data(forKey: "pairingBackoff"), let b = try? JSONDecoder().decode(PairingBackoff.self, from: d) {
    69	            backoff = b
    70	        } else {
    71	            backoff = PairingBackoff()
    72	        }
    73	        commands.core = self
    74	        localInput = LocalInputMonitor(injector: injector) { [weak self] in self?.localInputStarted() }
    75	        sessionState = SessionStateMonitor(
    76	            onLockChange: { [weak self] locked in self?.lockChanged(locked) },
    77	            onSleep: { [weak self] in self?.goingToSleep() }
    78	        )
    79	        server = HostServer(identity: identity, onConnection: { [weak self] link in self?.accept(link) },
    80	                            onAdvertising: { [weak self] a in self?.ui(.advertising(a)) })
    81	    }
    82	
    83	    func start() {
    84	        server.start()
    85	        localInput.start()
    86	        sessionState.start()
    87	        ui(.locked(isLocked))
    88	    }
    89	
    90	    var isLocked: Bool { sessionState.locked.withLock { $0 } }
    91	    var isPaused: Bool { paused.withLock { $0 } }
    92	
    93	    // MARK: Connections
    94	
    95	    private func accept(_ link: TCPLink) {
    96	        let channel: SecureChannel
    97	        do {
    98	            channel = try SecureChannel(link: link, side: .responder(allowed: [.pair, .control]),
    99	                                        localStatic: identity.keyPair, label: "ferry.host.channel")
   100	        } catch {
   101	            link.close()
   102	            return
   103	        }
   104	        let address = link.remoteDescription
   105	        channel.start(.init(
   106	            authorize: { [weak self] role, key in self?.authorize(role: role, key: key) ?? false },
   107	            ready: { [weak self] info in
   108	                guard let self else { return }
   109	                self.queue.async {
   110	                    switch channel.role {
   111	                    case .pair?: self.startPairSession(channel: channel, info: info)
   112	                    case .control?: self.startControlSession(channel: channel, info: info, address: address)
   113	                    default: channel.close()
   114	                    }
   115	                }
   116	            }
   117	        ))
   118	    }
   119	
   120	    /// Decides inside the handshake whether a proven key may continue; it changes nothing.
   121	    private func authorize(role: ChannelRole, key: Data) -> Bool {
   122	        if trust.isBlocked(key) { return false }
   123	        switch role {
   124	        case .pair:
   125	            return queue.sync { pairing?.isOpen == true && !(pairing?.isExpired(at: now) ?? true) && !backoff.isBlocked(at: now) }
   126	        case .control, .video, .bulk:
   127	            return trust.isTrusted(key)
   128	        }
   129	    }
   130	
   131	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   132	
   133	    // MARK: Control sessions
   134	
   135	    private func startControlSession(channel: SecureChannel, info: ChannelInfo, address: String) {
   136	        guard let phone = trust.phone(forKey: info.remoteStaticKey) else { channel.close(); return }
   137	        let session = ControlSession(core: self, channel: channel, phone: phone, address: address)
   138	        controls[ObjectIdentifier(session)] = session
   139	        session.start()
   140	    }
   141	
   142	    /// Called on `queue` once the session's hello has arrived.
   143	    func register(_ session: ControlSession) -> (active: Bool, controlledBy: String?) {
   144	        // The same phone reconnecting replaces its old session.
   145	        for (id, other) in controls where other !== session && other.phone.id == session.phone.id {
   146	            other.end(.goodbye(Goodbye(.takenOver, "Replaced by a new connection from the same phone.")))
   147	            controls[id] = nil
   148	            if activeID == id { activeID = nil }
   149	        }
   150	        if activeID == nil || controls[activeID!] == nil {
   151	            activeID = ObjectIdentifier(session)
   152	        }
   153	        trust.update(id: session.phone.id) { $0.lastSeen = Date() }
   154	        publishSessions()
   155	        let active = activeID == ObjectIdentifier(session)
   156	        return (active, active ? nil : controls[activeID!]?.phone.name)
   157	    }
   158	
   159	    func takeOver(_ session: ControlSession) {
   160	        queue.async { [self] in
   161	            guard controls[ObjectIdentifier(session)] != nil else { return }
   162	            if let id = activeID, id != ObjectIdentifier(session), let old = controls[id] {
   163	                old.end(.goodbye(Goodbye(.takenOver, "\(session.phone.name) took over.")))
   164	                controls[id] = nil
   165	            }
   166	            activeID = ObjectIdentifier(session)
   167	            session.setActive(true, controlledBy: nil)
   168	            publishSessions()
   169	        }
   170	    }
   171	
   172	    func isActive(_ session: ControlSession) -> Bool {
   173	        queue.sync { activeID == ObjectIdentifier(session) }
   174	    }
   175	
   176	    func unregister(_ session: ControlSession) {
   177	        queue.async { [self] in
   178	            let id = ObjectIdentifier(session)
   179	            controls[id] = nil
   180	            if activeID == id {
   181	                activeID = nil
   182	                // Hand control to another connected phone, if any, as standby promoted.
   183	                if let (nextID, next) = controls.first {
   184	                    activeID = nextID
   185	                    next.setActive(true, controlledBy: nil)
   186	                }
   187	            }
   188	            publishSessions()
   189	        }
   190	    }
   191	
   192	    private func publishSessions() {
   193	        let list = controls.map { id, s in
   194	            SessionSummary(id: s.phone.id, phoneName: s.phone.name, model: s.phone.model, active: id == activeID, address: s.address)
   195	        }
   196	        ui(.sessions(list.sorted { $0.active && !$1.active }))
   197	    }
   198	
   199	    func reportActivity(_ session: ControlSession, screen: Bool) {
   200	        ui(.activity(phoneName: session.phone.name, screen: screen))
   201	    }
   202	
   203	    /// Sends an event to every connected phone.
   204	    func broadcast(_ e: HostEvent) {
   205	        queue.async { [self] in controls.values.forEach { $0.send(event: e) } }
   206	    }
   207	
   208	    func frontAppChanged(bundleID: String, name: String) {
   209	        lastFrontApp.withLock { $0 = (bundleID, name) }
   210	        broadcast(.frontApp(bundleID: bundleID, name: name))
   211	        bumpEpoch()
   212	    }
   213	
   214	    func focusChanged(_ field: FocusedField?) {
   215	        lastFocus.withLock { $0 = field }
   216	        broadcast(.focus(field))
   217	        bumpEpoch()
   218	    }
   219	
   220	    // MARK: Typing epochs (PRD KEY-1)
   221	
   222	    var currentEpoch: UInt32 { queue.sync { typingEpoch } }
   223	
   224	    /// Ends the typing epoch: the Mac's caret may have moved.
   225	    func bumpEpoch() {
   226	        queue.async { [self] in
   227	            typingEpoch &+= 1
   228	            let e = typingEpoch
   229	            for s in controls.values { s.send(event: .typingEpoch(e)) }
   230	        }
   231	    }
   232	
   233	    // MARK: Pause, lock, local input, sleep
   234	
   235	    func setPaused(_ value: Bool) {
   236	        paused.withLock { $0 = value }
   237	        if value { injector.queue.async { [injector] in injector.releaseEverything() } }
   238	        queue.async { [self] in controls.values.forEach { $0.send(event: .paused(value)) } }
   239	        ui(.paused(value))
   240	    }
   241	
   242	    private func localInputStarted() {
   243	        injector.queue.async { [injector] in injector.releaseEverything() }
   244	        bumpEpoch()
   245	        queue.async { [self] in controls.values.forEach { $0.send(event: .localInput) } }
   246	    }
   247	
   248	    private func lockChanged(_ locked: Bool) {
   249	        ui(.locked(locked))
   250	        queue.async { [self] in
   251	            if locked {
   252	                injector.queue.async { [injector] in injector.releaseEverything() }
   253	                controls.values.forEach { $0.locked() }
   254	            } else {
   255	                // A fresh handshake after unlock (PRD CONN-7): the phones reconnect by themselves.
   256	                controls.values.forEach { $0.end(.goodbye(Goodbye(.locked, "The Mac was unlocked. Reconnecting."))) }
   257	                controls.removeAll()
   258	                activeID = nil
   259	                publishSessions()
   260	            }
   261	        }
   262	    }
   263	
   264	    private func goingToSleep() {
   265	        queue.sync { controls.values.forEach { $0.send(event: .goingToSleep) } }
   266	    }
   267	
   268	    func revoke(phoneID: String) {
   269	        queue.async { [self] in
   270	            for (id, s) in controls where s.phone.id == phoneID {
   271	                s.end(.goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
   272	                controls[id] = nil
   273	                if activeID == id { activeID = nil }
   274	            }
   275	            publishSessions()
   276	        }
   277	    }
   278	
   279	    /// Stop from the pill or menu: ends the session but keeps the phone paired. The phone does not reconnect
   280	    /// by itself after this.
   281	    func revokeSession(phoneID: String) {
   282	        queue.async { [self] in
   283	            for (id, s) in controls where s.phone.id == phoneID {
   284	                s.end(.goodbye(Goodbye(.userStopped, "Stopped at the Mac.")))
   285	                controls[id] = nil
   286	                if activeID == id { activeID = nil }
   287	            }
   288	            publishSessions()
   289	        }
   290	    }
   291	
   292	    func permissionsChanged(phoneID: String) {
   293	        guard let phone = trust.all.first(where: { $0.id == phoneID }) else { return }
   294	        queue.async { [self] in
   295	            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
   296	        }
   297	    }
   298	
   299	    // MARK: Pairing (PRD PAIR-2, PAIR-3)
   300	
   301	    func openPairing() {
   302	        queue.async { [self] in
   303	            let window: PairingWindow
   304	            if pairing?.isOpen == true, let p = pairing, !p.isExpired(at: now) { window = p } else { window = PairingWindow(now: now) }
   305	            pairing = window
   306	            let invite = PairingInvite(hostPublicKey: identity.keyPair.publicKey, token: window.token,
   307	                                       port: server.port == 0 ? HostServer.defaultPort : server.port,
   308	                                       addresses: HostServer.localAddresses(), hostName: hostName)
   309	            guard let url = try? invite.url() else { return }
   310	            ui(.pairingOpened(invite: url, expiresAt: Date().addingTimeInterval(window.lifetime - (now - window.openedAt))))
   311	            queue.asyncAfter(deadline: .now() + window.lifetime + 0.5) { [weak self] in
   312	                guard let self, let p = self.pairing, p.token == window.token else { return }
   313	                self.closePairing()
   314	            }
   315	        }
   316	    }
   317	
   318	    func closePairing() {
   319	        queue.async { [self] in
   320	            pairing?.close()
   321	            pairing = nil
   322	            ui(.pairingClosed)
   323	        }
   324	    }
   325	
   326	    private func startPairSession(channel: SecureChannel, info: ChannelInfo) {
   327	        let s = PairSession(core: self, channel: channel, info: info)
   328	        pairSessions[s.id] = s
   329	        s.start()
   330	    }
   331	
   332	    /// The token from a pair session's first transport message.
   333	    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
   334	        guard var window = pairing else { return .closed }
   335	        let result = window.check(token, at: now)
   336	        pairing = window
   337	        switch result {
   338	        case .accepted:
   339	            backoff.succeeded()
   340	        case .reused:
   341	            // Someone else holds this QR: cancel whatever is waiting for Allow.
   342	            for (id, other) in pairSessions where other !== session && other.awaitingAllow {
   343	                other.finish(.tokenReused)
   344	                pairSessions[id] = nil
   345	            }
   346	            ui(.allowCancelled("Someone else used this pairing code. Start pairing again."))
   347	            pairing?.close()
   348	            pairing = nil
   349	            ui(.pairingClosed)
   350	        case .wrong, .expired, .closed:
   351	            backoff.failed(at: now)
   352	        }
   353	        if let d = try? JSONEncoder().encode(backoff) { UserDefaults.standard.set(d, forKey: "pairingBackoff") }
   354	        return result
   355	    }
   356	
   357	    func requestAllow(_ session: PairSession) {
   358	        ui(.allowRequest(AllowRequest(id: session.id, phoneName: session.phoneName, model: session.phoneModel,
   359	                                      matchCode: session.matchCode, publicKey: session.info.remoteStaticKey)))
   360	    }
   361	
   362	    /// The owner's decision on the Allow sheet.
   363	    func decide(_ id: UUID, allow: Bool, permissions: Permissions) {
   364	        queue.async { [self] in
   365	            guard let s = pairSessions.removeValue(forKey: id) else { return }
   366	            if allow {
   367	                let phone = PairedPhone(publicKey: s.info.remoteStaticKey, name: s.phoneName, model: s.phoneModel,
   368	                                        permissions: permissions.union(permissions.contains(.input) ? [] : []),
   369	                                        pairedAt: Date(), lastSeen: nil, blocked: false)
   370	                trust.add(phone)
   371	                s.finish(.allowed(hostID: identity.hostID, hostName: hostName, permissions: permissions))
   372	                pairing?.close()
   373	                pairing = nil
   374	                ui(.pairingClosed)
   375	                ui(.paired(phone))
   376	            } else {
   377	                s.finish(.declined)
   378	            }
   379	        }
   380	    }
   381	
   382	    func pairSessionEnded(_ s: PairSession) {
   383	        queue.async { [self] in
   384	            if pairSessions.removeValue(forKey: s.id) != nil, s.awaitingAllow {
   385	                ui(.allowCancelled("\(s.phoneName) stopped pairing."))
   386	            }
   387	        }
   388	    }
   389	}
FILE:FerryHost/Session/PairSession.swift
     1	import Foundation
     2	import FerryKit
     3	
     4	/// One pairing attempt: token check in the first transport message, then the Allow sheet (PRD PAIR-3).
     5	final class PairSession: @unchecked Sendable {
     6	    let id = UUID()
     7	    let info: ChannelInfo
     8	    let matchCode: String
     9	    private(set) var phoneName = "A phone"
    10	    private(set) var phoneModel = ""
    11	    private(set) var awaitingAllow = false
    12	    private unowned let core: HostCore
    13	    private let channel: SecureChannel
    14	    private var gotHello = false
    15	    private var done = false
    16	
    17	    init(core: HostCore, channel: SecureChannel, info: ChannelInfo) {
    18	        self.core = core
    19	        self.channel = channel
    20	        self.info = info
    21	        self.matchCode = MatchCode.from(handshakeHash: info.handshakeHash)
    22	    }
    23	
    24	    func start() {
    25	        channel.attach(
    26	            frames: { [weak self] frame in
    27	                guard let self else { return }
    28	                self.core.queue.async { self.handle(frame) }
    29	            },
    30	            closed: { [weak self] _ in
    31	                guard let self else { return }
    32	                self.done = true
    33	                self.core.pairSessionEnded(self)
    34	            }
    35	        )
    36	    }
    37	
    38	    /// Runs on the core queue.
    39	    private func handle(_ frame: Frame) {
    40	        guard !gotHello else { return }
    41	        gotHello = true
    42	        guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload),
    43	              hello.role == .pair, let token = hello.pairingToken else {
    44	            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.protocolError))) ?? Data()), thenClose: true)
    45	            return
    46	        }
    47	        phoneName = String(hello.deviceName.prefix(60))
    48	        phoneModel = String(hello.deviceModel.prefix(60))
    49	        switch core.checkToken(token, from: self) {
    50	        case .accepted:
    51	            awaitingAllow = true
    52	            channel.send(.event, json: HostEvent.pairing(.waitingForAllow))
    53	            core.requestAllow(self)
    54	        case .reused:
    55	            finish(.tokenReused)
    56	        case .wrong, .expired, .closed:
    57	            channel.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.tokenInvalid, "This pairing code is no longer valid. Start pairing again on the Mac."))) ?? Data()), thenClose: true)
    58	        }
    59	    }
    60	
    61	    func finish(_ status: PairingStatus) {
    62	        awaitingAllow = false
    63	        channel.send(Frame(.event, (try? WireJSON.encode(HostEvent.pairing(status))) ?? Data()), thenClose: true)
    64	    }
    65	}
FILE:FerryHost/Session/ControlSession.swift
     1	import AppKit
     2	import FerryKit
     3	
     4	/// One phone's control channel: hello and welcome, hot input, commands, events, heartbeats (PRD 6.2, 6.3).
     5	final class ControlSession: @unchecked Sendable {
     6	    enum Ending: Sendable { case goodbye(Goodbye), silent }
     7	
     8	    let phone: PairedPhone
     9	    let address: String
    10	    private unowned let core: HostCore
    11	    private let channel: SecureChannel
    12	    private let queue = DispatchQueue(label: "ferry.host.session")
    13	    private var helloReceived = false
    14	    private var permissions: Permissions
    15	    private var active = false
    16	    private var isLockedState = false
    17	    private var held = HeldInput()
    18	    private var watch = HeartbeatWatch(now: ProcessInfo.processInfo.systemUptime)
    19	    private var timer: DispatchSourceTimer?
    20	    private var historyID: UUID?
    21	    private var ended = false
    22	    private var timings: [InputTiming] = []
    23	    private var lastActivityReport: TimeInterval = 0
    24	    private let sessionID = PairingWindow.randomToken()
    25	
    26	    init(core: HostCore, channel: SecureChannel, phone: PairedPhone, address: String) {
    27	        self.core = core
    28	        self.channel = channel
    29	        self.phone = phone
    30	        self.address = address
    31	        self.permissions = phone.permissions
    32	    }
    33	
    34	    func start() {
    35	        channel.attach(
    36	            frames: { [weak self] frame in
    37	                guard let self else { return }
    38	                self.queue.async { self.handle(frame) }
    39	            },
    40	            closed: { [weak self] _ in
    41	                guard let self else { return }
    42	                self.queue.async { self.closed() }
    43	            }
    44	        )
    45	        let t = DispatchSource.makeTimerSource(queue: queue)
    46	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(10))
    47	        t.setEventHandler { [weak self] in self?.tick() }
    48	        timer = t
    49	        t.resume()
    50	    }
    51	
    52	    // MARK: Frames
    53	
    54	    private func handle(_ frame: Frame) {
    55	        guard !ended else { return }
    56	        if !helloReceived {
    57	            guard frame.type == .hello, let hello = try? WireJSON.decode(Hello.self, from: frame.payload), hello.role == .control else {
    58	                end(.goodbye(Goodbye(.protocolError, "Expected hello.")))
    59	                return
    60	            }
    61	            guard hello.protocolVersion == ferryProtocolVersion else {
    62	                end(.goodbye(Goodbye(.versionMismatch, "This Mac runs Ferry protocol \(ferryProtocolVersion). Update the app.")))
    63	                return
    64	            }
    65	            helloReceived = true
    66	            watch.heard(at: now)
    67	            historyID = core.history.begin(phoneID: phone.id, phoneName: phone.name)
    68	            let result = core.queue.sync { core.register(self) }
    69	            active = result.active
    70	            isLockedState = core.isLocked
    71	            sendWelcome(controlledBy: result.controlledBy)
    72	            return
    73	        }
    74	        switch frame.type {
    75	        case .input:
    76	            guard let msg = try? InputMessage(decoding: frame.payload) else {
    77	                end(.goodbye(Goodbye(.protocolError, "Bad input frame.")))
    78	                return
    79	            }
    80	            input(msg)
    81	        case .ping:
    82	            guard let ping = try? Ping(decoding: frame.payload) else { return }
    83	            let received = monotonicNanos()
    84	            let pong = Pong(id: ping.id, phoneSent: ping.phoneSent, hostReceived: received, hostSent: monotonicNanos())
    85	            channel.send(Frame(.pong, pong.encoded()))
    86	            watch.heard(at: now)
    87	        case .command:
    88	            guard let env = try? WireJSON.decode(CommandEnvelope.self, from: frame.payload) else {
    89	                end(.goodbye(Goodbye(.protocolError, "Bad command.")))
    90	                return
    91	            }
    92	            command(env)
    93	        case .goodbye:
    94	            end(.silent)
    95	        default:
    96	            end(.goodbye(Goodbye(.protocolError, "Unexpected frame.")))
    97	        }
    98	    }
    99	
   100	    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
   101	
   102	    private func sendWelcome(controlledBy: String?) {
   103	        let welcome = Welcome(
   104	            hostID: core.identity.hostID, hostName: core.hostName, hostModel: SystemInfo.model,
   105	            osVersion: SystemInfo.osVersion, sessionID: sessionID, permissions: permissions,
   106	            capabilities: SystemInfo.capabilities(), locked: isLockedState, paused: core.isPaused,
   107	            displays: SystemInfo.displays(), channelTokens: [:], hostTime: monotonicNanos())
   108	        channel.send(.welcome, json: welcome)
   109	        send(event: .typingEpoch(core.currentEpoch))
   110	        send(event: .controlledBy(controlledBy))
   111	        if let (id, name) = core.lastFrontApp.withLock({ $0 }) {
   112	            send(event: .frontApp(bundleID: id, name: name))
   113	        } else if let front = NSWorkspace.shared.frontmostApplication {
   114	            send(event: .frontApp(bundleID: front.bundleIdentifier ?? "", name: front.localizedName ?? ""))
   115	        }
   116	        send(event: .focus(core.lastFocus.withLock { $0 }))
   117	    }
   118	
   119	    // MARK: Input (PRD 6.3, 6.4)
   120	
   121	    /// May this session's input reach the Mac right now?
   122	    private var inputAllowed: Bool {
   123	        active && permissions.contains(.input) && !isLockedState && !core.isPaused && !core.localInput.isPaused()
   124	    }
   125	
   126	    private func input(_ msg: InputMessage) {
   127	        watch.heard(at: now)
   128	        let injector = core.injector
   129	        if case let .heartbeat(keys, buttons) = msg.event {
   130	            guard inputAllowed else { releaseAll(); return }
   131	            let changes = held.reconcile(heldKeys: keys, heldButtons: buttons)
   132	            if !changes.isEmpty { injector.queue.async { ControlSession.apply(changes, injector) } }
   133	            return
   134	        }
   135	        guard inputAllowed else {
   136	            releaseAll()
   137	            return
   138	        }
   139	        held.note(msg.event)
   140	        let epochEnds: Bool
   141	        switch msg.event {
   142	        case .button(_, true, _), .scroll(_, _, .began, _): epochEnds = true
   143	        case let .key(code, true, _): epochEnds = KeyCode.navigation.contains(code)
   144	        default: epochEnds = false
   145	        }
   146	        let epoch = core.currentEpoch
   147	        let seq = msg.seq, touch = msg.touchTime
   148	        let pasteApp = false
   149	        injector.queue.async { [weak self] in
   150	            switch msg.event {
   151	            case let .move(dx, dy, raw):
   152	                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
   153	            case let .moveTo(display, x, y):
   154	                injector.move(toDisplay: display, x: Double(x), y: Double(y))
   155	            case let .button(b, down, mods):
   156	                injector.button(b, down: down, modifiers: Injector.flags(for: mods))
   157	            case let .scroll(dx, dy, phase, momentum):
   158	                injector.scroll(fingerDX: Double(dx), fingerDY: Double(dy), phase: phase, momentum: momentum)
   159	            case let .key(code, down, mods):
   160	                injector.key(code, down: down, modifiers: Injector.flags(for: mods))
   161	            case let .text(e, delete, insert):
   162	                // Deletes only count inside the current epoch (PRD KEY-1).
   163	                injector.type(insert, deleting: e == epoch ? Int(delete) : 0, pasteApp: pasteApp)
   164	            case let .gesture(g):
   165	                injector.gesture(g)
   166	            case .heartbeat:
   167	                break
   168	            }
   169	            let injected = monotonicNanos()
   170	            guard let self else { return }
   171	            self.queue.async { self.recordTiming(seq: seq, touch: touch, injected: injected) }
   172	        }
   173	        if epochEnds { core.bumpEpoch() }
   174	        if now - lastActivityReport > 0.5 {
   175	            lastActivityReport = now
   176	            core.reportActivity(self, screen: false)
   177	        }
   178	    }
   179	
   180	    static func apply(_ changes: [HeldInput.Change], _ injector: Injector) {
   181	        for c in changes {
   182	            switch c {
   183	            case .pressKey(let k): injector.key(k, down: true, modifiers: [])
   184	            case .releaseKey(let k): injector.key(k, down: false, modifiers: [])
   185	            case .pressButton(let b): injector.button(b, down: true, modifiers: [])
   186	            case .releaseButton(let b): injector.button(b, down: false, modifiers: [])
   187	            }
   188	        }
   189	    }
   190	
   191	    private func releaseAll() {
   192	        let changes = held.releaseAll()
   193	        guard !changes.isEmpty else { return }
   194	        let injector = core.injector
   195	        injector.queue.async { ControlSession.apply(changes, injector) }
   196	    }
   197	
   198	    private func recordTiming(seq: UInt32, touch: UInt64, injected: UInt64) {
   199	        timings.append(InputTiming(seq: seq, touchTime: touch, injected: injected))
   200	        if timings.count > 240 { timings.removeFirst(timings.count - 240) }
   201	    }
   202	
   203	    // MARK: Commands
   204	
   205	    private func command(_ env: CommandEnvelope) {
   206	        if case .takeOver = env.command {
   207	            core.takeOver(self)
   208	            reply(env.id, .success(.done))
   209	            return
   210	        }
   211	        let perm = env.command.requiredPermission
   212	        if !perm.isEmpty, !permissions.isSuperset(of: perm) {
   213	            reply(env.id, .failure(CommandFailure(.notPermitted, "This phone is not allowed to do that. Change it in Ferry Host's settings.")))
   214	            return
   215	        }
   216	        if isLockedState, !env.command.allowedWhileLocked {
   217	            reply(env.id, .failure(CommandFailure(.locked, "The Mac is locked. Unlock it at the Mac to do this.")))
   218	            return
   219	        }
   220	        if env.command.changesState, !active {
   221	            reply(env.id, .failure(CommandFailure(.busy, "Another phone is in control.")))
   222	            return
   223	        }
   224	        if let id = historyID, !perm.isEmpty { core.history.used(perm, in: id) }
   225	        core.commands.run(env, for: self) { [weak self] result in self?.reply(env.id, result) }
   226	    }
   227	
   228	    private func reply(_ id: UInt32, _ result: Result<ReplyValue, CommandFailure>) {
   229	        channel.send(.reply, json: Reply(id: id, result: result))
   230	    }
   231	
   232	    // MARK: Events and state
   233	
   234	    func send(event: HostEvent) {
   235	        queue.async { [self] in
   236	            guard helloReceived, !ended else { return }
   237	            channel.send(.event, json: event)
   238	        }
   239	    }
   240	
   241	    func setActive(_ value: Bool, controlledBy: String?) {
   242	        queue.async { [self] in
   243	            active = value
   244	            if !value { releaseAll() }
   245	            channel.send(.event, json: HostEvent.controlledBy(controlledBy))
   246	        }
   247	    }
   248	
   249	    func locked() {
   250	        queue.async { [self] in
   251	            isLockedState = true
   252	            releaseAll()
   253	            channel.send(.event, json: HostEvent.locked(true))
   254	        }
   255	    }
   256	
   257	    func updatePermissions(_ p: Permissions) {
   258	        queue.async { [self] in
   259	            permissions = p
   260	            if !p.contains(.input) { releaseAll() }
   261	            channel.send(.event, json: HostEvent.permissions(p))
   262	        }
   263	    }
   264	
   265	    private func tick() {
   266	        guard helloReceived, !ended else { return }
   267	        if watch.isSilent(at: now) { releaseAll() }
   268	        if !timings.isEmpty, Int(now * 10) % 10 == 0 {
   269	            channel.send(.event, json: HostEvent.inputTimings(timings))
   270	            timings = []
   271	        }
   272	    }
   273	
   274	    func end(_ how: Ending) {
   275	        queue.async { [self] in
   276	            guard !ended else { return }
   277	            if case .goodbye(let g) = how { channel.send(Frame(.goodbye, (try? WireJSON.encode(g)) ?? Data()), thenClose: true) }
   278	            else { channel.close() }
   279	            closed()
   280	        }
   281	    }
   282	
   283	    private func closed() {
   284	        guard !ended else { return }
   285	        ended = true
   286	        timer?.cancel()
   287	        releaseAll()
   288	        if let id = historyID { core.history.end(id) }
   289	        core.unregister(self)
   290	    }
   291	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Sources/FerryKit/Session/Link.swift
nl -ba FerryHost/Session/HostCore.swift | sed -n '135,389p'
nl -ba FerryHost/Session/CommandRouter.swift
nl -ba FerryHost/Session/TrustStore.swift
nl -ba FerryHost/Session/Identity.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import Foundation
     2	import Network
     3	
     4	/// A reliable, ordered byte pipe: TCP in the apps, memory in tests.
     5	public protocol ByteLink: AnyObject, Sendable {
     6	    /// Starts delivery. Handlers are called on the link's own queue, in order, never concurrently.
     7	    func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void)
     8	    func send(_ data: Data)
     9	    func close()
    10	    /// A short human description of the far end, for logs.
    11	    var remoteDescription: String { get }
    12	}
    13	
    14	/// `ByteLink` over a Network.framework TCP connection.
    15	public final class TCPLink: ByteLink, @unchecked Sendable {
    16	    public let connection: NWConnection
    17	    private let queue: DispatchQueue
    18	    private var closed = false
    19	    private var onClose: (@Sendable (Error?) -> Void)?
    20	
    21	    public init(connection: NWConnection, label: String = "ferry.link") {
    22	        self.connection = connection
    23	        self.queue = DispatchQueue(label: label)
    24	    }
    25	
    26	    /// Opens an outgoing TCP connection with no-delay and keepalive.
    27	    public convenience init(endpoint: NWEndpoint, serviceClass: NWParameters.ServiceClass = .interactiveVoice) {
    28	        self.init(connection: NWConnection(to: endpoint, using: TCPLink.parameters(serviceClass: serviceClass)))
    29	    }
    30	
    31	    public static func parameters(serviceClass: NWParameters.ServiceClass = .interactiveVoice) -> NWParameters {
    32	        let tcp = NWProtocolTCP.Options()
    33	        tcp.noDelay = true
    34	        tcp.enableKeepalive = true
    35	        tcp.keepaliveIdle = 2
    36	        tcp.keepaliveInterval = 1
    37	        tcp.keepaliveCount = 3
    38	        tcp.connectionTimeout = 4
    39	        let p = NWParameters(tls: nil, tcp: tcp)
    40	        p.serviceClass = serviceClass
    41	        p.includePeerToPeer = true
    42	        return p
    43	    }
    44	
    45	    public var remoteDescription: String { "\(connection.endpoint)" }
    46	
    47	    public func start(onReceive: @escaping @Sendable (Data) -> Void, onClose: @escaping @Sendable (Error?) -> Void) {
    48	        queue.async { [self] in
    49	            self.onClose = onClose
    50	            connection.stateUpdateHandler = { [weak self] state in
    51	                guard let self else { return }
    52	                switch state {
    53	                case .failed(let e): self.finish(e)
    54	                case .cancelled: self.finish(nil)
    55	                case .waiting(let e): self.finish(e)
    56	                default: break
    57	                }
    58	            }
    59	            receiveLoop(onReceive)
    60	            connection.start(queue: queue)
    61	        }
    62	    }
    63	
    64	    private func receiveLoop(_ onReceive: @escaping @Sendable (Data) -> Void) {
    65	        connection.receive(minimumIncompleteLength: 1, maximumLength: 256 * 1024) { [weak self] data, _, isComplete, error in
    66	            guard let self else { return }
    67	            if let data, !data.isEmpty { onReceive(data) }
    68	            if let error { self.finish(error); return }
    69	            if isComplete { self.finish(nil); return }
    70	            if !self.closed { self.receiveLoop(onReceive) }
    71	        }
    72	    }
    73	
    74	    private func finish(_ error: Error?) {
    75	        guard !closed else { return }
    76	        closed = true
    77	        connection.cancel()
    78	        onClose?(error)
    79	        onClose = nil
    80	    }
    81	
    82	    public func send(_ data: Data) {
    83	        queue.async { [self] in
    84	            guard !closed else { return }
    85	            connection.send(content: data, completion: .contentProcessed { [weak self] error in
    86	                if let error { self?.finish(error) }
    87	            })
    88	        }
    89	    }
    90	
    91	    public func close() {
    92	        queue.async { [self] in finish(nil) }
    93	    }
    94	}
   135	    private func startControlSession(channel: SecureChannel, info: ChannelInfo, address: String) {
   136	        guard let phone = trust.phone(forKey: info.remoteStaticKey) else { channel.close(); return }
   137	        let session = ControlSession(core: self, channel: channel, phone: phone, address: address)
   138	        controls[ObjectIdentifier(session)] = session
   139	        session.start()
   140	    }
   141	
   142	    /// Called on `queue` once the session's hello has arrived.
   143	    func register(_ session: ControlSession) -> (active: Bool, controlledBy: String?) {
   144	        // The same phone reconnecting replaces its old session.
   145	        for (id, other) in controls where other !== session && other.phone.id == session.phone.id {
   146	            other.end(.goodbye(Goodbye(.takenOver, "Replaced by a new connection from the same phone.")))
   147	            controls[id] = nil
   148	            if activeID == id { activeID = nil }
   149	        }
   150	        if activeID == nil || controls[activeID!] == nil {
   151	            activeID = ObjectIdentifier(session)
   152	        }
   153	        trust.update(id: session.phone.id) { $0.lastSeen = Date() }
   154	        publishSessions()
   155	        let active = activeID == ObjectIdentifier(session)
   156	        return (active, active ? nil : controls[activeID!]?.phone.name)
   157	    }
   158	
   159	    func takeOver(_ session: ControlSession) {
   160	        queue.async { [self] in
   161	            guard controls[ObjectIdentifier(session)] != nil else { return }
   162	            if let id = activeID, id != ObjectIdentifier(session), let old = controls[id] {
   163	                old.end(.goodbye(Goodbye(.takenOver, "\(session.phone.name) took over.")))
   164	                controls[id] = nil
   165	            }
   166	            activeID = ObjectIdentifier(session)
   167	            session.setActive(true, controlledBy: nil)
   168	            publishSessions()
   169	        }
   170	    }
   171	
   172	    func isActive(_ session: ControlSession) -> Bool {
   173	        queue.sync { activeID == ObjectIdentifier(session) }
   174	    }
   175	
   176	    func unregister(_ session: ControlSession) {
   177	        queue.async { [self] in
   178	            let id = ObjectIdentifier(session)
   179	            controls[id] = nil
   180	            if activeID == id {
   181	                activeID = nil
   182	                // Hand control to another connected phone, if any, as standby promoted.
   183	                if let (nextID, next) = controls.first {
   184	                    activeID = nextID
   185	                    next.setActive(true, controlledBy: nil)
   186	                }
   187	            }
   188	            publishSessions()
   189	        }
   190	    }
   191	
   192	    private func publishSessions() {
   193	        let list = controls.map { id, s in
   194	            SessionSummary(id: s.phone.id, phoneName: s.phone.name, model: s.phone.model, active: id == activeID, address: s.address)
   195	        }
   196	        ui(.sessions(list.sorted { $0.active && !$1.active }))
   197	    }
   198	
   199	    func reportActivity(_ session: ControlSession, screen: Bool) {
   200	        ui(.activity(phoneName: session.phone.name, screen: screen))
   201	    }
   202	
   203	    /// Sends an event to every connected phone.
   204	    func broadcast(_ e: HostEvent) {
   205	        queue.async { [self] in controls.values.forEach { $0.send(event: e) } }
   206	    }
   207	
   208	    func frontAppChanged(bundleID: String, name: String) {
   209	        lastFrontApp.withLock { $0 = (bundleID, name) }
   210	        broadcast(.frontApp(bundleID: bundleID, name: name))
   211	        bumpEpoch()
   212	    }
   213	
   214	    func focusChanged(_ field: FocusedField?) {
   215	        lastFocus.withLock { $0 = field }
   216	        broadcast(.focus(field))
   217	        bumpEpoch()
   218	    }
   219	
   220	    // MARK: Typing epochs (PRD KEY-1)
   221	
   222	    var currentEpoch: UInt32 { queue.sync { typingEpoch } }
   223	
   224	    /// Ends the typing epoch: the Mac's caret may have moved.
   225	    func bumpEpoch() {
   226	        queue.async { [self] in
   227	            typingEpoch &+= 1
   228	            let e = typingEpoch
   229	            for s in controls.values { s.send(event: .typingEpoch(e)) }
   230	        }
   231	    }
   232	
   233	    // MARK: Pause, lock, local input, sleep
   234	
   235	    func setPaused(_ value: Bool) {
   236	        paused.withLock { $0 = value }
   237	        if value { injector.queue.async { [injector] in injector.releaseEverything() } }
   238	        queue.async { [self] in controls.values.forEach { $0.send(event: .paused(value)) } }
   239	        ui(.paused(value))
   240	    }
   241	
   242	    private func localInputStarted() {
   243	        injector.queue.async { [injector] in injector.releaseEverything() }
   244	        bumpEpoch()
   245	        queue.async { [self] in controls.values.forEach { $0.send(event: .localInput) } }
   246	    }
   247	
   248	    private func lockChanged(_ locked: Bool) {
   249	        ui(.locked(locked))
   250	        queue.async { [self] in
   251	            if locked {
   252	                injector.queue.async { [injector] in injector.releaseEverything() }
   253	                controls.values.forEach { $0.locked() }
   254	            } else {
   255	                // A fresh handshake after unlock (PRD CONN-7): the phones reconnect by themselves.
   256	                controls.values.forEach { $0.end(.goodbye(Goodbye(.locked, "The Mac was unlocked. Reconnecting."))) }
   257	                controls.removeAll()
   258	                activeID = nil
   259	                publishSessions()
   260	            }
   261	        }
   262	    }
   263	
   264	    private func goingToSleep() {
   265	        queue.sync { controls.values.forEach { $0.send(event: .goingToSleep) } }
   266	    }
   267	
   268	    func revoke(phoneID: String) {
   269	        queue.async { [self] in
   270	            for (id, s) in controls where s.phone.id == phoneID {
   271	                s.end(.goodbye(Goodbye(.revoked, "This phone was removed on the Mac.")))
   272	                controls[id] = nil
   273	                if activeID == id { activeID = nil }
   274	            }
   275	            publishSessions()
   276	        }
   277	    }
   278	
   279	    /// Stop from the pill or menu: ends the session but keeps the phone paired. The phone does not reconnect
   280	    /// by itself after this.
   281	    func revokeSession(phoneID: String) {
   282	        queue.async { [self] in
   283	            for (id, s) in controls where s.phone.id == phoneID {
   284	                s.end(.goodbye(Goodbye(.userStopped, "Stopped at the Mac.")))
   285	                controls[id] = nil
   286	                if activeID == id { activeID = nil }
   287	            }
   288	            publishSessions()
   289	        }
   290	    }
   291	
   292	    func permissionsChanged(phoneID: String) {
   293	        guard let phone = trust.all.first(where: { $0.id == phoneID }) else { return }
   294	        queue.async { [self] in
   295	            for s in controls.values where s.phone.id == phoneID { s.updatePermissions(phone.permissions) }
   296	        }
   297	    }
   298	
   299	    // MARK: Pairing (PRD PAIR-2, PAIR-3)
   300	
   301	    func openPairing() {
   302	        queue.async { [self] in
   303	            let window: PairingWindow
   304	            if pairing?.isOpen == true, let p = pairing, !p.isExpired(at: now) { window = p } else { window = PairingWindow(now: now) }
   305	            pairing = window
   306	            let invite = PairingInvite(hostPublicKey: identity.keyPair.publicKey, token: window.token,
   307	                                       port: server.port == 0 ? HostServer.defaultPort : server.port,
   308	                                       addresses: HostServer.localAddresses(), hostName: hostName)
   309	            guard let url = try? invite.url() else { return }
   310	            ui(.pairingOpened(invite: url, expiresAt: Date().addingTimeInterval(window.lifetime - (now - window.openedAt))))
   311	            queue.asyncAfter(deadline: .now() + window.lifetime + 0.5) { [weak self] in
   312	                guard let self, let p = self.pairing, p.token == window.token else { return }
   313	                self.closePairing()
   314	            }
   315	        }
   316	    }
   317	
   318	    func closePairing() {
   319	        queue.async { [self] in
   320	            pairing?.close()
   321	            pairing = nil
   322	            ui(.pairingClosed)
   323	        }
   324	    }
   325	
   326	    private func startPairSession(channel: SecureChannel, info: ChannelInfo) {
   327	        let s = PairSession(core: self, channel: channel, info: info)
   328	        pairSessions[s.id] = s
   329	        s.start()
   330	    }
   331	
   332	    /// The token from a pair session's first transport message.
   333	    func checkToken(_ token: Data, from session: PairSession) -> PairingWindow.Check {
   334	        guard var window = pairing else { return .closed }
   335	        let result = window.check(token, at: now)
   336	        pairing = window
   337	        switch result {
   338	        case .accepted:
   339	            backoff.succeeded()
   340	        case .reused:
   341	            // Someone else holds this QR: cancel whatever is waiting for Allow.
   342	            for (id, other) in pairSessions where other !== session && other.awaitingAllow {
   343	                other.finish(.tokenReused)
   344	                pairSessions[id] = nil
   345	            }
   346	            ui(.allowCancelled("Someone else used this pairing code. Start pairing again."))
   347	            pairing?.close()
   348	            pairing = nil
   349	            ui(.pairingClosed)
   350	        case .wrong, .expired, .closed:
   351	            backoff.failed(at: now)
   352	        }
   353	        if let d = try? JSONEncoder().encode(backoff) { UserDefaults.standard.set(d, forKey: "pairingBackoff") }
   354	        return result
   355	    }
   356	
   357	    func requestAllow(_ session: PairSession) {
   358	        ui(.allowRequest(AllowRequest(id: session.id, phoneName: session.phoneName, model: session.phoneModel,
   359	                                      matchCode: session.matchCode, publicKey: session.info.remoteStaticKey)))
   360	    }
   361	
   362	    /// The owner's decision on the Allow sheet.
   363	    func decide(_ id: UUID, allow: Bool, permissions: Permissions) {
   364	        queue.async { [self] in
   365	            guard let s = pairSessions.removeValue(forKey: id) else { return }
   366	            if allow {
   367	                let phone = PairedPhone(publicKey: s.info.remoteStaticKey, name: s.phoneName, model: s.phoneModel,
   368	                                        permissions: permissions.union(permissions.contains(.input) ? [] : []),
   369	                                        pairedAt: Date(), lastSeen: nil, blocked: false)
   370	                trust.add(phone)
   371	                s.finish(.allowed(hostID: identity.hostID, hostName: hostName, permissions: permissions))
   372	                pairing?.close()
   373	                pairing = nil
   374	                ui(.pairingClosed)
   375	                ui(.paired(phone))
   376	            } else {
   377	                s.finish(.declined)
   378	            }
   379	        }
   380	    }
   381	
   382	    func pairSessionEnded(_ s: PairSession) {
   383	        queue.async { [self] in
   384	            if pairSessions.removeValue(forKey: s.id) != nil, s.awaitingAllow {
   385	                ui(.allowCancelled("\(s.phoneName) stopped pairing."))
   386	            }
   387	        }
   388	    }
   389	}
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
    11	    private let running = Mutex<[UInt32: Process]>([:])
    12	
    13	    typealias Done = @Sendable (Result<ReplyValue, CommandFailure>) -> Void
    14	
    15	    func run(_ env: CommandEnvelope, for session: ControlSession, done: @escaping Done) {
    16	        guard let core else { return }
    17	        let injector = core.injector
    18	        switch env.command {
    19	        // Media and sound
    20	        case .media(let a):
    21	            injector.queue.async {
    22	                injector.systemKey(a == .playPause ? .play : a == .next ? .next : .previous)
    23	                done(.success(.done))
    24	            }
    25	        case .getVolume:
    26	            done(.success(.volume(Audio.currentVolume())))
    27	        case .setVolume(let v):
    28	            done(Audio.setVolume(v) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    29	        case .stepVolume(let up):
    30	            let cur = Audio.currentVolume()
    31	            guard let level = cur.level else { done(.failure(noVolume())); return }
    32	            _ = Audio.setVolume(level + (up ? 0.0625 : -0.0625))
    33	            done(.success(.volume(Audio.currentVolume())))
    34	        case .setMuted(let m):
    35	            done(Audio.setMuted(m) ? .success(.volume(Audio.currentVolume())) : .failure(noVolume()))
    36	        case .listOutputDevices:
    37	            done(.success(.outputDevices(Audio.outputDevices())))
    38	        case .setOutputDevice(let id):
    39	            done(Audio.setDefaultOutput(id) ? .success(.volume(Audio.currentVolume())) : .failure(CommandFailure(.failed, "Could not switch to that output.")))
    40	        case .stepBrightness(let up):
    41	            guard SystemInfo.hasBuiltInDisplay else {
    42	                done(.failure(CommandFailure(.unsupported, "Brightness works on the built-in display only. This Mac's screen is not open.")))
    43	                return
    44	            }
    45	            injector.queue.async { injector.systemKey(up ? .brightnessUp : .brightnessDown); done(.success(.done)) }
    46	        case .nowPlaying:
    47	            DispatchQueue.main.async { done(.success(.nowPlaying(NowPlayingReader.read()))) }
    48	
    49	        // Apps
    50	        case .listRunningApps:
    51	            DispatchQueue.main.async { done(.success(.runningApps(Apps.running()))) }
    52	        case .listInstalledApps:
    53	            work.async { done(.success(.installedApps(Apps.installed()))) }
    54	        case .activateApp(let id):
    55	            DispatchQueue.main.async { done(Apps.activate(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    56	        case .hideApp(let id):
    57	            DispatchQueue.main.async { done(Apps.hide(id) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    58	        case .quitApp(let id):
    59	            DispatchQueue.main.async { done(Apps.quit(id, force: false) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    60	        case .forceQuitApp(let id):
    61	            DispatchQueue.main.async { done(Apps.quit(id, force: true) ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not open."))) }
    62	        case .launchApp(let id):
    63	            Apps.launch(id) { ok in done(ok ? .success(.done) : .failure(CommandFailure(.notFound, "That app is not installed."))) }
    64	        case .appIcon(let id, let size):
    65	            DispatchQueue.main.async {
    66	                if let png = Apps.icon(id, size: min(max(size, 16), 256)) { done(.success(.icon(png))) }
    67	                else { done(.failure(CommandFailure(.notFound, "No icon."))) }
    68	            }
    69	        case .openURL(let s):
    70	            guard let url = URL(string: s), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else {
    71	                done(.failure(CommandFailure(.notPermitted, "Only web links open from the phone.")))
    72	                return
    73	            }
    74	            DispatchQueue.main.async { NSWorkspace.shared.open(url); done(.success(.done)) }
    75	
    76	        // System
    77	        case .power(let a):
    78	            power(a, done: done)
    79	        case .keepAwake(let on):
    80	            keepAwake.set(on, reason: "phone:\(session.phone.id)")
    81	            done(.success(.systemStatus(status())))
    82	        case .systemStatus:
    83	            done(.success(.systemStatus(status())))
    84	
    85	        // Shortcuts
    86	        case .listShortcuts:
    87	            work.async { [self] in done(listShortcuts()) }
    88	        case .runShortcut(let id, let input):
    89	            work.async { [self] in done(runShortcut(id, input: input, requestID: env.id)) }
    90	        case .cancel(let requestID):
    91	            running.withLock { $0[requestID]?.terminate() }
    92	            done(.success(.done))
    93	
    94	        // Clipboard
    95	        case .pasteToMac(let item):
    96	            DispatchQueue.main.async { Clipboard.write(item); done(.success(.done)) }
    97	        case .copyFromMac:
    98	            DispatchQueue.main.async { done(.success(.clipboard(Clipboard.read()))) }
    99	
   100	        case .keyboardClosed:
   101	            done(.success(.done))
   102	        case .startScreen, .updateScreen, .stopScreen, .requestKeyframe:
   103	            done(.failure(CommandFailure(.unsupported, "Screen arrives in a later build.")))
   104	        case .takeOver:
   105	            done(.success(.done))
   106	        }
   107	    }
   108	
   109	    private func noVolume() -> CommandFailure {
   110	        CommandFailure(.unsupported, "\(Audio.currentVolume().deviceName) has no volume control on the Mac. Use the device's own controls.")
   111	    }
   112	
   113	    func status() -> SystemStatus {
   114	        let b = SystemInfo.battery()
   115	        return SystemStatus(batteryPercent: b?.percent, charging: b?.charging, onPower: SystemInfo.onPower,
   116	                            keepingAwake: keepAwake.isOn, osVersion: SystemInfo.osVersion, model: SystemInfo.model)
   117	    }
   118	
   119	    // MARK: Power (PRD SYS-1 to SYS-3)
   120	
   121	    private func power(_ a: PowerAction, done: @escaping Done) {
   122	        guard let core else { return }
   123	        switch a {
   124	        case .lock:
   125	            core.injector.queue.async { core.injector.lockScreen() }
   126	            // Report success only once the session reads as locked.
   127	            work.asyncAfter(deadline: .now() + 1.5) {
   128	                done(SessionStateMonitor.readLocked() ? .success(.done) : .failure(CommandFailure(.failed, "The Mac did not lock. Its lock shortcut may be changed or turned off.")))
   129	            }
   130	        case .displayOff:
   131	            work.async { done(CommandRouter.exec("/usr/bin/pmset", ["displaysleepnow"]) == 0 ? .success(.done) : .failure(CommandFailure(.failed, "Could not turn the display off."))) }
   132	        case .sleep:
   133	            work.asyncAfter(deadline: .now() + 0.3) {
   134	                let port = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
   135	                let r = IOPMSleepSystem(port)
   136	                IOServiceClose(port)
   137	                done(r == kIOReturnSuccess ? .success(.done) : .failure(CommandFailure(.failed, "The Mac refused to sleep.")))
   138	            }
   139	        case .restart, .shutDown:
   140	            let verb = a == .restart ? "restart" : "shut down"
   141	            DispatchQueue.main.async {
   142	                let script = NSAppleScript(source: "tell application \"System Events\" to \(verb)")
   143	                var error: NSDictionary?
   144	                script?.executeAndReturnError(&error)
   145	                if let error {
   146	                    done(.failure(CommandFailure(.permissionMissing, "The Mac did not \(verb): \(error[NSAppleScript.errorMessage] ?? "Automation is not allowed"). An open document may also be waiting at the Mac.")))
   147	                } else {
   148	                    done(.success(.done))
   149	                }
   150	            }
   151	        }
   152	    }
   153	
   154	    // MARK: Shortcuts (PRD SC-1)
   155	
   156	    private func listShortcuts() -> Result<ReplyValue, CommandFailure> {
   157	        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
   158	        guard code == 0 else { return .failure(CommandFailure(.failed, "Could not read the Shortcuts library.")) }
   159	        let list = out.split(separator: "\n").compactMap { line -> ShortcutInfo? in
   160	            let s = String(line)
   161	            guard s.hasSuffix(")"), let open = s.range(of: " (", options: .backwards) else { return nil }
   162	            let id = String(s[open.upperBound..<s.index(before: s.endIndex)])
   163	            return ShortcutInfo(id: id, name: String(s[..<open.lowerBound]))
   164	        }
   165	        return .success(.shortcuts(list))
   166	    }
   167	
   168	    private func runShortcut(_ id: String, input: String?, requestID: UInt32) -> Result<ReplyValue, CommandFailure> {
   169	        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ferry-shortcut-\(UUID().uuidString)")
   170	        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
   171	        defer { try? FileManager.default.removeItem(at: dir) }
   172	        var args = ["run", id, "--output-path", dir.appendingPathComponent("out.txt").path, "--output-type", "public.plain-text"]
   173	        if let input {
   174	            let inURL = dir.appendingPathComponent("in.txt")
   175	            try? Data(String(input.prefix(100_000)).utf8).write(to: inURL)
   176	            args += ["--input-path", inURL.path]
   177	        }
   178	        let (code, _) = CommandRouter.run("/usr/bin/shortcuts", args, timeout: 60, register: { [weak self] p in
   179	            self?.running.withLock { $0[requestID] = p }
   180	        })
   181	        running.withLock { $0[requestID] = nil }
   182	        if code == -2 { return .failure(CommandFailure(.timedOut, "The shortcut took longer than 60 seconds. It may be waiting for an answer on the Mac.")) }
   183	        if code == 15 || code == -15 { return .failure(CommandFailure(.cancelled, "Stopped.")) }
   184	        guard code == 0 else { return .failure(CommandFailure(.failed, "The shortcut stopped with an error.")) }
   185	        let out = (try? String(contentsOf: dir.appendingPathComponent("out.txt"), encoding: .utf8)) ?? ""
   186	        return .success(.shortcutOutput(String(out.prefix(20_000))))
   187	    }
   188	
   189	    // MARK: Processes
   190	
   191	    @discardableResult
   192	    static func exec(_ path: String, _ args: [String]) -> Int32 { run(path, args, timeout: 10).0 }
   193	
   194	    /// Runs a tool with an argument array (never a shell string). Returns (-2, "") on timeout.
   195	    static func run(_ path: String, _ args: [String], timeout: TimeInterval,
   196	                    register: ((Process) -> Void)? = nil) -> (Int32, String) {
   197	        let p = Process()
   198	        p.executableURL = URL(fileURLWithPath: path)
   199	        p.arguments = args
   200	        let pipe = Pipe()
   201	        p.standardOutput = pipe
   202	        p.standardError = Pipe()
   203	        do { try p.run() } catch { return (-1, "") }
   204	        register?(p)
   205	        let deadline = Date().addingTimeInterval(timeout)
   206	        var data = Data()
   207	        let reader = DispatchQueue(label: "ferry.proc.read")
   208	        let group = DispatchGroup()
   209	        group.enter()
   210	        let box = DataBox()
   211	        reader.async {
   212	            box.data = pipe.fileHandleForReading.readDataToEndOfFile()
   213	            group.leave()
   214	        }
   215	        while p.isRunning, Date() < deadline { usleep(20_000) }
   216	        if p.isRunning {
   217	            p.terminate()
   218	            _ = group.wait(timeout: .now() + 1)
   219	            return (-2, "")
   220	        }
   221	        _ = group.wait(timeout: .now() + 2)
   222	        data = box.data
   223	        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
   224	    }
   225	}
   226	
   227	private final class DataBox: @unchecked Sendable { var data = Data() }
     1	import Foundation
     2	import CryptoKit
     3	import Synchronization
     4	import FerryKit
     5	
     6	/// A phone the owner allowed at this Mac.
     7	struct PairedPhone: Codable, Sendable, Equatable, Identifiable {
     8	    var publicKey: Data
     9	    var name: String
    10	    var model: String
    11	    var permissions: Permissions
    12	    var pairedAt: Date
    13	    var lastSeen: Date?
    14	    var blocked: Bool
    15	
    16	    var id: String { PairedPhone.id(for: publicKey) }
    17	
    18	    /// A short, stable fingerprint of a phone key.
    19	    static func id(for key: Data) -> String {
    20	        SHA256.hash(data: key).prefix(8).map { String(format: "%02x", $0) }.joined()
    21	    }
    22	}
    23	
    24	/// Paired and blocked phones, saved as JSON in Application Support. Public keys are not secret.
    25	final class TrustStore: Sendable {
    26	    private let state: Mutex<[String: PairedPhone]>
    27	    private let url: URL
    28	    private let writeQueue = DispatchQueue(label: "ferry.host.trust.write")
    29	
    30	    init(directory: URL) {
    31	        url = directory.appendingPathComponent("phones.json")
    32	        var loaded: [String: PairedPhone] = [:]
    33	        if let data = try? Data(contentsOf: url), let list = try? JSONDecoder().decode([PairedPhone].self, from: data) {
    34	            for p in list { loaded[p.id] = p }
    35	        }
    36	        state = Mutex(loaded)
    37	    }
    38	
    39	    var all: [PairedPhone] {
    40	        state.withLock { Array($0.values) }.sorted { $0.pairedAt < $1.pairedAt }
    41	    }
    42	
    43	    func phone(forKey key: Data) -> PairedPhone? {
    44	        state.withLock { $0[PairedPhone.id(for: key)] }
    45	    }
    46	
    47	    /// May this key open control, video or bulk channels?
    48	    func isTrusted(_ key: Data) -> Bool {
    49	        guard let p = phone(forKey: key) else { return false }
    50	        return !p.blocked
    51	    }
    52	
    53	    func isBlocked(_ key: Data) -> Bool { phone(forKey: key)?.blocked ?? false }
    54	
    55	    func add(_ phone: PairedPhone) { mutate { $0[phone.id] = phone } }
    56	
    57	    func update(id: String, _ change: @Sendable (inout PairedPhone) -> Void) {
    58	        mutate { phones in
    59	            if var p = phones[id] {
    60	                change(&p)
    61	                phones[id] = p
    62	            }
    63	        }
    64	    }
    65	
    66	    func forget(id: String) { mutate { $0[id] = nil } }
    67	
    68	    private func mutate(_ body: (inout [String: PairedPhone]) -> Void) {
    69	        let snapshot = state.withLock { phones -> [PairedPhone] in
    70	            body(&phones)
    71	            return Array(phones.values)
    72	        }
    73	        let url = url
    74	        writeQueue.async {
    75	            guard let data = try? JSONEncoder().encode(snapshot) else { return }
    76	            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    77	            try? data.write(to: url, options: .atomic)
    78	        }
    79	    }
    80	}
    81	
    82	/// Connection history (PRD PAIR-7), kept for 30 days.
    83	final class History: Sendable {
    84	    struct Entry: Codable, Sendable, Identifiable, Equatable {
    85	        var id: UUID
    86	        var phoneID: String
    87	        var phoneName: String
    88	        var start: Date
    89	        var end: Date?
    90	        var used: Permissions
    91	    }
    92	
    93	    private let state: Mutex<[Entry]>
    94	    private let url: URL
    95	    private let writeQueue = DispatchQueue(label: "ferry.host.history.write")
    96	
    97	    init(directory: URL) {
    98	        url = directory.appendingPathComponent("history.json")
    99	        let loaded = (try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: url))) ?? []
   100	        let cutoff = Date().addingTimeInterval(-30 * 86_400)
   101	        state = Mutex(loaded.filter { $0.start > cutoff })
   102	    }
   103	
   104	    var entries: [Entry] { state.withLock { $0 }.sorted { $0.start > $1.start } }
   105	
   106	    func begin(phoneID: String, phoneName: String) -> UUID {
   107	        let e = Entry(id: UUID(), phoneID: phoneID, phoneName: phoneName, start: Date(), end: nil, used: [])
   108	        mutate { $0.append(e) }
   109	        return e.id
   110	    }
   111	
   112	    func used(_ p: Permissions, in id: UUID) {
   113	        let already = state.withLock { list in list.first(where: { $0.id == id })?.used.isSuperset(of: p) ?? true }
   114	        if already { return }
   115	        mutate { list in
   116	            if let i = list.firstIndex(where: { $0.id == id }) { list[i].used.formUnion(p) }
   117	        }
   118	    }
   119	
   120	    func end(_ id: UUID) {
   121	        mutate { list in
   122	            if let i = list.firstIndex(where: { $0.id == id }) { list[i].end = Date() }
   123	        }
   124	    }
   125	
   126	    private func mutate(_ body: (inout [Entry]) -> Void) {
   127	        let snapshot = state.withLock { list -> [Entry] in
   128	            body(&list)
   129	            return list
   130	        }
   131	        let url = url
   132	        writeQueue.async {
   133	            guard let data = try? JSONEncoder().encode(snapshot) else { return }
   134	            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
   135	            try? data.write(to: url, options: .atomic)
   136	        }
   137	    }
   138	}
     1	import Foundation
     2	import Security
     3	import FerryKit
     4	
     5	/// The Mac's long-term identity: its Noise key pair (in the Keychain) and a random host ID.
     6	struct HostIdentity: Sendable {
     7	    let keyPair: NoiseKeyPair
     8	    let hostID: String
     9	    /// Which keychain holds the key: the data-protection keychain when the build is provisioned for it.
    10	    let keychain: String
    11	
    12	    private static let service = "com.hatim.ferry.host.identity"
    13	    private static let account = "static-key"
    14	
    15	    static func loadOrCreate() throws -> HostIdentity {
    16	        let defaults = UserDefaults.standard
    17	        let hostID: String
    18	        if let id = defaults.string(forKey: "hostID") {
    19	            hostID = id
    20	        } else {
    21	            hostID = UUID().uuidString.lowercased()
    22	            defaults.set(hostID, forKey: "hostID")
    23	        }
    24	        for useDataProtection in [true, false] {
    25	            switch read(dataProtection: useDataProtection) {
    26	            case .found(let raw):
    27	                return HostIdentity(keyPair: try NoiseKeyPair(privateKeyRaw: raw), hostID: hostID,
    28	                                    keychain: useDataProtection ? "data protection" : "login")
    29	            case .missing:
    30	                let pair = NoiseKeyPair.generate()
    31	                if write(pair.privateKeyRaw, dataProtection: useDataProtection) {
    32	                    return HostIdentity(keyPair: pair, hostID: hostID, keychain: useDataProtection ? "data protection" : "login")
    33	                }
    34	            case .unavailable:
    35	                continue
    36	            }
    37	        }
    38	        throw HostError.keychain("Could not store the Mac's key in the Keychain.")
    39	    }
    40	
    41	    private enum ReadResult { case found(Data), missing, unavailable }
    42	
    43	    private static func baseQuery(dataProtection: Bool) -> [String: Any] {
    44	        var q: [String: Any] = [
    45	            kSecClass as String: kSecClassGenericPassword,
    46	            kSecAttrService as String: service,
    47	            kSecAttrAccount as String: account,
    48	        ]
    49	        if dataProtection { q[kSecUseDataProtectionKeychain as String] = true }
    50	        return q
    51	    }
    52	
    53	    private static func read(dataProtection: Bool) -> ReadResult {
    54	        var q = baseQuery(dataProtection: dataProtection)
    55	        q[kSecReturnData as String] = true
    56	        q[kSecMatchLimit as String] = kSecMatchLimitOne
    57	        var out: CFTypeRef?
    58	        let status = SecItemCopyMatching(q as CFDictionary, &out)
    59	        switch status {
    60	        case errSecSuccess:
    61	            if let d = out as? Data, d.count == 32 { return .found(d) }
    62	            return .missing
    63	        case errSecItemNotFound:
    64	            return .missing
    65	        default:
    66	            return .unavailable
    67	        }
    68	    }
    69	
    70	    private static func write(_ raw: Data, dataProtection: Bool) -> Bool {
    71	        var q = baseQuery(dataProtection: dataProtection)
    72	        q[kSecValueData as String] = raw
    73	        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    74	        q[kSecAttrSynchronizable as String] = false
    75	        q[kSecAttrLabel as String] = "Ferry Host identity"
    76	        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    77	    }
    78	}
    79	
    80	enum HostError: Error, LocalizedError {
    81	    case keychain(String)
    82	    case listener(String)
    83	
    84	    var errorDescription: String? {
    85	        switch self {
    86	        case .keychain(let s), .listener(let s): s
    87	        }
    88	    }
    89	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'trust\\.(forget|update|add)|revoke\\(|permissionsChanged|blocked' FerryHost Ferry | head -200
nl -ba FerryHost/Input/Injector.swift
nl -ba FerryHost/Input/KeyboardLayoutMap.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Session/TrustStore.swift:14:    var blocked: Bool
FerryHost/Session/TrustStore.swift:24:/// Paired and blocked phones, saved as JSON in Application Support. Public keys are not secret.
FerryHost/Session/TrustStore.swift:50:        return !p.blocked
FerryHost/Session/TrustStore.swift:53:    func isBlocked(_ key: Data) -> Bool { phone(forKey: key)?.blocked ?? false }
FerryHost/Session/HostCore.swift:153:        trust.update(id: session.phone.id) { $0.lastSeen = Date() }
FerryHost/Session/HostCore.swift:268:    func revoke(phoneID: String) {
FerryHost/Session/HostCore.swift:292:    func permissionsChanged(phoneID: String) {
FerryHost/Session/HostCore.swift:369:                                        pairedAt: Date(), lastSeen: nil, blocked: false)
FerryHost/Session/HostCore.swift:370:                trust.add(phone)
FerryHost/App/HostController.swift:132:        core?.trust.forget(id: phone.id)
FerryHost/App/HostController.swift:133:        core?.revoke(phoneID: phone.id)
FerryHost/App/HostController.swift:137:    func setBlocked(_ phone: PairedPhone, _ blocked: Bool) {
FerryHost/App/HostController.swift:138:        core?.trust.update(id: phone.id) { $0.blocked = blocked }
FerryHost/App/HostController.swift:139:        if blocked { core?.revoke(phoneID: phone.id) }
FerryHost/App/HostController.swift:144:        core?.trust.update(id: phone.id) { if on { $0.permissions.insert(p) } else { $0.permissions.remove(p) } }
FerryHost/App/HostController.swift:145:        core?.permissionsChanged(phoneID: phone.id)
Ferry/Connection/MacConnection.swift:205:            case .blocked?, .notPaired?: state = .stopped("The Mac does not accept this phone. Pair again at the Mac.")
Ferry/Modes/Onboarding.swift:76:                    Row(icon: "plus", title: "Add by address", subtitle: "For Tailscale or blocked networks") { model.onboarding = .address }
FerryHost/UI/Views.swift:44:                    Text(live != nil ? (live!.active ? "In control" : "Connected") : phone.blocked ? "Blocked" : lastSeen(phone))
FerryHost/UI/Views.swift:321:                                Button(phone.blocked ? "Unblock" : "Block") { host.setBlocked(phone, !phone.blocked) }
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
    60	        _ = raw
    61	    }
    62	
    63	    /// Moves the pointer to a normalised position on a display.
    64	    func move(toDisplay id: CGDirectDisplayID, x: Double, y: Double) {
    65	        let b = CGDisplayBounds(id)
    66	        guard !b.isEmpty else { return }
    67	        let target = CGPoint(x: b.minX + x * (b.width - 1), y: b.minY + y * (b.height - 1))
    68	        let cur = currentPosition()
    69	        move(dx: target.x - cur.x, dy: target.y - cur.y, raw: false, modifiers: [])
    70	    }
    71	
    72	    func button(_ b: MouseButton, down: Bool, modifiers: CGEventFlags) {
    73	        let p = currentPosition()
    74	        let now = ProcessInfo.processInfo.systemUptime
    75	        if down {
    76	            var count = 1
    77	            if let last = lastClick, last.button == b, now - last.time <= NSEvent.doubleClickInterval,
    78	               hypot(p.x - last.point.x, p.y - last.point.y) <= 5 {
    79	                count = min(last.count + 1, 3)
    80	            }
    81	            lastClick = (b, now, p, count)
    82	            buttonsDown.insert(b)
    83	        } else {
    84	            buttonsDown.remove(b)
    85	        }
    86	        let (type, cg): (CGEventType, CGMouseButton) = switch (b, down) {
    87	        case (.left, true): (.leftMouseDown, .left)
    88	        case (.left, false): (.leftMouseUp, .left)
    89	        case (.right, true): (.rightMouseDown, .right)
    90	        case (.right, false): (.rightMouseUp, .right)
    91	        case (.middle, true): (.otherMouseDown, .center)
    92	        case (.middle, false): (.otherMouseUp, .center)
    93	        }
    94	        guard let e = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: cg) else { return }
    95	        e.setIntegerValueField(.mouseEventClickState, value: Int64(lastClick?.count ?? 1))
    96	        e.flags = modifiers.union(modifiersFromKeys)
    97	        post(e)
    98	    }
    99	
   100	    /// Scrolls by a finger movement in points; natural scrolling follows the Mac's own setting.
   101	    func scroll(fingerDX: Double, fingerDY: Double, phase: ScrollPhase, momentum: MomentumPhase) {
   102	        let natural = Injector.naturalScrolling()
   103	        let sign: Double = natural ? 1 : -1
   104	        let wheelY = fingerDY * sign, wheelX = fingerDX * sign
   105	        guard let e = CGEvent(scrollWheelEvent2Source: source, units: .pixel, wheelCount: 2,
   106	                              wheel1: Int32(wheelY.rounded()), wheel2: Int32(wheelX.rounded()), wheel3: 0) else { return }
   107	        e.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
   108	        e.setDoubleValueField(.scrollWheelEventPointDeltaAxis1, value: wheelY)
   109	        e.setDoubleValueField(.scrollWheelEventPointDeltaAxis2, value: wheelX)
   110	        e.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1, value: wheelY)
   111	        e.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2, value: wheelX)
   112	        e.setIntegerValueField(.scrollWheelEventScrollPhase, value: Injector.phaseValue(phase))
   113	        e.setIntegerValueField(.scrollWheelEventMomentumPhase, value: Int64(momentum.rawValue))
   114	        e.location = currentPosition()
   115	        e.flags = modifiersFromKeys
   116	        post(e)
   117	    }
   118	
   119	    // MARK: Keys
   120	
   121	    func key(_ code: UInt16, down: Bool, modifiers: CGEventFlags) {
   122	        if let mod = KeyCode.modifiers[code] {
   123	            let flag = Injector.flags(for: mod)
   124	            if down { modifiersFromKeys.insert(flag) } else { modifiersFromKeys.remove(flag) }
   125	            guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
   126	            e.type = .flagsChanged
   127	            e.flags = modifiersFromKeys.union(modifiers)
   128	            post(e)
   129	            return
   130	        }
   131	        if down { keysDown.insert(code) } else { keysDown.remove(code) }
   132	        postKey(code, down: down, flags: modifiers.union(modifiersFromKeys).union(Injector.extraFlags(for: code)))
   133	        if down { startRepeat(code, flags: modifiers) } else if repeatingKey == code { stopRepeat() }
   134	    }
   135	
   136	    /// Presses and releases a key with exactly these modifiers, independent of anything held.
   137	    func tap(_ code: UInt16, flags: CGEventFlags) {
   138	        let f = flags.union(Injector.extraFlags(for: code))
   139	        postKey(code, down: true, flags: f)
   140	        postKey(code, down: false, flags: f)
   141	    }
   142	
   143	    private func postKey(_ code: UInt16, down: Bool, flags: CGEventFlags, autorepeat: Bool = false) {
   144	        guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
   145	        e.flags = flags
   146	        if autorepeat { e.setIntegerValueField(.keyboardEventAutorepeat, value: 1) }
   147	        post(e)
   148	    }
   149	
   150	    private func startRepeat(_ code: UInt16, flags: CGEventFlags) {
   151	        stopRepeat()
   152	        repeatingKey = code
   153	        let t = DispatchSource.makeTimerSource(queue: queue)
   154	        let delay = max(0.15, NSEvent.keyRepeatDelay), interval = max(0.015, NSEvent.keyRepeatInterval)
   155	        t.schedule(deadline: .now() + delay, repeating: interval)
   156	        t.setEventHandler { [weak self] in
   157	            guard let self, self.keysDown.contains(code) else { self?.stopRepeat(); return }
   158	            self.postKey(code, down: true, flags: flags.union(self.modifiersFromKeys).union(Injector.extraFlags(for: code)), autorepeat: true)
   159	        }
   160	        repeatTimer = t
   161	        t.resume()
   162	    }
   163	
   164	    private func stopRepeat() {
   165	        repeatTimer?.cancel()
   166	        repeatTimer = nil
   167	        repeatingKey = nil
   168	    }
   169	
   170	    /// Releases every key, modifier and button this injector holds.
   171	    func releaseEverything() {
   172	        stopRepeat()
   173	        for code in keysDown { postKey(code, down: false, flags: []) }
   174	        keysDown = []
   175	        if !modifiersFromKeys.isEmpty {
   176	            modifiersFromKeys = []
   177	            if let e = CGEvent(keyboardEventSource: source, virtualKey: KeyCode.command, keyDown: false) {
   178	                e.type = .flagsChanged
   179	                e.flags = []
   180	                post(e)
   181	            }
   182	        }
   183	        for b in buttonsDown { button(b, down: false, modifiers: []) }
   184	        buttonsDown = []
   185	    }
   186	
   187	    // MARK: Text (PRD KEY-2)
   188	
   189	    enum TextPath: String, Sendable { case keys, unicode, paste }
   190	
   191	    /// Types text one grapheme cluster at a time, each through one path.
   192	    func type(_ text: String, deleting: Int, pasteApp: Bool) {
   193	        lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime }
   194	        defer { lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime } }
   195	        for _ in 0..<deleting { tap(KeyCode.delete, flags: []) }
   196	        guard !text.isEmpty else { return }
   197	        if pasteApp, text.contains(where: { layout.lookup($0) == nil && !$0.isNewline }) {
   198	            Paster.paste(text) { [weak self] in self?.tap(KeyCode.v, flags: .maskCommand) }
   199	            return
   200	        }
   201	        for ch in text.precomposedStringWithCanonicalMapping {
   202	            if ch == "\n" || ch == "\r\n" || ch == "\r" { tap(KeyCode.returnKey, flags: []); continue }
   203	            if ch == "\t" { tap(KeyCode.tab, flags: []); continue }
   204	            if let (code, flags) = layout.lookup(ch) {
   205	                tap(code, flags: flags)
   206	            } else {
   207	                typeUnicode(String(ch))
   208	            }
   209	        }
   210	    }
   211	
   212	    private func typeUnicode(_ s: String) {
   213	        let units = Array(s.utf16)
   214	        for chunk in stride(from: 0, to: units.count, by: 20).map({ Array(units[$0..<min($0 + 20, units.count)]) }) {
   215	            for down in [true, false] {
   216	                guard let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
   217	                e.flags = []
   218	                e.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: chunk)
   219	                post(e)
   220	            }
   221	        }
   222	    }
   223	
   224	    // MARK: Gestures, media, system keys
   225	
   226	    func gesture(_ g: GestureShortcut) {
   227	        switch g {
   228	        case .missionControl:
   229	            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Mission Control.app"))
   230	        case .appExpose:
   231	            tap(KeyCode.down, flags: .maskControl)
   232	        case .spaceLeft:
   233	            tap(KeyCode.left, flags: .maskControl)
   234	        case .spaceRight:
   235	            tap(KeyCode.right, flags: .maskControl)
   236	        case .showDesktop:
   237	            tap(KeyCode.f11, flags: [])
   238	        case .zoomIn:
   239	            tap(KeyCode.equal, flags: .maskCommand)
   240	        case .zoomOut:
   241	            tap(KeyCode.minus, flags: .maskCommand)
   242	        }
   243	    }
   244	
   245	    enum SystemKey: Int32 {
   246	        case soundUp = 0, soundDown = 1, brightnessUp = 2, brightnessDown = 3, mute = 7
   247	        case play = 16, next = 17, previous = 18
   248	    }
   249	
   250	    /// Media and brightness keys go through the HID tap, where the system's media key handler listens.
   251	    func systemKey(_ key: SystemKey) {
   252	        for down in [true, false] {
   253	            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
   254	            let data1 = Int((key.rawValue << 16) | ((down ? 0xA : 0xB) << 8))
   255	            guard let ev = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags,
   256	                                              timestamp: 0, windowNumber: 0, context: nil, subtype: 8,
   257	                                              data1: data1, data2: -1),
   258	                  let cg = ev.cgEvent else { continue }
   259	            lastHIDPost.withLock { $0 = ProcessInfo.processInfo.systemUptime }
   260	            cg.post(tap: .cghidEventTap)
   261	        }
   262	    }
   263	
   264	    /// Locks the screen with the system shortcut ⌃⌘Q.
   265	    func lockScreen() { tap(KeyCode.q, flags: [.maskControl, .maskCommand]) }
   266	
   267	    // MARK: Helpers
   268	
   269	    private func post(_ e: CGEvent) {
   270	        lastPost.withLock { $0 = ProcessInfo.processInfo.systemUptime }
   271	        e.post(tap: .cgSessionEventTap)
   272	    }
   273	
   274	    /// The real pointer position when nothing of ours is in flight, else our tracked one.
   275	    private func currentPosition() -> CGPoint {
   276	        let real = CGEvent(source: nil)?.location ?? position
   277	        if hypot(real.x - position.x, real.y - position.y) > 2, buttonsDown.isEmpty { position = real }
   278	        return position
   279	    }
   280	
   281	    static func desktopBounds() -> CGRect {
   282	        var count: UInt32 = 0
   283	        CGGetActiveDisplayList(0, nil, &count)
   284	        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
   285	        CGGetActiveDisplayList(count, &ids, &count)
   286	        return ids.map { CGDisplayBounds($0) }.reduce(CGRect.null) { $0.union($1) }
   287	    }
   288	
   289	    static func naturalScrolling() -> Bool {
   290	        let v = UserDefaults(suiteName: ".GlobalPreferences")?.object(forKey: "com.apple.swipescrolldirection") as? Bool
   291	        return v ?? true
   292	    }
   293	
   294	    static func phaseValue(_ p: ScrollPhase) -> Int64 {
   295	        switch p {
   296	        case .none: 0
   297	        case .began: 1
   298	        case .changed: 4
   299	        case .ended: 8
   300	        case .cancelled: 16
   301	        case .mayBegin: 128
   302	        }
   303	    }
   304	
   305	    static func flags(for m: ModifierKeys) -> CGEventFlags {
   306	        var f: CGEventFlags = []
   307	        if m.contains(.shift) { f.insert(.maskShift) }
   308	        if m.contains(.control) { f.insert(.maskControl) }
   309	        if m.contains(.option) { f.insert(.maskAlternate) }
   310	        if m.contains(.command) { f.insert(.maskCommand) }
   311	        if m.contains(.function) { f.insert(.maskSecondaryFn) }
   312	        if m.contains(.capsLock) { f.insert(.maskAlphaShift) }
   313	        return f
   314	    }
   315	
   316	    /// Arrow and function keys carry these flags on a real keyboard; some shortcuts only match with them.
   317	    static func extraFlags(for code: UInt16) -> CGEventFlags {
   318	        let arrows: Set<UInt16> = [KeyCode.left, KeyCode.right, KeyCode.up, KeyCode.down]
   319	        if arrows.contains(code) { return [.maskNumericPad, .maskSecondaryFn] }
   320	        if KeyCode.functionKeys.contains(code) || [KeyCode.home, KeyCode.end, KeyCode.pageUp, KeyCode.pageDown, KeyCode.forwardDelete].contains(code) {
   321	            return [.maskSecondaryFn]
   322	        }
   323	        return []
   324	    }
   325	}
     1	import AppKit
     2	import Carbon
     3	import Synchronization
     4	
     5	/// Which characters the Mac's current keyboard layout can type with one key plus at most Shift and Option,
     6	/// and no dead key (PRD KEY-2). Rebuilt when the input source changes. An input method (Japanese, Chinese)
     7	/// turns the map off, because it would intercept raw keys.
     8	final class KeyboardLayoutMap: Sendable {
     9	    private let map = Mutex<[Character: (UInt16, CGEventFlags)]>([:])
    10	    private let inputSourceName = Mutex<String>("")
    11	
    12	    init() {
    13	        rebuild()
    14	        DistributedNotificationCenter.default().addObserver(
    15	            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
    16	            object: nil, queue: nil
    17	        ) { [weak self] _ in self?.rebuild() }
    18	    }
    19	
    20	    var currentSourceName: String { inputSourceName.withLock { $0 } }
    21	
    22	    func lookup(_ ch: Character) -> (UInt16, CGEventFlags)? {
    23	        map.withLock { $0[ch] }
    24	    }
    25	
    26	    func rebuild() {
    27	        var built: [Character: (UInt16, CGEventFlags)] = [:]
    28	        defer { map.withLock { $0 = built } }
    29	
    30	        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return }
    31	        let name = KeyboardLayoutMap.string(current, kTISPropertyLocalizedName) ?? "?"
    32	        inputSourceName.withLock { $0 = name }
    33	        if let type = KeyboardLayoutMap.string(current, kTISPropertyInputSourceType),
    34	           type == (kTISTypeKeyboardInputMethodModeEnabled as String) || type == (kTISTypeKeyboardInputMode as String) {
    35	            return
    36	        }
    37	        guard let layoutSource = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
    38	              let raw = TISGetInputSourceProperty(layoutSource, kTISPropertyUnicodeKeyLayoutData) else { return }
    39	        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
    40	        let kbType = UInt32(LMGetKbdType())
    41	        // Fewest modifiers first, so "a" maps to the plain key, not Option-something.
    42	        let combos: [(UInt32, CGEventFlags)] = [
    43	            (0, []), (UInt32(shiftKey >> 8), .maskShift),
    44	            (UInt32(optionKey >> 8), .maskAlternate), (UInt32((shiftKey | optionKey) >> 8), [.maskShift, .maskAlternate]),
    45	        ]
    46	        let skip: Set<UInt16> = [36, 48, 49, 51, 53, 71, 76] // return, tab, space handled elsewhere; delete, esc, clear, enter
    47	        data.withUnsafeBytes { buffer in
    48	            guard let base = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return }
    49	            for (modState, flags) in combos {
    50	                for code in UInt16(0)..<UInt16(51) where !skip.contains(code) {
    51	                    var deadKeyState: UInt32 = 0
    52	                    var length = 0
    53	                    var chars = [UniChar](repeating: 0, count: 8)
    54	                    let status = UCKeyTranslate(base, code, UInt16(kUCKeyActionDown), modState, kbType,
    55	                                                0, &deadKeyState, chars.count, &length, &chars)
    56	                    guard status == noErr, deadKeyState == 0, length > 0 else { continue }
    57	                    let s = String(utf16CodeUnits: chars, count: length)
    58	                    guard s.count == 1, let ch = s.first, !ch.isNewline,
    59	                          ch.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else { continue }
    60	                    if built[ch] == nil { built[ch] = (code, flags) }
    61	                }
    62	            }
    63	        }
    64	        // Space is always the space key.
    65	        built[" "] = (49, [])
    66	    }
    67	
    68	    private static func string(_ source: TISInputSource, _ key: CFString) -> String? {
    69	        guard let p = TISGetInputSourceProperty(source, key) else { return nil }
    70	        return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
    71	    }
    72	}
    73	
    74	/// The paste path for apps that ignore Unicode events (PRD KEY-2): save every item, write the text, press ⌘V,
    75	/// and restore the saved items only if nobody else wrote to the pasteboard in the meantime.
    76	enum Paster {
    77	    static let handoffDelay: TimeInterval = 0.3
    78	
    79	    static func paste(_ text: String, pressPaste: @escaping @Sendable () -> Void) {
    80	        DispatchQueue.main.async {
    81	            let pb = NSPasteboard.general
    82	            let saved: [NSPasteboardItem] = (pb.pasteboardItems ?? []).map { item in
    83	                let copy = NSPasteboardItem()
    84	                for type in item.types {
    85	                    if let d = item.data(forType: type) { copy.setData(d, forType: type) }
    86	                }
    87	                return copy
    88	            }
    89	            pb.clearContents()
    90	            pb.setString(text, forType: .string)
    91	            let ours = pb.changeCount
    92	            pressPaste()
    93	            DispatchQueue.main.asyncAfter(deadline: .now() + handoffDelay) {
    94	                guard pb.changeCount == ours else { return }
    95	                pb.clearContents()
    96	                if !saved.isEmpty { pb.writeObjects(saved) }
    97	            }
    98	        }
    99	    }
   100	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'nl -ba FerryHost/System/Monitors.swift
nl -ba FerryHost/Focus/FocusWatcher.swift' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import CoreGraphics
     3	import Synchronization
     4	
     5	/// "Local input wins" (PRD HOST-5): when the Mac's own keyboard, mouse or trackpad is used, phone input pauses
     6	/// for a moment. Ferry posts at the session tap; the per-type hardware idle counters then move only for real
     7	/// hardware, and for Ferry's own media keys (HID tap), which are ignored here.
     8	final class LocalInputMonitor: @unchecked Sendable {
     9	    static let holdOff: TimeInterval = 2
    10	
    11	    private let queue = DispatchQueue(label: "ferry.host.localinput")
    12	    private var timer: DispatchSourceTimer?
    13	    private let injector: Injector
    14	    private let onLocalInput: @Sendable () -> Void
    15	    let pausedUntil = Mutex<TimeInterval>(0)
    16	
    17	    init(injector: Injector, onLocalInput: @escaping @Sendable () -> Void) {
    18	        self.injector = injector
    19	        self.onLocalInput = onLocalInput
    20	    }
    21	
    22	    func start() {
    23	        let t = DispatchSource.makeTimerSource(queue: queue)
    24	        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(20))
    25	        t.setEventHandler { [weak self] in self?.tick() }
    26	        timer = t
    27	        t.resume()
    28	    }
    29	
    30	    /// Per-type counters only: injected events reset the "any event" counter when they move the pointer, but
    31	    /// leave these alone (measured on this Mac, 2026-10-10).
    32	    static let hardwareTypes: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseDragged, .rightMouseDown,
    33	                                               .rightMouseDragged, .otherMouseDown, .scrollWheel, .keyDown, .flagsChanged]
    34	
    35	    private func tick() {
    36	        let idle = LocalInputMonitor.hardwareTypes
    37	            .map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }
    38	            .min() ?? .infinity
    39	        guard idle < 0.12 else { return }
    40	        let now = ProcessInfo.processInfo.systemUptime
    41	        let lastHID = injector.lastHIDPost.withLock { $0 }
    42	        // Our own media keys reset the counter; ignore activity right after one.
    43	        if abs((now - idle) - lastHID) < 0.08 { return }
    44	        let wasPaused = isPaused(at: now)
    45	        pausedUntil.withLock { $0 = now + LocalInputMonitor.holdOff }
    46	        if !wasPaused { onLocalInput() }
    47	    }
    48	
    49	    func isPaused(at now: TimeInterval = ProcessInfo.processInfo.systemUptime) -> Bool {
    50	        pausedUntil.withLock { now < $0 }
    51	    }
    52	}
    53	
    54	/// Screen lock and sleep (PRD CONN-7, CONN-8).
    55	final class SessionStateMonitor: @unchecked Sendable {
    56	    let locked = Mutex<Bool>(SessionStateMonitor.readLocked())
    57	    private let onLockChange: @Sendable (Bool) -> Void
    58	    private let onSleep: @Sendable () -> Void
    59	    private var tokens: [NSObjectProtocol] = []
    60	
    61	    init(onLockChange: @escaping @Sendable (Bool) -> Void, onSleep: @escaping @Sendable () -> Void) {
    62	        self.onLockChange = onLockChange
    63	        self.onSleep = onSleep
    64	    }
    65	
    66	    func start() {
    67	        let dnc = DistributedNotificationCenter.default()
    68	        tokens.append(dnc.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: nil) { [weak self] _ in
    69	            self?.set(true)
    70	        })
    71	        tokens.append(dnc.addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: nil) { [weak self] _ in
    72	            self?.set(false)
    73	        })
    74	        let wc = NSWorkspace.shared.notificationCenter
    75	        tokens.append(wc.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: nil) { [weak self] _ in
    76	            self?.onSleep()
    77	        })
    78	        tokens.append(wc.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: nil) { [weak self] _ in
    79	            self?.set(true)
    80	        })
    81	        tokens.append(wc.addObserver(forName: NSWorkspace.sessionDidBecomeActiveNotification, object: nil, queue: nil) { [weak self] _ in
    82	            self?.set(SessionStateMonitor.readLocked())
    83	        })
    84	    }
    85	
    86	    private func set(_ value: Bool) {
    87	        let changed = locked.withLock { old -> Bool in
    88	            defer { old = value }
    89	            return old != value
    90	        }
    91	        if changed { onLockChange(value) }
    92	    }
    93	
    94	    /// Undocumented: the session dictionary carries this key only while the screen is locked (PRD HOST-10).
    95	    static func readLocked() -> Bool {
    96	        guard let d = CGSessionCopyCurrentDictionary() as? [String: Any] else { return false }
    97	        if let v = d["CGSSessionScreenIsLocked"] as? Bool { return v }
    98	        if let v = d["CGSSessionScreenIsLocked"] as? Int { return v != 0 }
    99	        return false
   100	    }
   101	}
     1	import AppKit
     2	import ApplicationServices
     3	import FerryKit
     4	
     5	/// Watches which app is in front and which text field has focus, through Accessibility (PRD KEY-4, HOST-8).
     6	///
     7	/// One observer per front app, recreated on every switch with an immediate query; focus must be stable for
     8	/// 250 ms before the phone hears about it; calls time out; secure fields are never reported.
     9	@MainActor
    10	final class FocusWatcher {
    11	    var onFrontApp: ((String, String) -> Void)?
    12	    var onFocus: ((FocusedField?) -> Void)?
    13	    /// The caret or selection moved for a reason other than Ferry's own typing: end the typing epoch.
    14	    var onSelectionMoved: (() -> Void)?
    15	    /// When Ferry last typed, so its own caret moves are not mistaken for someone else's.
    16	    var lastTyping: () -> TimeInterval = { 0 }
    17	
    18	    private var observer: AXObserver?
    19	    private var app: AXUIElement?
    20	    private var pid: pid_t = 0
    21	    private var focused: AXUIElement?
    22	    private var reported: String?
    23	    private var pending: DispatchWorkItem?
    24	    private var token: NSObjectProtocol?
    25	
    26	    static let textRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]
    27	
    28	    func start() {
    29	        token = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { note in
    30	            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    31	            MainActor.assumeIsolated { self.frontAppChanged(app) }
    32	        }
    33	        frontAppChanged(NSWorkspace.shared.frontmostApplication)
    34	    }
    35	
    36	    private func frontAppChanged(_ running: NSRunningApplication?) {
    37	        guard let running, running.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
    38	        onFrontApp?(running.bundleIdentifier ?? "", running.localizedName ?? "")
    39	        attach(to: running)
    40	    }
    41	
    42	    private func attach(to running: NSRunningApplication) {
    43	        if let observer { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode) }
    44	        observer = nil
    45	        focused = nil
    46	        pid = running.processIdentifier
    47	        let appElement = AXUIElementCreateApplication(pid)
    48	        AXUIElementSetMessagingTimeout(appElement, 0.25)
    49	        // Chromium and Electron build their accessibility tree only when asked.
    50	        AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    51	        app = appElement
    52	        var obs: AXObserver?
    53	        let refcon = Unmanaged.passUnretained(self).toOpaque()
    54	        guard AXObserverCreate(pid, { _, element, notification, refcon in
    55	            guard let refcon else { return }
    56	            let watcher = Unmanaged<FocusWatcher>.fromOpaque(refcon).takeUnretainedValue()
    57	            let name = notification as String
    58	            MainActor.assumeIsolated { watcher.notified(name, element) }
    59	        }, &obs) == .success, let obs else {
    60	            schedule(nil)
    61	            return
    62	        }
    63	        observer = obs
    64	        AXObserverAddNotification(obs, appElement, kAXFocusedUIElementChangedNotification as CFString, refcon)
    65	        AXObserverAddNotification(obs, appElement, kAXSelectedTextChangedNotification as CFString, refcon)
    66	        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)
    67	        queryFocus()
    68	    }
    69	
    70	    private func notified(_ name: String, _ element: AXUIElement) {
    71	        if name == kAXFocusedUIElementChangedNotification as String {
    72	            queryFocus()
    73	        } else if name == kAXSelectedTextChangedNotification as String {
    74	            if ProcessInfo.processInfo.systemUptime - lastTyping() > 0.35 { onSelectionMoved?() }
    75	        }
    76	    }
    77	
    78	    private func queryFocus() {
    79	        guard let app else { return }
    80	        var value: CFTypeRef?
    81	        let err = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
    82	        guard err == .success, let v = value, CFGetTypeID(v) == AXUIElementGetTypeID() else {
    83	            focused = nil
    84	            schedule(nil)
    85	            return
    86	        }
    87	        let element = v as! AXUIElement
    88	        focused = element
    89	        schedule(describe(element))
    90	    }
    91	
    92	    /// A text-capable, non-secure element, or nil.
    93	    private func describe(_ e: AXUIElement) -> FocusedField? {
    94	        let role = string(e, kAXRoleAttribute) ?? ""
    95	        let subrole = string(e, kAXSubroleAttribute) ?? ""
    96	        if subrole == "AXSecureTextField" || role == "AXSecureTextField" { return nil }
    97	        var isText = FocusWatcher.textRoles.contains(role) || FocusWatcher.textRoles.contains(subrole)
    98	        if !isText {
    99	            // Editable web content and custom editors: a settable value with a selection.
   100	            var settable: DarwinBoolean = false
   101	            var range: CFTypeRef?
   102	            if AXUIElementIsAttributeSettable(e, kAXValueAttribute as CFString, &settable) == .success, settable.boolValue,
   103	               AXUIElementCopyAttributeValue(e, kAXSelectedTextRangeAttribute as CFString, &range) == .success {
   104	                isText = true
   105	            }
   106	        }
   107	        guard isText else { return nil }
   108	        let label = string(e, kAXPlaceholderValueAttribute) ?? string(e, kAXDescriptionAttribute)
   109	            ?? string(e, kAXTitleAttribute) ?? string(e, kAXRoleDescriptionAttribute) ?? "text field"
   110	        let running = NSRunningApplication(processIdentifier: pid)
   111	        return FocusedField(id: "\(pid):\(CFHash(e)):\(role)", appName: running?.localizedName ?? "",
   112	                            appBundleID: running?.bundleIdentifier ?? "", label: String(label.prefix(40)))
   113	    }
   114	
   115	    private func string(_ e: AXUIElement, _ attr: String) -> String? {
   116	        var v: CFTypeRef?
   117	        guard AXUIElementCopyAttributeValue(e, attr as CFString, &v) == .success, let s = v as? String, !s.isEmpty else { return nil }
   118	        return s
   119	    }
   120	
   121	    /// Reports only after focus has held still for 250 ms.
   122	    private func schedule(_ field: FocusedField?) {
   123	        pending?.cancel()
   124	        let w = DispatchWorkItem { [weak self] in
   125	            MainActor.assumeIsolated {
   126	                guard let self, field?.id != self.reported else { return }
   127	                self.reported = field?.id
   128	                self.onFocus?(field)
   129	            }
   130	        }
   131	        pending = w
   132	        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: w)
   133	    }
   134	
   135	    var current: FocusedField? { focused.flatMap(describe) }
   136	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'for f in Ferry/Connection/Discovery.swift Ferry/Connection/Store.swift Ferry/Connection/PairingFlow.swift Ferry/Connection/MacConnection.swift; do echo "FILE:$f"; nl -ba "$f"; done' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FILE:Ferry/Connection/Discovery.swift
     1	import Foundation
     2	import Network
     3	import FerryKit
     4	
     5	/// A Ferry Host seen on this network by Bonjour. Its service name is neutral; the TXT record carries a short
     6	/// host ID that a paired phone matches to the Mac's real name (PRD PAIR-1).
     7	struct DiscoveredMac: Identifiable, Equatable, Sendable {
     8	    var serviceName: String
     9	    var shortID: String
    10	    var endpoint: NWEndpoint
    11	    var id: String { serviceName }
    12	}
    13	
    14	@MainActor @Observable
    15	final class Discovery {
    16	    enum Status: Equatable { case idle, browsing, denied(String), failed(String) }
    17	
    18	    private(set) var macs: [DiscoveredMac] = []
    19	    private(set) var status: Status = .idle
    20	    private var browser: NWBrowser?
    21	
    22	    func start() {
    23	        guard browser == nil else { return }
    24	        let b = NWBrowser(for: .bonjourWithTXTRecord(type: "_ferry._tcp", domain: nil), using: TCPLink.parameters())
    25	        b.stateUpdateHandler = { state in
    26	            DispatchQueue.main.async {
    27	                MainActor.assumeIsolated {
    28	                    let d = AppModel.shared.discovery
    29	                    switch state {
    30	                    case .ready: d.status = .browsing
    31	                    case .waiting(let e):
    32	                        d.status = Discovery.isPolicyDenied(e) ? .denied("Local Network is off for Ferry.") : .failed("\(e)")
    33	                    case .failed(let e):
    34	                        d.status = Discovery.isPolicyDenied(e) ? .denied("Local Network is off for Ferry.") : .failed("\(e)")
    35	                        d.restart()
    36	                    default: break
    37	                    }
    38	                }
    39	            }
    40	        }
    41	        b.browseResultsChangedHandler = { results, _ in
    42	            let found: [DiscoveredMac] = results.compactMap { r in
    43	                guard case let .service(name, _, _, _) = r.endpoint else { return nil }
    44	                var short = ""
    45	                if case let .bonjour(txt) = r.metadata, let id = txt["id"] { short = id }
    46	                return DiscoveredMac(serviceName: name, shortID: short, endpoint: r.endpoint)
    47	            }
    48	            DispatchQueue.main.async { MainActor.assumeIsolated { AppModel.shared.discovery.macs = found.sorted { $0.serviceName < $1.serviceName } } }
    49	        }
    50	        b.start(queue: DispatchQueue(label: "ferry.discovery"))
    51	        browser = b
    52	    }
    53	
    54	    func stop() {
    55	        browser?.cancel()
    56	        browser = nil
    57	        status = .idle
    58	    }
    59	
    60	    private func restart() {
    61	        stop()
    62	        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { MainActor.assumeIsolated { AppModel.shared.discovery.start() } }
    63	    }
    64	
    65	    func endpoint(for mac: PairedMac) -> NWEndpoint? {
    66	        macs.first { $0.shortID == mac.shortID }?.endpoint
    67	    }
    68	
    69	    nonisolated static func isPolicyDenied(_ e: NWError) -> Bool {
    70	        if case let .dns(code) = e, code == DNSServiceErrorType(kDNSServiceErr_PolicyDenied) { return true }
    71	        return false
    72	    }
    73	}
FILE:Ferry/Connection/Store.swift
     1	import Foundation
     2	import Security
     3	import UIKit
     4	import FerryKit
     5	
     6	/// The phone's long-term key, in the Keychain, readable after first unlock so Siri and the Action button
     7	/// work while the phone is locked (PRD PAIR-4).
     8	enum PhoneIdentity {
     9	    private static let service = "com.hatim.ferry.identity"
    10	    private static let account = "static-key"
    11	
    12	    static func loadOrCreate() -> NoiseKeyPair {
    13	        var q: [String: Any] = [
    14	            kSecClass as String: kSecClassGenericPassword,
    15	            kSecAttrService as String: service,
    16	            kSecAttrAccount as String: account,
    17	            kSecReturnData as String: true,
    18	            kSecMatchLimit as String: kSecMatchLimitOne,
    19	        ]
    20	        var out: CFTypeRef?
    21	        if SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let raw = out as? Data,
    22	           let pair = try? NoiseKeyPair(privateKeyRaw: raw) {
    23	            return pair
    24	        }
    25	        let pair = NoiseKeyPair.generate()
    26	        q[kSecReturnData as String] = nil
    27	        q[kSecMatchLimit as String] = nil
    28	        q[kSecValueData as String] = pair.privateKeyRaw
    29	        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    30	        q[kSecAttrSynchronizable as String] = false
    31	        SecItemAdd(q as CFDictionary, nil)
    32	        return pair
    33	    }
    34	}
    35	
    36	/// A Mac this phone paired with.
    37	struct PairedMac: Codable, Identifiable, Equatable, Sendable {
    38	    var hostID: String
    39	    var name: String
    40	    var publicKey: Data
    41	    var addresses: [String]
    42	    var port: UInt16
    43	    var permissions: Permissions
    44	    var pairedAt: Date
    45	    var id: String { hostID }
    46	
    47	    /// The first eight characters of the host ID, as the Bonjour TXT record carries it.
    48	    var shortID: String { String(hostID.prefix(8)) }
    49	}
    50	
    51	/// Paired Macs as JSON in Application Support. Public keys and names only; nothing secret.
    52	@MainActor
    53	final class MacStore {
    54	    private let url: URL
    55	
    56	    init() {
    57	        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    58	        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    59	        url = dir.appendingPathComponent("macs.json")
    60	    }
    61	
    62	    func load() -> [PairedMac] {
    63	        (try? JSONDecoder().decode([PairedMac].self, from: Data(contentsOf: url))) ?? []
    64	    }
    65	
    66	    func save(_ macs: [PairedMac]) {
    67	        if let d = try? JSONEncoder().encode(macs) { try? d.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]) }
    68	    }
    69	}
    70	
    71	/// What this phone calls itself to the Mac.
    72	enum DeviceInfo {
    73	    static var name: String {
    74	        if let custom = UserDefaults.standard.string(forKey: "deviceName"), !custom.isEmpty { return custom }
    75	        return UIDevice.current.name
    76	    }
    77	
    78	    static var model: String {
    79	        var u = utsname()
    80	        uname(&u)
    81	        let id = withUnsafeBytes(of: &u.machine) { raw in
    82	            String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
    83	        }
    84	        return models[id] ?? (UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone")
    85	    }
    86	
    87	    private static let models: [String: String] = [
    88	        "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max", "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus",
    89	        "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max", "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max",
    90	        "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus", "iPhone17,5": "iPhone 16e",
    91	        "iPhone18,1": "iPhone 17 Pro", "iPhone18,2": "iPhone 17 Pro Max", "iPhone18,3": "iPhone 17", "iPhone18,4": "iPhone Air",
    92	    ]
    93	
    94	    static let appVersion = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "0"
    95	}
FILE:Ferry/Connection/PairingFlow.swift
     1	import Foundation
     2	import Network
     3	import FerryKit
     4	
     5	/// Pairing from a scanned (or opened) invite: handshake with the Mac key from the QR, token in the first
     6	/// encrypted message, match code on both screens, Allow at the Mac (PRD PAIR-2, PAIR-3).
     7	@MainActor @Observable
     8	final class PairingFlow {
     9	    enum Step: Equatable {
    10	        case connecting
    11	        case waitingForAllow(code: String)
    12	        case paired(PairedMac)
    13	        case failed(String)
    14	    }
    15	
    16	    let invite: PairingInvite
    17	    private(set) var step: Step = .connecting
    18	    private var channel: SecureChannel?
    19	    private var candidates: [NWEndpoint] = []
    20	    private var index = 0
    21	    private var matchCode = ""
    22	
    23	    init(invite: PairingInvite) {
    24	        self.invite = invite
    25	    }
    26	
    27	    func start() {
    28	        var list: [NWEndpoint] = []
    29	        if let port = NWEndpoint.Port(rawValue: invite.port) {
    30	            list += invite.addresses.map { .hostPort(host: NWEndpoint.Host($0), port: port) }
    31	        }
    32	        // Discovered Macs too, in case the QR's addresses are stale; a wrong Mac fails the handshake.
    33	        list += AppModel.shared.discovery.macs.map(\.endpoint)
    34	        candidates = list
    35	        index = 0
    36	        tryNext()
    37	    }
    38	
    39	    func cancel() {
    40	        channel?.close()
    41	        channel = nil
    42	    }
    43	
    44	    private func tryNext() {
    45	        guard index < candidates.count else {
    46	            step = .failed("Ferry could not reach the Mac. Check that the phone and the Mac are on the same network.")
    47	            return
    48	        }
    49	        let endpoint = candidates[index]
    50	        index += 1
    51	        let link = TCPLink(endpoint: endpoint)
    52	        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .pair, remoteStatic: invite.hostPublicKey),
    53	                                          localStatic: AppModel.shared.identity, handshakeTimeout: 3, label: "ferry.phone.pair") else { return }
    54	        channel = ch
    55	        ch.start(.init(ready: { info in
    56	            PairingFlow.onMain { flow in flow.ready(info) }
    57	        }))
    58	        ch.attach(
    59	            frames: { frame in PairingFlow.onMain { flow in flow.handle(frame) } },
    60	            closed: { _ in PairingFlow.onMain { flow in flow.closed(ch) } }
    61	        )
    62	    }
    63	
    64	    private nonisolated static func onMain(_ body: @escaping @MainActor (PairingFlow) -> Void) {
    65	        DispatchQueue.main.async { MainActor.assumeIsolated { if let f = AppModel.shared.pairing { body(f) } } }
    66	    }
    67	
    68	    private func ready(_ info: ChannelInfo) {
    69	        matchCode = MatchCode.from(handshakeHash: info.handshakeHash)
    70	        let hello = Hello(role: .pair, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name,
    71	                          deviceModel: DeviceInfo.model, pairingToken: invite.token)
    72	        channel?.send(.hello, json: hello)
    73	    }
    74	
    75	    private func handle(_ frame: Frame) {
    76	        switch frame.type {
    77	        case .event:
    78	            guard case let .pairing(status)? = try? WireJSON.decode(HostEvent.self, from: frame.payload) else { return }
    79	            switch status {
    80	            case .waitingForAllow:
    81	                step = .waitingForAllow(code: matchCode)
    82	            case let .allowed(hostID, hostName, permissions):
    83	                let mac = PairedMac(hostID: hostID, name: hostName, publicKey: invite.hostPublicKey, addresses: invite.addresses,
    84	                                    port: invite.port, permissions: permissions, pairedAt: Date())
    85	                step = .paired(mac)
    86	                AppModel.shared.paired(mac)
    87	            case .declined:
    88	                step = .failed("The Mac declined. If you did not decline, pair again from the Ferry menu on the Mac.")
    89	            case .tokenReused:
    90	                step = .failed("Someone else used this pairing code. Start pairing again on the Mac, and check the code on both screens.")
    91	            }
    92	        case .goodbye:
    93	            let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
    94	            step = .failed(g?.message.isEmpty == false ? g!.message : "The Mac ended pairing. Start again from the Ferry menu on the Mac.")
    95	        default:
    96	            break
    97	        }
    98	    }
    99	
   100	    private func closed(_ ch: SecureChannel) {
   101	        guard ch === channel else { return }
   102	        channel = nil
   103	        switch step {
   104	        case .connecting:
   105	            tryNext()
   106	        case .waitingForAllow:
   107	            step = .failed("The Mac stopped pairing. Start again from the Ferry menu on the Mac.")
   108	        default:
   109	            break
   110	        }
   111	    }
   112	}
FILE:Ferry/Connection/MacConnection.swift
     1	import Foundation
     2	import Network
     3	import UIKit
     4	import FerryKit
     5	
     6	/// One control session with a paired Mac (PRD 6.2), with automatic reconnect.
     7	@MainActor @Observable
     8	final class MacConnection {
     9	    enum State: Equatable {
    10	        case connecting
    11	        case connected
    12	        case locked
    13	        case asleep
    14	        case lost(String)
    15	        /// Ended on purpose: by Stop at the Mac, revocation, or a version mismatch. No automatic reconnect.
    16	        case stopped(String)
    17	    }
    18	
    19	    let mac: PairedMac
    20	    private(set) var state: State = .connecting
    21	    private(set) var welcome: Welcome?
    22	    private(set) var quality: LinkQuality = .good
    23	    private(set) var rttMs: Double?
    24	    private(set) var inputLatencyMs: (p50: Double, p95: Double)?
    25	    private(set) var permissions: Permissions
    26	    private(set) var paused = false
    27	    private(set) var controlledBy: String?
    28	    private(set) var frontApp: (bundleID: String, name: String)?
    29	    private(set) var focus: FocusedField?
    30	    private(set) var volume: VolumeState?
    31	    private(set) var nowPlaying: NowPlaying?
    32	    private(set) var typingEpoch: UInt32 = 0
    33	    /// Bumped whenever the Mac ends a typing epoch or local input happens, for the keyboard to reset.
    34	    private(set) var epochResets = 0
    35	    /// When the person at the Mac last used its own keyboard or mouse.
    36	    private(set) var lastLocalInput = Date.distantPast
    37	
    38	    private var channel: SecureChannel?
    39	    private var seq: UInt32 = 0
    40	    private var commandID: UInt32 = 0
    41	    private var pending: [UInt32: CheckedContinuation<ReplyValue, Error>] = [:]
    42	    private var clock = ClockSync()
    43	    private var pingID: UInt32 = 0
    44	    private var timers: [Timer] = []
    45	    private var attempt = 0
    46	    private var latencySamples: [Double] = []
    47	    private var wantConnected = false
    48	    private var generation = 0
    49	
    50	    /// Keys and buttons this phone holds right now; the heartbeat carries them (PRD CONN-4).
    51	    private(set) var heldKeys: Set<UInt16> = []
    52	    private(set) var heldButtons: Set<MouseButton> = []
    53	
    54	    init(mac: PairedMac) {
    55	        self.mac = mac
    56	        self.permissions = mac.permissions
    57	    }
    58	
    59	    // MARK: Lifecycle
    60	
    61	    func connect() {
    62	        wantConnected = true
    63	        if case .stopped = state { return }
    64	        guard channel == nil else { return }
    65	        open()
    66	    }
    67	
    68	    /// Connect again after Stop at the Mac; only on the person's request.
    69	    func reconnectNow() {
    70	        state = .connecting
    71	        attempt = 0
    72	        wantConnected = true
    73	        open()
    74	    }
    75	
    76	    func disconnect(reason: String = "") {
    77	        wantConnected = false
    78	        teardown(sendGoodbye: true)
    79	    }
    80	
    81	    private func open() {
    82	        generation += 1
    83	        let gen = generation
    84	        state = .connecting
    85	        let endpoint: NWEndpoint
    86	        if let e = AppModel.shared.discovery.endpoint(for: mac) {
    87	            endpoint = e
    88	        } else if let addr = mac.addresses.isEmpty ? nil : mac.addresses[attempt % mac.addresses.count],
    89	                  let port = NWEndpoint.Port(rawValue: mac.port) {
    90	            endpoint = .hostPort(host: NWEndpoint.Host(addr), port: port)
    91	        } else {
    92	            state = .lost("No address for this Mac.")
    93	            scheduleReconnect()
    94	            return
    95	        }
    96	        let link = TCPLink(endpoint: endpoint)
    97	        guard let ch = try? SecureChannel(link: link, side: .initiator(role: .control, remoteStatic: mac.publicKey),
    98	                                          localStatic: AppModel.shared.identity, label: "ferry.phone.control") else { return }
    99	        channel = ch
   100	        ch.start(.init(ready: { _ in
   101	            Self.onMain { conn in
   102	                guard conn.generation == gen else { return }
   103	                conn.sendHello()
   104	            }
   105	        }))
   106	        // attach() owns the close handler, so it is the one that reports drops.
   107	        ch.attach(
   108	            frames: { frame in Self.onMain { conn in if conn.generation == gen { conn.handle(frame) } } },
   109	            closed: { error in
   110	                Self.onMain { conn in
   111	                    guard conn.generation == gen else { return }
   112	                    conn.closed(error)
   113	                }
   114	            }
   115	        )
   116	    }
   117	
   118	    /// Runs on the main thread in order, for this Mac's current connection.
   119	    private nonisolated static func onMain(_ body: @escaping @MainActor (MacConnection) -> Void) {
   120	        DispatchQueue.main.async {
   121	            MainActor.assumeIsolated {
   122	                if let c = AppModel.shared.connection { body(c) }
   123	            }
   124	        }
   125	    }
   126	
   127	    private func sendHello() {
   128	        let hello = Hello(role: .control, appVersion: DeviceInfo.appVersion, deviceName: DeviceInfo.name, deviceModel: DeviceInfo.model)
   129	        channel?.send(.hello, json: hello)
   130	    }
   131	
   132	    private func teardown(sendGoodbye: Bool) {
   133	        timers.forEach { $0.invalidate() }
   134	        timers = []
   135	        if sendGoodbye, let ch = channel {
   136	            ch.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: monotonicNanos(), event: .heartbeat(heldKeys: [], heldButtons: [])).encoded()))
   137	            ch.send(Frame(.goodbye, (try? WireJSON.encode(Goodbye(.userStopped))) ?? Data()), thenClose: true)
   138	        } else {
   139	            channel?.close()
   140	        }
   141	        channel = nil
   142	        heldKeys = []
   143	        heldButtons = []
   144	        for (_, c) in pending { c.resume(throwing: CommandFailure(.failed, "The connection closed.")) }
   145	        pending = [:]
   146	    }
   147	
   148	    private func closed(_ error: Error?) {
   149	        let wasConnected = state == .connected
   150	        teardown(sendGoodbye: false)
   151	        if case .stopped = state { return }
   152	        if state != .asleep, state != .locked {
   153	            state = .lost(wasConnected ? "Lost the Mac. Trying again." : "Cannot reach the Mac. Trying again.")
   154	        }
   155	        scheduleReconnect()
   156	    }
   157	
   158	    private func scheduleReconnect() {
   159	        guard wantConnected, UIApplication.shared.applicationState != .background else { return }
   160	        let delays: [Double] = [0.2, 0.5, 1, 2, 3]
   161	        let d = delays[min(attempt, delays.count - 1)]
   162	        attempt += 1
   163	        let gen = generation
   164	        DispatchQueue.main.asyncAfter(deadline: .now() + d) {
   165	            MainActor.assumeIsolated {
   166	                guard let c = AppModel.shared.connection, c.generation == gen, c.channel == nil, c.wantConnected else { return }
   167	                if case .stopped = c.state { return }
   168	                c.open()
   169	            }
   170	        }
   171	    }
   172	
   173	    // MARK: Frames
   174	
   175	    private func handle(_ frame: Frame) {
   176	        switch frame.type {
   177	        case .welcome:
   178	            guard let w = try? WireJSON.decode(Welcome.self, from: frame.payload) else { return }
   179	            welcome = w
   180	            permissions = w.permissions
   181	            paused = w.paused
   182	            state = w.locked ? .locked : .connected
   183	            attempt = 0
   184	            startTimers()
   185	            AppModel.shared.macConnected(self, welcome: w)
   186	        case .event:
   187	            guard let e = try? WireJSON.decode(HostEvent.self, from: frame.payload) else { return }
   188	            apply(e)
   189	        case .reply:
   190	            guard let r = try? WireJSON.decode(Reply.self, from: frame.payload), let c = pending.removeValue(forKey: r.id) else { return }
   191	            switch r.result {
   192	            case .success(let v): c.resume(returning: v)
   193	            case .failure(let f): c.resume(throwing: f)
   194	            }
   195	        case .pong:
   196	            guard let pong = try? Pong(decoding: frame.payload) else { return }
   197	            clock.add(pong, phoneReceived: monotonicNanos())
   198	            rttMs = clock.latestRTT.map { Double($0) / 1e6 }
   199	            quality = LinkQuality.from(rttP95: clock.rtt(percentile: 0.95))
   200	        case .goodbye:
   201	            let g = try? WireJSON.decode(Goodbye.self, from: frame.payload)
   202	            switch g?.reason {
   203	            case .userStopped?: state = .stopped("Stopped at the Mac.")
   204	            case .revoked?: state = .stopped("This phone was removed on the Mac. Pair again to use it.")
   205	            case .blocked?, .notPaired?: state = .stopped("The Mac does not accept this phone. Pair again at the Mac.")
   206	            case .versionMismatch?: state = .stopped(g?.message ?? "Update Ferry or Ferry Host.")
   207	            case .takenOver?: state = .stopped(g?.message ?? "Another phone took over.")
   208	            case .locked?: state = .connecting
   209	            default: break
   210	            }
   211	        default:
   212	            break
   213	        }
   214	    }
   215	
   216	    private func apply(_ e: HostEvent) {
   217	        switch e {
   218	        case let .frontApp(id, name): frontApp = (id, name)
   219	        case .focus(let f): focus = f
   220	        case .typingEpoch(let n):
   221	            typingEpoch = n
   222	            epochResets += 1
   223	        case .volume(let v): volume = v
   224	        case .nowPlaying(let n): nowPlaying = n
   225	        case .locked(let l): state = l ? .locked : .connected
   226	        case .paused(let p): paused = p
   227	        case .goingToSleep: state = .asleep
   228	        case .permissions(let p): permissions = p
   229	        case .displays, .capabilities, .pairing: break
   230	        case .localInput:
   231	            lastLocalInput = Date()
   232	            epochResets += 1
   233	            heldKeys = []
   234	            heldButtons = []
   235	        case .controlledBy(let name): controlledBy = name
   236	        case .inputTimings(let list):
   237	            guard let offset = clock.offset else { return }
   238	            for t in list {
   239	                let ms = Double(Int64(bitPattern: t.injected) - offset - Int64(bitPattern: t.touchTime)) / 1e6
   240	                if ms > -50, ms < 2000 { latencySamples.append(ms) }
   241	            }
   242	            if latencySamples.count > 600 { latencySamples.removeFirst(latencySamples.count - 600) }
   243	            let s = latencySamples.sorted()
   244	            if !s.isEmpty { inputLatencyMs = (s[s.count / 2], s[min(s.count - 1, Int(Double(s.count) * 0.95))]) }
   245	        }
   246	    }
   247	
   248	    private func startTimers() {
   249	        timers.forEach { $0.invalidate() }
   250	        let hb = Timer(timeInterval: 0.1, repeats: true) { _ in
   251	            MainActor.assumeIsolated { AppModel.shared.connection?.heartbeat() }
   252	        }
   253	        let pinger = Timer(timeInterval: 0.5, repeats: true) { _ in
   254	            MainActor.assumeIsolated { AppModel.shared.connection?.ping() }
   255	        }
   256	        RunLoop.main.add(hb, forMode: .common)
   257	        RunLoop.main.add(pinger, forMode: .common)
   258	        timers = [hb, pinger]
   259	        ping()
   260	    }
   261	
   262	    private func heartbeat() {
   263	        guard state == .connected else { return }
   264	        send(.heartbeat(heldKeys: Array(heldKeys), heldButtons: Array(heldButtons)))
   265	    }
   266	
   267	    private func ping() {
   268	        pingID &+= 1
   269	        channel?.send(Frame(.ping, Ping(id: pingID, phoneSent: monotonicNanos()).encoded()))
   270	    }
   271	
   272	    // MARK: Input (hot path)
   273	
   274	    private func nextSeq() -> UInt32 {
   275	        seq &+= 1
   276	        return seq
   277	    }
   278	
   279	    /// Sends one input event; `touchTime` is the phone monotonic time of the touch that caused it.
   280	    func send(_ event: InputEvent, touchTime: UInt64 = monotonicNanos()) {
   281	        switch event {
   282	        case let .key(code, down, _):
   283	            if down { heldKeys.insert(code) } else { heldKeys.remove(code) }
   284	        case let .button(b, down, _):
   285	            if down { heldButtons.insert(b) } else { heldButtons.remove(b) }
   286	        default: break
   287	        }
   288	        guard state == .connected, let channel else { return }
   289	        channel.send(Frame(.input, InputMessage(seq: nextSeq(), touchTime: touchTime, event: event).encoded()))
   290	    }
   291	
   292	    /// Presses and releases a key with modifiers.
   293	    func tap(_ code: UInt16, modifiers: ModifierKeys = []) {
   294	        send(.key(code: code, down: true, modifiers: modifiers))
   295	        send(.key(code: code, down: false, modifiers: modifiers))
   296	    }
   297	
   298	    /// Lets go of everything at once: the app is leaving the foreground (PRD CONN-4).
   299	    func releaseAll() {
   300	        for k in heldKeys { send(.key(code: k, down: false, modifiers: [])) }
   301	        for b in heldButtons { send(.button(b, down: false, modifiers: [])) }
   302	        heldKeys = []
   303	        heldButtons = []
   304	        send(.heartbeat(heldKeys: [], heldButtons: []))
   305	    }
   306	
   307	    // MARK: Commands
   308	
   309	    func run(_ command: Command, timeout: TimeInterval = 15) async throws -> ReplyValue {
   310	        guard state == .connected || (state == .locked && command.allowedWhileLocked), let channel else {
   311	            throw CommandFailure(.failed, state == .locked ? "The Mac is locked." : "Not connected to the Mac.")
   312	        }
   313	        commandID &+= 1
   314	        let id = commandID
   315	        let gen = generation
   316	        channel.send(.command, json: CommandEnvelope(id: id, command: command))
   317	        return try await withCheckedThrowingContinuation { cont in
   318	            pending[id] = cont
   319	            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) {
   320	                MainActor.assumeIsolated {
   321	                    guard let c = AppModel.shared.connection, c.generation == gen, let p = c.pending.removeValue(forKey: id) else { return }
   322	                    p.resume(throwing: CommandFailure(.timedOut, "The Mac did not answer."))
   323	                }
   324	            }
   325	        }
   326	    }
   327	
   328	    /// Fire and forget, for buttons; failures surface as a notice.
   329	    func perform(_ command: Command) {
   330	        Task {
   331	            do { _ = try await run(command) } catch let f as CommandFailure {
   332	                AppModel.shared.notice = f.message
   333	            } catch {
   334	                AppModel.shared.notice = error.localizedDescription
   335	            }
   336	        }
   337	    }
   338	
   339	    // MARK: Derived
   340	
   341	    var dotState: StatusDot.State {
   342	        switch state {
   343	        case .connected: quality == .good ? .good : quality == .fair ? .fair : .fair
   344	        case .connecting: .fair
   345	        case .locked, .asleep, .stopped: .idle
   346	        case .lost: .lost
   347	        }
   348	    }
   349	
   350	    var statusWord: String? {
   351	        switch state {
   352	        case .connected:
   353	            if paused { return "Paused" }
   354	            if controlledBy != nil { return "Other phone" }
   355	            return quality == .good ? nil : quality == .fair ? "Fair link" : "Poor link"
   356	        case .connecting: return "Connecting"
   357	        case .locked: return "Locked"
   358	        case .asleep: return "Asleep"
   359	        case .lost: return "Reconnecting"
   360	        case .stopped: return "Stopped"
   361	        }
   362	    }
   363	
   364	    var canSendInput: Bool { state == .connected && !paused && controlledBy == nil && permissions.contains(.input) }
   365	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'connection\\s*=|pairing\\s*=|releaseAll\\(\\)|scenePhase|MacConnection\\(' Ferry -g '*.swift'
nl -ba Ferry/Modes/Pad.swift
nl -ba Ferry/Modes/Keyboard.swift" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/App/FerryApp.swift:7:    @Environment(\.scenePhase) private var scenePhase
Ferry/App/FerryApp.swift:14:                .onChange(of: scenePhase) { _, phase in model.scenePhase(phase) }
Ferry/App/FerryApp.swift:38:        .animation(Tok.brandCurve, value: model.pairing == nil)
Ferry/Connection/MacConnection.swift:299:    func releaseAll() {
Ferry/App/AppModel.swift:78:            connection = MacConnection(mac: mac)
Ferry/App/AppModel.swift:80:            connection = MacConnection(mac: mac)
Ferry/App/AppModel.swift:99:        pairing = flow
Ferry/App/AppModel.swift:109:            MainActor.assumeIsolated { AppModel.shared.pairing = nil }
Ferry/App/AppModel.swift:116:        let c = MacConnection(mac: mac)
Ferry/App/AppModel.swift:117:        connection = c
Ferry/App/AppModel.swift:126:            connection = macs.first.map { MacConnection(mac: $0) }
Ferry/App/AppModel.swift:142:    func scenePhase(_ phase: ScenePhase) {
Ferry/App/AppModel.swift:148:            connection?.releaseAll()
Ferry/App/AppModel.swift:152:            connection?.releaseAll()
Ferry/Modes/MainShell.swift:169:                        model.pairing = nil
Ferry/Modes/MainShell.swift:172:                        model.connection = nil
Ferry/Modes/Onboarding.swift:297:                Button("Scan again") { model.pairing = nil; model.onboarding = .scan }.buttonStyle(LoomButtonStyle())
Ferry/Modes/Onboarding.swift:299:            Button("Cancel") { flow.cancel(); model.pairing = nil }.buttonStyle(LoomButtonStyle(kind: .quiet, height: 44))
     1	import SwiftUI
     2	import UIKit
     3	import FerryKit
     4	
     5	/// Sticky modifiers shared by the pad's clicks and the key row (never typed text, PRD KEY-2).
     6	/// Tap once for the next press only; tap twice quickly to lock.
     7	@MainActor @Observable
     8	final class StickyModifiers {
     9	    static let shared = StickyModifiers()
    10	    private(set) var once: ModifierKeys = []
    11	    private(set) var locked: ModifierKeys = []
    12	    private var lastTap: (ModifierKeys, Date)?
    13	
    14	    var active: ModifierKeys { once.union(locked) }
    15	
    16	    func tap(_ m: ModifierKeys) {
    17	        let now = Date()
    18	        if locked.contains(m) {
    19	            locked.remove(m)
    20	        } else if once.contains(m), let last = lastTap, last.0 == m, now.timeIntervalSince(last.1) < 0.4 {
    21	            once.remove(m)
    22	            locked.insert(m)
    23	        } else if once.contains(m) {
    24	            once.remove(m)
    25	        } else {
    26	            once.insert(m)
    27	        }
    28	        lastTap = (m, now)
    29	    }
    30	
    31	    /// Takes the modifiers for one press and clears the one-shot ones.
    32	    func consume() -> ModifierKeys {
    33	        let m = active
    34	        once = []
    35	        return m
    36	    }
    37	
    38	    func state(_ m: ModifierKeys) -> Int { locked.contains(m) ? 2 : once.contains(m) ? 1 : 0 }
    39	}
    40	
    41	/// The trackpad mode (PRD 6.3).
    42	struct PadView: View {
    43	    @Environment(AppModel.self) private var model
    44	    @Environment(\.palette) private var palette
    45	    @State private var used = UserDefaults.standard.bool(forKey: "padUsed")
    46	
    47	    var body: some View {
    48	        VStack(spacing: 0) {
    49	            ZStack(alignment: .topLeading) {
    50	                TrackpadRepresentable(onFirstUse: {
    51	                    if !used { used = true; UserDefaults.standard.set(true, forKey: "padUsed") }
    52	                })
    53	                .accessibilityLabel("Trackpad")
    54	                .accessibilityHint("Move one finger to move the pointer. Tap to click.")
    55	                if !used {
    56	                    VStack(spacing: 8) {
    57	                        Text("Glide to move").font(Tok.serif(28)).foregroundStyle(palette.head)
    58	                        Text("Tap to click. Two fingers scroll.\nThree fingers switch spaces.")
    59	                            .font(Tok.sans(13)).foregroundStyle(palette.text.opacity(0.8)).multilineTextAlignment(.center)
    60	                    }
    61	                    .frame(maxWidth: .infinity, maxHeight: .infinity)
    62	                    .allowsHitTesting(false)
    63	                    .transition(.opacity)
    64	                }
    65	                ModifierChips().padding(.top, 2)
    66	                if let c = model.connection, !c.canSendInput, c.state == .connected {
    67	                    InputBlockedNote(connection: c).frame(maxWidth: .infinity, maxHeight: .infinity)
    68	                }
    69	            }
    70	            if model.settings.clickButtons {
    71	                ClickButtons().frame(height: 58)
    72	            }
    73	        }
    74	        .animation(Tok.feedback, value: used)
    75	    }
    76	}
    77	
    78	struct InputBlockedNote: View {
    79	    let connection: MacConnection
    80	    @Environment(\.palette) private var palette
    81	
    82	    var body: some View {
    83	        VStack(spacing: 10) {
    84	            if let other = connection.controlledBy {
    85	                Text("\(other) is in control").font(Tok.serif(24)).foregroundStyle(palette.head)
    86	                Button("Take over") { connection.perform(.takeOver) }.buttonStyle(LoomButtonStyle(height: 44)).frame(width: 180)
    87	            } else if connection.paused {
    88	                Text("Paused at the Mac").font(Tok.serif(24)).foregroundStyle(palette.head)
    89	                Text("Press ⌃⌥⌘P on the Mac to resume.").font(Tok.sans(14)).foregroundStyle(palette.text)
    90	            } else if !connection.permissions.contains(.input) {
    91	                Text("This phone is a remote only").font(Tok.serif(24)).foregroundStyle(palette.head)
    92	                Text("Pointer and keyboard are off for it in Ferry Host's settings.").font(Tok.sans(14)).foregroundStyle(palette.text)
    93	                    .multilineTextAlignment(.center)
    94	            }
    95	        }
    96	        .padding(24)
    97	        .glass()
    98	        .padding(24)
    99	    }
   100	}
   101	
   102	struct ModifierChips: View {
   103	    @State private var mods = StickyModifiers.shared
   104	    @Environment(\.palette) private var palette
   105	
   106	    var body: some View {
   107	        HStack(spacing: 6) {
   108	            chip("⌘", .command, "Command")
   109	            chip("⌥", .option, "Option")
   110	            chip("⌃", .control, "Control")
   111	            chip("⇧", .shift, "Shift")
   112	        }
   113	    }
   114	
   115	    private func chip(_ glyph: String, _ m: ModifierKeys, _ name: String) -> some View {
   116	        let state = mods.state(m)
   117	        return Button { mods.tap(m) } label: {
   118	            Text(glyph).font(.system(size: 15, weight: .medium))
   119	                .frame(width: 38, height: 34)
   120	                .foregroundStyle(state > 0 ? palette.onAccent : palette.head)
   121	                .background(RoundedRectangle(cornerRadius: Tok.corner).fill(state > 0 ? palette.accent : palette.cap))
   122	                .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(state == 2 ? palette.head : palette.capEdge, lineWidth: state == 2 ? 2 : 1))
   123	        }
   124	        .buttonStyle(.plain)
   125	        .accessibilityLabel(name)
   126	        .accessibilityValue(state == 2 ? "Locked" : state == 1 ? "Next click" : "Off")
   127	    }
   128	}
   129	
   130	/// Click and right-click buttons along the bottom edge; hold one to drag (PRD PAD-6).
   131	struct ClickButtons: View {
   132	    @Environment(AppModel.self) private var model
   133	    @Environment(\.palette) private var palette
   134	    @State private var down: MouseButton?
   135	
   136	    var body: some View {
   137	        HStack(spacing: 0) {
   138	            button(.left, "Click")
   139	            Rectangle().fill(palette.line).frame(width: 1)
   140	            button(.right, "Right click")
   141	        }
   142	        .overlay(alignment: .top) { Rectangle().fill(palette.line).frame(height: 1) }
   143	    }
   144	
   145	    private func button(_ b: MouseButton, _ label: String) -> some View {
   146	        Text(label.uppercased()).font(Tok.sans(11, medium: true, fixed: true)).tracking(1.5)
   147	            .foregroundStyle(palette.text)
   148	            .frame(maxWidth: .infinity, maxHeight: .infinity)
   149	            .background(down == b ? palette.line : .clear)
   150	            .contentShape(Rectangle())
   151	            .gesture(DragGesture(minimumDistance: 0)
   152	                .onChanged { _ in
   153	                    guard down == nil else { return }
   154	                    down = b
   155	                    if model.settings.haptics { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
   156	                    model.connection?.send(.button(b, down: true, modifiers: StickyModifiers.shared.consume()))
   157	                }
   158	                .onEnded { _ in
   159	                    model.connection?.send(.button(b, down: false, modifiers: []))
   160	                    down = nil
   161	                })
   162	            .accessibilityElement()
   163	            .accessibilityLabel(label)
   164	            .accessibilityAddTraits(.isButton)
   165	            .accessibilityAction {
   166	                model.connection?.send(.button(b, down: true, modifiers: []))
   167	                model.connection?.send(.button(b, down: false, modifiers: []))
   168	            }
   169	    }
   170	}
   171	
   172	struct TrackpadRepresentable: UIViewRepresentable {
   173	    var onFirstUse: () -> Void
   174	
   175	    func makeUIView(context: Context) -> TrackpadSurface {
   176	        let v = TrackpadSurface()
   177	        v.onFirstUse = onFirstUse
   178	        return v
   179	    }
   180	
   181	    func updateUIView(_ uiView: TrackpadSurface, context: Context) {}
   182	}
   183	
   184	/// The touch surface: precise multi-touch in UIKit (PRD PAD-1 to PAD-11).
   185	final class TrackpadSurface: UIView {
   186	    var onFirstUse: (() -> Void)?
   187	
   188	    private enum Phase { case idle, pointer, holdDrag, scroll, threeFinger }
   189	    private var phase: Phase = .idle
   190	    private var touches: [UITouch: CGPoint] = [:]
   191	    private var startTime: TimeInterval = 0
   192	    private var startCentroid: CGPoint = .zero
   193	    private var maxMove: CGFloat = 0
   194	    private var maxCount = 0
   195	    private var holdTimer: Timer?
   196	    private var gestureFired = false
   197	
   198	    // Per-frame accumulation (sent on the display link).
   199	    private var pendingMove = CGVector.zero
   200	    private var pendingScroll = CGVector.zero
   201	    private var pendingTouchTime: UInt64 = 0
   202	    private var scrollStarted = false
   203	    private var scrollVelocity = CGVector.zero
   204	    private var momentum = CGVector.zero
   205	    private var momentumActive = false
   206	    private var link: CADisplayLink?
   207	    private var lastFrame: CFTimeInterval = 0
   208	    private let light = UIImpactFeedbackGenerator(style: .light)
   209	    private let medium = UIImpactFeedbackGenerator(style: .medium)
   210	
   211	    override init(frame: CGRect) {
   212	        super.init(frame: frame)
   213	        isMultipleTouchEnabled = true
   214	        backgroundColor = .clear
   215	        isAccessibilityElement = true
   216	        accessibilityTraits = .allowsDirectInteraction
   217	    }
   218	
   219	    required init?(coder: NSCoder) { fatalError() }
   220	
   221	    /// Three-finger swipes must reach the Mac, not iOS undo (PRD PAD-11).
   222	    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }
   223	
   224	    override func didMoveToWindow() {
   225	        super.didMoveToWindow()
   226	        link?.invalidate()
   227	        guard window != nil else { return }
   228	        let l = CADisplayLink(target: self, selector: #selector(frame(_:)))
   229	        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
   230	        l.add(to: .main, forMode: .common)
   231	        link = l
   232	    }
   233	
   234	    private var model: AppModel { AppModel.shared }
   235	    private var settings: InputSettings { model.settings }
   236	    private func send(_ e: InputEvent, at t: UInt64 = monotonicNanos()) { model.connection?.send(e, touchTime: t) }
   237	
   238	    private func centroid() -> CGPoint {
   239	        guard !touches.isEmpty else { return .zero }
   240	        let sum = touches.values.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
   241	        return CGPoint(x: sum.x / CGFloat(touches.count), y: sum.y / CGFloat(touches.count))
   242	    }
   243	
   244	    // MARK: Touches
   245	
   246	    override func touchesBegan(_ set: Set<UITouch>, with event: UIEvent?) {
   247	        onFirstUse?()
   248	        stopMomentum()
   249	        for t in set { touches[t] = t.location(in: self) }
   250	        if touches.count == set.count {
   251	            // A new gesture.
   252	            startTime = event?.timestamp ?? CACurrentMediaTime()
   253	            maxMove = 0
   254	            maxCount = 0
   255	            gestureFired = false
   256	            phase = .pointer
   257	            if settings.haptics { light.prepare() }
   258	            scheduleHold()
   259	        }
   260	        maxCount = max(maxCount, touches.count)
   261	        startCentroid = centroid()
   262	        if touches.count >= 2 { cancelHold() }
   263	        if touches.count == 2, phase != .holdDrag { phase = .scroll; scrollStarted = false }
   264	        if touches.count >= 3 { phase = .threeFinger }
   265	    }
   266	
   267	    override func touchesMoved(_ set: Set<UITouch>, with event: UIEvent?) {
   268	        let before = centroid()
   269	        var single = CGVector.zero
   270	        for t in set {
   271	            // Coalesced touches give every sample the hardware saw between frames.
   272	            let samples = event?.coalescedTouches(for: t) ?? [t]
   273	            if touches.count == 1, phase == .pointer || phase == .holdDrag, let first = samples.first {
   274	                var prev = touches[t] ?? first.precisePreviousLocation(in: self)
   275	                for s in samples {
   276	                    let p = s.preciseLocation(in: self)
   277	                    single.dx += p.x - prev.x
   278	                    single.dy += p.y - prev.y
   279	                    prev = p
   280	                }
   281	            }
   282	            touches[t] = t.preciseLocation(in: self)
   283	        }
   284	        let after = centroid()
   285	        let d = CGVector(dx: after.x - before.x, dy: after.y - before.y)
   286	        maxMove = max(maxMove, hypot(after.x - startCentroid.x, after.y - startCentroid.y))
   287	        if maxMove > 8 { cancelHold() }
   288	        pendingTouchTime = monotonicNanos()
   289	        switch phase {
   290	        case .pointer, .holdDrag:
   291	            if touches.count == 1 { pendingMove.dx += single.dx; pendingMove.dy += single.dy }
   292	        case .scroll:
   293	            pendingScroll.dx += d.dx
   294	            pendingScroll.dy += d.dy
   295	        case .threeFinger:
   296	            threeFingerSwipe()
   297	        case .idle:
   298	            break
   299	        }
   300	    }
   301	
   302	    override func touchesEnded(_ set: Set<UITouch>, with event: UIEvent?) { end(set, cancelled: false, event: event) }
   303	    override func touchesCancelled(_ set: Set<UITouch>, with event: UIEvent?) { end(set, cancelled: true, event: event) }
   304	
   305	    private func end(_ set: Set<UITouch>, cancelled: Bool, event: UIEvent?) {
   306	        for t in set { touches[t] = nil }
   307	        guard touches.isEmpty else { return }
   308	        cancelHold()
   309	        let duration = (event?.timestamp ?? CACurrentMediaTime()) - startTime
   310	        let isTap = !cancelled && duration < 0.25 && maxMove < 10
   311	        switch phase {
   312	        case .holdDrag:
   313	            flush()
   314	            send(.button(.left, down: false, modifiers: []))
   315	        case .pointer where isTap && maxCount == 1 && settings.tapToClick:
   316	            click(.left)
   317	        case .scroll:
   318	            if isTap && maxCount == 2 {
   319	                click(.right)
   320	            } else if scrollStarted {
   321	                flush()
   322	                send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none))
   323	                startMomentum()
   324	            }
   325	        default:
   326	            break
   327	        }
   328	        phase = .idle
   329	    }
   330	
   331	    private func click(_ b: MouseButton) {
   332	        let mods = StickyModifiers.shared.consume()
   333	        let t = monotonicNanos()
   334	        send(.button(b, down: true, modifiers: mods), at: t)
   335	        send(.button(b, down: false, modifiers: mods), at: t)
   336	        if settings.haptics { light.impactOccurred() }
   337	    }
   338	
   339	    // Press and hold without moving starts a drag (PRD PAD-2).
   340	    private func scheduleHold() {
   341	        cancelHold()
   342	        holdTimer = Timer.scheduledTimer(withTimeInterval: 0.32, repeats: false) { [weak self] _ in
   343	            MainActor.assumeIsolated {
   344	                guard let self, self.phase == .pointer, self.touches.count == 1, self.maxMove < 8 else { return }
   345	                self.phase = .holdDrag
   346	                self.send(.button(.left, down: true, modifiers: StickyModifiers.shared.consume()))
   347	                if self.settings.haptics { self.medium.impactOccurred() }
   348	            }
   349	        }
   350	    }
   351	
   352	    private func cancelHold() {
   353	        holdTimer?.invalidate()
   354	        holdTimer = nil
   355	    }
   356	
   357	    private func threeFingerSwipe() {
   358	        guard !gestureFired, settings.gestureShortcuts else { return }
   359	        let c = centroid()
   360	        let dx = c.x - startCentroid.x, dy = c.y - startCentroid.y
   361	        guard max(abs(dx), abs(dy)) > 50 else { return }
   362	        gestureFired = true
   363	        let g: GestureShortcut = abs(dy) > abs(dx) ? (dy < 0 ? .missionControl : .appExpose) : (dx < 0 ? .spaceRight : .spaceLeft)
   364	        send(.gesture(g))
   365	        if settings.haptics { medium.impactOccurred() }
   366	    }
   367	
   368	    // MARK: Frame pacing, acceleration, momentum
   369	
   370	    @objc private func frame(_ l: CADisplayLink) {
   371	        let dt = lastFrame == 0 ? l.duration : l.timestamp - lastFrame
   372	        lastFrame = l.timestamp
   373	        if momentumActive {
   374	            stepMomentum(dt: dt)
   375	        } else {
   376	            flush(dt: dt)
   377	        }
   378	    }
   379	
   380	    private func flush(dt: CFTimeInterval = 1.0 / 120) {
   381	        if pendingMove != .zero {
   382	            let dist = hypot(pendingMove.dx, pendingMove.dy)
   383	            let speed = dist / max(dt, 1.0 / 240)
   384	            let gain = settings.pointerSpeed * (1.25 + 1.9 * min(speed / 1100, 1.6))
   385	            send(.move(dx: Float(pendingMove.dx * gain), dy: Float(pendingMove.dy * gain), raw: false), at: pendingTouchTime)
   386	            pendingMove = .zero
   387	        }
   388	        if pendingScroll != .zero {
   389	            let k = 1.4 * settings.scrollSpeed
   390	            let v = CGVector(dx: pendingScroll.dx * k, dy: pendingScroll.dy * k)
   391	            send(.scroll(dx: Float(v.dx), dy: Float(v.dy), phase: scrollStarted ? .changed : .began, momentum: .none), at: pendingTouchTime)
   392	            scrollStarted = true
   393	            // Velocity in points per second, smoothed, for momentum.
   394	            let inst = CGVector(dx: v.dx / max(dt, 1.0 / 240), dy: v.dy / max(dt, 1.0 / 240))
   395	            scrollVelocity = CGVector(dx: scrollVelocity.dx * 0.6 + inst.dx * 0.4, dy: scrollVelocity.dy * 0.6 + inst.dy * 0.4)
   396	            pendingScroll = .zero
   397	        }
   398	    }
   399	
   400	    private func startMomentum() {
   401	        let speed = hypot(scrollVelocity.dx, scrollVelocity.dy)
   402	        scrollStarted = false
   403	        guard speed > 250 else { scrollVelocity = .zero; return }
   404	        momentum = scrollVelocity
   405	        scrollVelocity = .zero
   406	        momentumActive = true
   407	        send(.scroll(dx: 0, dy: 0, phase: .none, momentum: .began))
   408	    }
   409	
   410	    private func stepMomentum(dt: CFTimeInterval) {
   411	        let decay = pow(0.92, dt * 60)
   412	        momentum = CGVector(dx: momentum.dx * decay, dy: momentum.dy * decay)
   413	        let step = CGVector(dx: momentum.dx * dt, dy: momentum.dy * dt)
   414	        if hypot(momentum.dx, momentum.dy) < 40 {
   415	            stopMomentum()
   416	            return
   417	        }
   418	        send(.scroll(dx: Float(step.dx), dy: Float(step.dy), phase: .none, momentum: .changed))
   419	    }
   420	
   421	    private func stopMomentum() {
   422	        guard momentumActive else { return }
   423	        momentumActive = false
   424	        momentum = .zero
   425	        send(.scroll(dx: 0, dy: 0, phase: .none, momentum: .ended))
   426	    }
   427	}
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
    42	            guard f.id != suppressedField else { return }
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
    56	    @MainActor static func userClosed(_ field: FocusedField) {
    57	        suppressedField = field.id
    58	        autoOpened = false
    59	        AppModel.shared.connection?.perform(.keyboardClosed(fieldID: field.id))
    60	    }
    61	}
    62	
    63	/// A text view that is never seen: it holds exactly what Ferry typed in this epoch.
    64	final class FerryTextView: UITextView, UITextViewDelegate {
    65	    private var shadow = TypingShadow()
    66	    var seenResets = -1
    67	    var limitToWord = false { didSet { shadow.limitToCurrentWord = limitToWord } }
    68	    private var inDelete = false
    69	    private var accessory: UIHostingController<AnyView>?
    70	
    71	    func configure(settings: InputSettings, palette: Palette) {
    72	        delegate = self
    73	        autocorrectionType = settings.autocorrect ? .yes : .no
    74	        autocapitalizationType = settings.autocorrect ? .sentences : .none
    75	        spellCheckingType = settings.autocorrect ? .yes : .no
    76	        smartQuotesType = .no
    77	        smartDashesType = .no
    78	        smartInsertDeleteType = .no
    79	        keyboardAppearance = palette.isNight ? .dark : .light
    80	        backgroundColor = .clear
    81	        textColor = .clear
    82	        tintColor = .clear
    83	        let host = UIHostingController(rootView: AnyView(KeyAccessory().environment(AppModel.shared).environment(\.palette, palette)))
    84	        host.view.backgroundColor = .clear
    85	        host.sizingOptions = .intrinsicContentSize
    86	        host.view.frame = CGRect(x: 0, y: 0, width: 400, height: 116)
    87	        host.view.autoresizingMask = [.flexibleWidth]
    88	        accessory = host
    89	        inputAccessoryView = host.view
    90	    }
    91	
    92	    private var connection: MacConnection? { AppModel.shared.connection }
    93	
    94	    func resetShadow(epoch: UInt32) {
    95	        shadow.reset(epoch: epoch)
    96	        if !text.isEmpty, markedTextRange == nil { text = "" }
    97	    }
    98	
    99	    /// After a Return or Tab the Mac's caret has moved on; start fresh locally.
   100	    private func localReset() {
   101	        shadow.reset(epoch: shadow.epoch)
   102	        text = ""
   103	    }
   104	
   105	    func textViewDidChange(_ textView: UITextView) {
   106	        guard !inDelete, markedTextRange == nil else { return }
   107	        let edits = shadow.update(to: text)
   108	        for e in edits { connection?.send(e.inputEvent) }
   109	        if let last = text.last, last == "\n" || last == "\t" { localReset() }
   110	    }
   111	
   112	    override func deleteBackward() {
   113	        // An explicit backspace always goes through as the Delete key, even with nothing typed here.
   114	        let before = text.count
   115	        inDelete = true
   116	        super.deleteBackward()
   117	        inDelete = false
   118	        if markedTextRange != nil { return }
   119	        let removed = max(1, before - text.count)
   120	        for _ in 0..<removed { connection?.tap(KeyCode.delete) }
   121	        shadow.adopt(text)
   122	    }
   123	}
   124	
   125	/// Mac keys in pages, and the shortcut strip, above the iOS keyboard (PRD KEY-3, KEY-5).
   126	struct KeyAccessory: View {
   127	    @Environment(AppModel.self) private var model
   128	    @Environment(\.palette) private var palette
   129	    @State private var mods = StickyModifiers.shared
   130	    @State private var page = 0
   131	
   132	    private let keysPage: [(String, UInt16)] = [
   133	        ("esc", KeyCode.escape), ("tab", KeyCode.tab), ("←", KeyCode.left), ("↑", KeyCode.up), ("↓", KeyCode.down),
   134	        ("→", KeyCode.right), ("⌦", KeyCode.forwardDelete), ("return", KeyCode.returnKey),
   135	    ]
   136	    private var functionPage: [(String, UInt16)] {
   137	        KeyCode.functionKeys.enumerated().map { ("F\($0.offset + 1)", $0.element) } +
   138	            [("home", KeyCode.home), ("end", KeyCode.end), ("pg up", KeyCode.pageUp), ("pg dn", KeyCode.pageDown)]
   139	    }
   140	    private let shortcuts: [(String, String, UInt16, ModifierKeys)] = [
   141	        ("Copy", "⌘C", KeyCode.c, .command), ("Paste", "⌘V", KeyCode.v, .command), ("Cut", "⌘X", KeyCode.x, .command),
   142	        ("Undo", "⌘Z", KeyCode.z, .command), ("Redo", "⇧⌘Z", KeyCode.z, [.command, .shift]),
   143	        ("Select all", "⌘A", KeyCode.a, .command), ("Find", "⌘F", KeyCode.f, .command),
   144	        ("Spotlight", "⌘ space", KeyCode.space, .command), ("New tab", "⌘T", KeyCode.t, .command),
   145	        ("Close", "⌘W", KeyCode.w, .command), ("Quit app", "⌘Q", KeyCode.q, .command),
   146	        ("Screenshot", "⇧⌘5", KeyCode.five, [.command, .shift]),
   147	    ]
   148	
   149	    var body: some View {
   150	        VStack(spacing: 6) {
   151	            HStack(spacing: 8) {
   152	                if let f = model.connection?.focus {
   153	                    Text("Typing into ").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   154	                        + Text(f.appName).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head)
   155	                        + Text(f.label.isEmpty ? "" : " · \(f.label)").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   156	                } else if let app = model.connection?.frontApp {
   157	                    Text("Typing into \(app.name)").font(Tok.sans(12.5, fixed: true)).foregroundStyle(palette.text)
   158	                }
   159	                Spacer()
   160	                Button {
   161	                    if let f = model.connection?.focus { KeyboardBridge.userClosed(f) }
   162	                    model.keyboardOpen = false
   163	                } label: {
   164	                    Text("Done").font(Tok.sans(13, medium: true, fixed: true)).foregroundStyle(palette.head)
   165	                }
   166	                .accessibilityLabel("Close the keyboard")
   167	            }
   168	            .padding(.horizontal, 12)
   169	            ScrollView(.horizontal, showsIndicators: false) {
   170	                HStack(spacing: 6) {
   171	                    Button { page = 1 - page } label: {
   172	                        cap(page == 0 ? "fn" : "keys", active: false, wide: true)
   173	                    }.buttonStyle(.plain).accessibilityLabel(page == 0 ? "Function keys" : "Keys")
   174	                    if page == 0 {
   175	                        modifier("⌘", .command, "Command"); modifier("⌥", .option, "Option")
   176	                        modifier("⌃", .control, "Control"); modifier("⇧", .shift, "Shift")
   177	                        ForEach(keysPage, id: \.1) { label, code in key(label, code) }
   178	                    } else {
   179	                        ForEach(functionPage, id: \.1) { label, code in key(label, code) }
   180	                    }
   181	                }
   182	                .padding(.horizontal, 12)
   183	            }
   184	            ScrollView(.horizontal, showsIndicators: false) {
   185	                HStack(spacing: 6) {
   186	                    ForEach(shortcuts, id: \.0) { name, hint, code, m in
   187	                        Button {
   188	                            model.connection?.tap(code, modifiers: m.union(mods.consume()))
   189	                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
   190	                        } label: {
   191	                            HStack(spacing: 6) {
   192	                                Text(name).font(Tok.sans(12.5, medium: true, fixed: true)).foregroundStyle(palette.head)
   193	                                Text(hint).font(Tok.sans(11, medium: true, fixed: true)).foregroundStyle(palette.quiet)
   194	                            }
   195	                            .padding(.horizontal, 11).frame(height: 32).glass()
   196	                        }
   197	                        .buttonStyle(.plain)
   198	                        .accessibilityLabel(name)
   199	                    }
   200	                }
   201	                .padding(.horizontal, 12)
   202	            }
   203	        }
   204	        .padding(.vertical, 6)
   205	        .frame(height: 116)
   206	    }
   207	
   208	    private func cap(_ label: String, active: Bool, wide: Bool = false, locked: Bool = false) -> some View {
   209	        Text(label).font(Tok.sans(14, medium: true, fixed: true))
   210	            .frame(minWidth: wide ? 52 : 38).frame(height: 34).padding(.horizontal, 4)
   211	            .foregroundStyle(active ? palette.onAccent : palette.head)
   212	            .background(RoundedRectangle(cornerRadius: Tok.corner).fill(active ? palette.accent : palette.cap))
   213	            .overlay(RoundedRectangle(cornerRadius: Tok.corner).stroke(locked ? palette.head : palette.capEdge, lineWidth: locked ? 2 : 1))
   214	    }
   215	
   216	    private func key(_ label: String, _ code: UInt16) -> some View {
   217	        Button {
   218	            model.connection?.tap(code, modifiers: mods.consume())
   219	            UIImpactFeedbackGenerator(style: .light).impactOccurred()
   220	        } label: { cap(label, active: false, wide: label.count > 2) }
   221	        .buttonStyle(.plain)
   222	        .accessibilityLabel(KeyCode.label(for: code))
   223	    }
   224	
   225	    private func modifier(_ glyph: String, _ m: ModifierKeys, _ name: String) -> some View {
   226	        let s = mods.state(m)
   227	        return Button { mods.tap(m) } label: { cap(glyph, active: s > 0, locked: s == 2) }
   228	            .buttonStyle(.plain)
   229	            .accessibilityLabel(name)
   230	            .accessibilityValue(s == 2 ? "Locked" : s == 1 ? "Next key" : "Off")
   231	    }
   232	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba Ferry/App/AppModel.swift | sed -n '60,175p'
nl -ba Ferry/App/FerryApp.swift | sed -n '1,80p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
    60	    private let store = MacStore()
    61	
    62	    private(set) var macs: [PairedMac] = []
    63	    var connection: MacConnection?
    64	    var pairing: PairingFlow?
    65	    var mode: Mode = .pad
    66	    var keyboardOpen = false
    67	    var showMore = false
    68	    var showMacs = false
    69	    var notice: String?
    70	    var settings = InputSettings.load() { didSet { settings.save() } }
    71	    var onboarding: Onboarding = .welcome
    72	
    73	    enum Onboarding: Equatable { case welcome, find, scan, address }
    74	
    75	    private init() {
    76	        macs = store.load()
    77	        if let last = UserDefaults.standard.string(forKey: "currentMac"), let mac = macs.first(where: { $0.hostID == last }) ?? macs.first {
    78	            connection = MacConnection(mac: mac)
    79	        } else if let mac = macs.first {
    80	            connection = MacConnection(mac: mac)
    81	        }
    82	    }
    83	
    84	    var hasMac: Bool { connection != nil }
    85	
    86	    // MARK: Pairing
    87	
    88	    func open(url: URL) {
    89	        guard let invite = try? PairingInvite(url: url) else {
    90	            notice = "That is not a Ferry pairing code."
    91	            return
    92	        }
    93	        startPairing(invite)
    94	    }
    95	
    96	    func startPairing(_ invite: PairingInvite) {
    97	        pairing?.cancel()
    98	        let flow = PairingFlow(invite: invite)
    99	        pairing = flow
   100	        flow.start()
   101	    }
   102	
   103	    func paired(_ mac: PairedMac) {
   104	        macs.removeAll { $0.hostID == mac.hostID }
   105	        macs.append(mac)
   106	        store.save(macs)
   107	        select(mac)
   108	        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
   109	            MainActor.assumeIsolated { AppModel.shared.pairing = nil }
   110	        }
   111	    }
   112	
   113	    func select(_ mac: PairedMac) {
   114	        connection?.disconnect()
   115	        UserDefaults.standard.set(mac.hostID, forKey: "currentMac")
   116	        let c = MacConnection(mac: mac)
   117	        connection = c
   118	        c.connect()
   119	    }
   120	
   121	    func forget(_ mac: PairedMac) {
   122	        macs.removeAll { $0.hostID == mac.hostID }
   123	        store.save(macs)
   124	        if connection?.mac.hostID == mac.hostID {
   125	            connection?.disconnect()
   126	            connection = macs.first.map { MacConnection(mac: $0) }
   127	            connection?.connect()
   128	        }
   129	    }
   130	
   131	    func macConnected(_ c: MacConnection, welcome: Welcome) {
   132	        // Keep the Mac's name and permissions fresh.
   133	        if let i = macs.firstIndex(where: { $0.hostID == c.mac.hostID }) {
   134	            macs[i].name = welcome.hostName
   135	            macs[i].permissions = welcome.permissions
   136	            store.save(macs)
   137	        }
   138	    }
   139	
   140	    // MARK: App lifecycle (PRD CONN-3, CONN-4)
   141	
   142	    func scenePhase(_ phase: ScenePhase) {
   143	        switch phase {
   144	        case .active:
   145	            discovery.start()
   146	            connection?.connect()
   147	        case .background:
   148	            connection?.releaseAll()
   149	            connection?.disconnect()
   150	            keyboardOpen = false
   151	        case .inactive:
   152	            connection?.releaseAll()
   153	        @unknown default:
   154	            break
   155	        }
   156	    }
   157	}
     1	import SwiftUI
     2	import FerryKit
     3	
     4	@main
     5	struct FerryApp: App {
     6	    @State private var model = AppModel.shared
     7	    @Environment(\.scenePhase) private var scenePhase
     8	
     9	    var body: some Scene {
    10	        WindowGroup {
    11	            RootView()
    12	                .environment(model)
    13	                .onOpenURL { model.open(url: $0) }
    14	                .onChange(of: scenePhase) { _, phase in model.scenePhase(phase) }
    15	        }
    16	    }
    17	}
    18	
    19	struct RootView: View {
    20	    @Environment(AppModel.self) private var model
    21	    @Environment(\.colorScheme) private var scheme
    22	
    23	    var body: some View {
    24	        let palette = model.settings.appearance.palette(for: scheme)
    25	        ZStack {
    26	            WeaveBackground().ignoresSafeArea()
    27	            if let flow = model.pairing {
    28	                PairingView(flow: flow)
    29	            } else if model.hasMac {
    30	                MainShell()
    31	            } else {
    32	                OnboardingView()
    33	            }
    34	        }
    35	        .environment(\.palette, palette)
    36	        .preferredColorScheme(palette.isNight ? .dark : .light)
    37	        .tint(palette.head)
    38	        .animation(Tok.brandCurve, value: model.pairing == nil)
    39	        .animation(Tok.brandCurve, value: model.hasMac)
    40	    }
    41	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'dragLock|relative|recenter|defer|preferredScreenEdgesDeferring|systemGesture' Ferry FerryHost FerryKit | head -200
rg -n 'InputSettings' Ferry -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/Session/HostServer.swift:94:        defer { freeifaddrs(ifaddr) }
FerryHost/Session/HostServer.swift:97:            defer { p = cur.pointee.ifa_next }
FerryHost/Session/CommandRouter.swift:171:        defer { try? FileManager.default.removeItem(at: dir) }
FerryHost/System/Monitors.swift:88:            defer { old = value }
FerryHost/Input/KeyboardLayoutMap.swift:28:        defer { map.withLock { $0 = built } }
FerryKit/Sources/FerryKit/Wire/Input.swift:37:    /// Relative pointer motion. `raw` means relative mode for games: deltas without cursor clamping.
FerryHost/UI/Windows.swift:15:                         backing: .buffered, defer: false)
FerryHost/UI/Windows.swift:74:                   backing: .buffered, defer: false)
FerryHost/Input/Injector.swift:194:        defer { lastText.withLock { $0 = ProcessInfo.processInfo.systemUptime } }
FerryHost/UI/Views.swift:70:        return d.formatted(.relative(presentation: .named))
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift:14:        defer { lock.unlock() }
Ferry/Modes/MainShell.swift:38:        .defersSystemGestures(on: .bottom)
Ferry/Design/Tokens.swift:23:        fixed ? .custom("thmanyahserifdisplay-Light", fixedSize: size) : .custom("thmanyahserifdisplay-Light", size: size, relativeTo: .title)
Ferry/Design/Tokens.swift:28:        return fixed ? .custom(name, fixedSize: size) : .custom(name, size: size, relativeTo: .body)
Ferry/App/AppModel.swift:34:    var dragLock = false
Ferry/Modes/Keyboard.swift:71:    func configure(settings: InputSettings, palette: Palette) {
Ferry/Modes/More.swift:217:                        Text("Automatically").tag(InputSettings.FollowFocus.automatic)
Ferry/Modes/More.swift:218:                        Text("Ask").tag(InputSettings.FollowFocus.ask)
Ferry/Modes/More.swift:219:                        Text("Never").tag(InputSettings.FollowFocus.off)
Ferry/Modes/Pad.swift:235:    private var settings: InputSettings { model.settings }
Ferry/App/AppModel.swift:30:struct InputSettings: Codable, Equatable {
Ferry/App/AppModel.swift:44:    static func load() -> InputSettings {
Ferry/App/AppModel.swift:45:        guard let d = UserDefaults.standard.data(forKey: "inputSettings"), let s = try? JSONDecoder().decode(InputSettings.self, from: d) else { return InputSettings() }
Ferry/App/AppModel.swift:70:    var settings = InputSettings.load() { didSet { settings.save() } }

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'final class KeepAwake|struct KeepAwake|func set\\(' FerryHost -g '*.swift'
rg -n 'final class Audio|enum Audio|enum Apps|enum Clipboard|enum SystemInfo' FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryHost/System/Monitors.swift:86:    private func set(_ value: Bool) {
FerryHost/System/SystemInfo.swift:70:final class KeepAwake: @unchecked Sendable {
FerryHost/System/SystemInfo.swift:77:    func set(_ on: Bool, reason: String) {
FerryHost/Media/Audio.swift:6:enum Audio {
FerryHost/Apps/Apps.swift:5:enum Apps {
FerryHost/Apps/Apps.swift:90:enum Clipboard {
FerryHost/System/SystemInfo.swift:7:enum SystemInfo {

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryHost/App/HostController.swift | sed -n '1,180p'
rg -n 'HostCore\\(' FerryHost -g '*.swift'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	import AppKit
     2	import SwiftUI
     3	import ServiceManagement
     4	import FerryKit
     5	
     6	/// What the Mac's own screens show. Lives on the main thread; `HostCore` does the work.
     7	@MainActor @Observable
     8	final class HostController {
     9	    static let shared = HostController()
    10	
    11	    var advertising: HostServer.Advertising = .starting
    12	    var sessions: [SessionSummary] = []
    13	    var phones: [PairedPhone] = []
    14	    var pairingURL: URL?
    15	    var pairingExpires: Date?
    16	    var allow: AllowRequest?
    17	    var notice: String?
    18	    var paused = false
    19	    var locked = false
    20	    var activity: (name: String, screen: Bool, at: Date)?
    21	    var startupError: String?
    22	    var permissions = PermissionStatus.read()
    23	
    24	    private(set) var core: HostCore?
    25	    let windows = WindowManager()
    26	    private var hotkey: Hotkey?
    27	    private let focus = FocusWatcher()
    28	    private var permissionTimer: Timer?
    29	
    30	    private init() {
    31	        do {
    32	            let identity = try HostIdentity.loadOrCreate()
    33	            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    34	                .appendingPathComponent("Ferry Host", isDirectory: true)
    35	            let core = HostCore(identity: identity, supportDirectory: support) { event in
    36	                DispatchQueue.main.async { MainActor.assumeIsolated { HostController.shared.apply(event) } }
    37	            }
    38	            self.core = core
    39	            phones = core.trust.all
    40	            core.start()
    41	            HostLog.write("start host=\(identity.hostID.prefix(8)) keychain=\(identity.keychain) service=\(core.server.serviceName)")
    42	        } catch {
    43	            startupError = error.localizedDescription
    44	        }
    45	        hotkey = Hotkey { [weak self] in self?.togglePause() }
    46	        if let core {
    47	            focus.onFrontApp = { id, name in core.frontAppChanged(bundleID: id, name: name) }
    48	            focus.onFocus = { field in
    49	                core.focusChanged(field)
    50	                HostLog.write("focus \(field.map { "\($0.appName) \($0.label)" } ?? "none")")
    51	            }
    52	            focus.onSelectionMoved = { core.bumpEpoch() }
    53	            focus.lastTyping = { core.injector.lastText.withLock { $0 } }
    54	            focus.start()
    55	        }
    56	        TestHooks.install()
    57	        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
    58	            MainActor.assumeIsolated { HostController.shared.permissions = PermissionStatus.read() }
    59	        }
    60	        if !permissions.allRequired { DispatchQueue.main.async { self.windows.showFirstRun() } }
    61	    }
    62	
    63	    // MARK: Events from the core
    64	
    65	    func apply(_ e: HostUIEvent) {
    66	        switch e {
    67	        case .advertising(let a):
    68	            advertising = a
    69	            HostLog.write("advertising \(a)")
    70	        case .sessions(let s):
    71	            sessions = s
    72	            if s.isEmpty { windows.hidePill() } else { windows.showPill() }
    73	        case .pairingOpened(let url, let expires):
    74	            pairingURL = url
    75	            pairingExpires = expires
    76	            windows.showPair()
    77	            HostLog.write("pairing opened")
    78	            TestHooks.logInvite(url)
    79	        case .pairingClosed:
    80	            pairingURL = nil
    81	            pairingExpires = nil
    82	            if allow == nil { windows.closePair() }
    83	        case .allowRequest(let r):
    84	            allow = r
    85	            windows.showAllow()
    86	            HostLog.write("allow requested by \(r.phoneName) code \(r.matchCode)")
    87	        case .allowCancelled(let why):
    88	            allow = nil
    89	            notice = why
    90	            windows.closeAllow()
    91	        case .paired(let p):
    92	            phones = core?.trust.all ?? []
    93	            notice = "\(p.name) is paired."
    94	            allow = nil
    95	            windows.closeAllow()
    96	            windows.closePair()
    97	            HostLog.write("paired \(p.name)")
    98	        case .paused(let p):
    99	            paused = p
   100	        case .locked(let l):
   101	            locked = l
   102	        case .activity(let name, let screen):
   103	            activity = (name, screen, Date())
   104	            windows.pillActivity()
   105	        case .phonesChanged:
   106	            phones = core?.trust.all ?? []
   107	        }
   108	    }
   109	
   110	    // MARK: Actions
   111	
   112	    func openPairing() { core?.openPairing() }
   113	    func cancelPairing() { core?.closePairing(); windows.closePair() }
   114	
   115	    func decide(allow ok: Bool, permissions: Permissions) {
   116	        guard let r = allow else { return }
   117	        core?.decide(r.id, allow: ok, permissions: permissions)
   118	        if !ok { allow = nil; windows.closeAllow() }
   119	    }
   120	
   121	    func togglePause() {
   122	        paused.toggle()
   123	        core?.setPaused(paused)
   124	    }
   125	
   126	    func stopSessions() {
   127	        guard let core else { return }
   128	        for s in sessions { core.revokeSession(phoneID: s.id) }
   129	    }
   130	
   131	    func forget(_ phone: PairedPhone) {
   132	        core?.trust.forget(id: phone.id)
   133	        core?.revoke(phoneID: phone.id)
   134	        phones = core?.trust.all ?? []
   135	    }
   136	
   137	    func setBlocked(_ phone: PairedPhone, _ blocked: Bool) {
   138	        core?.trust.update(id: phone.id) { $0.blocked = blocked }
   139	        if blocked { core?.revoke(phoneID: phone.id) }
   140	        phones = core?.trust.all ?? []
   141	    }
   142	
   143	    func setPermission(_ phone: PairedPhone, _ p: Permissions, on: Bool) {
   144	        core?.trust.update(id: phone.id) { if on { $0.permissions.insert(p) } else { $0.permissions.remove(p) } }
   145	        core?.permissionsChanged(phoneID: phone.id)
   146	        phones = core?.trust.all ?? []
   147	    }
   148	
   149	    var startsAtLogin: Bool {
   150	        get { SMAppService.mainApp.status == .enabled }
   151	        set {
   152	            do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
   153	            catch { notice = "Could not change Start at login: \(error.localizedDescription)" }
   154	        }
   155	    }
   156	
   157	    var activeSession: SessionSummary? { sessions.first(where: \.active) }
   158	
   159	    var statusLine: String {
   160	        if startupError != nil { return "Ferry Host could not start" }
   161	        if paused { return "Paused" }
   162	        if locked { return "Mac is locked" }
   163	        if let a = activeSession { return "\(a.phoneName) is in control" }
   164	        switch advertising {
   165	        case .advertising: return "Waiting for a phone"
   166	        case .starting: return "Starting"
   167	        case .refused: return "Not visible on this network"
   168	        case .failed: return "Not listening"
   169	        }
   170	    }
   171	}
   172	
   173	/// The macOS permissions Ferry Host needs, read live (PRD HOST-2).
   174	struct PermissionStatus: Equatable {
   175	    var accessibility: Bool
   176	    var postEvents: Bool
   177	    var screenRecording: Bool
   178	
   179	    static func read() -> PermissionStatus {
   180	        PermissionStatus(accessibility: AXIsProcessTrusted(), postEvents: CGPreflightPostEventAccess(),
FerryHost/App/HostController.swift:35:            let core = HostCore(identity: identity, supportDirectory: support) { event in

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'KeyboardBridge\\.focusChanged|epochResets|typingEpoch' Ferry -g '*.swift'
rg -n 'dragLock|relative mode|raw:' docs Ferry -g '*.md' -g '*.swift' | head -100" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Modes/Keyboard.swift:19:        let resets = model.connection?.epochResets ?? 0
Ferry/Modes/Keyboard.swift:20:        let epoch = model.connection?.typingEpoch ?? 0
Ferry/Connection/MacConnection.swift:32:    private(set) var typingEpoch: UInt32 = 0
Ferry/Connection/MacConnection.swift:34:    private(set) var epochResets = 0
Ferry/Connection/MacConnection.swift:220:        case .typingEpoch(let n):
Ferry/Connection/MacConnection.swift:221:            typingEpoch = n
Ferry/Connection/MacConnection.swift:222:            epochResets += 1
Ferry/Connection/MacConnection.swift:232:            epochResets += 1
Ferry/Modes/MainShell.swift:36:        .onChange(of: model.connection?.focus) { _, field in KeyboardBridge.focusChanged(field) }
Ferry/Modes/Pad.swift:385:            send(.move(dx: Float(pendingMove.dx * gain), dy: Float(pendingMove.dy * gain), raw: false), at: pendingTouchTime)
Ferry/App/AppModel.swift:34:    var dragLock = false
docs/reviews/round2-codex.md:204:| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
docs/reviews/round2-codex.md:559:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/round2-codex.md:1128:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/round2-codex.md:1420:   399	| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/round3-codex.md:155:| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
docs/reviews/round3-codex.md:519:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/round3-codex.md:1057:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/PRD.md:44:| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
docs/PRD.md:408:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/m1-codex.md:109:    44	| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
docs/reviews/m1-codex.md:497:   408	| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/m1-codex.md:1480:    37	    /// Relative pointer motion. `raw` means relative mode for games: deltas without cursor clamping.
docs/reviews/m1-codex.md:1481:    38	    case move(dx: Float, dy: Float, raw: Bool)
docs/reviews/m1-codex.md:1568:   125	            event = .move(dx: try r.f32(), dy: try r.f32(), raw: try flag())
docs/reviews/m1-codex.md:3265:   152	                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
docs/reviews/m1-codex.md:4198:    70	    private static func write(_ raw: Data, dataProtection: Bool) -> Bool {
docs/reviews/m1-codex.md:4286:    41	    func move(dx: Double, dy: Double, raw: Bool, modifiers: CGEventFlags) {
docs/reviews/m1-codex.md:4314:    69	        move(dx: target.x - cur.x, dy: target.y - cur.y, raw: false, modifiers: [])
docs/reviews/m1-codex.md:5980:   385	            send(.move(dx: Float(pendingMove.dx * gain), dy: Float(pendingMove.dy * gain), raw: false), at: pendingTouchTime)
docs/reviews/m1-codex.md:6405:/bin/zsh -lc "rg -n 'dragLock|relative|recenter|defer|preferredScreenEdgesDeferring|systemGesture' Ferry FerryHost FerryKit | head -200
docs/reviews/m1-codex.md:6413:FerryKit/Sources/FerryKit/Wire/Input.swift:37:    /// Relative pointer motion. `raw` means relative mode for games: deltas without cursor clamping.
docs/reviews/m1-codex.md:6422:Ferry/App/AppModel.swift:34:    var dragLock = false

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'git status --short
ls -l docs/reviews/m1-codex.md 2>/dev/null || true
tail -80 docs/reviews/m1-codex.md 2>/dev/null || true' in /Users/hatim/Desktop/ferry
 succeeded in 1377ms:
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-pbqrz2bp' (errno=Operation not permitted)
2026-10-10 22:42:12.033 xcodebuild[3347:489050]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 22:42:12.174 xcodebuild[3347:489049] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
git: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
git: error: couldn't create cache file '/tmp/xcrun_db-yMkjLnUF' (errno=Operation not permitted)
2026-10-10 22:42:12.565 xcodebuild[3351:489066]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 22:42:12.680 xcodebuild[3351:489065] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
fatal: not a git repository (or any of the parent directories): .git
-rw-r--r--@ 1 hatim  staff  378336 Oct 10 22:42 docs/reviews/m1-codex.md
   149	    var startsAtLogin: Bool {
   150	        get { SMAppService.mainApp.status == .enabled }
   151	        set {
   152	            do { newValue ? try SMAppService.mainApp.register() : try SMAppService.mainApp.unregister() }
   153	            catch { notice = "Could not change Start at login: \(error.localizedDescription)" }
   154	        }
   155	    }
   156	
   157	    var activeSession: SessionSummary? { sessions.first(where: \.active) }
   158	
   159	    var statusLine: String {
   160	        if startupError != nil { return "Ferry Host could not start" }
   161	        if paused { return "Paused" }
   162	        if locked { return "Mac is locked" }
   163	        if let a = activeSession { return "\(a.phoneName) is in control" }
   164	        switch advertising {
   165	        case .advertising: return "Waiting for a phone"
   166	        case .starting: return "Starting"
   167	        case .refused: return "Not visible on this network"
   168	        case .failed: return "Not listening"
   169	        }
   170	    }
   171	}
   172	
   173	/// The macOS permissions Ferry Host needs, read live (PRD HOST-2).
   174	struct PermissionStatus: Equatable {
   175	    var accessibility: Bool
   176	    var postEvents: Bool
   177	    var screenRecording: Bool
   178	
   179	    static func read() -> PermissionStatus {
   180	        PermissionStatus(accessibility: AXIsProcessTrusted(), postEvents: CGPreflightPostEventAccess(),
FerryHost/App/HostController.swift:35:            let core = HostCore(identity: identity, supportDirectory: support) { event in

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'KeyboardBridge\\.focusChanged|epochResets|typingEpoch' Ferry -g '*.swift'
rg -n 'dragLock|relative mode|raw:' docs Ferry -g '*.md' -g '*.swift' | head -100" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Modes/Keyboard.swift:19:        let resets = model.connection?.epochResets ?? 0
Ferry/Modes/Keyboard.swift:20:        let epoch = model.connection?.typingEpoch ?? 0
Ferry/Connection/MacConnection.swift:32:    private(set) var typingEpoch: UInt32 = 0
Ferry/Connection/MacConnection.swift:34:    private(set) var epochResets = 0
Ferry/Connection/MacConnection.swift:220:        case .typingEpoch(let n):
Ferry/Connection/MacConnection.swift:221:            typingEpoch = n
Ferry/Connection/MacConnection.swift:222:            epochResets += 1
Ferry/Connection/MacConnection.swift:232:            epochResets += 1
Ferry/Modes/MainShell.swift:36:        .onChange(of: model.connection?.focus) { _, field in KeyboardBridge.focusChanged(field) }
Ferry/Modes/Pad.swift:385:            send(.move(dx: Float(pendingMove.dx * gain), dy: Float(pendingMove.dy * gain), raw: false), at: pendingTouchTime)
Ferry/App/AppModel.swift:34:    var dragLock = false
docs/reviews/round2-codex.md:204:| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
docs/reviews/round2-codex.md:559:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/round2-codex.md:1128:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/round2-codex.md:1420:   399	| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/round3-codex.md:155:| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
docs/reviews/round3-codex.md:519:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/round3-codex.md:1057:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/PRD.md:44:| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
docs/PRD.md:408:| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/m1-codex.md:109:    44	| Touchpad and clicks | Relative and absolute touchpad, click regions | Trackpad mode with loupe, direct touch | Mouse | Trackpad, click buttons, gesture shortcuts, relative mode |
docs/reviews/m1-codex.md:497:   408	| Synthetic input limits | Some apps ignore Unicode key events; games reading raw HID ignore synthetic mouse events | Three insertion paths with an app matrix; relative mode scoped to games that read mouse events; limits listed. |
docs/reviews/m1-codex.md:1480:    37	    /// Relative pointer motion. `raw` means relative mode for games: deltas without cursor clamping.
docs/reviews/m1-codex.md:1481:    38	    case move(dx: Float, dy: Float, raw: Bool)
docs/reviews/m1-codex.md:1568:   125	            event = .move(dx: try r.f32(), dy: try r.f32(), raw: try flag())
docs/reviews/m1-codex.md:3265:   152	                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
docs/reviews/m1-codex.md:4198:    70	    private static func write(_ raw: Data, dataProtection: Bool) -> Bool {
docs/reviews/m1-codex.md:4286:    41	    func move(dx: Double, dy: Double, raw: Bool, modifiers: CGEventFlags) {
docs/reviews/m1-codex.md:4314:    69	        move(dx: target.x - cur.x, dy: target.y - cur.y, raw: false, modifiers: [])
docs/reviews/m1-codex.md:5980:   385	            send(.move(dx: Float(pendingMove.dx * gain), dy: Float(pendingMove.dy * gain), raw: false), at: pendingTouchTime)
docs/reviews/m1-codex.md:6405:/bin/zsh -lc "rg -n 'dragLock|relative|recenter|defer|preferredScreenEdgesDeferring|systemGesture' Ferry FerryHost FerryKit | head -200
docs/reviews/m1-codex.md:6413:FerryKit/Sources/FerryKit/Wire/Input.swift:37:    /// Relative pointer motion. `raw` means relative mode for games: deltas without cursor clamping.
docs/reviews/m1-codex.md:6422:Ferry/App/AppModel.swift:34:    var dragLock = false

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'git status --short
ls -l docs/reviews/m1-codex.md 2>/dev/null || true
tail -80 docs/reviews/m1-codex.md 2>/dev/null || true' in /Users/hatim/Desktop/ferry

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'SWIFT|CONCURRENCY|STRICT' project.yml FerryKit/Package.swift Makefile
ls -la FerryKit | sed -n '1,80p'
find FerryKit -maxdepth 2 -type d -name '.build' -print" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
rg: Makefile: No such file or directory (os error 2)
project.yml:10:    SWIFT_VERSION: "6.0"
project.yml:11:    SWIFT_STRICT_CONCURRENCY: complete
total 8
drwxr-xr-x@  7 hatim  staff  224 Oct 10 22:17 .
drwxr-xr-x@ 14 hatim  staff  448 Oct 10 22:40 ..
drwxr-xr-x@ 13 hatim  staff  416 Oct 10 22:42 .build
drwxrwxrwx@  3 hatim  staff   96 Oct 10 22:17 .swiftpm
-rw-r--r--@  1 hatim  staff  453 Oct 10 21:57 Package.swift
drwxr-xr-x@  3 hatim  staff   96 Oct 10 21:57 Sources
drwxr-xr-x@  3 hatim  staff   96 Oct 10 21:57 Tests
FerryKit/.build

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'swift test --skip-build' in /Users/hatim/Desktop/ferry/FerryKit
 exited 1 in 3538ms:
swift: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
swift: error: couldn't create cache file '/tmp/xcrun_db-z6Gc3rgA' (errno=Operation not permitted)
2026-10-10 22:42:22.136 xcodebuild[3557:489740]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 22:42:22.253 xcodebuild[3557:489738] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
2026-10-10 22:42:22.582 xcodebuild[3611:489869]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 22:42:22.693 xcodebuild[3611:489865] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
swift: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
swift: error: couldn't create cache file '/tmp/xcrun_db-f5iBqOtE' (errno=Operation not permitted)
2026-10-10 22:42:23.061 xcodebuild[3628:489973]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 22:42:23.178 xcodebuild[3628:489972] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
error: InternalError(description: "Internal error. Please file a bug at https://github.com/swiftlang/swift-package-manager/issues with this info. Failed to parse target info (malformed(json: \"error: permissionDenied\", underlyingError: Error Domain=NSCocoaErrorDomain Code=3840 \"Invalid value around line 1, column 0.\" UserInfo={NSDebugDescription=Invalid value around line 1, column 0., NSJSONSerializationErrorIndex=0})).\nRaw compiler output: error: permissionDenied")

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg --files FerryKit/Tests | sort
rg -n 'SecureChannel|Pairing|TypingShadow|HeldInput|HandshakeLimiter|FrameDecoder|InputMessage' FerryKit/Tests" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
FerryKit/Tests/FerryKitTests/NoiseCipherTests.swift
FerryKit/Tests/FerryKitTests/NoiseFramerTests.swift
FerryKit/Tests/FerryKitTests/NoiseHandshakeTests.swift
FerryKit/Tests/FerryKitTests/NoiseSecurityTests.swift
FerryKit/Tests/FerryKitTests/NoiseVectorTests.swift
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift
FerryKit/Tests/FerryKitTests/Resources/noise-vectors.json
FerryKit/Tests/FerryKitTests/SessionClockSyncTests.swift
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift
FerryKit/Tests/FerryKitTests/WireBytesTests.swift
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift
FerryKit/Tests/FerryKitTests/WireInputTests.swift
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:54:    // MARK: Hello, Welcome, Goodbye, PairingStatus
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:86:    func goodbyeAndPairing() throws {
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:93:        let statuses: [PairingStatus] = [.waitingForAllow, .allowed(hostID: "h", hostName: "Mac", permissions: [.input, .files]),
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:96:            #expect(try WireJSON.decode(PairingStatus.self, from: WireJSON.encode(s)) == s)
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:108:    // MARK: PairingInvite
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:110:    static func invite() -> PairingInvite {
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:111:        PairingInvite(hostPublicKey: Data((0..<32).map { UInt8(truncatingIfNeeded: $0 &* 37 &+ 251) }), token: Data((0..<16).map { UInt8($0 | 0xF0) }),
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:124:        #expect(try PairingInvite(url: url) == i)
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:126:        #expect(try PairingInvite(url: try #require(URL(string: url.absoluteString))) == i)
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:149:            #expect(throws: (any Error).self, "\(s)") { try PairingInvite(url: Self.url(s)) }
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:159:        #expect(throws: WireError.invalidValue("invite fields")) { try PairingInvite(url: try i.url()) }
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:23:            let wire = InputMessage(seq: 1, touchTime: 1, event: e.inputEvent).encoded()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:24:            guard let back = try? InputMessage(decoding: wire), case let .text(ep, delete, insert) = back.event else {
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:51:struct TypingShadowTests {
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:58:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:68:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:78:        var s = TypingShadow(epoch: 4)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:88:        var t = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:97:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:106:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:124:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:135:        var s = TypingShadow(epoch: 1)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:149:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:158:        var s = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:167:        var s = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:176:        var s = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:186:        var t = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:193:        var s = TypingShadow(limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:216:        var s = TypingShadow(epoch: 3)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:219:        #expect(edits.count >= 30_000 / InputMessage.maxTextBytes)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:223:            #expect(e.insert.utf8.count <= InputMessage.maxTextBytes)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:226:            let back = try InputMessage(decoding: InputMessage(seq: 0, touchTime: 0, event: e.inputEvent).encoded())
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:241:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:242:        #expect(s.update(to: String(repeating: "a", count: InputMessage.maxTextBytes)).count == 1)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:243:        var t = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:244:        let e = t.update(to: String(repeating: "a", count: InputMessage.maxTextBytes) + "é")
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:245:        #expect(e.map(\.insert.utf8.count) == [InputMessage.maxTextBytes, 2])
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:250:        var s = TypingShadow()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:295:        var s = TypingShadow(epoch: 0)
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:317:        var s = TypingShadow(epoch: 0, limitToCurrentWord: true)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:5:@Suite("Pairing window, backoff and handshake limiter (PRD PAIR-2, PAIR-3, section 9)")
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:6:struct PairingWindowTests {
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:11:        let w = PairingWindow(now: 1000)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:15:        #expect(PairingWindow(now: 1000).token != w.token)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:16:        let tokens = Set((0..<200).map { _ in PairingWindow.randomToken() })
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:22:        var w = PairingWindow(now: 0, token: Self.token)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:35:        var w = PairingWindow(now: 0, token: Self.token)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:43:        var w = PairingWindow(now: 100, token: Self.token)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:48:        var v = PairingWindow(now: 100, token: Self.token)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:54:        var w = PairingWindow(now: 0, token: Self.token)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:63:        var w = PairingWindow(now: 0, token: Self.token)
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:77:            #expect(PairingWindow.constantTimeEqual(a, b) == (a == b))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:80:        #expect(PairingWindow.constantTimeEqual(base[1...], Data([2, 3, 4])), "slices compare by content")
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:81:        #expect(PairingWindow.constantTimeEqual(Data(), Data()))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:84:    // MARK: PairingBackoff
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:88:        var b = PairingBackoff()
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:106:        var b = PairingBackoff()
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:113:        var b = PairingBackoff()
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:124:        var b = PairingBackoff()
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:126:        let back = try JSONDecoder().decode(PairingBackoff.self, from: JSONEncoder().encode(b))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:131:    // MARK: HandshakeLimiter
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:135:        var l = HandshakeLimiter()
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:148:        var l = HandshakeLimiter()
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:162:        var l = HandshakeLimiter()
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:173:        var l = HandshakeLimiter(overall: 2, perSource: 1)
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:6:struct SessionHeldInputTests {
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:9:        var h = HeldInput()
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:28:        var h = HeldInput()
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:41:        var h = HeldInput()
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:53:        var h = HeldInput()
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:63:        var h = HeldInput()
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:88:        #expect(released == model.sorted().map(HeldInput.Change.releaseKey))
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:43:    let channel: SecureChannel
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:52:    init(link: ByteLink, side: SecureChannel.Side, keys: NoiseKeyPair, timeout: TimeInterval) throws {
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:54:        self.channel = try SecureChannel(link: link, side: side, localStatic: keys, handshakeTimeout: timeout,
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:59:        channel.start(SecureChannel.Handlers(
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:142:struct SessionSecureChannelTests {
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:213:        let messages = (large + SecureChannel.maxNoisePlaintext - 1) / SecureChannel.maxNoisePlaintext
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:346:                d[0] = SecureChannel.roleTags[.pair]!
FerryKit/Tests/FerryKitTests/WireInputTests.swift:5:@Suite("Wire input: InputMessage binary codec")
FerryKit/Tests/FerryKitTests/WireInputTests.swift:23:            .text(epoch: 1, delete: 0, insert: String(repeating: "a", count: InputMessage.maxTextBytes)),
FerryKit/Tests/FerryKitTests/WireInputTests.swift:24:            .text(epoch: 1, delete: 0, insert: String(repeating: "😀", count: InputMessage.maxTextBytes / 4)),
FerryKit/Tests/FerryKitTests/WireInputTests.swift:63:            let m = InputMessage(seq: UInt32(i) &* 2_654_435_761, touchTime: UInt64(i) << 40 | 0xFFFF, event: e)
FerryKit/Tests/FerryKitTests/WireInputTests.swift:66:            #expect(try InputMessage(decoding: bytes) == m, "\(e)")
FerryKit/Tests/FerryKitTests/WireInputTests.swift:72:        let m = InputMessage(seq: 0x0102_0304, touchTime: 0x1112_1314_1516_1718, event: .gesture(.showDesktop))
FerryKit/Tests/FerryKitTests/WireInputTests.swift:74:        let k = InputMessage(seq: 1, touchTime: 2, event: .key(code: 0x0102, down: true, modifiers: [.command]))
FerryKit/Tests/FerryKitTests/WireInputTests.swift:81:            let bytes = InputMessage(seq: 9, touchTime: 9, event: e).encoded()
FerryKit/Tests/FerryKitTests/WireInputTests.swift:83:                #expect(throws: WireError.self, "\(e) cut at \(n)") { try InputMessage(decoding: bytes.prefix(n)) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:91:            var bytes = InputMessage(seq: 1, touchTime: 1, event: e).encoded()
FerryKit/Tests/FerryKitTests/WireInputTests.swift:93:            #expect(throws: WireError.invalidValue("trailing bytes"), "\(e)") { try InputMessage(decoding: bytes) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:101:        #expect(throws: WireError.unknownSubtype(raw)) { try InputMessage(decoding: w.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:113:        #expect(throws: WireError.invalidValue("non-finite float")) { try InputMessage(decoding: move.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:115:        #expect(throws: WireError.invalidValue("non-finite float")) { try InputMessage(decoding: moveTo.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:117:        #expect(throws: WireError.invalidValue("non-finite float")) { try InputMessage(decoding: scroll.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:123:        let bytes = InputMessage(seq: 1, touchTime: 1, event: .moveTo(display: 0, x: x, y: y)).encoded()
FerryKit/Tests/FerryKitTests/WireInputTests.swift:124:        #expect(throws: WireError.invalidValue("position")) { try InputMessage(decoding: bytes) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:130:        w.u32(1); w.u16(0); w.u16(UInt16(InputMessage.maxTextBytes + 1))
FerryKit/Tests/FerryKitTests/WireInputTests.swift:131:        w.bytes(Data(repeating: 0x61, count: InputMessage.maxTextBytes + 1))
FerryKit/Tests/FerryKitTests/WireInputTests.swift:132:        #expect(throws: WireError.invalidValue("text too long")) { try InputMessage(decoding: w.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:139:        #expect(throws: WireError.invalidUTF8) { try InputMessage(decoding: w.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:148:        #expect(throws: WireError.invalidValue("too many held keys")) { try InputMessage(decoding: w.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:153:        let m = InputMessage(seq: 1, touchTime: 1, event: .heartbeat(heldKeys: (0..<40).map { UInt16($0) }, heldButtons: []))
FerryKit/Tests/FerryKitTests/WireInputTests.swift:154:        let back = try InputMessage(decoding: m.encoded())
FerryKit/Tests/FerryKitTests/WireInputTests.swift:160:        let m = InputMessage(seq: 1, touchTime: 1, event: .heartbeat(heldKeys: [], heldButtons: [.middle, .left]))
FerryKit/Tests/FerryKitTests/WireInputTests.swift:162:        #expect(try InputMessage(decoding: m.encoded()).event == .heartbeat(heldKeys: [], heldButtons: [.left, .middle]))
FerryKit/Tests/FerryKitTests/WireInputTests.swift:168:        #expect(throws: WireError.invalidValue("button 3")) { try InputMessage(decoding: button.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:170:        #expect(throws: WireError.invalidValue("scroll phase")) { try InputMessage(decoding: phase.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:172:        #expect(throws: WireError.invalidValue("scroll phase")) { try InputMessage(decoding: momentum.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:174:        #expect(throws: WireError.invalidValue("gesture 7")) { try InputMessage(decoding: gesture.data) }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:181:        let text = String(repeating: "a", count: InputMessage.maxTextBytes - 1) + tail + "zz"
FerryKit/Tests/FerryKitTests/WireInputTests.swift:182:        let bytes = InputMessage(seq: 1, touchTime: 1, event: .text(epoch: 1, delete: 0, insert: text)).encoded()
FerryKit/Tests/FerryKitTests/WireInputTests.swift:183:        let back = try InputMessage(decoding: bytes)
FerryKit/Tests/FerryKitTests/WireInputTests.swift:185:        #expect(insert.utf8.count <= InputMessage.maxTextBytes)
FerryKit/Tests/FerryKitTests/WireInputTests.swift:186:        #expect(insert.utf8.count >= InputMessage.maxTextBytes - 3)
FerryKit/Tests/FerryKitTests/WireInputTests.swift:193:        let valid = Self.samples.map { InputMessage(seq: 5, touchTime: 6, event: $0).encoded() }
FerryKit/Tests/FerryKitTests/WireInputTests.swift:206:                let m = try InputMessage(decoding: bytes)
FerryKit/Tests/FerryKitTests/WireInputTests.swift:207:                #expect(try InputMessage(decoding: m.encoded()) == m)
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:114:@Suite("Wire frames: Frame and FrameDecoder")
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:135:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:146:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:153:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:161:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:172:        #expect(FrameType.input.maxPayload >= 1 + 4 + 8 + 4 + 2 + 2 + InputMessage.maxTextBytes)
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:177:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:190:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:201:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:217:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:232:        var d = FrameDecoder()
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:242:                d = FrameDecoder()

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Tests/FerryKitTests/PairingWindowTests.swift | sed -n '80,190p'
nl -ba FerryKit/Tests/FerryKitTests/TypingShadowTests.swift | sed -n '145,215p'
nl -ba FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift | sed -n '140,390p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
    80	        #expect(PairingWindow.constantTimeEqual(base[1...], Data([2, 3, 4])), "slices compare by content")
    81	        #expect(PairingWindow.constantTimeEqual(Data(), Data()))
    82	    }
    83	
    84	    // MARK: PairingBackoff
    85	
    86	    @Test("backoff doubles from 1 s and caps at 300 s")
    87	    func backoffGrowth() {
    88	        var b = PairingBackoff()
    89	        #expect(!b.isBlocked(at: 0))
    90	        var delays: [Double] = []
    91	        var t = 1000.0
    92	        for _ in 0..<14 {
    93	            b.failed(at: t)
    94	            delays.append(b.blockedUntil - t)
    95	            #expect(b.isBlocked(at: t))
    96	            #expect(b.isBlocked(at: b.blockedUntil - 0.001))
    97	            #expect(!b.isBlocked(at: b.blockedUntil))
    98	            t = b.blockedUntil
    99	        }
   100	        #expect(delays == [1, 2, 4, 8, 16, 32, 64, 128, 256, 300, 300, 300, 300, 300])
   101	        #expect(b.failures == 14)
   102	    }
   103	
   104	    @Test("the cap holds even after a very long run of failures")
   105	    func backoffNoOverflow() {
   106	        var b = PairingBackoff()
   107	        for _ in 0..<5000 { b.failed(at: 0) }
   108	        #expect(b.blockedUntil == 300)
   109	    }
   110	
   111	    @Test("success clears the backoff")
   112	    func backoffReset() {
   113	        var b = PairingBackoff()
   114	        for _ in 0..<5 { b.failed(at: 50) }
   115	        b.succeeded()
   116	        #expect(b.failures == 0)
   117	        #expect(!b.isBlocked(at: 50))
   118	        b.failed(at: 60)
   119	        #expect(b.blockedUntil == 61)
   120	    }
   121	
   122	    @Test("backoff survives encoding, as the host persists it across restarts")
   123	    func backoffCodable() throws {
   124	        var b = PairingBackoff()
   125	        for _ in 0..<4 { b.failed(at: 10) }
   126	        let back = try JSONDecoder().decode(PairingBackoff.self, from: JSONEncoder().encode(b))
   127	        #expect(back == b)
   128	        #expect(back.isBlocked(at: 17.9))
   129	    }
   130	
   131	    // MARK: HandshakeLimiter
   132	
   133	    @Test("at most 10 handshakes per sliding second overall")
   134	    func overallLimit() {
   135	        var l = HandshakeLimiter()
   136	        func allow(_ source: String, _ t: Double) -> Bool { l.allow(source: source, at: t) }
   137	        for i in 0..<10 { #expect(allow("10.0.0.\(i)", 5 + Double(i) * 0.01)) }
   138	        #expect(!allow("10.0.0.99", 5.5))
   139	        #expect(!allow("10.0.0.99", 5.999))
   140	        // The first one (t = 5.00) leaves the window at t = 6.00.
   141	        #expect(allow("10.0.0.99", 6.0))
   142	        #expect(!allow("10.0.0.98", 6.005))
   143	        #expect(allow("10.0.0.98", 6.011))
   144	    }
   145	
   146	    @Test("at most 3 handshakes per source per sliding second")
   147	    func perSourceLimit() {
   148	        var l = HandshakeLimiter()
   149	        func allow(_ source: String, _ t: Double) -> Bool { l.allow(source: source, at: t) }
   150	        #expect(allow("a", 0))
   151	        #expect(allow("a", 0.3))
   152	        #expect(allow("a", 0.6))
   153	        #expect(!allow("a", 0.9))
   154	        #expect(allow("b", 0.9), "another source is not affected")
   155	        #expect(allow("a", 1.0))
   156	        #expect(!allow("a", 1.2))
   157	        #expect(allow("a", 1.31))
   158	    }
   159	
   160	    @Test("refused attempts do not use up the budget")
   161	    func refusalsAreFree() {
   162	        var l = HandshakeLimiter()
   163	        func allow(_ source: String, _ t: Double) -> Bool { l.allow(source: source, at: t) }
   164	        for _ in 0..<3 { #expect(allow("flood", 0)) }
   165	        for i in 0..<1000 { #expect(!allow("flood", 0.5 + Double(i) / 10_000)) }
   166	        #expect(allow("flood", 1.0))
   167	        for i in 0..<9 { #expect(allow("s\(i)", 1.0)) }
   168	        #expect(!allow("late", 1.0))
   169	    }
   170	
   171	    @Test("custom limits apply")
   172	    func customLimits() {
   173	        var l = HandshakeLimiter(overall: 2, perSource: 1)
   174	        func allow(_ source: String, _ t: Double) -> Bool { l.allow(source: source, at: t) }
   175	        #expect(allow("a", 0))
   176	        #expect(!allow("a", 0))
   177	        #expect(allow("b", 0))
   178	        #expect(!allow("c", 0))
   179	    }
   180	}
   145	    }
   146	
   147	    @Test("adopt records a change without sending it")
   148	    func adopt() {
   149	        var s = TypingShadow()
   150	        _ = s.update(to: "hello")
   151	        s.adopt("hell")
   152	        #expect(s.text == "hell")
   153	        #expect(s.update(to: "hello") == [Self.edit(0, "o")])
   154	    }
   155	
   156	    @Test("limitToCurrentWord: deletes inside the current word go through")
   157	    func limitInsideWord() {
   158	        var s = TypingShadow(limitToCurrentWord: true)
   159	        _ = s.update(to: "hello wrld")
   160	        #expect(s.deletableCount == 4)
   161	        #expect(s.update(to: "hello world") == [Self.edit(3, "orld")])
   162	        #expect(s.update(to: "hello wor") == [Self.edit(2, "")])
   163	    }
   164	
   165	    @Test("limitToCurrentWord: an edit reaching past the word becomes insert-only")
   166	    func limitCrossingWord() {
   167	        var s = TypingShadow(limitToCurrentWord: true)
   168	        _ = s.update(to: "hello wrld")
   169	        // Would delete all ten characters; only "wrld" is the current word, so nothing is deleted.
   170	        #expect(s.update(to: "Hello world") == [Self.edit(0, "Hello world")])
   171	        #expect(s.text == "Hello world")
   172	    }
   173	
   174	    @Test("limitToCurrentWord: a backspace over a trailing space is dropped (finding)")
   175	    func limitTrailingSpace() {
   176	        var s = TypingShadow(limitToCurrentWord: true)
   177	        var mac = MacFieldModel()
   178	        mac.limitToCurrentWord = true
   179	        mac.apply(s.update(to: "hello "), epoch: 0)
   180	        #expect(s.deletableCount == 0, "a trailing space ends the current word")
   181	        // The field lost its space, but no edit is sent: the Mac keeps "hello ".
   182	        #expect(s.update(to: "hello") == [])
   183	        #expect(s.text == "hello")
   184	        #expect(mac.text == mac.pre + "hello ")
   185	        // iOS's double-space full stop has the same shape: "hello " becomes "hello. ", and the Mac gets "hello . ".
   186	        var t = TypingShadow(limitToCurrentWord: true)
   187	        _ = t.update(to: "hello ")
   188	        #expect(t.update(to: "hello. ") == [Self.edit(0, ". ")])
   189	    }
   190	
   191	    @Test("limitToCurrentWord: after an insert-only edit, later deletes never reach text the Mac holds differently")
   192	    func limitNoCorruptionAfterFallback() {
   193	        var s = TypingShadow(limitToCurrentWord: true)
   194	        var mac = MacFieldModel()
   195	        mac.limitToCurrentWord = true
   196	        mac.apply(s.update(to: "hello "), epoch: 0)
   197	        mac.apply(s.update(to: "hello"), epoch: 0)      // dropped: the Mac still has "hello "
   198	        mac.apply(s.update(to: "help"), epoch: 0)       // must not delete "o " on the Mac
   199	        #expect(mac.problems.isEmpty, "\(mac.problems)")
   200	        #expect(!mac.text.hasSuffix("hellp"), "the Mac text was corrupted: \(mac.text.debugDescription)")
   201	        // After the fallback the edit is insert-only, so the Mac reads "hello p": extra text, never lost text.
   202	        #expect(mac.text == mac.pre + "hello p")
   203	        // Typing continues normally, and its own characters stay deletable.
   204	        mac.apply(s.update(to: "helpful"), epoch: 0)
   205	        mac.apply(s.update(to: "helpfu"), epoch: 0)
   206	        #expect(mac.text == mac.pre + "hello pfu")
   207	        #expect(mac.problems.isEmpty, "\(mac.problems)")
   208	    }
   209	
   210	    @Test("long inserts split under maxTextBytes without splitting a grapheme")
   211	    func longInsertSplits() throws {
   212	        var rng = SeededRandom(seed: 21)
   213	        let pieces = ["a", "é", "e\u{301}", "👨‍👩‍👧‍👦", "🇸🇦", "مَ", "سلام", " ", "👍🏽", "\n"]
   214	        var text = ""
   215	        while text.utf8.count < 30_000 { text += pieces[Int.random(in: 0..<pieces.count, using: &rng)] }
   140	
   141	@Suite("Secure channel over a memory link")
   142	struct SessionSecureChannelTests {
   143	    typealias H = ChannelHarness
   144	
   145	    static func connected(plan: FaultPlan = .clean, wrapInitiator: (ByteLink) -> ByteLink = { $0 }) async throws -> H.Pair {
   146	        let p = try H.make(plan: plan, wrapInitiator: wrapInitiator)
   147	        p.responder.start()
   148	        p.initiator.start()
   149	        let ok = await pollUntil { p.initiator.isReady && p.responder.isReady }
   150	        try #require(ok, "handshake did not finish: initiator \(p.initiator.closeReasons), responder \(p.responder.closeReasons)")
   151	        return p
   152	    }
   153	
   154	    @Test("the handshake completes on both sides with one hash and the right peer keys")
   155	    func handshake() async throws {
   156	        let p = try await Self.connected()
   157	        let i = try #require(p.initiator.ready.current), r = try #require(p.responder.ready.current)
   158	        #expect(i.handshakeHash == r.handshakeHash)
   159	        #expect(i.handshakeHash.count == 32)
   160	        #expect(i.remoteStaticKey == p.responder.keys.publicKey)
   161	        #expect(r.remoteStaticKey == p.initiator.keys.publicKey)
   162	        #expect(MatchCode.from(handshakeHash: i.handshakeHash) == MatchCode.from(handshakeHash: r.handshakeHash))
   163	        #expect(p.responder.channel.role == .control)
   164	        #expect(p.initiator.channel.role == .control)
   165	        #expect(p.responder.channel.info == r)
   166	        #expect(p.initiator.readyCount.current == 1 && p.responder.readyCount.current == 1)
   167	        let calls = p.responder.authorizeCalls.current
   168	        #expect(calls.count == 1)
   169	        #expect(calls.first?.0 == .control)
   170	        #expect(calls.first?.1 == p.initiator.keys.publicKey)
   171	        #expect(p.initiator.authorizeCalls.current.isEmpty, "only the responder authorizes")
   172	        #expect(p.initiator.closeReasons.isEmpty && p.responder.closeReasons.isEmpty)
   173	    }
   174	
   175	    @Test("two sessions with the same keys get different handshake hashes")
   176	    func freshHashes() async throws {
   177	        let a = try await Self.connected(), b = try await Self.connected()
   178	        #expect(a.initiator.ready.current?.handshakeHash != b.initiator.ready.current?.handshakeHash)
   179	    }
   180	
   181	    @Test("frames flow both ways, in order")
   182	    func framesBothWays() async throws {
   183	        let p = try await Self.connected()
   184	        for n in 0..<500 { p.initiator.channel.send(H.numbered(n, size: 4 + n % 50)) }
   185	        for n in 0..<300 { p.responder.channel.send(H.numbered(n, type: .event)) }
   186	        #expect(await pollUntil { p.responder.frames.current.count == 500 && p.initiator.frames.current.count == 300 })
   187	        #expect(p.responder.frames.current.map(H.number) == Array(0..<500))
   188	        #expect(p.responder.frames.current.allSatisfy { $0.type == .command })
   189	        #expect(p.initiator.frames.current.map(H.number) == Array(0..<300))
   190	        #expect(p.responder.frames.current[37] == H.numbered(37, size: 4 + 37 % 50))
   191	    }
   192	
   193	    @Test("a 300 KB frame spans several Noise messages and arrives whole, both ways")
   194	    func largeFrame() async throws {
   195	        let spy = SyncBox<TamperLink?>(nil)
   196	        let p = try await Self.connected(wrapInitiator: { link in
   197	            let t = TamperLink(link)
   198	            spy.with { $0 = t }
   199	            return t
   200	        })
   201	        let tamper = try #require(spy.current)
   202	        let payload = Data((0..<300_000).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) })
   203	        let before = tamper.bytesSent.current
   204	        p.initiator.channel.send(Frame(.bulk, payload))
   205	        p.initiator.channel.send(H.numbered(1))
   206	        p.responder.channel.send(Frame(.bulk, payload))
   207	        #expect(await pollUntil { p.responder.frames.current.count == 2 && p.initiator.frames.current.count == 1 })
   208	        #expect(p.responder.frames.current.first == Frame(.bulk, payload))
   209	        #expect(p.responder.frames.current.last == H.numbered(1))
   210	        #expect(p.initiator.frames.current.first == Frame(.bulk, payload))
   211	        // 300,005 frame bytes in pieces of at most 65,519: five Noise messages, each with a 2-byte length and a 16-byte tag.
   212	        let large = 300_005
   213	        let messages = (large + SecureChannel.maxNoisePlaintext - 1) / SecureChannel.maxNoisePlaintext
   214	        #expect(messages == 5)
   215	        let small = Frame.headerSize + 8 + 18
   216	        #expect(tamper.bytesSent.current - before == large + messages * 18 + small)
   217	    }
   218	
   219	    @Test("frames at the Noise message boundary", arguments: [65_514, 65_515, 65_516, 131_033, 131_034])
   220	    func boundaries(payloadSize: Int) async throws {
   221	        let p = try await Self.connected()
   222	        let f = Frame(.bulk, Data(repeating: 0xA5, count: payloadSize))
   223	        p.initiator.channel.send(f)
   224	        p.initiator.channel.send(H.numbered(2))
   225	        #expect(await pollUntil { p.responder.frames.current.count == 2 })
   226	        #expect(p.responder.frames.current == [f, H.numbered(2)])
   227	    }
   228	
   229	    @Test("a stream re-chunked into random pieces, starting with the lone role byte, still works", arguments: [UInt64(1), 2, 3, 4])
   230	    func rechunked(seed: UInt64) async throws {
   231	        let p = try await Self.connected(wrapInitiator: { link in
   232	            TamperLink(link) { chunk, index in
   233	                var rng = SeededRandom(seed: seed &+ UInt64(index))
   234	                var pieces: [Data] = []
   235	                var i = chunk.startIndex
   236	                if index == 0 { pieces.append(chunk[i...i]); i += 1 }
   237	                while i < chunk.endIndex {
   238	                    let n = min(chunk.endIndex - i, Int.random(in: 1...40, using: &rng))
   239	                    pieces.append(Data(chunk[i..<(i + n)]))
   240	                    i += n
   241	                }
   242	                return pieces
   243	            }
   244	        })
   245	        for n in 0..<50 { p.initiator.channel.send(H.numbered(n, size: 100)) }
   246	        #expect(await pollUntil { p.responder.frames.current.count == 50 })
   247	        #expect(p.responder.frames.current.map(H.number) == Array(0..<50))
   248	    }
   249	
   250	    @Test("attach() delivers frames that arrived before it, then later ones, in order")
   251	    func attachBuffers() async throws {
   252	        let p = try await Self.connected()
   253	        for n in 0..<5 { p.initiator.channel.send(H.numbered(n)) }
   254	        // The start handler sees them as they arrive; nothing is attached yet.
   255	        #expect(await pollUntil { p.responder.frames.current.count == 5 })
   256	        let attached = SyncBox<[Int]>([]), attachedCloses = SyncBox<[CloseReason]>([])
   257	        p.responder.channel.attach(frames: { f in attached.with { $0.append(H.number(f)) } },
   258	                                   closed: { e in attachedCloses.with { $0.append(CloseReason(e)) } })
   259	        #expect(await pollUntil { attached.current.count == 5 })
   260	        for n in 5..<10 { p.initiator.channel.send(H.numbered(n)) }
   261	        #expect(await pollUntil { attached.current.count == 10 })
   262	        #expect(attached.current == Array(0..<10))
   263	        // attach() takes over the close: the start handler's closed is no longer called.
   264	        p.initiator.channel.close()
   265	        #expect(await pollUntil { attachedCloses.current.count == 1 })
   266	        #expect(attachedCloses.current == [.channel(.closed)])
   267	        #expect(p.responder.closeReasons.isEmpty)
   268	        // The start handler's frame callback kept seeing every frame alongside the attached sink.
   269	        #expect(p.responder.frames.current.count == 10)
   270	    }
   271	
   272	    @Test("attach() on a channel that already closed delivers the early frames, then the close")
   273	    func attachAfterClose() async throws {
   274	        let p = try await Self.connected()
   275	        for n in 0..<3 { p.initiator.channel.send(H.numbered(n)) }
   276	        #expect(await pollUntil { p.responder.frames.current.count == 3 })
   277	        p.initiator.channel.close()
   278	        #expect(await pollUntil { p.responder.closeReasons.count == 1 })
   279	        let events = SyncBox<[String]>([])
   280	        p.responder.channel.attach(frames: { f in events.with { $0.append("frame \(H.number(f))") } },
   281	                                   closed: { e in events.with { $0.append("closed \(CloseReason(e))") } })
   282	        #expect(await pollUntil { events.current.count == 4 })
   283	        #expect(events.current == ["frame 0", "frame 1", "frame 2", "closed closed"])
   284	    }
   285	
   286	    @Test("more than 64 frames before attach() closes the channel")
   287	    func attachOverflow() async throws {
   288	        let p = try await Self.connected()
   289	        for n in 0..<65 { p.initiator.channel.send(H.numbered(n)) }
   290	        #expect(await pollUntil { !p.responder.closeReasons.isEmpty })
   291	        #expect(p.responder.closeReasons == [.channel(.protocolError("too many frames before attach"))])
   292	        #expect(await pollUntil { !p.initiator.closeReasons.isEmpty })
   293	    }
   294	
   295	    @Test("authorize returning false closes the channel with rejectedPeer")
   296	    func authorizeFalse() async throws {
   297	        let p = try H.make()
   298	        p.responder.start(authorize: { _, _ in false })
   299	        p.initiator.start()
   300	        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
   301	        #expect(p.responder.closeReasons == [.channel(.rejectedPeer)])
   302	        #expect(p.initiator.closeReasons == [.channel(.closed)])
   303	        #expect(p.responder.authorizeCalls.current.map(\.1) == [p.initiator.keys.publicKey])
   304	        #expect(!p.initiator.isReady && !p.responder.isReady)
   305	    }
   306	
   307	    @Test("a role the responder does not allow is rejected before authorize runs", arguments: [ChannelRole.control, .video, .bulk])
   308	    func roleNotAllowed(role: ChannelRole) async throws {
   309	        let p = try H.make(role: role, allowed: [.pair])
   310	        p.responder.start()
   311	        p.initiator.start()
   312	        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
   313	        #expect(p.responder.closeReasons == [.channel(.rejectedPeer)])
   314	        #expect(p.responder.authorizeCalls.current.isEmpty)
   315	        #expect(!p.initiator.isReady && !p.responder.isReady)
   316	    }
   317	
   318	    @Test("each allowed role is accepted and reported", arguments: ChannelRole.allCases)
   319	    func everyRole(role: ChannelRole) async throws {
   320	        let p = try H.make(role: role, allowed: Set(ChannelRole.allCases))
   321	        p.responder.start()
   322	        p.initiator.start()
   323	        #expect(await pollUntil { p.initiator.isReady && p.responder.isReady })
   324	        #expect(p.responder.channel.role == role)
   325	        #expect(p.responder.authorizeCalls.current.first?.0 == role)
   326	    }
   327	
   328	    @Test("a wrong responder key on the initiator fails the handshake")
   329	    func wrongResponderKey() async throws {
   330	        let p = try H.make(responderKeyForInitiator: NoiseKeyPair.generate().publicKey)
   331	        p.responder.start()
   332	        p.initiator.start()
   333	        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
   334	        #expect(p.responder.closeReasons.first?.isHandshakeFailure == true, "\(p.responder.closeReasons)")
   335	        #expect(p.initiator.closeReasons == [.channel(.closed)])
   336	        #expect(p.responder.authorizeCalls.current.isEmpty)
   337	        #expect(!p.initiator.isReady && !p.responder.isReady)
   338	    }
   339	
   340	    @Test("a role tag changed in transit breaks the handshake, because the prologue binds it")
   341	    func roleTagTampered() async throws {
   342	        let p = try H.make(role: .control, allowed: [.control, .pair], wrapInitiator: { link in
   343	            TamperLink(link) { chunk, index in
   344	                guard index == 0 else { return [chunk] }
   345	                var d = Data(chunk)
   346	                d[0] = SecureChannel.roleTags[.pair]!
   347	                return [d]
   348	            }
   349	        })
   350	        p.responder.start()
   351	        p.initiator.start()
   352	        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
   353	        #expect(p.responder.closeReasons.first?.isHandshakeFailure == true, "\(p.responder.closeReasons)")
   354	        #expect(p.responder.authorizeCalls.current.isEmpty, "authorize never sees a pair-role claim")
   355	        #expect(!p.responder.isReady)
   356	    }
   357	
   358	    @Test("an unknown role tag is rejected")
   359	    func unknownRoleTag() async throws {
   360	        let p = try H.make(wrapInitiator: { link in
   361	            TamperLink(link) { chunk, index in
   362	                guard index == 0 else { return [chunk] }
   363	                var d = Data(chunk)
   364	                d[0] = 0x77
   365	                return [d]
   366	            }
   367	        })
   368	        p.responder.start()
   369	        p.initiator.start()
   370	        #expect(await pollUntil { p.responder.closeReasons.count == 1 })
   371	        #expect(p.responder.closeReasons == [.channel(.rejectedPeer)])
   372	    }
   373	
   374	    @Test("the handshake times out on a half-open link")
   375	    func handshakeTimeout() async throws {
   376	        let p = try H.make(plan: FaultPlan(halfOpenAfter: 0), timeout: 0.15)
   377	        let started = ContinuousClock.now
   378	        p.responder.start()
   379	        p.initiator.start()
   380	        #expect(await pollUntil { p.responder.closeReasons.count == 1 && p.initiator.closeReasons.count == 1 })
   381	        #expect(p.initiator.closeReasons == [.channel(.handshakeTimeout)])
   382	        #expect(p.responder.closeReasons == [.channel(.handshakeTimeout)])
   383	        #expect(ContinuousClock.now - started >= .milliseconds(140))
   384	        #expect(!p.initiator.isReady && !p.responder.isReady)
   385	    }
   386	
   387	    @Test("a frame larger than its type allows closes the receiver with a protocol error")
   388	    func oversizedFromPeer() async throws {
   389	        let p = try await Self.connected()
   390	        p.initiator.channel.send(Frame(.ping, Data(repeating: 0, count: FrameType.ping.maxPayload + 1)))

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Tests/FerryKitTests/TypingShadowTests.swift | sed -n '210,335p'
nl -ba FerryKit/Tests/FerryKitTests/WireBytesTests.swift | sed -n '170,260p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   210	    @Test("long inserts split under maxTextBytes without splitting a grapheme")
   211	    func longInsertSplits() throws {
   212	        var rng = SeededRandom(seed: 21)
   213	        let pieces = ["a", "é", "e\u{301}", "👨‍👩‍👧‍👦", "🇸🇦", "مَ", "سلام", " ", "👍🏽", "\n"]
   214	        var text = ""
   215	        while text.utf8.count < 30_000 { text += pieces[Int.random(in: 0..<pieces.count, using: &rng)] }
   216	        var s = TypingShadow(epoch: 3)
   217	        _ = s.update(to: "xyz")
   218	        let edits = s.update(to: "xy" + text)
   219	        #expect(edits.count >= 30_000 / InputMessage.maxTextBytes)
   220	        #expect(edits.first?.delete == 1)
   221	        #expect(edits.dropFirst().allSatisfy { $0.delete == 0 })
   222	        for e in edits {
   223	            #expect(e.insert.utf8.count <= InputMessage.maxTextBytes)
   224	            #expect(!e.insert.isEmpty)
   225	            #expect(e.epoch == 3)
   226	            let back = try InputMessage(decoding: InputMessage(seq: 0, touchTime: 0, event: e.inputEvent).encoded())
   227	            #expect(back.event == e.inputEvent, "an edit must survive the wire unchanged")
   228	        }
   229	        #expect(edits.map(\.insert).joined() == text)
   230	        // No piece boundary falls inside a grapheme: the pieces' characters add up to the whole.
   231	        #expect(edits.map(\.insert.count).reduce(0, +) == text.count)
   232	        var mac = MacFieldModel()
   233	        mac.apply([Self.edit(0, "xyz", epoch: 3)], epoch: 3)
   234	        mac.apply(edits, epoch: 3)
   235	        #expect(mac.text == mac.pre + "xy" + text)
   236	        #expect(mac.problems.isEmpty, "\(mac.problems)")
   237	    }
   238	
   239	    @Test("an insert of exactly maxTextBytes is one edit; one byte more is two")
   240	    func splitBoundary() {
   241	        var s = TypingShadow()
   242	        #expect(s.update(to: String(repeating: "a", count: InputMessage.maxTextBytes)).count == 1)
   243	        var t = TypingShadow()
   244	        let e = t.update(to: String(repeating: "a", count: InputMessage.maxTextBytes) + "é")
   245	        #expect(e.map(\.insert.utf8.count) == [InputMessage.maxTextBytes, 2])
   246	    }
   247	
   248	    @Test("a delete of more than 65,535 characters still deletes them all on the wire")
   249	    func hugeDelete() {
   250	        var s = TypingShadow()
   251	        var mac = MacFieldModel()
   252	        mac.apply(s.update(to: String(repeating: "a", count: 70_000)), epoch: 0)
   253	        let edits = s.update(to: "b")
   254	        #expect(edits.allSatisfy { $0.delete <= Int(UInt16.max) })
   255	        #expect(edits.map(\.delete).reduce(0, +) == 70_000)
   256	        mac.apply(edits, epoch: 0)
   257	        #expect(mac.text == mac.pre + "b")
   258	        #expect(mac.problems.isEmpty, "\(mac.problems.prefix(3))")
   259	    }
   260	
   261	    // MARK: Random sessions
   262	
   263	    static let alphabet = ["a", "b", "t", "h", "e", " ", " ", "é", "\u{301}", "👍", "🏽", "🇸", "🇦", "\u{200D}", "👨",
   264	                           "م", "َ", "سلام", "\n", "x", "ْ", "1️⃣"]
   265	
   266	    /// Only whole clusters that start with a base character, so nothing typed can merge into the character before it.
   267	    static let wholeClusters = ["a", "b", "t", "h", "e", " ", " ", "é", "e\u{301}", "👍🏽", "🇸🇦", "👨‍👩", "مَ", "سلام", "\n", "x", "1️⃣"]
   268	
   269	    static func randomText(_ rng: inout SeededRandom, max: Int, from letters: [String]) -> String {
   270	        (0..<Int.random(in: 1...max, using: &rng)).map { _ in letters[Int.random(in: 0..<letters.count, using: &rng)] }.joined()
   271	    }
   272	
   273	    /// One random change to the phone's field: typing, backspaces, a word replaced, a tail replaced.
   274	    static func mutate(_ field: String, _ rng: inout SeededRandom, from letters: [String] = alphabet) -> String {
   275	        var f = field
   276	        switch Int.random(in: 0..<10, using: &rng) {
   277	        case 0...3:
   278	            f += randomText(&rng, max: 4, from: letters)
   279	        case 4...5:
   280	            f.removeLast(min(f.count, Int.random(in: 1...3, using: &rng)))
   281	        case 6...7:
   282	            let cut = f.lastIndex(where: { $0.isWhitespace }).map { f.index(after: $0) } ?? f.startIndex
   283	            f = String(f[..<cut]) + randomText(&rng, max: 5, from: letters)
   284	        default:
   285	            f.removeLast(min(f.count, Int.random(in: 0...6, using: &rng)))
   286	            f += randomText(&rng, max: 6, from: letters)
   287	        }
   288	        return f
   289	    }
   290	
   291	    @Test("random sessions: the Mac always reads what the phone's field reads, and deletes stay in the epoch",
   292	          arguments: Array(UInt64(1)...40))
   293	    func randomSessions(seed: UInt64) {
   294	        var rng = SeededRandom(seed: seed)
   295	        var s = TypingShadow(epoch: 0)
   296	        var mac = MacFieldModel()
   297	        var field = ""
   298	        for _ in 0..<300 {
   299	            if Int.random(in: 0..<40, using: &rng) == 0 {
   300	                s.reset(epoch: s.epoch + 1)
   301	                mac.newEpoch()
   302	                field = ""
   303	                continue
   304	            }
   305	            field = Self.mutate(field, &rng)
   306	            mac.apply(s.update(to: field), epoch: s.epoch)
   307	            #expect(s.text == field)
   308	            #expect(mac.text == mac.pre + field, "seed \(seed)")
   309	        }
   310	        #expect(mac.problems.isEmpty, "seed \(seed): \(mac.problems.prefix(3))")
   311	    }
   312	
   313	    @Test("random sessions with limitToCurrentWord: no delete crosses a word or the epoch on the Mac",
   314	          arguments: Array(UInt64(101)...140))
   315	    func randomLimitedSessions(seed: UInt64) {
   316	        var rng = SeededRandom(seed: seed)
   317	        var s = TypingShadow(epoch: 0, limitToCurrentWord: true)
   318	        var mac = MacFieldModel()
   319	        mac.limitToCurrentWord = true
   320	        var field = ""
   321	        for _ in 0..<300 {
   322	            if Int.random(in: 0..<40, using: &rng) == 0 {
   323	                s.reset(epoch: s.epoch + 1)
   324	                mac.newEpoch()
   325	                field = ""
   326	                continue
   327	            }
   328	            field = Self.mutate(field, &rng, from: Self.wholeClusters)
   329	            mac.apply(s.update(to: field), epoch: s.epoch)
   330	            // What the shadow still considers deletable is exactly what the Mac holds at the end of its field.
   331	            let tail = String(s.text.suffix(s.deletableCount))
   332	            #expect(mac.text.hasSuffix(tail), "seed \(seed): Mac \(mac.text.suffix(12).debugDescription), shadow tail \(tail.debugDescription)")
   333	        }
   334	        #expect(mac.problems.isEmpty, "seed \(seed): \(mac.problems.prefix(3))")
   335	    }
   170	                        .bulk: 0x60, .goodbye: 0x7F])
   171	        #expect(Pong(id: 0, phoneSent: 0, hostReceived: 0, hostSent: 0).encoded().count <= FrameType.pong.maxPayload)
   172	        #expect(FrameType.input.maxPayload >= 1 + 4 + 8 + 4 + 2 + 2 + InputMessage.maxTextBytes)
   173	    }
   174	
   175	    @Test("a partial header yields nothing until the rest arrives")
   176	    func partialHeader() throws {
   177	        var d = FrameDecoder()
   178	        let bytes = Frame(.ping, Data([7, 7])).encoded()
   179	        for i in 0..<(bytes.count - 1) {
   180	            #expect(try d.append(bytes[i...i]).isEmpty)
   181	        }
   182	        #expect(try d.append(bytes.suffix(1)) == [Frame(.ping, Data([7, 7]))])
   183	    }
   184	
   185	    @Test("several frames in one chunk come out in order")
   186	    func manyPerChunk() throws {
   187	        let frames = Self.sampleFrames(seed: 7, count: 200)
   188	        var stream = Data()
   189	        frames.forEach { stream.append($0.encoded()) }
   190	        var d = FrameDecoder()
   191	        #expect(try d.append(stream) == frames)
   192	        #expect(try d.append(Data()).isEmpty)
   193	    }
   194	
   195	    @Test("random split points reassemble the same frames", arguments: Array(UInt64(1)...25))
   196	    func randomSplits(seed: UInt64) throws {
   197	        let frames = Self.sampleFrames(seed: seed, count: 60)
   198	        var stream = Data()
   199	        frames.forEach { stream.append($0.encoded()) }
   200	        var rng = SeededRandom(seed: seed &* 31)
   201	        var d = FrameDecoder()
   202	        var out: [Frame] = []
   203	        var i = 0
   204	        while i < stream.count {
   205	            let n = min(stream.count - i, Int.random(in: 1...700, using: &rng))
   206	            // Hand over a slice with a non-zero start index, as Data slices from a larger buffer have.
   207	            out += try d.append(stream[i..<(i + n)])
   208	            i += n
   209	        }
   210	        #expect(out == frames, "seed \(seed)")
   211	    }
   212	
   213	    @Test("a large frame fed in Noise-sized pieces decodes once complete")
   214	    func largeFrame() throws {
   215	        let payload = Data((0..<(3 * 1024 * 1024)).map { UInt8(truncatingIfNeeded: $0 &* 7) })
   216	        let bytes = Frame(.videoFrame, payload).encoded()
   217	        var d = FrameDecoder()
   218	        var out: [Frame] = []
   219	        var i = 0
   220	        while i < bytes.count {
   221	            let n = min(65_519, bytes.count - i)
   222	            out += try d.append(bytes.subdata(in: i..<(i + n)))
   223	            i += n
   224	        }
   225	        #expect(out.count == 1)
   226	        #expect(out.first?.payload == payload)
   227	    }
   228	
   229	    @Test("random bytes never crash the decoder", arguments: Array(UInt64(100)..<120))
   230	    func fuzz(seed: UInt64) {
   231	        var rng = SeededRandom(seed: seed)
   232	        var d = FrameDecoder()
   233	        for _ in 0..<200 {
   234	            var chunk = Data((0..<Int.random(in: 0...64, using: &rng)).map { _ in UInt8.random(in: 0...255, using: &rng) })
   235	            // Keep lengths small most of the time, so some random frames actually complete.
   236	            if chunk.count >= 4, Bool.random(using: &rng) { chunk[chunk.startIndex + 1] = 0; chunk[chunk.startIndex + 2] = 0; chunk[chunk.startIndex + 3] = 0 }
   237	            do {
   238	                let frames = try d.append(chunk)
   239	                for f in frames { #expect(f.payload.count <= f.type.maxPayload) }
   240	            } catch {
   241	                #expect(error is WireError)
   242	                d = FrameDecoder()
   243	            }
   244	        }
   245	    }
   246	}

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'find .build -type f -perm -111 -maxdepth 8 -print | sort | head -50' in /Users/hatim/Desktop/ferry/FerryKit
 succeeded in 0ms:
.build/arm64-apple-macosx/debug/FerryKitPackageTests.xctest/Contents/MacOS/FerryKitPackageTests

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc .build/arm64-apple-macosx/debug/FerryKitPackageTests.xctest/Contents/MacOS/FerryKitPackageTests in /Users/hatim/Desktop/ferry/FerryKit
 exited 126 in 0ms:
zsh:1: exec format error: .build/arm64-apple-macosx/debug/FerryKitPackageTests.xctest/Contents/MacOS/FerryKitPackageTests

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n 'finding|must|never|regression|reboot|concurrent|duplicate|race|timeout|leak|handoff|takeOver|raw|drag' FerryKit/Tests FerryHost Ferry -g '*.swift' | head -300" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
Ferry/Connection/PairingFlow.swift:29:        if let port = NWEndpoint.Port(rawValue: invite.port) {
Ferry/Connection/Store.swift:21:        if SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let raw = out as? Data,
Ferry/Connection/Store.swift:22:           let pair = try? NoiseKeyPair(privateKeyRaw: raw) {
Ferry/Connection/Store.swift:81:        let id = withUnsafeBytes(of: &u.machine) { raw in
Ferry/Connection/Store.swift:82:            String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:22:            let p = Permissions(rawValue: UInt32(bits))
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:42:        #expect(Permissions.all.rawValue == (1 << 10) - 1)
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:50:        #expect(Set(Permissions.names.map(\.0.rawValue)).count == names.count)
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:51:        for (flag, _) in Permissions.names { #expect(flag.rawValue.nonzeroBitCount == 1) }
FerryKit/Tests/FerryKitTests/WireMessagesTests.swift:211:        // A million codes, 1000 draws: collisions are possible but rare (expected about 0.5).
Ferry/Connection/MacConnection.swift:33:    /// Bumped whenever the Mac ends a typing epoch or local input happens, for the keyboard to reset.
Ferry/Connection/MacConnection.swift:94:                  let port = NWEndpoint.Port(rawValue: mac.port) {
Ferry/Connection/MacConnection.swift:318:    func run(_ command: Command, timeout: TimeInterval = 15) async throws -> ReplyValue {
Ferry/Connection/MacConnection.swift:328:            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) {
Ferry/App/AppModel.swift:6:    var id: String { rawValue }
Ferry/App/AppModel.swift:34:    var dragLock = false
Ferry/Modes/Keyboard.swift:63:/// A text view that is never seen: it holds exactly what Ferry typed in this epoch.
Ferry/Connection/ScreenSession.swift:9:/// Frames are decoded by `AVSampleBufferDisplayLayer` straight from the channel's queue, never through the main
Ferry/Connection/ScreenSession.swift:241:        joined.withUnsafeBytes { raw in
Ferry/Connection/ScreenSession.swift:242:            guard let base = raw.bindMemory(to: UInt8.self).baseAddress else { return }
Ferry/Connection/ScreenSession.swift:266:        let copied = payload.withUnsafeBytes { raw in
Ferry/Connection/ScreenSession.swift:267:            CMBlockBufferReplaceDataBytes(with: raw.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: payload.count)
FerryHost/Session/HostServer.swift:27:        // Neutral name: "Ferry" plus a short ID derived from the host ID, never the computer's name.
FerryHost/Session/HostServer.swift:36:                if let p = NWEndpoint.Port(rawValue: HostServer.defaultPort), let fixed = try? NWListener(using: TCPLink.parameters(), on: p) {
FerryHost/Session/HostServer.swift:50:                        self.port = l.port?.rawValue ?? 0
FerryHost/Session/ControlSession.swift:155:            case let .move(dx, dy, raw):
FerryHost/Session/ControlSession.swift:156:                injector.move(dx: Double(dx), dy: Double(dy), raw: raw, modifiers: [])
FerryHost/Session/ControlSession.swift:210:        if case .takeOver = env.command {
FerryHost/Session/ControlSession.swift:211:            core.takeOver(self)
FerryKit/Tests/FerryKitTests/NoiseCipherTests.swift:32:        #expect(ours != reference.combined)  // never the nonce-prefixed form
FerryKit/Tests/FerryKitTests/NoiseCipherTests.swift:75:        #expect(sender.nonce == UInt64.max)  // never wraps to 0
FerryKit/Tests/FerryKitTests/NoiseCipherTests.swift:112:    @Test("protocol names: all three are exactly 32 bytes, so h starts as the raw name")
FerryHost/Session/CommandRouter.swift:10:    private let work = DispatchQueue(label: "ferry.host.commands", attributes: .concurrent)
FerryHost/Session/CommandRouter.swift:104:        case .takeOver:
FerryHost/Session/CommandRouter.swift:157:        let (code, out) = CommandRouter.run("/usr/bin/shortcuts", ["list", "--show-identifiers"], timeout: 20)
FerryHost/Session/CommandRouter.swift:178:        let (code, _) = CommandRouter.run("/usr/bin/shortcuts", args, timeout: 60, register: { [weak self] p in
FerryHost/Session/CommandRouter.swift:192:    static func exec(_ path: String, _ args: [String]) -> Int32 { run(path, args, timeout: 10).0 }
FerryHost/Session/CommandRouter.swift:194:    /// Runs a tool with an argument array (never a shell string). Returns (-2, "") on timeout.
FerryHost/Session/CommandRouter.swift:195:    static func run(_ path: String, _ args: [String], timeout: TimeInterval,
FerryHost/Session/CommandRouter.swift:205:        let deadline = Date().addingTimeInterval(timeout)
FerryHost/Session/CommandRouter.swift:218:            _ = group.wait(timeout: .now() + 1)
FerryHost/Session/CommandRouter.swift:221:        _ = group.wait(timeout: .now() + 2)
FerryHost/Apps/Apps.swift:83:        image.draw(in: NSRect(x: 0, y: 0, width: px, height: px))
Ferry/Design/Components.swift:28:/// The mark drawing itself: the only working indicator. Shows whole under Reduce Motion.
Ferry/Design/Components.swift:53:    /// Draw (0 to 38 percent of 2.2 s), hold (to 58), clear the same way (to 96). `once` stops after drawing.
Ferry/Design/Components.swift:166:/// Line icons drawn in Ferry's own stroke style, by SF Symbol where one fits.
FerryHost/Session/Identity.swift:26:            case .found(let raw):
FerryHost/Session/Identity.swift:27:                return HostIdentity(keyPair: try NoiseKeyPair(privateKeyRaw: raw), hostID: hostID,
FerryHost/Session/Identity.swift:70:    private static func write(_ raw: Data, dataProtection: Bool) -> Bool {
FerryHost/Session/Identity.swift:72:        q[kSecValueData as String] = raw
Ferry/Modes/Apps.swift:23:                        .textInputAutocapitalization(.never).autocorrectionDisabled()
Ferry/Modes/Apps.swift:74:                        TextField("Paste a link", text: $link).font(Tok.sans(15)).textInputAutocapitalization(.never).autocorrectionDisabled()
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:174:    @Test("limitToCurrentWord: a backspace over a trailing space is dropped (finding)")
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:191:    @Test("limitToCurrentWord: after an insert-only edit, later deletes never reach text the Mac holds differently")
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:198:        mac.apply(s.update(to: "help"), epoch: 0)       // must not delete "o " on the Mac
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:201:        // After the fallback the edit is insert-only, so the Mac reads "hello p": extra text, never lost text.
FerryKit/Tests/FerryKitTests/TypingShadowTests.swift:227:            #expect(back.event == e.inputEvent, "an edit must survive the wire unchanged")
Ferry/Modes/More.swift:132:                if case .shortcutOutput(let out) = try await c?.run(.runShortcut(id: s.id, input: nil), timeout: 70) { output = out }
Ferry/Modes/More.swift:231:                    LabeledContent("Link", value: model.connection?.quality.rawValue.capitalized ?? "–")
Ferry/Modes/More.swift:254:/// Free-account builds expire after 7 days; read the embedded profile so it never fails silently (PRD INT-4).
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift:21:/// Polls `condition` every 2 ms until it holds or `timeout` passes; returns whether it held.
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift:22:func pollUntil(timeout: Duration = .seconds(3), _ condition: @Sendable () -> Bool) async -> Bool {
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift:24:    let deadline = clock.now + timeout
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift:46:    static func deliver(count: Int, plan: FaultPlan, timeout: Duration = .seconds(5)) async -> [Int] {
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift:52:        _ = await pollUntil(timeout: timeout) { got.current.count >= count }
FerryKit/Tests/FerryKitTests/SessionMemoryLinkTests.swift:131:    func gracefulClose() async {
FerryKit/Tests/FerryKitTests/NoiseHandshakeTests.swift:104:        // XX never pre-knows the peer key; silently ignoring one would look like pinning that never happens.
FerryKit/Tests/FerryKitTests/NoiseHandshakeTests.swift:116:    @Test("key pairs restore from raw bytes and never print the private key")
FerryKit/Tests/FerryKitTests/NoiseHandshakeTests.swift:122:        // The raw input may be a slice with a non-zero start index.
FerryHost/Screen/ScreenStreamer.swift:169:              let statusRaw = info[.status] as? Int, SCFrameStatus(rawValue: statusRaw) == .complete,
Ferry/Modes/Screen.swift:49:                    Text("Tap to click. Hold to right click. Drag to drag. Two fingers scroll. Pinch the picture to zoom.")
Ferry/Modes/Screen.swift:68:            let q = quality == .automatic ? "Auto" : quality.rawValue.capitalized
Ferry/Modes/Screen.swift:152:    private var dragging = false
Ferry/Modes/Screen.swift:208:            dragging = false
Ferry/Modes/Screen.swift:214:                    guard let self, !self.dragging, !self.scrolling, self.active.count == 1 else { return }
Ferry/Modes/Screen.swift:235:                                     phase: dragging ? .changed : .began, momentum: .none))
Ferry/Modes/Screen.swift:236:            dragging = true
Ferry/Modes/Screen.swift:240:        if !dragging, hypot(p.x - start.x, p.y - start.y) > 8, !longFired {
Ferry/Modes/Screen.swift:241:            dragging = true
Ferry/Modes/Screen.swift:246:        if dragging { moveTo(p) }
Ferry/Modes/Screen.swift:258:            if dragging { connection?.send(.scroll(dx: 0, dy: 0, phase: .ended, momentum: .none)) }
Ferry/Modes/Screen.swift:259:        } else if dragging {
Ferry/Modes/Screen.swift:268:        dragging = false
FerryHost/Session/HostCore.swift:169:    func takeOver(_ session: ControlSession) {
FerryKit/Tests/FerryKitTests/NoiseSecurityTests.swift:63:            // Message 1 of NN/XX carries no DH, so reading it succeeds; the DH in message 2 must not.
FerryKit/Tests/FerryKitTests/NoiseSecurityTests.swift:194:        // Known IK property: message 1 has no replay protection, so its payload must not trigger one-shot actions.
FerryKit/Tests/FerryKitTests/SessionClockSyncTests.swift:65:        #expect(abs(mean - offset) > 10 * Self.ms, "the test must be one a plain mean fails")
FerryKit/Tests/FerryKitTests/WireInputTests.swift:11:            .move(dx: 0, dy: 0, raw: false),
FerryKit/Tests/FerryKitTests/WireInputTests.swift:12:            .move(dx: -12.5, dy: 3.25, raw: true),
FerryKit/Tests/FerryKitTests/WireInputTests.swift:13:            .move(dx: .greatestFiniteMagnitude, dy: -.greatestFiniteMagnitude, raw: false),
FerryKit/Tests/FerryKitTests/WireInputTests.swift:19:            .key(code: .max, down: true, modifiers: ModifierKeys(rawValue: 0x3F)),
FerryKit/Tests/FerryKitTests/WireInputTests.swift:98:    func unknownSubtype(raw: UInt8) {
FerryKit/Tests/FerryKitTests/WireInputTests.swift:100:        w.u8(raw); w.u32(1); w.u64(1)
FerryKit/Tests/FerryKitTests/WireInputTests.swift:101:        #expect(throws: WireError.unknownSubtype(raw)) { try InputMessage(decoding: w.data) }
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:145:        w.u8(type.rawValue)
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:147:        // Only the 5 header bytes have arrived: the decoder must not wait for (or buffer) the payload.
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:148:        #expect(throws: WireError.frameTooLarge(type: type.rawValue, length: type.maxPayload + 1)) { try d.append(w.data) }
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:154:        #expect(throws: WireError.frameTooLarge(type: FrameType.videoFrame.rawValue, length: Int(UInt32.max))) {
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:155:            try d.append(Data([0xFF, 0xFF, 0xFF, 0xFF, FrameType.videoFrame.rawValue]))
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:160:    func unknownType(raw: UInt8) {
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:162:        #expect(throws: WireError.unknownFrameType(raw)) { try d.append(Data([0, 0, 0, 0, raw])) }
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:167:        let raw = Dictionary(uniqueKeysWithValues: FrameType.allCases.map { ($0, $0.rawValue) })
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:168:        #expect(raw == [.hello: 0x01, .welcome: 0x02, .input: 0x10, .command: 0x20, .reply: 0x21, .event: 0x30,
FerryKit/Tests/FerryKitTests/WireBytesTests.swift:229:    @Test("random bytes never crash the decoder", arguments: Array(UInt64(100)..<120))
FerryKit/Tests/FerryKitTests/PairingWindowTests.swift:61:    @Test("a reuse after the lifetime reports expired, not reused (finding)")
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:13:        h.note(.move(dx: 1, dy: 1, raw: false))
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:60:    @Test("a random sequence never leaves anything held after releaseAll", arguments: Array(UInt64(1)...10))
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:92:    @Test("the heartbeat watch goes silent only after the timeout")
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:95:        #expect(w.timeout == 1.0)
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:103:        var short = HeartbeatWatch(timeout: 0.25, now: 0)
FerryKit/Tests/FerryKitTests/SessionHeldInputTests.swift:105:        short.timeout = 2
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:52:    init(link: ByteLink, side: SecureChannel.Side, keys: NoiseKeyPair, timeout: TimeInterval) throws {
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:54:        self.channel = try SecureChannel(link: link, side: side, localStatic: keys, handshakeTimeout: timeout,
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:126:                     responderKeyForInitiator: Data? = nil, timeout: TimeInterval = 3,
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:132:                               keys: iKeys, timeout: timeout)
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:133:        let r = try ChannelEnd(link: b, side: .responder(allowed: allowed), keys: rKeys, timeout: timeout)
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:370:        #expect(p.responder.authorizeCalls.current.isEmpty, "authorize never sees a pair-role claim")
FerryKit/Tests/FerryKitTests/SessionSecureChannelTests.swift:392:        let p = try H.make(plan: FaultPlan(halfOpenAfter: 0), timeout: 0.15)
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:35:        .takeOver,
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:71:        case .takeOver: "takeOver"
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:92:        for s in [#"{"id":1,"command":{"selfDestruct":{}}}"#, #"{"id":1}"#, #"{"command":{"takeOver":{}}}"#,
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:93:                  #"{"id":-1,"command":{"takeOver":{}}}"#, #"{"id":1,"command":{"setVolume":{"_0":"loud"}}}"#, "[]"] {
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:118:            (.systemStatus, []), (.cancel(requestID: 1), []), (.takeOver, []), (.keyboardClosed(fieldID: "f"), []),
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:122:        for c in Self.commands { #expect(c.requiredPermission.rawValue.nonzeroBitCount <= 1, "one grant per command: \(c)") }
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:136:                                  .startScreen(Self.screen), .requestKeyframe, .keyboardClosed(fieldID: "f"), .takeOver]
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:140:        // Beyond CONN-7's list, the code also allows these two while locked (reported as a finding).
FerryKit/Tests/FerryKitTests/WireCommandsTests.swift:150:                                   .keepAwake(true), .takeOver, .startScreen(Self.screen)]
FerryHost/Input/KeyboardLayoutMap.swift:7:/// turns the map off, because it would intercept raw keys.
FerryHost/Input/KeyboardLayoutMap.swift:38:              let raw = TISGetInputSourceProperty(layoutSource, kTISPropertyUnicodeKeyLayoutData) else { return }
FerryHost/Input/KeyboardLayoutMap.swift:39:        let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
FerryHost/Input/KeyboardLayoutMap.swift:77:    static let handoffDelay: TimeInterval = 0.3
FerryHost/Input/KeyboardLayoutMap.swift:93:            DispatchQueue.main.asyncAfter(deadline: .now() + handoffDelay) {
FerryKit/Tests/FerryKitTests/NoiseVectorTests.swift:151:        try #require(vector.messages.count > handshakeCount, "vector must include transport messages")
FerryHost/Input/Injector.swift:8:/// Events are posted at the session tap from a private event source, so they never reset the hardware idle
FerryHost/Input/Injector.swift:40:    /// Moves the pointer by a delta in points; with `raw`, the deltas also travel unclamped for games.
FerryHost/Input/Injector.swift:41:    func move(dx: Double, dy: Double, raw: Bool, modifiers: CGEventFlags) {
FerryHost/Input/Injector.swift:60:        _ = raw
FerryHost/Input/Injector.swift:69:        move(dx: target.x - cur.x, dy: target.y - cur.y, raw: false, modifiers: [])
FerryHost/Input/Injector.swift:113:        e.setIntegerValueField(.scrollWheelEventMomentumPhase, value: Int64(momentum.rawValue))
FerryHost/Input/Injector.swift:253:            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
FerryHost/Input/Injector.swift:254:            let data1 = Int((key.rawValue << 16) | ((down ? 0xA : 0xB) << 8))
Ferry/Modes/Pad.swift:5:/// Sticky modifiers shared by the pad's clicks and the key row (never typed text, PRD KEY-2).
Ferry/Modes/Pad.swift:86:                Button("Take over") { connection.perform(.takeOver) }.buttonStyle(LoomButtonStyle(height: 44)).frame(width: 180)
Ferry/Modes/Pad.swift:130:/// Click and right-click buttons along the bottom edge; hold one to drag (PRD PAD-6).
Ferry/Modes/Pad.swift:221:    /// Three-finger swipes must reach the Mac, not iOS undo (PRD PAD-11).
Ferry/Modes/Pad.swift:339:    // Press and hold without moving starts a drag (PRD PAD-2).
Ferry/Modes/Pad.swift:385:            send(.move(dx: Float(pendingMove.dx * gain), dy: Float(pendingMove.dy * gain), raw: false), at: pendingTouchTime)
FerryHost/Focus/FocusWatcher.swift:7:/// One observer per front app, recreated on every switch with an immediate query; focus must be stable for
FerryHost/Focus/FocusWatcher.swift:8:/// 250 ms before the phone hears about it; calls time out; secure fields are never reported.
FerryHost/UI/Views.swift:157:                    Text("It works once and ends in 2 minutes. This window never shows up in screen sharing or recordings.")
FerryHost/UI/Tokens.swift:67:/// The mark drawing itself: the only working indicator (PRD section 8). Stops under Reduce Motion.
FerryHost/UI/Tokens.swift:90:    /// Draw in (0 to 38%), hold (to 58%), clear the same way (to 96%).

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba FerryKit/Tests/FerryKitTests/WireCommandsTests.swift | sed -n '100,165p'
nl -ba FerryKit/Tests/FerryKitTests/PairingWindowTests.swift | sed -n '1,82p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
   100	        #expect(throws: EncodingError.self) { try WireJSON.encode(Command.setVolume(.nan)) }
   101	    }
   102	
   103	    // MARK: Policy tables
   104	
   105	    @Test("required permissions follow PAIR-6")
   106	    func requiredPermissions() {
   107	        let expected: [(Command, Permissions)] = [
   108	            (.media(.playPause), .media), (.getVolume, .media), (.setVolume(0.5), .media), (.stepVolume(up: true), .media), (.setMuted(false), .media),
   109	            (.setOutputDevice(id: 1), .media), (.listOutputDevices, .media), (.stepBrightness(up: true), .media), (.nowPlaying, .media),
   110	            (.listRunningApps, .apps), (.listInstalledApps, .apps), (.activateApp(bundleID: "a"), .apps), (.hideApp(bundleID: "a"), .apps),
   111	            (.quitApp(bundleID: "a"), .apps), (.forceQuitApp(bundleID: "a"), .apps), (.launchApp(bundleID: "a"), .apps),
   112	            (.appIcon(bundleID: "a", size: 64), .apps), (.openURL("x"), .apps),
   113	            (.power(.lock), .lockAndDisplay), (.power(.displayOff), .lockAndDisplay), (.power(.sleep), .sleep),
   114	            (.power(.restart), .restart), (.power(.shutDown), .restart), (.keepAwake(false), .sleep),
   115	            (.listShortcuts, .shortcuts), (.runShortcut(id: "s", input: nil), .shortcuts),
   116	            (.pasteToMac(.text("t")), .clipboard), (.copyFromMac, .clipboard),
   117	            (.startScreen(Self.screen), .screen), (.updateScreen(Self.screen), .screen), (.stopScreen, .screen), (.requestKeyframe, .screen),
   118	            (.systemStatus, []), (.cancel(requestID: 1), []), (.takeOver, []), (.keyboardClosed(fieldID: "f"), []),
   119	        ]
   120	        #expect(Set(expected.map { Self.caseName($0.0) }).count == Self.commandCaseCount)
   121	        for (c, p) in expected { #expect(c.requiredPermission == p, "\(c)") }
   122	        for c in Self.commands { #expect(c.requiredPermission.rawValue.nonzeroBitCount <= 1, "one grant per command: \(c)") }
   123	    }
   124	
   125	    @Test("while locked, CONN-7's list is allowed and output, brightness, apps, screen and the rest are refused")
   126	    func lockedPolicy() {
   127	        // CONN-7: play or pause, next, previous, volume and mute; display off; sleep.
   128	        let allowed: [Command] = [.media(.playPause), .media(.next), .media(.previous), .getVolume, .setVolume(0.2),
   129	                                  .stepVolume(up: true), .stepVolume(up: false), .setMuted(true),
   130	                                  .power(.displayOff), .power(.sleep)]
   131	        for c in allowed { #expect(c.allowedWhileLocked, "\(c)") }
   132	        let refused: [Command] = [.setOutputDevice(id: 1), .listOutputDevices, .stepBrightness(up: true), .nowPlaying,
   133	                                  .power(.lock), .power(.restart), .power(.shutDown), .keepAwake(true),
   134	                                  .listRunningApps, .activateApp(bundleID: "a"), .quitApp(bundleID: "a"), .openURL("x"),
   135	                                  .runShortcut(id: "s", input: nil), .listShortcuts, .pasteToMac(.text("t")), .copyFromMac,
   136	                                  .startScreen(Self.screen), .requestKeyframe, .keyboardClosed(fieldID: "f"), .takeOver]
   137	        for c in refused { #expect(!c.allowedWhileLocked, "\(c)") }
   138	        // Everything allowed while locked still needs a grant that is on by default.
   139	        for c in allowed { #expect(Permissions.defaults.contains(c.requiredPermission), "\(c)") }
   140	        // Beyond CONN-7's list, the code also allows these two while locked (reported as a finding).
   141	        #expect(Command.systemStatus.allowedWhileLocked)
   142	        #expect(Command.cancel(requestID: 1).allowedWhileLocked)
   143	    }
   144	
   145	    @Test("CONN-9: state-changing commands are flagged, reads are not")
   146	    func changesState() {
   147	        let changing: [Command] = [.quitApp(bundleID: "a"), .forceQuitApp(bundleID: "a"), .runShortcut(id: "s", input: nil),
   148	                                   .power(.lock), .power(.sleep), .power(.restart), .power(.shutDown), .pasteToMac(.text("x")),
   149	                                   .media(.next), .setVolume(0.5), .setMuted(true), .launchApp(bundleID: "a"), .openURL("x"),
   150	                                   .keepAwake(true), .takeOver, .startScreen(Self.screen)]
   151	        for c in changing { #expect(c.changesState, "\(c)") }
   152	        let reads: [Command] = [.getVolume, .listOutputDevices, .nowPlaying, .listRunningApps, .listInstalledApps,
   153	                                .appIcon(bundleID: "a", size: 1), .systemStatus, .listShortcuts, .copyFromMac, .requestKeyframe]
   154	        for c in reads { #expect(!c.changesState, "\(c)") }
   155	    }
   156	
   157	    // MARK: Replies
   158	
   159	    static let values: [ReplyValue] = [
   160	        .done,
   161	        .runningApps([RunningApp(bundleID: "com.apple.Safari", name: "Safari", isFrontmost: true, isHidden: false, windowCount: 3)]),
   162	        .runningApps([]),
   163	        .installedApps([InstalledApp(bundleID: "com.apple.Notes", name: "Notes")]),
   164	        .outputDevices([OutputDevice(id: 5, name: "Beyond TV", isDefault: true, hasVolume: false)]),
   165	        .icon(Data(repeating: 0xAB, count: 300)),
     1	import Foundation
     2	import Testing
     3	@testable import FerryKit
     4	
     5	@Suite("Pairing window, backoff and handshake limiter (PRD PAIR-2, PAIR-3, section 9)")
     6	struct PairingWindowTests {
     7	    static let token = Data((0..<16).map { UInt8($0 + 1) })
     8	
     9	    @Test("a fresh window lasts two minutes with a random 128-bit token")
    10	    func defaults() {
    11	        let w = PairingWindow(now: 1000)
    12	        #expect(w.lifetime == 120)
    13	        #expect(w.token.count == 16)
    14	        #expect(w.isOpen && !w.consumed)
    15	        #expect(PairingWindow(now: 1000).token != w.token)
    16	        let tokens = Set((0..<200).map { _ in PairingWindow.randomToken() })
    17	        #expect(tokens.count == 200)
    18	    }
    19	
    20	    @Test("the right token is accepted once; every later presentation is a reuse")
    21	    func acceptedOnceThenReused() {
    22	        var w = PairingWindow(now: 0, token: Self.token)
    23	        #expect(w.check(Self.token, at: 1) == .accepted)
    24	        #expect(w.consumed)
    25	        #expect(w.check(Self.token, at: 2) == .reused)
    26	        #expect(w.check(Self.token, at: 3) == .reused)
    27	        #expect(w.check(Data(repeating: 0, count: 16), at: 4) == .wrong, "a wrong token is still wrong after use")
    28	    }
    29	
    30	    @Test("wrong tokens are refused and do not consume the window", arguments: [
    31	        Data(repeating: 0, count: 16), Data((0..<16).map { UInt8($0 + 1) }).dropLast() + Data([0]),
    32	        Data((0..<15).map { UInt8($0 + 1) }), Data((0..<17).map { UInt8($0 + 1) }), Data(),
    33	    ])
    34	    func wrong(presented: Data) {
    35	        var w = PairingWindow(now: 0, token: Self.token)
    36	        #expect(w.check(presented, at: 1) == .wrong)
    37	        #expect(!w.consumed)
    38	        #expect(w.check(Self.token, at: 2) == .accepted)
    39	    }
    40	
    41	    @Test("the token expires after its lifetime, not before")
    42	    func expiry() {
    43	        var w = PairingWindow(now: 100, token: Self.token)
    44	        #expect(!w.isExpired(at: 220))
    45	        #expect(w.isExpired(at: 220.001))
    46	        #expect(w.check(Self.token, at: 220.5) == .expired)
    47	        #expect(!w.consumed)
    48	        var v = PairingWindow(now: 100, token: Self.token)
    49	        #expect(v.check(Self.token, at: 220) == .accepted, "exactly at the lifetime still counts")
    50	    }
    51	
    52	    @Test("a closed window refuses everything")
    53	    func closed() {
    54	        var w = PairingWindow(now: 0, token: Self.token)
    55	        w.close()
    56	        #expect(!w.isOpen)
    57	        #expect(w.check(Self.token, at: 1) == .closed)
    58	        #expect(w.check(Data(repeating: 9, count: 16), at: 1) == .closed)
    59	    }
    60	
    61	    @Test("a reuse after the lifetime reports expired, not reused (finding)")
    62	    func reuseAfterExpiry() {
    63	        var w = PairingWindow(now: 0, token: Self.token)
    64	        #expect(w.check(Self.token, at: 10) == .accepted)
    65	        // PAIR-3 says a reused token cancels any pending Allow; once the lifetime has passed the window says
    66	        // `.expired` instead, so a caller keyed on `.reused` would not cancel an Allow sheet left open past 2 min.
    67	        #expect(w.check(Self.token, at: 121) == .expired)
    68	    }
    69	
    70	    @Test("constant-time compare agrees with ==")
    71	    func constantTime() {
    72	        var rng = SeededRandom(seed: 8)
    73	        for _ in 0..<500 {
    74	            let n = Int.random(in: 0...20, using: &rng)
    75	            let a = Data((0..<n).map { _ in UInt8.random(in: 0...3, using: &rng) })
    76	            let b = Bool.random(using: &rng) ? a : Data((0..<Int.random(in: 0...20, using: &rng)).map { _ in UInt8.random(in: 0...3, using: &rng) })
    77	            #expect(PairingWindow.constantTimeEqual(a, b) == (a == b))
    78	        }
    79	        let base = Data([1, 2, 3, 4])
    80	        #expect(PairingWindow.constantTimeEqual(base[1...], Data([2, 3, 4])), "slices compare by content")
    81	        #expect(PairingWindow.constantTimeEqual(Data(), Data()))
    82	    }

codex
1. **Major — stale callbacks mutate a different connection.** [PairingFlow.swift:64](/Users/hatim/Desktop/ferry/Ferry/Connection/PairingFlow.swift:64) and [MacConnection.swift:118](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:118) route callbacks through `AppModel.shared` instead of the originating object. Switching Macs can let the old close tear down the new connection because both instances commonly have generation `1`; replacing a pairing flow can apply the old host’s `allowed` event using the new invite’s key and addresses. Capture weak `self` and verify the originating channel, rather than looking up the current singleton object.

2. **Major — replayed IK message 1 creates indefinitely retained sessions.** [SecureChannel.swift:108](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/SecureChannel.swift:108) stops enforcing a timeout as soon as the Noise handshake completes, while [ControlSession.swift:34](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:34) and [PairSession.swift:24](/Users/hatim/Desktop/ferry/FerryHost/Session/PairSession.swift:24) have no deadline for the first transport `hello`. An attacker replaying a captured IK first message can keep TCP open without possessing transport keys, accumulating sessions and 10 Hz timers at three per second. Require a valid first transport frame within a short deadline and cap concurrent pre-hello sessions.

3. **Major — late token reuse does not cancel pending approval.** [PairingWindow.swift:37](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift:37) checks expiry before whether the matching token was consumed. A second authenticated pairing session can complete before expiry, delay its hello, then present the used token after two minutes; the result is `.expired`, so [HostCore.swift:337](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:337) leaves the original Allow sheet live. Cancel pending approval on expiry and retain/check a consumed-token tombstone so matching reuse is always reported as reuse.

4. **Major — frame parsing permits cheap CPU exhaustion.** [Frame.swift:72](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Wire/Frame.swift:72) copies the entire remaining buffer after every decoded frame. One 65 KB Noise plaintext containing thousands of zero-payload frames causes quadratic copying before the 64-frame pre-attach limit is examined. While pairing is open, an otherwise unauthorised key can trigger this before its token is checked. Parse with an offset, compact once, and impose a per-message frame-count limit.

5. **Major — trust-store writes can persist revoked privileges.** [TrustStore.swift:68](/Users/hatim/Desktop/ferry/FerryHost/Session/TrustStore.swift:68) takes a snapshot under the mutex but enqueues its write after releasing the lock. Concurrent `lastSeen` and permission/block updates can enqueue snapshots in the reverse order, leaving an older, unblocked or more-permissive record on disk; those grants return after restart. Serialize mutation, snapshot creation, and write ordering, or attach monotonically increasing revisions and discard stale writes.

6. **Major — persisted pairing backoff uses a reboot-relative clock.** [PairingWindow.swift:57](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift:57) persists `blockedUntil` derived from system uptime. After reboot, uptime returns near zero, so one historical failed token can block pairing until the machine reaches its previous uptime—potentially weeks. Persist a wall-clock deadline, or persist only failure state and reconstruct a bounded deadline at launch.

7. **Major — “send then close” can discard the final authenticated result.** [SecureChannel.swift:141](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/SecureChannel.swift:141) closes after an arbitrary 300 ms, while [Link.swift:82](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:82) provides no send completion. Under backpressure, `NWConnection.cancel()` can discard the `allowed` or goodbye frame. The Mac may trust a phone that never receives and stores the pairing result. Add a send-completion API and close only after `.contentProcessed`, with a bounded fallback timeout.

8. **Major — command request IDs are not deduplicated.** [ControlSession.swift:205](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:205) executes every envelope without recording IDs. Duplicate delivery from client logic can run a Shortcut, quit an app, or issue a power operation twice, contrary to CONN-9. Track in-flight and completed state-changing IDs per session and return the cached result for duplicates.

9. **Major — handoff can release the new controller’s input.** [HostCore.swift:159](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:159) asynchronously ends the old session and independently activates the new one. The new phone can press a key before the old session’s queued release reaches the global `Injector`; that late release produces key-up, while the new session still believes the key is held and therefore does not re-press it. Complete old-session release through an injector barrier before activating/notifying the new session.

10. **Major — local input can be mistaken for Ferry’s media key.** [Monitors.swift:35](/Users/hatim/Desktop/ferry/FerryHost/System/Monitors.swift:35) ignores every hardware event whose inferred timestamp lies within 80 ms of Ferry’s last HID post. If the user presses a physical key shortly after a remote media command, that event is ignored; by the next poll it is too old, so remote control never pauses. Track counter baselines per event type or exclude the exact injected event without suppressing neighbouring physical events.

11. **Major — heartbeat state loses modifiers.** [Input.swift:47](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Wire/Input.swift:47) carries only key codes and buttons. After a one-second stall during a Command-click drag, [ControlSession.swift:180](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:180) re-presses the button with no modifiers, potentially turning a modified selection into an ordinary drag. Encode the full held state, including persistent modifiers or modifiers associated with each held input.

12. **Major — relative mode and drag lock are nonfunctional.** [Injector.swift:41](/Users/hatim/Desktop/ferry/FerryHost/Input/Injector.swift:41) clamps the cursor identically in both modes and explicitly discards `raw`; [Pad.swift:385](/Users/hatim/Desktop/ferry/Ferry/Modes/Pad.swift:385) never sends `raw: true`. Also, [Pad.swift:312](/Users/hatim/Desktop/ferry/Ferry/Modes/Pad.swift:312) always releases a held drag and never consults `dragLock`. Implement cursor recentering/unbounded deltas plus a selectable phone mode, and honor drag-lock state when a drag touch ends.

13. **Minor — large typing deletions silently truncate.** [TypingShadow.swift:15](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Text/TypingShadow.swift:15) clamps a deletion to `UInt16`, while [TypingShadow.swift:75](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Text/TypingShadow.swift:75) splits only inserted text. Replacing more than 65,535 graphemes leaves undeleted text on the Mac while the shadow assumes it is gone. Split deletion into multiple edits before sending the insertion.

14. **Minor — the locked-state policy is not the PRD’s exact whitelist.** [Commands.swift:86](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Wire/Commands.swift:86) additionally permits `systemStatus` and `cancel`, and [ControlSession.swift:205](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:205) handles `takeOver` before any lock-policy check. A paired standby phone can change control ownership while locked. Route every command through one policy gate and allow only the commands enumerated by CONN-7.
hook: Stop
hook: Stop Completed
tokens used
180,857
1. **Major — stale callbacks mutate a different connection.** [PairingFlow.swift:64](/Users/hatim/Desktop/ferry/Ferry/Connection/PairingFlow.swift:64) and [MacConnection.swift:118](/Users/hatim/Desktop/ferry/Ferry/Connection/MacConnection.swift:118) route callbacks through `AppModel.shared` instead of the originating object. Switching Macs can let the old close tear down the new connection because both instances commonly have generation `1`; replacing a pairing flow can apply the old host’s `allowed` event using the new invite’s key and addresses. Capture weak `self` and verify the originating channel, rather than looking up the current singleton object.

2. **Major — replayed IK message 1 creates indefinitely retained sessions.** [SecureChannel.swift:108](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/SecureChannel.swift:108) stops enforcing a timeout as soon as the Noise handshake completes, while [ControlSession.swift:34](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:34) and [PairSession.swift:24](/Users/hatim/Desktop/ferry/FerryHost/Session/PairSession.swift:24) have no deadline for the first transport `hello`. An attacker replaying a captured IK first message can keep TCP open without possessing transport keys, accumulating sessions and 10 Hz timers at three per second. Require a valid first transport frame within a short deadline and cap concurrent pre-hello sessions.

3. **Major — late token reuse does not cancel pending approval.** [PairingWindow.swift:37](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift:37) checks expiry before whether the matching token was consumed. A second authenticated pairing session can complete before expiry, delay its hello, then present the used token after two minutes; the result is `.expired`, so [HostCore.swift:337](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:337) leaves the original Allow sheet live. Cancel pending approval on expiry and retain/check a consumed-token tombstone so matching reuse is always reported as reuse.

4. **Major — frame parsing permits cheap CPU exhaustion.** [Frame.swift:72](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Wire/Frame.swift:72) copies the entire remaining buffer after every decoded frame. One 65 KB Noise plaintext containing thousands of zero-payload frames causes quadratic copying before the 64-frame pre-attach limit is examined. While pairing is open, an otherwise unauthorised key can trigger this before its token is checked. Parse with an offset, compact once, and impose a per-message frame-count limit.

5. **Major — trust-store writes can persist revoked privileges.** [TrustStore.swift:68](/Users/hatim/Desktop/ferry/FerryHost/Session/TrustStore.swift:68) takes a snapshot under the mutex but enqueues its write after releasing the lock. Concurrent `lastSeen` and permission/block updates can enqueue snapshots in the reverse order, leaving an older, unblocked or more-permissive record on disk; those grants return after restart. Serialize mutation, snapshot creation, and write ordering, or attach monotonically increasing revisions and discard stale writes.

6. **Major — persisted pairing backoff uses a reboot-relative clock.** [PairingWindow.swift:57](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Pairing/PairingWindow.swift:57) persists `blockedUntil` derived from system uptime. After reboot, uptime returns near zero, so one historical failed token can block pairing until the machine reaches its previous uptime—potentially weeks. Persist a wall-clock deadline, or persist only failure state and reconstruct a bounded deadline at launch.

7. **Major — “send then close” can discard the final authenticated result.** [SecureChannel.swift:141](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/SecureChannel.swift:141) closes after an arbitrary 300 ms, while [Link.swift:82](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Session/Link.swift:82) provides no send completion. Under backpressure, `NWConnection.cancel()` can discard the `allowed` or goodbye frame. The Mac may trust a phone that never receives and stores the pairing result. Add a send-completion API and close only after `.contentProcessed`, with a bounded fallback timeout.

8. **Major — command request IDs are not deduplicated.** [ControlSession.swift:205](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:205) executes every envelope without recording IDs. Duplicate delivery from client logic can run a Shortcut, quit an app, or issue a power operation twice, contrary to CONN-9. Track in-flight and completed state-changing IDs per session and return the cached result for duplicates.

9. **Major — handoff can release the new controller’s input.** [HostCore.swift:159](/Users/hatim/Desktop/ferry/FerryHost/Session/HostCore.swift:159) asynchronously ends the old session and independently activates the new one. The new phone can press a key before the old session’s queued release reaches the global `Injector`; that late release produces key-up, while the new session still believes the key is held and therefore does not re-press it. Complete old-session release through an injector barrier before activating/notifying the new session.

10. **Major — local input can be mistaken for Ferry’s media key.** [Monitors.swift:35](/Users/hatim/Desktop/ferry/FerryHost/System/Monitors.swift:35) ignores every hardware event whose inferred timestamp lies within 80 ms of Ferry’s last HID post. If the user presses a physical key shortly after a remote media command, that event is ignored; by the next poll it is too old, so remote control never pauses. Track counter baselines per event type or exclude the exact injected event without suppressing neighbouring physical events.

11. **Major — heartbeat state loses modifiers.** [Input.swift:47](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Wire/Input.swift:47) carries only key codes and buttons. After a one-second stall during a Command-click drag, [ControlSession.swift:180](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:180) re-presses the button with no modifiers, potentially turning a modified selection into an ordinary drag. Encode the full held state, including persistent modifiers or modifiers associated with each held input.

12. **Major — relative mode and drag lock are nonfunctional.** [Injector.swift:41](/Users/hatim/Desktop/ferry/FerryHost/Input/Injector.swift:41) clamps the cursor identically in both modes and explicitly discards `raw`; [Pad.swift:385](/Users/hatim/Desktop/ferry/Ferry/Modes/Pad.swift:385) never sends `raw: true`. Also, [Pad.swift:312](/Users/hatim/Desktop/ferry/Ferry/Modes/Pad.swift:312) always releases a held drag and never consults `dragLock`. Implement cursor recentering/unbounded deltas plus a selectable phone mode, and honor drag-lock state when a drag touch ends.

13. **Minor — large typing deletions silently truncate.** [TypingShadow.swift:15](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Text/TypingShadow.swift:15) clamps a deletion to `UInt16`, while [TypingShadow.swift:75](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Text/TypingShadow.swift:75) splits only inserted text. Replacing more than 65,535 graphemes leaves undeleted text on the Mac while the shadow assumes it is gone. Split deletion into multiple edits before sending the insertion.

14. **Minor — the locked-state policy is not the PRD’s exact whitelist.** [Commands.swift:86](/Users/hatim/Desktop/ferry/FerryKit/Sources/FerryKit/Wire/Commands.swift:86) additionally permits `systemStatus` and `cancel`, and [ControlSession.swift:205](/Users/hatim/Desktop/ferry/FerryHost/Session/ControlSession.swift:205) handles `takeOver` before any lock-policy check. A paired standby phone can change control ownership while locked. Route every command through one policy gate and allow only the commands enumerated by CONN-7.
exit 0
