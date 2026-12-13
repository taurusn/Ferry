# Ferry: product requirements

| | |
|---|---|
| Product | Ferry, an iPhone and iPad app that controls a Mac, plus Ferry Host, the Mac app it talks to |
| Owner | Hatim Alshehri |
| Status | **v1.0, approved 2026-10-10** after three review rounds (Claude, two fresh-eyes reviewers, Codex three times). Changes from here on are logged in Appendix A. |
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
- ~~Our own relay for reaching the Mac from outside the network.~~ Moved into scope 2026-11-25 as a personal v0 on SEET (CONN-28 to CONN-33, `docs/design/away-relay.md`).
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
| PAIR-3 | The phone scans the QR, completes the handshake and sends the token in its first encrypted message; only when that token checks out does the Mac show the Allow sheet. Both screens show the same **6-digit match code** derived from the handshake hash, so the owner can see that the phone in hand is the one asking (someone who photographed the QR would show a different code). The Allow sheet names the phone, shows the code and the permission switches (PAIR-6), and says plainly that Input lets a phone do anything a person at the keyboard can. Nothing is trusted until the owner clicks Allow. A used token presented again in a later, separately authenticated session means someone else has the QR: it cancels any pending Allow and warns on both screens. The pairing window is excluded from screen capture and screen sharing. | L |
| PAIR-4 | Each device has its own long-term key pair in the Keychain, this-device-only and never synced: on iOS readable after first unlock (so Siri and the Action button work while the phone is locked); on macOS in the data-protection keychain if the personal team can provision Ferry Host with an application identifier (checked in spike S), otherwise in the login keychain restricted to Ferry Host. After pairing, each side stores the other's public key. A phone whose key changes is treated as a new phone and must pair again. | L |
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
| CONN-7 | **Locked Mac.** When the screen locks, Ferry Host releases input, closes the video and bulk channels, invalidates their tokens, and keeps the control session in a Locked state that allows exactly these, each only if the phone holds the grant: play or pause, next, previous, volume and mute (Media; output and brightness are refused while locked); display off (Lock and display off); sleep (Sleep and keep awake). The phone shows "Mac is locked". On unlock, Ferry Host closes that session and the phone reconnects with a fresh handshake (within 2 s). Logging out or switching user closes every session; each Mac user runs their own Ferry Host. | L |
| CONN-8 | When the phone asked the Mac to sleep, or the Mac announced it is going to sleep, the phone shows "Mac is asleep" instead of "lost". | L |
| CONN-9 | Commands that change things (quit, force quit, Shortcuts, power, file send) carry a request ID; Ferry Host never runs one ID twice, and the phone never resends them after a reconnect. | L |
| CONN-10 | **Phone-side permissions.** Ferry declares its Bonjour service, Local Network and camera reasons. When Local Network is off it says so and offers Add by address; when the camera is off, Scan says how to turn it on. | L |
| CONN-11 | Wake on LAN by unicast to the Mac's last address, or through the network's sleep proxy. | Later |
| CONN-12 | USB cable transport. | Later (experiment) |
| CONN-13 | **Connection journal.** The phone keeps `connection.log` (routes tried, the path that won, drops, app phases, Bonjour results); Ferry Host's log survives launches and records each channel's path and each session's start, end and reason. | 1.1 |
| CONN-14 | **Liveness off the main thread.** Pings every 0.25 s from the link's own queue; silence measured from bytes received. Suspect at max(0.75 s, 4 × p95 round trip) starts a warm replacement; at 1.5 s the label says Reconnecting and a ready replacement takes over; the old link closes only when a replacement is ready, it fails, or after 8 s. Not applied while the Mac is locked or asleep. | 1.1 |
| CONN-15 | **Route racing.** The last route that worked, the Bonjour service, and saved routes on the phone's subnets (150 ms apart), then routes for other places and tunnels after 1 s; the first to finish the handshake wins, the rest close before hello. LAN routes never go over cellular. Other channels follow the winner's resolved address. | 1.1 |
| CONN-16 | **Event-driven reconnect.** Bonjour seeing the Mac, a network change, a touch, the app coming back and a non-viable link start or join the race at once; blind retries every 0.5 s for 10 s, then 1 s for a minute, then 3 s; after the Mac announces sleep, automatic retries stop after 10 s. A better path moves the session when nothing is held. | 1.1 |
| CONN-17 | **Fresh routes.** The welcome and an `addresses` event carry the Mac's addresses with their kind (LAN, bridge, tunnel); the phone merges them with routes that worked into at most 8 saved routes (30-day expiry; typed-in routes never expire). | 1.1 |
| CONN-19 | **Siri and the Action button race the same routes,** with their own Bonjour browser, and use the app's session only when it is live. | 1.1 |
| CONN-20 | **No App Nap while a phone controls the Mac,** without holding off idle sleep (INT-5 owns that). | 1.1 |
| CONN-21 | **No replay after a stall.** Input is held back while the link is quiet and sent on recovery after a full heartbeat: summed moves, the latest absolute position, recent clicks and taps as pairs, recent scrolls and gestures, all typed text. | 1.1 |
| CONN-22 | **Pending until hello on the host.** A channel that finished the handshake joins the sessions only on hello; race losers leave no trace and give their pre-hello place back at once. | 1.1 |
| CONN-23 | **Ordered same-phone replacement.** The old session ends as `superseded`, its release reaches the Mac before the new session is active; keep-awake and the history row carry over; the pill holds 2 s across a reconnect. | 1.1 |
| CONN-24 | **Host silence reap.** A full session silent for 5 s ends; one-shots keep their 75 s limit. | 1.1 |
| CONN-25 | **Flood limit for racing:** 6 accepts per source per second (overall 10). | 1.1 |
| CONN-26 | **Idle state.** Leaving the foreground ends in `idle`, so Siri no longer trusts a session that is gone. | 1.1 |
| CONN-27 | **Invisible swap.** Held keys and buttons carry over and are pressed again; pending state-changing commands say "This may have run on the Mac"; Screen restarts on each new session with no tap; files not yet started go out on the new session; a file whose answer was lost says it may have reached the Mac (no automatic resend). | 1.1 |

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
| SCR-5 | Display picker for more than one display, on the picture itself in portrait and landscape; the list follows displays added, removed or resized while connected. Touches go to the display the newest frame shows, and the capture keeps that display's aspect, so the frame is the whole display and taps map exactly on mixed and arranged displays. | L |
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
| INT-1 | App Intents for Siri, Shortcuts and the Action button: play or pause, volume up and down, mute, lock the Mac, display off, run a pinned Mac Shortcut, open Ferry on a mode. An intent opens a control channel only, to the cached address first, within a 4 s budget; it never takes over from another phone, never holds input, and closes when done. Authentication per intent: play or pause, volume, mute, lock the Mac and display off run with the phone locked; running a Mac Shortcut requires the phone to be unlocked; opening Ferry on a mode opens the app, so iOS asks for unlock itself. Both the iOS 26 run modes and the iOS 18 equivalent are declared. | L |
| INT-2 | The phone stays awake in Screen and Layouts, and in Media while something plays. | L |
| INT-4 | **Build expiry.** Ferry reads its own provisioning expiry, shows the days left in Settings, and warns 48 hours ahead, so a free-account build never fails silently on day 7. | L |
| INT-5 | **Mac stays reachable.** Optional Ferry Host setting: keep the Mac awake while a phone is connected and the Mac is on power. When the Mac is asleep or locked anyway, the phone says to wake it at the Mac. | L |
| INT-3 | Control Center controls and a Live Activity with media controls. | 1.x (needs an extension; checked against the free account's limits first) |

### 6.13 Ferry Host (Mac)

| ID | Requirement | Tier |
|---|---|---|
| HOST-1 | Menu bar app with no Dock icon: status, Pair a phone, Pause control, phones, permissions, Settings, Quit. | L |
| HOST-2 | First run walks through Accessibility (checked two ways: posting events and reading other apps), Screen Recording, and Automation for System Events, Music and Spotify, each with its live state. Local Network has no status call, so Ferry Host reports what it observes: advertising works, or advertising was refused (Bonjour registration needs Local Network access on macOS 15 and later, while accepting connections does not, so a manual address still works). Revoked permissions are noticed and shown. | L |
| HOST-3 | **Control pill**, shown for as long as a phone is connected, over every Space and full-screen app at the top centre. Full size (phone name, what it is using, Stop) while input arrives and for 3 s after, and the whole time Screen is streaming; between inputs it shrinks to the Ferry mark at half opacity, so a movie on the couch is not covered. A click on the pill folds it to the mark until the mark is clicked, through input and Screen; while Screen streams, the mark shows at full strength. A phone that newly takes control always shows the full pill. It never disappears while a session is open. | L |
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
3. Pair a phone: QR, then the Allow sheet with the phone's name, the 6-digit match code and the permission switches.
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
| M3a | Media, apps, system (MED, APP, SYS L rows), keep-awake while connected (INT-5) | Each action checked by an independent read: volume through AppleScript, front app through `NSWorkspace`, lock through the session state; honest states on the TV (no software volume, no brightness) |
| M3b | Shortcuts, clipboard, files, App Intents, build expiry warning (INT-4) | A test Shortcut's output, the pasteboard after paste and copy, the received file's bytes; every intent run once with the phone locked and once unlocked, each behaving as its INT-1 authentication rule says; the expiry warning shown for a profile set to expire within 48 hours |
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

### Round 3 (2026-10-10): Codex sign-off, Claude

Raw review: `docs/reviews/round3-codex.md`. Codex's verdict: approve after five fixes, all made here.
- Tokens were said to travel in the first handshake message while that message must cause nothing. Every token now travels in the first transport message and is consumed only there; a reused token is a signal only from a separately authenticated session.
- The locked-state whitelist was ambiguous. CONN-7 now lists each allowed command and its grant; output and brightness are refused while locked.
- Section 7 still said "key fingerprint". Now the match code.
- The provisioning check sat in both M0 and the spike; INT-5 had no milestone; intents lacked lock tests. Check moved to spike S, INT-5 to M3a, INT-4 and per-intent lock tests to M3b, with each intent's authentication rule in INT-1.
- Sketch: forward delete added to the Keys page; Automation no longer claims to enable Lock; the Media grant is named "Media, sound and brightness".
- My own read: the two-minute summary now describes the match code and the permission choice.

**Approved by Claude as v1.0.** Every blocker from three rounds is resolved, every remaining disagreement is recorded with its reason, and the riskiest unknowns are scheduled as spike S before M0.

### Build log (changes found while building, 2026-10-10)

- **Local input detection.** Moving the pointer with injected events resets the "any event" hardware idle counter; the per-type counters stay untouched. Found when phone input paused itself in the first M1 run; HOST-5 now watches the per-type counters only (section 9 updated).
- **Drag gesture.** "Tap then hold and move" (PAD-2) made the second tap a double click, which zooms or minimises a window when dragging by its title bar. The pad uses press and hold (0.32 s) to start a drag instead, with drag lock as a setting. Double tap stays a double click.
- **Follow focus and local use.** When the person at the Mac moves focus themselves (typing in Terminal, say), the phone ignored nothing and opened its keyboard. Focus changes within 3 s of local input are now ignored on the phone.
- **Signing.** The personal team ID is 2U8YZJV343; 94CUPX29LJ in the certificate's name is the person's ID. Ferry Host has no provisioning profile, so its key lives in the login keychain (PAIR-4 fallback).
- **M1 code review (Codex, `docs/reviews/m1-codex-final.md`).** 12 major and 2 minor findings, all fixed: callbacks bound to the object that started them; a 3 s deadline and a cap for channels before their first message; consumed pairing tokens kept as tombstones; quadratic frame parsing removed; trust store writes ordered; pairing backoff on the wall clock; send-then-close waits for the bytes to leave; request IDs de-duplicated; take-over activates the new phone only after the old one's release; the media-key suppression window removed; modifiers kept with held input; relative mode and drag lock implemented; long deletions split; one policy gate for every command including take-over.
- **FerryKit tests (fresh agent).** 151 new tests; 6 bugs found and fixed (memory link reordering and half-open close, UTF-8 cut mid-character, word-limited typing deleting across a word, huge deletes clamped, backoff locked out after reboot). The suite now runs 228 tests including 2,000 seeded fault sessions per pass.
- **M2 to M4 code review (Codex, `docs/reviews/m2-m4-codex-final.md`).** 1 blocker and 18 major findings, all fixed: files wait for the bulk channel's ready signal; bulk closes on lock and revocation; file quotas, duplicate IDs and queued-byte caps; quarantine before the file appears; one-shot connections limited to an allowlist and one command; secondary tokens validated before they are consumed, one per session and role, 64 overall; no cross-queue sync on the hello deadline; request IDs strictly increasing; Shortcuts keyed by session; keep-awake released when a session ends; screen lifecycle serialised, each frame labelled with the region it shows, no ageing of unacknowledged frames; race-free clock offset and callbacks bound to their session on the phone; Touch mode releases the button when a drag becomes a scroll; display picker; per-app paste mode; Ask chip and per-app "do not open"; intents run only pinned Shortcuts and declare iOS 26 run modes.
- **M5 code review (Codex, `docs/reviews/m5-codex-final.md`, checked again in `docs/reviews/m5-fixes-codex.md`).** 4 major layout findings and 6 incomplete earlier fixes, all fixed and confirmed: a key held by two controls under different modifiers is handed over (up, then down under the remaining holder's modifiers), and a tap on a held key restores the hold; mouse buttons counted per button; a second finger on a held control never reaches a control hidden underneath; layout files read at most 512 KB plus one byte whatever size the file provider reports, and control, combo and sequence lists counted before they are built; file saving stops the moment the Mac locks or the phone is revoked, every queued bulk message counts against the quota, and the phone never waits on a closed bulk channel; a one-shot connection is spent before its command is routed; Shortcuts keyed by the session's random ID; the screen streamer stops the old capture before switching displays, drops frames from a replaced capture, and stops capture and closes the channel on the ack timeout; keyframe requests go only to the connection that owns the screen. Codex's second look found two small follow-on races (a stale 6 s ready timeout, unacknowledged frames left from a replaced capture), both fixed.
- **Pill fold and Automation step (Hatim, 2026-10-11, first use on his iPhone).** He wanted to hide the full pill while using Screen and open it again exactly: a click now folds it to the mark and a click on the mark opens it (HOST-3 updated). The first-run Automation step was hard-coded as not allowed and its button gave no feedback when permission already existed; it now reads the System Events permission, asks through macOS, and offers System Settings once denied.
- **Arabic.** All 295 phone strings translated, the build-expiry notice included (String Catalog, `docs/loc/ar-translations.json`); lists, menus and the mode bar mirror; the pad, click buttons and Mac key row keep their physical layout. Messages composed on the Mac stay English for now.
- **Connection 1.1 (2026-10-13, `docs/design/connection-1.1.md`).** Hatim: optimise the current connection before any new option, for seamless use. Measured first with new journals on both sides and a fault relay (`scripts/faultproxy.py`, bench `scripts/connbench.py`): a cold launch with a stale saved address took 4.3 s because the first attempt hung on that address while Bonjour already had the Mac; a silent dead link was never noticed (the dot stayed green); a returning Mac waited up to 4.7 s; every app switch was a new session; Siri used only the first saved address and failed after the app was backgrounded (`disconnect()` left the state at connected); the pairing QR saved Zscaler's `100.64.0.1` as if it were a Tailscale address; the host log was wiped on every launch; Ferry Host held no App Nap assertion. Design reviewed in two rounds (Codex, a fresh-eyes agent); it changed the design in four places: never close the only link on a timer, judge silence off the main thread, pending candidates invisible to the host, and an ordered same-phone replacement. Built as CONN-13 to CONN-27 (CONN-18, a background grace, was cut). Found while benching: one slow candidate held a race open so quick routes could not retry; failed candidates now rejoin the running race.
- **Away through the SEET relay (2026-11-25, `docs/design/away-relay.md`).** Hatim: "make one of the retries of the connection be over the seet server, tunneled to my phone", reviewed by Claude alone at his call. One more race candidate (`via=relay`, 1.5 s after the race starts, at once with no Wi-Fi) through a blind relay on SEET that joins the phone and a connection the Mac opens on request; Noise IK unchanged inside; per-phone Allow from away (off by default), checked in the handshake; relay details only in welcomes to allowed phones; back to local on Bonjour, a network change or a 15 s check while the Mac may be near. Rows CONN-28 to CONN-33 live in the design note until the next PRD pass.
- **Second display (2026-10-11, `docs/design/second-display.md`).** Hatim could not switch Screen to his second display: the picker hid in the status menu and was missing in landscape, and the display list never changed after connecting. Now a Display button on the picture, a host display list that follows the Mac's display changes, touches sent to the display the newest frame shows, and a capture that restarts when its display moves or changes size (SCR-5 reworded to what is built). Codex reviewed the design (`docs/reviews/display-design-codex.md`) and the code (`docs/reviews/display-code-codex.md`); the code review's three majors were fixed on 2026-10-13: screen changes run in the order they are sent, a capture macOS stops ends the stream instead of leaving a frozen picture, and a reconnect restarts Screen by session (CONN-27).
- **One Ferry Host at a time (2026-10-13).** A second copy, a Debug build left running beside the one in /Applications, could not listen on port 47800 and retried every 2 s for 2 h 41 min (4,646 log lines) while sharing the trust store and history with the first. Ferry Host now takes a lock in its support directory at launch: a second copy quits with one log line, and a lock that cannot be taken at all stops startup with the reason in the menu. If another program holds port 47800 it listens on a fallback port that it keeps across launches, so saved routes still work (Bonjour finds it either way); other listener failures back off from 2 s to a minute. Codex review and verification: `docs/reviews/host-instance-codex.md`.
- **Click buttons far above the keys (Hatim, 2026-10-13, iPhone).** With the keyboard open, the click bar sat about 100 pt above the Mac key row; in Screen the trackpad collapsed and the layout rode up under the status bar. The numbers fit the keyboard's space coming out one key row (116 pt) too tall; the simulator never showed it. The key row was an input accessory view hosted by SwiftUI inside the keyboard; it is now part of the main layout, resting on the keyboard's top edge, so only the system keyboard sets the space. A fresh-eyes review (Codex was out of credits) caught two regressions of the move, both fixed before install: content taller than the space above the keys (sideways) is clipped instead of pushing the key row behind the keyboard, and the mode bar steps aside while the keyboard is open; the key row's scrolling no longer dismisses the keyboard. Screen's zoom buttons, pinch and zoom hint work only with a picture (the buttons covered the failure message). Known: on iPad a floating keyboard leaves the key row at the bottom of the screen.
- **Verified end to end in the simulator against the real Ferry Host:** QR pairing with matching codes on iPhone and iPad, pointer in four directions, click, double click, right click, typing, Follow focus, local input pausing the phone, release within 0.1 s on app kill and 1.02 s on a silent link with re-press after recovery, Apps with real icons, live screen (HEVC, 22 fps from the TV), a 300 KB file into Downloads intact with quarantine and origin, Night and Arabic.
