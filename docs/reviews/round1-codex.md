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
session id: 01a12703-4be2-7420-8d1a-f517d7775612
--------
user
You are a senior iOS and macOS engineer and a demanding product lead. Review the PRD at docs/PRD.md for a product called Ferry (iPhone app that controls a Mac, plus a Mac host app). Also look at docs/research/*.html only if you need competitor facts. Be blunt and specific. Report: (1) technical claims that are wrong or risky on macOS 26 / iOS 26 (input injection, ScreenCaptureKit, TLS-PSK in Network.framework, usbmuxd tunnel, Accessibility focus observation, media keys, Core Audio volume, lock/sleep methods, shortcuts CLI, free Apple ID signing limits); (2) security holes in pairing and sessions; (3) missing features a user would expect from 'control everything on my Mac from my phone' and anything needed to clearly beat iKontroller; (4) priority mistakes (P0 items that should move, P1 that must be P0); (5) acceptance criteria that are vague or untestable; (6) architecture decisions you would change and why. Number every finding, give severity (blocker/major/minor), and a concrete fix. End with a verdict: approve, or approve after listed changes, or reject.
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Ignoring unknown `features` requirement `ultrafast_mode` from requirements layers: enterprise-managed requirements Fast mode access (rbac-fast-mode), enterprise-managed requirements Ultra Fast mode access (rbac-ultrafast-mode), enterprise-managed requirements Computer History access (rbac-computer-history)
warning: Under-development features enabled: artifact. Under-development features are incomplete and may behave unpredictably. To suppress this warning, set `suppress_unstable_features_warning = true` in /Users/hatim/.codex/config.toml.
hook: SessionStart
hook: SessionStart Completed
hook: UserPromptSubmit
hook: UserPromptSubmit Completed
codex
I’ll audit the PRD against current Apple platform behavior and treat each requested topic as a claim that needs a testable correction. I’m using the OpenAI docs skill only if this turns into a Codex-product question; for this Apple review it isn’t applicable, so I’ll inspect the repository and verify unstable platform claims from Apple’s primary documentation.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "pwd && rg --files -g 'AGENTS.md' -g 'docs/PRD.md' -g 'docs/research/*.html' -g 'Package.swift' -g '*.xcodeproj/project.pbxproj'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
/Users/hatim/Desktop/ferry
docs/PRD.md
docs/research/ik_ios.html
docs/research/id629019487.html
docs/research/id6740011610.html
docs/research/id6790185433.html

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '1,260p' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
# Ferry: product requirements

| | |
|---|---|
| Product | Ferry, an iPhone and iPad app that controls a Mac, plus Ferry Host, the Mac app it talks to |
| Owner | Hatim Alshehri |
| Status | Draft v0.1, 2026-10-10, under review |
| Design source | Loom's UI contract (`~/Desktop/Loom/loom-site/docs/DESIGN.md`), applied to native iOS and macOS |
| Benchmark | iKontroller 2.3 (iOS app plus iKontroller Desktop for Mac) |

## 1. Summary

Ferry turns an iPhone or iPad into the full set of hands for a Mac: trackpad, keyboard, live screen with direct touch, media and sound, apps and windows, system actions, Mac Shortcuts, clipboard and files, and custom controller layouts for games and presentations. A small Mac app, Ferry Host, sits in the menu bar, pairs once with a code, and carries out what the phone asks.

iKontroller is a layout builder for gaming-style control: touchpad, mapped buttons, joysticks and a tilt stick. Ferry matches all of that and adds the things iKontroller has no answer for: a real Mac keyboard with every key and modifier, a keyboard that opens by itself when a Mac text field is focused (the exact request in iKontroller's top review), a live screen you can touch, media and volume, app switching and launching, lock and sleep, Mac Shortcuts, clipboard, and layouts that switch on their own with the app in front.

The look is Loom's: paper and deep green, Thmanyah type, the weave as texture and as the only working indicator, calm screens with one place per signal.

## 2. Who it is for and the jobs

1. **The couch.** The Mac is on the TV or across the room. Play, pause, volume, scrub, pick the next video, type a search.
2. **The presenter.** Next slide, previous slide, black screen, see what the audience sees.
3. **The desk with a second device.** Phone as an extra trackpad, macro pad or shortcut deck beside the keyboard.
4. **The player.** WASD, a joystick, tilt to steer, a touchpad for camera look, on a custom layout.
5. **The helper.** "Lock my Mac", "put it to sleep", "what is on the screen", "send this photo to my Mac", from another room.

## 3. Competition

All facts below were read from the App Store pages on 2026-10-10 (saved in `docs/research/`) and from the iKontroller Desktop 2.3 bundle installed on this Mac.

| | iKontroller 2.3 | TouchNow Remote | Remote, Mouse and Keyboard | Control (Ryan Whitney) | **Ferry v1** |
|---|---|---|---|---|---|
| Touchpad, clicks, scroll | Yes (relative and absolute) | Yes | Yes | No | Yes, with real trackpad gestures |
| Mapped buttons, joystick, tilt stick | Yes (core feature) | Game mode | Custom panels | Keypad | Yes, plus any Ferry action on a button |
| Full Mac keyboard (Esc, F-keys, modifiers) | Single mapped keys only | Yes, sticky modifiers | Keyboard | Keypad | Yes, sticky modifiers |
| Keyboard opens on Mac text focus | No (top review asks for it) | Not listed | Not listed | No | **Yes** |
| Live screen with touch | No | Yes, 1080p60 | "View your computer screen live" | No | Yes |
| Media and volume | Through mapped keys | Not listed | Yes | Yes, AppleScript | Yes |
| Apps (switch, launch, quit) | No | No | Launch or quit apps | No | Yes |
| Mac Shortcuts | No | No | Shortcuts and scripts | Shortcuts on keypad | Yes, the whole Shortcuts library |
| Clipboard | No | Clipboard sync | Not listed | No | Yes |
| Layout switches with front app | No | Yes | Not listed | No | Yes |
| Connection | Wi-Fi, cellular, USB-C, Lightning | Peer-to-peer, relay when away (paid) | Same Wi-Fi only | Same network, Remote Access | Wi-Fi, USB cable, any routable address (Tailscale) |
| Pairing | Code entry, block list | QR or PIN, allowlist, red banner on Mac | Not listed | macOS Remote Access | Code or QR, trusted list, visible control indicator, kill switch |
| Price | Free, Gold $14.99 or $0.99/month | Free locally, Remote Access $2.99 or $19.99 | Free, Pro up to $39.99 | Free | Decided later (section 14) |

What this says:
- iKontroller owns custom layouts and is thin everywhere else. Ferry has to equal its layout builder and then cover the rest of the Mac.
- TouchNow is the strongest all-rounder, built around streaming. Ferry's edge over it is the keyboard that follows text focus, apps, Shortcuts, and the per-app layouts with Ferry actions inside them.
- Nobody in this set treats Arabic as a first-class input. Ferry types Unicode text, so Arabic, emoji and dictation go through untouched.

## 4. Goals, non-goals and how we measure

**Goals for v1**
1. Everything iKontroller 2.3 does, at equal or better quality (section 6.11 lists the parity items one by one).
2. A complete Mac remote beyond iKontroller: keyboard, screen, media, apps, system, Shortcuts, clipboard.
3. Feels local: pointer moves within one frame of the finger on the same Wi-Fi.
4. Safe: nothing controls the Mac without a pairing the owner approved, and the Mac always shows when it is being controlled.
5. Loom-grade design on both apps.

**Non-goals for v1**
- Reaching the Mac from outside the local network through our own relay. (A Tailscale address typed by hand works; a relay service comes later.)
- Windows or Linux hosts.
- Android.
- Unlocking the Mac's login screen from the phone.
- A public layout store with accounts.
- Audio streaming from the Mac.

**Measures**

| Measure | Target | How it is measured |
|---|---|---|
| Control round trip on the same 5 GHz Wi-Fi | p50 ≤ 10 ms, p95 ≤ 25 ms | Ping frames on the control channel, shown in Diagnostics |
| Screen view | 30 fps at the Mac's native aspect, 60 fps when the link allows | Frame counter on the phone |
| Screen glass to glass | ≤ 150 ms on LAN | Phone screenshot of a millisecond clock on the Mac, compared with the Mac clock |
| Reconnect after Wi-Fi drop or returning to the app | ≤ 2 s, no tap needed | Timed in tests |
| Stuck keys | Zero. Every held key and button is released on the Mac within 500 ms of losing the phone | Heartbeat timeout test |
| Ferry Host idle cost | < 1% CPU, < 80 MB memory | Activity Monitor sample over 5 minutes |

## 5. Principles

1. **Hands first.** The trackpad is the home screen. Everything else is one tap away and never in the way of the finger.
2. **Text is text.** Typing sends characters, so any language, emoji, dictation and autocorrect just work. Raw key codes are used only where a key has no character (Esc, arrows, F-keys) or where a game needs a physical key.
3. **The Mac decides what it allows.** Pairing, permissions and the kill switch live on the Mac.
4. **One place per signal.** Connection state lives in one spot on each app. Rust appears only when something failed.
5. **Nothing leaves the room.** No accounts, no analytics, no cloud. All traffic is encrypted between the two devices.

## 6. Features

Priority: **P0** ships in v1 and blocks release. **P1** ships in v1 and is built after the P0 set. **P2** is planned after v1.

### 6.1 Pairing and trust

| ID | Requirement | Pri |
|---|---|---|
| PAIR-1 | Ferry Host advertises itself on the local network. The phone lists nearby Macs by their computer name. | P0 |
| PAIR-2 | To pair, the phone asks; the Mac shows a 6-digit code and the phone's name; the user types the code on the phone. The code expires after 2 minutes; 5 wrong codes end the attempt. | P0 |
| PAIR-3 | The Mac's pairing window also shows a QR code. Scanning it pairs with no typing. | P1 |
| PAIR-4 | After pairing, both sides keep a long-term secret in the Keychain. Later connections are encrypted and authenticated with it, with no code. | P0 |
| PAIR-5 | Ferry Host keeps a trusted list and a blocked list. Forgetting a phone deletes its secret; blocking also refuses its future pairing requests. | P0 |
| PAIR-6 | Ferry Host keeps a connection history (phone, start, end). | P1 |
| PAIR-7 | A phone can be paired with several Macs and switch between them. | P0 |

### 6.2 Connection

| ID | Requirement | Pri |
|---|---|---|
| CONN-1 | Wi-Fi discovery (Bonjour) and direct connection on the local network. | P0 |
| CONN-2 | Manual address entry (IP or hostname plus port) for networks where discovery is blocked, and for Tailscale. | P0 |
| CONN-3 | USB cable: when the phone is plugged into the Mac, Ferry Host reaches the phone through the cable and prefers it over Wi-Fi. | P1 |
| CONN-4 | Automatic reconnect after a drop or when the app returns to the foreground, within 2 s. | P0 |
| CONN-5 | Heartbeat both ways. If the phone goes silent for 500 ms, Ferry Host releases every held key and mouse button. | P0 |
| CONN-6 | Link quality (good, fair, poor) from measured round trip and loss, shown as the colour of the connection dot. Diagnostics shows the numbers. | P0 |

### 6.3 Trackpad

| ID | Requirement | Pri |
|---|---|---|
| PAD-1 | One finger moves the pointer with an acceleration curve. Speed is adjustable. | P0 |
| PAD-2 | Tap to click; two-finger tap to right click; tap then hold and move to drag; a drag lock option. | P0 |
| PAD-3 | Two-finger scroll in pixels with momentum after release, following the Mac's natural scrolling setting. | P0 |
| PAD-4 | Three-finger swipe up for Mission Control, down for App Exposé, left and right to change Space. | P0 |
| PAD-5 | Pinch to zoom, sent as ⌘+ and ⌘−. | P1 |
| PAD-6 | Optional left and right click buttons along the bottom edge. | P0 |
| PAD-7 | Haptic tick on click and on drag start. | P0 |
| PAD-8 | Relative mode for games: pointer deltas are sent as raw motion so camera look works. | P0 |
| PAD-9 | Landscape layout with the trackpad filling the screen. | P0 |

### 6.4 Keyboard

| ID | Requirement | Pri |
|---|---|---|
| KEY-1 | The iOS keyboard types into the Mac as Unicode text: any language, emoji, autocorrect and dictation. Return, delete, tab and arrows map to their keys. | P0 |
| KEY-2 | A Mac key row above the keyboard: Esc, Tab, ⌘ ⌥ ⌃ ⇧ (tap for one press, double tap to lock), arrows, forward delete, Home, End, Page Up, Page Down, and an F1 to F12 strip. | P0 |
| KEY-3 | **Follow focus.** When a text field gets focus on the Mac, the phone opens the keyboard. Setting: automatic, ask, or off. | P0 |
| KEY-4 | **Edit on phone.** For the focused Mac field, pull its text into a phone editor, edit with iOS selection, paste and dictation, and send it back. | P1 |
| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | P0 |
| KEY-6 | A full Mac-layout keyboard drawn by Ferry for key-exact input in games and shortcuts. | P1 |
| KEY-7 | Autocorrect and auto-capitalisation can be turned off for typing code or passwords. | P0 |

### 6.5 Screen

| ID | Requirement | Pri |
|---|---|---|
| SCR-1 | Live view of a Mac display, hardware encoded on the Mac and decoded on the phone. | P0 |
| SCR-2 | Direct touch: tap clicks at that point, long press right clicks, drag drags, two fingers scroll. | P0 |
| SCR-3 | Pinch and pan to zoom the view on the phone without touching the Mac. | P0 |
| SCR-4 | Display picker for Macs with more than one display. | P1 |
| SCR-5 | Quality: automatic, with a choice of Saver, Balanced, Sharp. | P0 |
| SCR-6 | The key row and keyboard are available over the screen. | P0 |
| SCR-7 | Streaming runs only while the Screen view is open and the app is in the foreground. | P0 |
| SCR-8 | Trackpad-over-screen mode: drive a cursor on the streamed image with relative motion. | P1 |
| SCR-9 | Stream a single window. | P2 |

### 6.6 Media and sound

| ID | Requirement | Pri |
|---|---|---|
| MED-1 | Play or pause, next, previous through the Mac's media keys, so they reach whatever app is playing. | P0 |
| MED-2 | Volume slider and mute that read and set the real output volume, and update when the Mac changes it. | P0 |
| MED-3 | Display brightness up and down. | P0 |
| MED-4 | Output device picker (speakers, AirPods, display). | P1 |
| MED-5 | Now Playing title, artist and artwork for Music and Spotify. | P1 |
| MED-6 | Seek and playback position. | P2 |

### 6.7 Apps and windows

| ID | Requirement | Pri |
|---|---|---|
| APP-1 | Running apps with icons, front app first. Tap to switch; hide; quit; force quit with confirmation. | P0 |
| APP-2 | Launch any installed app, with search and pinned favourites. | P0 |
| APP-3 | Open a URL on the Mac from a link typed or pasted on the phone. | P0 |
| APP-4 | Windows of the front app: bring forward, minimise, close, full screen. | P1 |
| APP-5 | Tile the front window left, right or full. | P1 |
| APP-6 | Mission Control, App Exposé, Show Desktop and Space switching as buttons. | P0 |

### 6.8 System

| ID | Requirement | Pri |
|---|---|---|
| SYS-1 | Lock the Mac. | P0 |
| SYS-2 | Sleep the display. Sleep the Mac. | P0 |
| SYS-3 | Restart and shut down, each with a confirmation on the phone. | P1 |
| SYS-4 | Keep the Mac awake while a toggle is on. | P0 |
| SYS-5 | Mac battery level and charging state, for laptops. | P1 |
| SYS-6 | Light and dark appearance toggle. | P1 |
| SYS-7 | Screenshot of the Mac sent to the phone (save to Photos or share). | P1 |
| SYS-8 | Wake on LAN for a sleeping Mac that allows network wake. | P2 |

### 6.9 Mac Shortcuts

| ID | Requirement | Pri |
|---|---|---|
| SC-1 | List the Mac's Shortcuts library and run any shortcut, with optional text input and its text output shown on the phone. | P0 |
| SC-2 | Pin shortcuts; pinned shortcuts can be placed on layouts as buttons. | P0 |

### 6.10 Clipboard and files

| ID | Requirement | Pri |
|---|---|---|
| CLIP-1 | Send the phone's clipboard to the Mac (text, link, image). | P0 |
| CLIP-2 | Bring the Mac's clipboard to the phone. | P0 |
| FILE-1 | Send photos and files from the phone to the Mac's Downloads folder, with progress. | P1 |
| FILE-2 | Browse Mac folders and fetch a file to the phone. | P2 |

### 6.11 Layouts (iKontroller parity and beyond)

Parity items, each matched to the iKontroller 2.3 description and release notes:

| ID | Requirement | iKontroller equivalent | Pri |
|---|---|---|---|
| LAY-1 | Touchpad control, relative or absolute. | Touchpad, relative and absolute | P0 |
| LAY-2 | Left and right click regions with single, double, triple click and long press; a combined region. | Left region, right region, combined | P0 |
| LAY-3 | Scroll region, vertical or horizontal. | Scroll region | P0 |
| LAY-4 | Button mapped to a key. | Button | P0 |
| LAY-5 | Joystick mapped to four keys. | Joystick | P0 |
| LAY-6 | Tilt stick (gyroscope) mapped to four keys, with sensitivity and recentring. | Gyrostick | P0 |
| LAY-7 | Editor with a snap grid, size, width and height per control. | Grid system, size controls (2.2) | P0 |
| LAY-8 | Layout background colour, chosen from the Ferry palette. | Background colour (2.0) | P0 |
| LAY-9 | Floating menu button with size, fade delay and resting opacity settings. | FAB settings (2.3) | P1 |
| LAY-10 | Layouts adapt to other iPhone and iPad sizes. | Layout adaptation (2.3) | P0 |
| LAY-11 | Works with every Mac keyboard layout. | All keyboard layouts (2.3) | P0 |
| LAY-12 | Share and import layouts as files. (iKontroller has an online store; Ferry v1 shares files, store is P2.) | Kontroller Store (2.0) | P1 |

Beyond iKontroller:

| ID | Requirement | Pri |
|---|---|---|
| LAY-13 | A button can fire a key combination, a sequence, or any Ferry action (media, volume, app, shortcut, system). | P0 for combos and actions, P1 for sequences |
| LAY-14 | Joystick and tilt stick can drive the pointer as well as keys. | P1 |
| LAY-15 | Slider control bound to volume, brightness or scroll. | P1 |
| LAY-16 | Link a layout to Mac apps; it opens by itself when that app comes to the front. | P1 |
| LAY-17 | Starter layouts: Presentation, Video, Game (WASD), Meeting, Code. | P1 |
| LAY-18 | Physical game controller connected to the phone, mapped to keys. | P2 |

### 6.12 Ferry Host (Mac)

| ID | Requirement | Pri |
|---|---|---|
| HOST-1 | Menu bar app with no Dock icon. The menu shows status, Pair a phone, paired phones, Pause control, permissions, Settings, Quit. | P0 |
| HOST-2 | First run walks through the permissions (Accessibility, Screen Recording, Local Network, Automation on first use) with a live check next to each. | P0 |
| HOST-3 | While a phone is in control, the menu bar mark changes and an optional floating pill names the phone, with Stop. | P0 |
| HOST-4 | Pause control from the menu, and a global hotkey (⌃⌥⌘P) that pauses or resumes. | P0 for the menu, P1 for the hotkey |
| HOST-5 | Start at login. | P0 |
| HOST-6 | Settings: paired and blocked phones, history, start at login, indicator pill, pointer speed multiplier. | P0 |
| HOST-7 | Ferry Host sends the front app's identity to the phone when it changes (for LAY-16 and for Follow focus). | P0 |

### 6.13 Ferry on the phone: settings

Pointer speed, scroll speed, tap to click, drag lock, haptics, Follow focus mode, autocorrect, screen quality, appearance (Paper, Night, follow system), paired Macs (rename, forget), Diagnostics (round trip, loss, frame rate, log export), About. P0, except Diagnostics log export at P1.

## 7. Screens

**iPhone and iPad**
1. **Welcome.** The Ferry mark drawing itself, one line, Find your Mac.
2. **Find your Mac.** Nearby Macs as rows; Add by address; Scan code.
3. **Enter the code.** Six boxes, the Mac's name, what to look for on the Mac.
4. **Home: Trackpad.** The weave as the touch surface. Top band: Mac name and the connection dot. Bottom: the mode bar.
5. **Keyboard sheet.** The key row and shortcut strip over the iOS keyboard; opens from any mode and by itself on Mac text focus.
6. **Screen.** The Mac's display edge to edge, touch to click, pinch to zoom, quality and display in a small menu.

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '261,620p' docs/PRD.md" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
7. **Media.** Now Playing card, transport, volume, output, brightness.
8. **Apps.** Running apps, then all apps with search; windows of the front app.
9. **Layouts.** The chosen layout full screen, layouts list, editor with grid and control inspector.
10. **More.** System actions, Shortcuts, clipboard, files, Settings.
11. **Mac switcher.** From the Mac name in the top band.

Mode bar: Trackpad, Screen, Media, Apps, Layouts. The keyboard has its own button on the band so it is reachable from every mode; More lives on the band too.

**Mac**
1. **Menu.** Status line, Pair a phone, phones, Pause control, permissions, Settings, Quit.
2. **First run.** Three steps with live checks.
3. **Pair a phone.** The code in large serif figures, the QR, the phone name when one asks.
4. **Control pill.** Floating at the top centre while controlled.
5. **Settings.** Phones, history, general.

## 8. Design: Loom's contract on native

Taken as is from Loom's `DESIGN.md`:
- **Tokens.** `paper #F6F3EB`, `paper-2 #FBF9F4`, `ink #284734`, `ink-2 #1F3328`, `sage #8FA394`, `rule #DAD5C8`, `tint-1 #E3E7DF`, `tint-2 #C9D3CA`, `tint-3 #A9B8AC`, `rust #9C4A2E` (failures only), pressed ink `#1f3a2a`. Nothing outside the table.
- **Type.** Thmanyah Serif Display Light for titles and the pairing code; Thmanyah Sans 400 and 500 for everything else; SF Mono only for addresses and diagnostics. Sizes from Loom's table converted to points, plus iOS Dynamic Type scaling on text screens.
- **The weave.** The dot weave at 22 pt spacing is the trackpad surface. The mark's thread draw is the only working indicator (connecting, pairing, loading the screen). No spinners, no pulsing dots.
- **Shape.** 2 pt corners on cards, buttons and keys.
- **Motion.** Structural moves on Loom's curve `(.22, .8, .2, 1)` over 0.34 s; small feedback 0.15 s. Reduce Motion stops every animation and shows the mark whole.
- **Calm.** Connection state lives only in the top band dot (phone) and the menu bar mark (Mac). At most one pill per row. Secondary controls stay quiet.
- **Copy.** Short declarative sentences, the action on the button ("Pair", "Send to Mac", "Lock"), no exclamation marks, no em-dashes, no "AI".
- **Focus and accessibility.** A visible focus ring in ink; every icon button has a label.

Where Ferry goes past the contract (each one deliberate):
- **Night.** Loom has no dark mode. A remote is used in dark rooms, so Ferry adds Night built only from Loom tokens: background `ink-2`, raised surfaces `ink`, text `paper`, quiet text `sage`, lines `rgba(paper, .12)`. No new colours.
- **System sheets** keep iOS's own corner radius, because iOS draws them.
- **The mark.** Ferry needs its own mark so it is not mistaken for Loom: the same thread language, built as one long thread crossing between two small weave blocks (the ferry crossing). Drawn in the design sketch for sign-off.
- **The keyboard row** uses tinted key caps (`tint-1` on Paper, `ink` on Night) because keys need edges to be hit reliably.

## 9. Architecture

```
iPhone / iPad                                   Mac
┌──────────────────────┐                        ┌───────────────────────────┐
│ Ferry (SwiftUI)      │   control channel      │ Ferry Host (SwiftUI+AppKit)│
│  Modes, Layouts      │ ◀──TLS-PSK over TCP──▶ │  Session, Pairing          │
│  Input engine        │   (frames, JSON+bin)   │  Injector (CGEvent)        │
│  Video decoder       │                        │  Focus watcher (AX)        │
│  (AVSampleBuffer     │   video channel        │  Capture (ScreenCaptureKit)│
│   DisplayLayer)      │ ◀──TLS-PSK over TCP─── │  Encoder (VideoToolbox)    │
│                      │                        │  Media, Apps, System,      │
│ FerryKit (shared)    │   USB: usbmuxd tunnel  │  Shortcuts, Clipboard      │
└──────────────────────┘                        │ FerryKit (shared)          │
                                                └───────────────────────────┘
```

- **FerryKit**, a local Swift package used by both apps: wire protocol, framing, message types, pairing crypto, layout model.
- **Transport.** Network.framework. Discovery by Bonjour service `_ferry._tcp`. TCP with no-delay, wrapped in TLS with a pre-shared key, the pattern Apple uses in its peer-to-peer sample. Two connections per session: **control** (input, commands, events) and **video**, so a large frame never delays a click.
- **Pairing crypto.** The first connection uses a key derived from the 6-digit code and the Mac's identity (HKDF-SHA256). Inside it the Mac issues a random 32-byte device secret and a device ID. Every later connection uses the device ID as the PSK identity and the secret as the key. The code channel is short-lived and attempt-limited (PAIR-2).
- **Frames.** `u32 length · u8 type · payload`. Hot-path messages (pointer, scroll, key, button) are compact binary. Everything else is JSON through Codable, carrying a protocol version so older apps can refuse cleanly.
- **Input injection.** CGEvent for pointer, buttons, scroll (pixel units, phases and momentum) and keys; Unicode strings for typed text; system-defined events for media and brightness keys; Core Audio for volume and output device.
- **Focus watcher.** Accessibility observers on the front app report when a text-capable element gains or loses focus, and read or set its value for Edit on phone.
- **Screen.** ScreenCaptureKit stream of the chosen display, VideoToolbox H.264 hardware encoding with bitrate set from link quality, sent as length-framed access units; the phone decodes into `AVSampleBufferDisplayLayer`. The sender keeps only the newest frame when the socket backs up and asks for a keyframe on recovery.
- **Apps and windows.** `NSWorkspace` for running and installed apps and icons; Accessibility for windows.
- **System.** Lock through the system lock shortcut; display sleep and Mac sleep through `pmset`; restart and shut down through System Events (Automation); keep awake through an IOKit power assertion; battery through IOKit power sources.
- **Shortcuts.** The `shortcuts` command line tool that ships with macOS (`list`, `run` with input and output files).
- **USB.** Ferry Host talks to `usbmuxd` (the socket iTunes and Xcode use) to open a tunnel to a port the phone app listens on while plugged in.
- **State on the phone.** Paired Macs and secrets in the Keychain; layouts as JSON files in the app's documents; settings in `UserDefaults`.

## 10. Quality bar

- **Latency** as in section 4. Pointer moves are coalesced to the display refresh on the phone and sent immediately.
- **Reliability.** Reconnect without a tap; no stuck keys; the screen stream recovers from loss without restarting the session.
- **Battery.** No background work on the phone except finishing a file send. Screen streaming stops when the app leaves the foreground.
- **Privacy.** No accounts, analytics or third-party SDKs. Every byte between the devices is encrypted.
- **Accessibility.** VoiceOver labels on every control; Dynamic Type on list and text screens; Reduce Motion honoured.
- **Languages.** English and Arabic. Arabic mirrors lists and menus; the trackpad, key row and layouts keep their physical geometry.
- **Devices.** iPhone and iPad, portrait and landscape. iOS 17 or later. macOS 14 or later, Apple silicon and Intel.

## 11. Constraints and risks

| Risk | Effect | Plan |
|---|---|---|
| Free Apple ID signing | iPhone install expires after 7 days; some capabilities need the paid program | v1 uses no capability that needs a paid account. Each capability is checked when first added to the project. Reinstall by cable when it expires. |
| macOS privacy permissions | Ferry Host does nothing until Accessibility and Screen Recording are granted in System Settings | First-run checklist with live status. Sign every build with the same Apple Development identity so grants survive rebuilds. |
| Synthetic gestures | macOS has no public way to post trackpad gesture events | Three-finger swipes and pinch become the matching shortcuts and the Mission Control app. |
| Now Playing on recent macOS | The private Now Playing interface is closed to third-party apps on recent macOS (to confirm on 26.5 during the build) | Media keys for control everywhere; Music and Spotify metadata through their AppleScript support (MED-5). |
| Secure text fields | Password fields on the Mac turn on secure input | Typing still posts; Follow focus does not read secure fields. |
| Local network permission on both OSes | Discovery fails silently if refused | Clear prompts and a recovery screen that links to Settings. |
| Screen recording reminders | macOS periodically asks the user to reconfirm screen recording for apps (to confirm on 26.5) | Explain it in first run; Screen view shows a clear message when the grant is missing. |
| Testing moves the real cursor | Automated tests on this Mac drive the real pointer and keyboard | Run input tests in short, announced windows, against a test app that records what it receives. |

## 12. Milestones

Each milestone ends with a real-app test (section 13), my own review and a Codex review of the code.

| # | Scope | Exit test |
|---|---|---|
| M0 | Repo, XcodeGen project with both apps, FerryKit, tokens and fonts in both apps, `make build test` | Both apps build for simulator, device and Mac; FerryKit unit tests pass |
| M1 | Discovery, pairing, encrypted sessions, reconnect, heartbeat; trackpad (PAD-1 to PAD-9) | The simulator app pairs with the running Ferry Host; an idb swipe moves the real Mac pointer by the expected amount; clicks and scrolls arrive at the probe app |
| M2 | Keyboard (KEY-1, 2, 3, 5, 7) | idb types English and Arabic; the probe app receives exactly that text; focusing a Mac text field opens the phone keyboard |
| M3 | Media, apps, system, Shortcuts, clipboard (P0 rows) | Each action checked on the Mac: volume read back, front app read back, a test shortcut's output, the pasteboard's contents |
| M4 | Screen (SCR P0 rows) | The simulator shows the Mac display; a tap on a known spot clicks a known button in the probe app; frame rate and latency recorded |
| M5 | Layouts (LAY P0 rows) | A layout built in the editor; joystick and buttons fire the expected keys in the probe app |
| M6 | P1 rows, Ferry Host first run and pill, Night, Arabic, iPad | Screenshots in both appearances and both languages; install on the iPhone "Eight" by cable; real Wi-Fi latency measured on the device |

## 13. Test plan

- **Real apps only.** Tests run the built Ferry Host and the built iOS app. No mocked transport.
- **Ferry Probe**, a small Mac test app built alongside (never shipped). It records the keys, text, clicks with coordinates and scrolls it actually receives, to a log file. It is the independent witness that injected input reached a real app.
- **iOS Simulator driven with idb** (`idb ui describe-all`, `tap`, `swipe`, `text`), the setup already used for Slite.
- **FerryKit unit tests** for framing, every message round trip, pairing key derivation, layout encoding.
- **Device pass** on the iPhone over Wi-Fi and USB for gyroscope, haptics, real latency and battery.

## 14. Open questions for Hatim

1. **Distribution.** Personal use first, or an App Store product later? This decides pricing and when the paid developer account is worth it.
2. **Paid Apple developer account.** It removes the 7-day reinstall and opens TestFlight.
3. **Desktop folder colour.** Teal (personal) or red (commercial venture).

## Appendix A. Review log

(Filled in during review rounds.)

codex
The first pass already exposes several release blockers: the PIN-derived TLS design permits low-entropy guessing, the USB plan relies on an undocumented Apple daemon, “raw” game mouse input is not what `CGEvent` provides, and the security model does not define what happens on Mac lock, concurrent controllers, or independent control/video channel binding. I’m now checking the exact SDK/API boundaries and then I’ll turn this into numbered, testable fixes rather than general cautions.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'xcrun --show-sdk-path && xcodebuild -version && sw_vers && rg -n "pre_shared_key|tls_pre_shared|scrollPhase|momentumPhase|kCGScrollWheelEvent|NX_KEYTYPE|SCStreamConfiguration|captureMicrophone|showsCursor|queueDepth|shortcuts run|display.*sleep|sleepnow" /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/usr/include /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks 2>/dev/null | head -n 260' in /Users/hatim/Desktop/ferry
 succeeded in 1833ms:
xcrun: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
xcrun: error: couldn't create cache file '/tmp/xcrun_db-OywE7JaT' (errno=Operation not permitted)
2026-10-10 21:13:28.610 xcodebuild[66139:319034]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:13:28.830 xcodebuild[66139:319033] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
xcrun: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
xcrun: error: couldn't create cache file '/tmp/xcrun_db-NxCzt5yz' (errno=Operation not permitted)
2026-10-10 21:13:29.214 xcodebuild[66142:319052]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:13:29.326 xcodebuild[66142:319051] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk
xcodebuild: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
xcodebuild: error: couldn't create cache file '/tmp/xcrun_db-wzpofsSh' (errno=Operation not permitted)
xcodebuild: warning: confstr() failed with code 5: couldn't get path of DARWIN_USER_TEMP_DIR; using /tmp instead
xcodebuild: error: couldn't create cache file '/tmp/xcrun_db-xEMb3VEZ' (errno=Operation not permitted)
2026-10-10 21:13:29.668 xcodebuild[66147:319067]  DVTFilePathFSEvents: Failed to start fs event stream.
2026-10-10 21:13:29.778 xcodebuild[66147:319066] [MT] DVTDeveloperPaths: Failed to get length of DARWIN_USER_CACHE_DIR from confstr(3), error = Error Domain=NSPOSIXErrorDomain Code=5 "Input/output error". Using NSCachesDirectory instead.
Xcode 26.6
Build version 17F113
ProductName:		macOS
ProductVersion:		26.5.1
BuildVersion:		25F80
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AVFoundation.framework/Versions/A/Headers/AVPlayer.h:668:/// Indicates whether video playback prevents display and device sleep.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AVFoundation.framework/Versions/A/Headers/AVPlayer.h:671:/// Setting this property to NO does not force the display to sleep, it simply stops preventing display sleep. Other apps or frameworks within your app may still be preventing display sleep for various reasons.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:285: *                  The display may dim and idle sleep while <code>kIOPMAssertPreventUserIdleSystemSleep</code> is
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:305: *                  Note that the display may still sleep for other reasons, like a user closing a
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:310: *                  While the display is prevented from dimming, the system cannot go into idle sleep.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:545: * @discussion          This causes the display to power on and postpone display sleep,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:546: *                      up to the user's display sleep Energy Saver settings.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:568: *                          on how frequently this function call is repeated and the current display sleep timer value.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:75: *   For example, displays and disks set this capability for their ON power state; since the system may not idle sleep while the display (and thus keyboard or mouse) or the disk is active.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AVFoundation.framework/Versions/A/Headers/AVSampleBufferDisplayLayer.h:246: @abstract   Indicates whether video playback prevents display and device sleep.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AVFoundation.framework/Versions/A/Headers/AVSampleBufferDisplayLayer.h:249: Setting this property to NO does not force the display to sleep, it simply stops preventing display sleep.  Other apps or frameworks within your app may still be preventing display sleep for various reasons.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Security.tbd:1263:                       _sec_protocol_metadata_access_peer_certificate_chain, _sec_protocol_metadata_access_pre_shared_keys, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Security.tbd:1294:                       _sec_protocol_options_add_external_pre_shared_key, _sec_protocol_options_add_pre_shared_key, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Security.tbd:1310:                       _sec_protocol_options_get_external_pre_shared_keys_enabled, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Security.tbd:1312:                       _sec_protocol_options_get_quic_use_legacy_codepoint, _sec_protocol_options_get_raw_external_pre_shared_keys_enabled, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Security.tbd:1321:                       _sec_protocol_options_set_external_pre_shared_key_selection_block, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Security.tbd:1328:                       _sec_protocol_options_set_pqtls_mode, _sec_protocol_options_set_pre_shared_key_selection_block, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Security.tbd:1343:                       _sec_protocol_options_set_tls_pre_shared_key_identity_hint, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Security.tbd:1347:                       _sec_protocol_options_set_tls_tickets_enabled, _sec_protocol_options_set_use_raw_external_pre_shared_keys, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:56:#define NX_KEYTYPE_SOUND_UP		0
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:57:#define NX_KEYTYPE_SOUND_DOWN		1
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:58:#define NX_KEYTYPE_BRIGHTNESS_UP	2
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:59:#define NX_KEYTYPE_BRIGHTNESS_DOWN	3
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:60:#define NX_KEYTYPE_CAPS_LOCK		4
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:61:#define NX_KEYTYPE_HELP			5
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:63:#define	NX_KEYTYPE_MUTE			7
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:66:#define NX_KEYTYPE_NUM_LOCK		10
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:68:#define NX_KEYTYPE_CONTRAST_UP		11
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:69:#define NX_KEYTYPE_CONTRAST_DOWN	12
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:70:#define NX_KEYTYPE_LAUNCH_PANEL		13
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:71:#define NX_KEYTYPE_EJECT		14
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:72:#define NX_KEYTYPE_VIDMIRROR		15
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:74:#define NX_KEYTYPE_PLAY			16
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:75:#define NX_KEYTYPE_NEXT			17
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:76:#define NX_KEYTYPE_PREVIOUS		18
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:77:#define NX_KEYTYPE_FAST			19
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:78:#define NX_KEYTYPE_REWIND		20
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:80:#define NX_KEYTYPE_ILLUMINATION_UP	21
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:81:#define NX_KEYTYPE_ILLUMINATION_DOWN	22
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:82:#define NX_KEYTYPE_ILLUMINATION_TOGGLE	23
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:88:#define NX_KEYTYPE_MENU		25
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:93:                                ((1 << NX_KEYTYPE_SOUND_UP) | (1 << NX_KEYTYPE_SOUND_DOWN) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:94:                                (1 << NX_POWER_KEY) | (1 << NX_KEYTYPE_MUTE) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:95:                                (1 << NX_KEYTYPE_BRIGHTNESS_UP) | (1 << NX_KEYTYPE_BRIGHTNESS_DOWN) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:96:                                (1 << NX_KEYTYPE_CONTRAST_UP) | (1 << NX_KEYTYPE_CONTRAST_UP) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:97:                                (1 << NX_KEYTYPE_LAUNCH_PANEL) | (1 << NX_KEYTYPE_EJECT) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:98:                                (1 << NX_KEYTYPE_VIDMIRROR) | (1 << NX_KEYTYPE_PLAY) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:99:                                (1 << NX_KEYTYPE_NEXT) | (1 << NX_KEYTYPE_PREVIOUS) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:100:                                (1 << NX_KEYTYPE_FAST) | (1 << NX_KEYTYPE_REWIND) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:101:                                (1 << NX_KEYTYPE_ILLUMINATION_UP) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:102:                                (1 << NX_KEYTYPE_ILLUMINATION_DOWN) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/hidsystem/ev_keymap.h:103:                                (1 << NX_KEYTYPE_ILLUMINATION_TOGGLE) | 0)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolMetadata.h:268: * @function sec_protocol_metadata_access_pre_shared_keys
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolMetadata.h:283:sec_protocol_metadata_access_pre_shared_keys(sec_protocol_metadata_t metadata, void (^handler)(dispatch_data_t psk, dispatch_data_t psk_identity));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:357: * @function sec_protocol_options_add_pre_shared_key
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:373:sec_protocol_options_add_pre_shared_key(sec_protocol_options_t options, dispatch_data_t psk, dispatch_data_t psk_identity);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:376: * @function sec_protocol_options_set_tls_pre_shared_key_identity_hint
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:390:sec_protocol_options_set_tls_pre_shared_key_identity_hint(sec_protocol_options_t options, dispatch_data_t psk_identity_hint);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:395: * @block sec_protocol_pre_shared_key_selection_complete_t
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:403:typedef void (^sec_protocol_pre_shared_key_selection_complete_t)(dispatch_data_t _Nullable psk_identity);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:406: * @block sec_protocol_pre_shared_key_selection_t
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:418: *      A `sec_protocol_pre_shared_key_selection_complete_t` block to be invoked when PSK selection is complete.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:420:typedef void (^sec_protocol_pre_shared_key_selection_t)(sec_protocol_metadata_t metadata, dispatch_data_t _Nullable psk_identity_hint, sec_protocol_pre_shared_key_selection_complete_t complete);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:423: * @function sec_protocol_options_set_pre_shared_key_selection_block
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:432: *      A `sec_protocol_pre_shared_key_selection_t` block.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h:439:sec_protocol_options_set_pre_shared_key_selection_block(sec_protocol_options_t options, sec_protocol_pre_shared_key_selection_t psk_selection_block, dispatch_queue_t psk_selection_queue);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/SwiftUICore.framework/Versions/A/SwiftUICore.tbd:33247:                       '_$s7SwiftUI12_GraphInputsVAAE16scrollPhaseState09AttributeC008OptionalH0VyAA06ScrollfG0VGvg', 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/SwiftUICore.framework/Versions/A/SwiftUICore.tbd:33248:                       '_$s7SwiftUI12_GraphInputsVAAE16scrollPhaseState09AttributeC008OptionalH0VyAA06ScrollfG0VGvpMV', 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/SwiftUICore.framework/Versions/A/SwiftUICore.tbd:33264:                       '_$s7SwiftUI12_GraphInputsVAAE17scrollPhaseStatesAA5StackOy09AttributeC008OptionalI0VyAA06ScrollF5StateVGGvg', 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/SwiftUICore.framework/Versions/A/SwiftUICore.tbd:33265:                       '_$s7SwiftUI12_GraphInputsVAAE17scrollPhaseStatesAA5StackOy09AttributeC008OptionalI0VyAA06ScrollF5StateVGGvpMV', 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/CarbonEvents.h:14744: *    All connected displays have gone to sleep.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AppKit.framework/Versions/C/Headers/NSEvent.h:356:@property (readonly) NSEventPhase momentumPhase API_AVAILABLE(macos(10.7));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/pwr_mgt/IOPM.h:75: *   For example, displays and disks set this capability for their ON power state; since the system may not idle sleep while the display (and thus keyboard or mouse) or the disk is active.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AppKit.framework/Versions/C/Headers/NSCursor.h:156:@property (class, readonly, nullable, strong) NSCursor *currentSystemCursor API_DEPRECATED("No longer recommended. Use ScreenCaptureKit to capture the screen. Use the `showsCursor` property on `SCStreamConfiguration` to control whether or not to include the cursor in the capture. Or, use `NSCursor.currentCursor` if needing to just get the current cursor for this application.", macos(10.6, API_TO_BE_DEPRECATED));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/IOService.h:1776: *   @discussion Implement <code>setAggressiveness</code> to receive a notification when an "aggressiveness Aggressiveness factors are a loose set of power management variables that contain values for system sleep timeout, display sleep timeout, whether the system is on battery or AC, and other power management features. There are several aggressiveness factors that can be broadcast and a driver may take action on whichever factors apply to it.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:56:#define NX_KEYTYPE_SOUND_UP		0
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:57:#define NX_KEYTYPE_SOUND_DOWN		1
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:58:#define NX_KEYTYPE_BRIGHTNESS_UP	2
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:59:#define NX_KEYTYPE_BRIGHTNESS_DOWN	3
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:60:#define NX_KEYTYPE_CAPS_LOCK		4
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:61:#define NX_KEYTYPE_HELP			5
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:63:#define	NX_KEYTYPE_MUTE			7
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:66:#define NX_KEYTYPE_NUM_LOCK		10
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:68:#define NX_KEYTYPE_CONTRAST_UP		11
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:69:#define NX_KEYTYPE_CONTRAST_DOWN	12
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:70:#define NX_KEYTYPE_LAUNCH_PANEL		13
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:71:#define NX_KEYTYPE_EJECT		14
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:72:#define NX_KEYTYPE_VIDMIRROR		15
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:74:#define NX_KEYTYPE_PLAY			16
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:75:#define NX_KEYTYPE_NEXT			17
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:76:#define NX_KEYTYPE_PREVIOUS		18
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:77:#define NX_KEYTYPE_FAST			19
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:78:#define NX_KEYTYPE_REWIND		20
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:80:#define NX_KEYTYPE_ILLUMINATION_UP	21
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:81:#define NX_KEYTYPE_ILLUMINATION_DOWN	22
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:82:#define NX_KEYTYPE_ILLUMINATION_TOGGLE	23
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:88:#define NX_KEYTYPE_MENU		25
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:93:                                ((1 << NX_KEYTYPE_SOUND_UP) | (1 << NX_KEYTYPE_SOUND_DOWN) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:94:                                (1 << NX_POWER_KEY) | (1 << NX_KEYTYPE_MUTE) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:95:                                (1 << NX_KEYTYPE_BRIGHTNESS_UP) | (1 << NX_KEYTYPE_BRIGHTNESS_DOWN) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:96:                                (1 << NX_KEYTYPE_CONTRAST_UP) | (1 << NX_KEYTYPE_CONTRAST_UP) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:97:                                (1 << NX_KEYTYPE_LAUNCH_PANEL) | (1 << NX_KEYTYPE_EJECT) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:98:                                (1 << NX_KEYTYPE_VIDMIRROR) | (1 << NX_KEYTYPE_PLAY) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:99:                                (1 << NX_KEYTYPE_NEXT) | (1 << NX_KEYTYPE_PREVIOUS) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:100:                                (1 << NX_KEYTYPE_FAST) | (1 << NX_KEYTYPE_REWIND) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:101:                                (1 << NX_KEYTYPE_ILLUMINATION_UP) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:102:                                (1 << NX_KEYTYPE_ILLUMINATION_DOWN) | \
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Kernel.framework/Versions/A/Headers/IOKit/hidsystem/ev_keymap.h:103:                                (1 << NX_KEYTYPE_ILLUMINATION_TOGGLE) | 0)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCScreenshotManager.h:59:@property(nonatomic, assign) BOOL showsCursor;
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCScreenshotManager.h:143:+ (void)captureSampleBufferWithFilter:(SCContentFilter *)contentFilter configuration:(SCStreamConfiguration *)config completionHandler:(nullable void (^)(CMSampleBufferRef _Nullable sampleBuffer, NSError *_Nullable error))completionHandler NS_SWIFT_NAME(captureSampleBuffer(contentFilter:configuration:completionHandler:)) API_AVAILABLE(macos(14.0));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCScreenshotManager.h:152:+ (void)captureImageWithFilter:(SCContentFilter *)contentFilter configuration:(SCStreamConfiguration *)config completionHandler:(nullable void (^)(CGImageRef _Nullable sampleBuffer, NSError *_Nullable error))completionHandler NS_SWIFT_NAME(captureImage(contentFilter:configuration:completionHandler:)) API_AVAILABLE(macos(14.0));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:21:    SCStreamOutputTypeScreen is a screen capture sample buffer. This sample buffer that is wrapping a CMSampleBuffer that is backed by an IOSurface. The width and height of the sample buffer is what is defined in the SCStreamConfiguration for width and height. The sample buffer will be called back on the provided queue when adding a SCStreamOutput. The pixel format of the sample buffer will be what is defined in the SCStreamConfiguration. In the case of multiple window capture, the width and height will be that of the display passed in for the filter. The background color of multiwindow sample buffers will be default black and can be set through the SCStreamConfiguration.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:25: SCStreamOutputTypeAudio is an audio capture sample buffer. This sample buffer that is wrapping an audio buffer list. The format of the audio buffer is based on sampleRate and channelCount set in SCStreamConfiguration.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:185: @abstract SCStreamConfiguration
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:186: @discussion SCStreamConfiguration is an object that encapsulates the SCStream properties such as output width, height, pixelformat and others.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:189:@interface SCStreamConfiguration : NSObject
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:192: @typedef SCStreamConfigurationPreset
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:193: @abstract Client can use SCStreamConfigurationPreset to create SCStreamConfiguration with suggested values of properties for various use cases
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:194: @constant SCStreamConfigurationPresetCaptureHDRLocalDisplay using this preset will help client set suggested values for captureDynamicRange, pixelFormat, ColorSpace, colorMatrix in order to get HDR capture output with SCStream, optimized for rendering on the local captured display.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:195: @constant SCStreamConfigurationPresetCaptureHDRCanonicalDisplay using this preset will help client set suggested values for captureDynamicRange, pixelFormat, ColorSpace, colorMatrix in order to get HDR capture output with SCStream, optimized for rendering on canonical HDR display
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:196: @constant SCStreamConfigurationPresetCaptureHDRScreenshotLocalDisplay using this preset will help client set suggested values for captureDynamicRange, pixelFormat, ColorSpace in order to get HDR screenshot with SCScreenshotManager, optimized for rendering on the local captured display.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:197: @constant SCStreamConfigurationPresetCaptureHDRScreenshotCanonicalDisplay using this preset will help client set suggested values for captureDynamicRange, pixelFormat, ColorSpace in order to get HDR screenshot with SCScreenshotManager, optimized for rendering on canonical HDR display
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:198: @constant SCStreamConfigurationPresetCaptureHDRRecordingPreservedSDRHDR10 using this preset will help client set suggested values for captureDynamicRange, pixelFormat, and colorSpace intended for a stream recording in HDR10, optimized for rendering on the canonical HDR display.  This preset will also add HDR10 metadata to the video recording that is designed to preserve the SDR range during video playback.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:201:typedef NS_ENUM(NSInteger, SCStreamConfigurationPreset) {
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:202:    SCStreamConfigurationPresetCaptureHDRStreamLocalDisplay,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:203:    SCStreamConfigurationPresetCaptureHDRStreamCanonicalDisplay,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:204:    SCStreamConfigurationPresetCaptureHDRScreenshotLocalDisplay,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:205:    SCStreamConfigurationPresetCaptureHDRScreenshotCanonicalDisplay,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:206:    SCStreamConfigurationPresetCaptureHDRRecordingPreservedSDRHDR10 API_AVAILABLE(macos(26.0), macCatalyst(26.0))
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:207:} NS_SWIFT_NAME(SCStreamConfiguration.Preset) API_AVAILABLE(macos(15.0), macCatalyst(18.2));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:254:@property(nonatomic, assign) BOOL showsCursor;
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:257: @abstract SCStreamProperty that specifies whether to draw a circle around the cursor click, default is NO. This property will not be affected by showsCursor. This property currently applies when pixelFormat is set to BGRA.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:279:@property(nonatomic, assign) NSInteger queueDepth;
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:360:@property(nonatomic, assign) BOOL captureMicrophone API_AVAILABLE(macos(15.0));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:374: @abstract Returns an instance of SCStreamConfiguration corresponding to the given preset
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:376: @discussion The SCStreamConfiguration of the returned object can be used as a guide for creating and configuring an SCStream. If all the suggested properties are respected in creating the SCStream, the resulting capture result will conform to the criteria implied by the preset.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:378:+ (instancetype)streamConfigurationWithPreset:(SCStreamConfigurationPreset)preset API_AVAILABLE(macos(15.0));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:464:- (instancetype)initWithFilter:(SCContentFilter *)contentFilter configuration:(SCStreamConfiguration *)streamConfig delegate:(id<SCStreamDelegate> _Nullable)delegate;
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h:500:- (void)updateConfiguration:(SCStreamConfiguration *)streamConfig completionHandler:(nullable void (^)(NSError *_Nullable error))completionHandler NS_SWIFT_ASYNC_NAME(updateConfiguration(_:)) NS_SWIFT_NAME(updateConfiguration(_:completionHandler:));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/ScreenCaptureKit.tbd:89:                       SCShareableContentInformation, SCStatusItem, SCStream, SCStreamConfiguration, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Foundation.framework/Versions/C/Headers/NSProcessInfo.h:119: This API also provides a mechanism to disable system-wide idle sleep and display idle sleep. These can have a large impact on the user experience, so be sure not to forget to end activities that disable sleep (including NSActivityUserInitiated).
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:192:  kCGScrollWheelEventDeltaAxis1 = 11,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:197:  kCGScrollWheelEventDeltaAxis2 = 12,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:200:  kCGScrollWheelEventDeltaAxis3 = 13,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:209:  kCGScrollWheelEventFixedPtDeltaAxis1 = 93,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:217:  kCGScrollWheelEventFixedPtDeltaAxis2 = 94,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:220:  kCGScrollWheelEventFixedPtDeltaAxis3 = 95,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:226:  kCGScrollWheelEventPointDeltaAxis1 = 96,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:231:  kCGScrollWheelEventPointDeltaAxis2 = 97,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:234:  kCGScrollWheelEventPointDeltaAxis3 = 98,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:237:  kCGScrollWheelEventScrollPhase = 99,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:240:  kCGScrollWheelEventScrollCount = 100,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:242:  kCGScrollWheelEventMomentumPhase = 123,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:247:  kCGScrollWheelEventInstantMouser = 14,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:374:  kCGScrollWheelEventIsContinuous = 88,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:385:  kCGScrollWheelEventMomentumOptionPhase = 173,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:388:  kCGScrollWheelEventAcceleratedDeltaAxis1 = 176,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:389:  kCGScrollWheelEventAcceleratedDeltaAxis2 = 175,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:390:  kCGScrollWheelEventRawDeltaAxis1 = 178,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h:391:  kCGScrollWheelEventRawDeltaAxis2 = 177
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes:1242:  SwiftName: CGDisplayStream.queueDepth
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGDisplayConfiguration.h:285:/* Return true if the display is asleep (and is therefore not drawable);

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "sed -n '330,455p' /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Security.framework/Versions/A/Headers/SecProtocolOptions.h; sed -n '130,270p' /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEventTypes.h; sed -n '250,330p' /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ScreenCaptureKit.framework/Versions/A/Headers/SCStream.h; /usr/bin/shortcuts help 2>&1; /usr/bin/man pmset | col -bx | rg -n -C 3 'sleepnow|displaysleepnow|touch|root|superuser' | head -n 120" in /Users/hatim/Desktop/ferry
 succeeded in 441ms:
 * @param options
 *      A `sec_protocol_options_t` instance.
 *
 * @param server_name
 *      A NULL-terminated string carrying the server name.
 */
API_AVAILABLE(macos(10.14), ios(12.0), watchos(5.0), tvos(12.0))
void
sec_protocol_options_set_tls_server_name(sec_protocol_options_t options, const char *server_name);

/*!
 * @function sec_protocol_options_set_tls_diffie_hellman_parameters
 *
 * @abstract
 *      Set the supported Diffie-Hellman parameters.
 *
 * @param options
 *      A `sec_protocol_options_t` instance.
 *
 * @param params
 *      A dispatch_data_t containing legacy Diffie-Hellman parameters.
 */
API_DEPRECATED("DHE ciphersuites are no longer supported", macos(10.14, 10.15), ios(12.0, 13.0), watchos(5.0, 6.0), tvos(12.0, 13.0))
void
sec_protocol_options_set_tls_diffie_hellman_parameters(sec_protocol_options_t options, dispatch_data_t params);

/*!
 * @function sec_protocol_options_add_pre_shared_key
 *
 * @abstract
 *      Add a pre-shared key (PSK) and its identity to the options.
 *
 * @param options
 *      A `sec_protocol_options_t` instance.
 *
 * @param psk
 *      A dispatch_data_t containing a PSK blob.
 *
 * @param psk_identity
 *      A dispatch_data_t containing a PSK identity blob.
 */
API_AVAILABLE(macos(10.14), ios(12.0), watchos(5.0), tvos(12.0))
void
sec_protocol_options_add_pre_shared_key(sec_protocol_options_t options, dispatch_data_t psk, dispatch_data_t psk_identity);

/*!
 * @function sec_protocol_options_set_tls_pre_shared_key_identity_hint
 *
 * @abstract
 *      Set the PSK identity hint to use by servers when negotiating a PSK ciphersuite.
 *      See https://tools.ietf.org/html/rfc4279 for more details.
 *
 * @param options
 *      A `sec_protocol_options_t` instance.
 *
 * @param psk_identity_hint
 *      A dispatch_data_t containing a PSK identity hint.
 */
API_AVAILABLE(macos(10.15), ios(13.0), watchos(6.0), tvos(13.0))
void
sec_protocol_options_set_tls_pre_shared_key_identity_hint(sec_protocol_options_t options, dispatch_data_t psk_identity_hint);

#ifdef __BLOCKS__

/*!
 * @block sec_protocol_pre_shared_key_selection_complete_t
 *
 * @abstract
 *      Block to be invoked when a PSK selection event is complete and a PSK identity is chosen.
 *
 * @param psk_identity
 *      A `dispatch_data_t` instance carrying the chosen PSK identity, or nil if one does not match.
 */
typedef void (^sec_protocol_pre_shared_key_selection_complete_t)(dispatch_data_t _Nullable psk_identity);

/*!
 * @block sec_protocol_pre_shared_key_selection_t
 *
 * @abstract
 *      Block to be invoked when the client must choose a PSK identity given a hint from its peer.
 *
 * @param metadata
 *      A `sec_protocol_metadata_t` instance.
 *
 * @param psk_identity_hint
 *      A `dispatch_data_t` object carrying the peer's (optional) PSK identity hint.
 *
 * @param complete
 *      A `sec_protocol_pre_shared_key_selection_complete_t` block to be invoked when PSK selection is complete.
 */
typedef void (^sec_protocol_pre_shared_key_selection_t)(sec_protocol_metadata_t metadata, dispatch_data_t _Nullable psk_identity_hint, sec_protocol_pre_shared_key_selection_complete_t complete);

/*!
 * @function sec_protocol_options_set_pre_shared_key_selection_block
 *
 * @abstract
 *      Set the PSK selection block.
 *
 * @param options
 *      A `sec_protocol_options_t` instance.
 *
 * @param psk_selection_block
 *      A `sec_protocol_pre_shared_key_selection_t` block.
 *
 * @params psk_selection_queue
 *      A `dispatch_queue_t` on which the PSK selection block should be called.
 */
API_AVAILABLE(macos(10.15), ios(13.0), watchos(6.0), tvos(13.0))
void
sec_protocol_options_set_pre_shared_key_selection_block(sec_protocol_options_t options, sec_protocol_pre_shared_key_selection_t psk_selection_block, dispatch_queue_t psk_selection_queue);

#endif // __BLOCKS__

/*!
 * @function sec_protocol_options_set_tls_tickets_enabled
 *
 * @abstract
 *      Enable or disable TLS session ticket support.
 *
 * @param options
 *      A `sec_protocol_options_t` instance.
 *
 * @param tickets_enabled
 *      Flag to enable or disable TLS session ticket support.
 */
API_AVAILABLE(macos(10.14), ios(12.0), watchos(5.0), tvos(12.0))
  kCGEventTapDisabledByTimeout = 0xFFFFFFFE,
  kCGEventTapDisabledByUserInput = 0xFFFFFFFF
};

/* Event timestamp; roughly, nanoseconds since startup. */
typedef uint64_t CGEventTimestamp;

/* Constants used as keys to access specialized fields in low-level events. */
typedef CF_ENUM(uint32_t, CGEventField) {
  /* Key to access an integer field that contains the mouse button event
     number. Matching mouse-down and mouse-up events will have the same
     event number. */
  kCGMouseEventNumber = 0,

  /* Key to access an integer field that contains the mouse button click
  state. A click state of 1 represents a single click. A click state of 2
  represents a double-click. A click state of 3 represents a
  triple-click. */
  kCGMouseEventClickState = 1,

  /* Key to access a double field that contains the mouse button pressure.
     The pressure value may range from 0 to 1, with 0 representing the mouse
     being up. This value is commonly set by tablet pens mimicking a
     mouse. */
  kCGMouseEventPressure = 2,

  /* Key to access an integer field that contains the mouse button
     number. */
  kCGMouseEventButtonNumber = 3,

  /* Key to access an integer field that contains the horizontal mouse delta
     since the last mouse movement event. */
  kCGMouseEventDeltaX = 4,

  /* Key to access an integer field that contains the vertical mouse delta
     since the last mouse movement event. */
  kCGMouseEventDeltaY = 5,

  /* Key to access an integer field. The value is non-zero if the event
     should be ignored by the Inkwell subsystem. */
  kCGMouseEventInstantMouser = 6,

  /* Key to access an integer field that encodes the mouse event subtype as
     a `kCFNumberIntType'. */
  kCGMouseEventSubtype = 7,

  /* Key to access an integer field, non-zero when this is an autorepeat of
     a key-down, and zero otherwise. */
  kCGKeyboardEventAutorepeat = 8,

  /* Key to access an integer field that contains the virtual keycode of the
     key-down or key-up event. */
  kCGKeyboardEventKeycode = 9,

  /* Key to access an integer field that contains the keyboard type
     identifier. */
  kCGKeyboardEventKeyboardType = 10,

  /* Key to access an integer field that contains scrolling data. This field
     typically contains the change in vertical position since the last
     scrolling event from a Mighty Mouse scroller or a single-wheel mouse
     scroller. */
  kCGScrollWheelEventDeltaAxis1 = 11,

  /* Key to access an integer field that contains scrolling data. This field
     typically contains the change in horizontal position since the last
     scrolling event from a Mighty Mouse scroller. */
  kCGScrollWheelEventDeltaAxis2 = 12,

  /* This field is not used. */
  kCGScrollWheelEventDeltaAxis3 = 13,

  /* Key to access a field that contains scrolling data. The scrolling data
     represents a line-based or pixel-based change in vertical position
     since the last scrolling event from a Mighty Mouse scroller or a
     single-wheel mouse scroller. The scrolling data uses a fixed-point
     16.16 signed integer format. If this key is passed to
     `CGEventGetDoubleValueField', the fixed-point value is converted to a
     double value. */
  kCGScrollWheelEventFixedPtDeltaAxis1 = 93,

  /* Key to access a field that contains scrolling data. The scrolling data
     represents a line-based or pixel-based change in horizontal position
     since the last scrolling event from a Mighty Mouse scroller. The
     scrolling data uses a fixed-point 16.16 signed integer format. If this
     key is passed to `CGEventGetDoubleValueField', the fixed-point value is
     converted to a double value. */
  kCGScrollWheelEventFixedPtDeltaAxis2 = 94,

  /* This field is not used. */
  kCGScrollWheelEventFixedPtDeltaAxis3 = 95,

  /* Key to access an integer field that contains pixel-based scrolling
     data. The scrolling data represents the change in vertical position
     since the last scrolling event from a Mighty Mouse scroller or a
     single-wheel mouse scroller. */
  kCGScrollWheelEventPointDeltaAxis1 = 96,

  /* Key to access an integer field that contains pixel-based scrolling
     data. The scrolling data represents the change in horizontal position
     since the last scrolling event from a Mighty Mouse scroller. */
  kCGScrollWheelEventPointDeltaAxis2 = 97,

  /* This field is not used. */
  kCGScrollWheelEventPointDeltaAxis3 = 98,
    
  /*  */
  kCGScrollWheelEventScrollPhase = 99,
    
  /* rdar://11259169 */
  kCGScrollWheelEventScrollCount = 100,
    
  kCGScrollWheelEventMomentumPhase = 123,
    
  /* Key to access an integer field that indicates whether the event should
     be ignored by the Inkwell subsystem. If the value is non-zero, the
     event should be ignored. */
  kCGScrollWheelEventInstantMouser = 14,

  /* Key to access an integer field that contains the absolute X coordinate
     in tablet space at full tablet resolution. */
  kCGTabletEventPointX = 15,

  /* Key to access an integer field that contains the absolute Y coordinate
     in tablet space at full tablet resolution. */
  kCGTabletEventPointY = 16,

  /* Key to access an integer field that contains the absolute Z coordinate
     in tablet space at full tablet resolution. */
  kCGTabletEventPointZ = 17,

  /* Key to access an integer field that contains the tablet button state.
     Bit 0 is the first button, and a set bit represents a closed or pressed
     button. Up to 16 buttons are supported. */
  kCGTabletEventPointButtons = 18,

  /* Key to access a double field that contains the tablet pen pressure. A
     value of 0.0 represents no pressure, and 1.0 represents maximum
     pressure. */
  kCGTabletEventPointPressure = 19,


/*!
 @abstract SCStreamProperty that specifies whether the cursor should appear in the stream.  By default the cursor is visible.
 */
@property(nonatomic, assign) BOOL showsCursor;

/*!
 @abstract SCStreamProperty that specifies whether to draw a circle around the cursor click, default is NO. This property will not be affected by showsCursor. This property currently applies when pixelFormat is set to BGRA.
 */
@property (nonatomic, assign) BOOL showMouseClicks API_AVAILABLE(macos(15.0));

/*!
 @abstract SCStreamProperty for background color. By default the background color is clear.
 */
@property(nonatomic, assign) CGColorRef backgroundColor;

/*!
 @abstract SCStreamProperty that specifies that the stream only samples a subset of the frame input. For display streams, if not set, then the entire display is streamed. For independent window streams, if not set, then the entire window is streamed. The rectangle is specified in points in the display’s logical coordinate system.
 */
@property(nonatomic, assign) CGRect sourceRect;

/*!
 @abstract SCStreamProperty that specifies that the stream outputs the frame data into a subset of the output IOSurface object. For both display streams and independent window streams, if not set, then the entire output surface is used. The rectangle is specified in pixels in the display's coordinate system.
 */
@property(nonatomic, assign) CGRect destinationRect;

/*!
 @abstract SCStreamProperty that specifies the number of frames to keep in the queue.  If not set the default value is 8 frames.  Specifying more frames uses more memory, but may allow you to process frame data without stalling the display stream and should not exceed 8 frames.
 */
@property(nonatomic, assign) NSInteger queueDepth;

/*!
 @abstract SCStreamProperty that specifies the YCbCr matrix applied to the output surface.  The value must be one of the strings specified in https://developer.apple.com/documentation/coregraphics/quartz_display_services/display_stream_ycbcr_to_rgb_conversion_matrix_options. Should only be used if your pixel format is 420v or 420f.
 */
@property(nonatomic, assign) CFStringRef colorMatrix;

/*!
 @abstract SCStreamProperty that specifies the color space of the output buffer.  If not set the output buffer uses the same color space as the display. The value must be one of the strings specified in
 https://developer.apple.com/documentation/coregraphics/cgcolorspace/color_space_names.
 */
@property(nonatomic, assign) CFStringRef colorSpaceName;

/*!
 @abstract SCStreamProperty that specifies whether the audio will be captured.  By default audio is not captured.
 */
@property(nonatomic, assign) BOOL capturesAudio API_AVAILABLE(macos(13.0));

/*!
 @abstract SCStreamProperty to specify the sample rate for audio. Default is set to 48000.
 */
@property(nonatomic, assign) NSInteger sampleRate API_AVAILABLE(macos(13.0));

/*!
 @abstract SCStreamProperty to specify channel count. Default is set to two.
 */
@property(nonatomic, assign) NSInteger channelCount API_AVAILABLE(macos(13.0));

/*!
 @abstract SCAudioProperty whether to exclude audio from current process. Default is set to NO.
 */
@property(nonatomic, assign) BOOL excludesCurrentProcessAudio API_AVAILABLE(macos(13.0));

/*!
 @abstract SCStreamProperty to ignore framing on windows in the display sharing case (will ignore shadows).
 */
@property(nonatomic, assign) BOOL ignoreShadowsDisplay API_AVAILABLE(macos(14.0));

/*!
 @abstract SCStreamProperty to ignore framing on windows in the single window sharing case (will ignore shadows).
 */
@property(nonatomic, assign) BOOL ignoreShadowsSingleWindow API_AVAILABLE(macos(14.0));

/*!
 @abstract captureResolution Choose between automatic, best, and nominal.
 */
@property(nonatomic, assign) SCCaptureResolutionType captureResolution API_AVAILABLE(macos(14.0));

/*!
 @abstract SCStreamProperty to capture only the shadows of windows.
 */
@property(nonatomic, assign) BOOL capturesShadowsOnly API_AVAILABLE(macos(14.0));
OVERVIEW: Command-line utility for running shortcuts.

USAGE: shortcuts <subcommand>

OPTIONS:
  -h, --help              Show help information.

SUBCOMMANDS:
  run                     Run a shortcut.
  list                    List your shortcuts.
  view                    View a shortcut in Shortcuts.
  sign                    Sign a shortcut file.

  See 'shortcuts help <subcommand>' for detailed help.
/usr/bin/man: line 1314: cannot create temp file for here document: Operation not permitted

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc '/usr/bin/shortcuts help run 2>&1; /usr/bin/shortcuts help list 2>&1; /usr/bin/pmset help 2>&1 | head -n 160; rg -n -C 4 "AXFocusedUIElement|AXSecureTextField|AXUIElementSetAttributeValue|AXObserverCreate|CGEventKeyboardSetUnicodeString|CGEventPost|CGPreflightScreenCaptureAccess|AudioHardwarePropertyDefaultOutputDevice|VirtualMasterVolume" /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks 2>/dev/null | head -n 360' in /Users/hatim/Desktop/ferry
 succeeded in 53ms:
OVERVIEW: Run a shortcut.

USAGE: shortcuts run <shortcut-name-or-identifier> [--input-path <input-path> ...] [--output-path <output-path>] [--output-type <output-type>]

ARGUMENTS:
  <shortcut-name-or-identifier>
                          The shortcut name or identifier to run.

OPTIONS:
  -i, --input-path <input-path>
                          The input to provide to the shortcut.
  -o, --output-path <output-path>
                          Where to write the shortcut output, if applicable.
  --output-type <output-type>
                          What type to output data in, in Universal Type
                          Identifier format.
  -h, --help              Show help information.

OVERVIEW: List your shortcuts.

USAGE: shortcuts list [--folder-name <folder-name>] [--folders] [--show-identifiers]

OPTIONS:
  -f, --folder-name <folder-name>
                          The folder name or identifier to list shortcuts in,
                          or "none" to list shortcuts not in a folder.
  --folders               List folders instead of shortcuts.
  --show-identifiers      Show identifiers with each result.
  -h, --help              Show help information.

Usage: pmset <options>
See pmset(1) for details: 'man pmset'
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-9-exports:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-10-  - targets:         [ x86_64-macos, arm64e-macos ]
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-11-    symbols:         [ _AXAPIEnabled, _AXIsProcessTrusted, _AXIsProcessTrustedWithOptions, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-12-                       _AXMakeProcessTrusted, _AXObserverAddNotification, _AXObserverAddNotificationAsync, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd:13:                       _AXObserverCreate, _AXObserverCreateWithInfoCallback, _AXObserverGetRunLoopSource, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-14-                       _AXObserverGetTypeID, _AXObserverRemoveNotification, _AXObserverRemoveNotificationAsync, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-15-                       _AXSerializeCFType, _AXTextMarkerCreate, _AXTextMarkerGetBytePtr, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-16-                       _AXTextMarkerGetLength, _AXTextMarkerGetTypeID, _AXTextMarkerRangeCopyEndMarker, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-17-                       _AXTextMarkerRangeCopyStartMarker, _AXTextMarkerRangeCreate, 
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-23-                       _AXUIElementCopyParameterizedAttributeNames, _AXUIElementCopyParameterizedAttributeValue, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-24-                       _AXUIElementCreateApplication, _AXUIElementCreateSystemWide, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-25-                       _AXUIElementGetAttributeValueCount, _AXUIElementGetPid, _AXUIElementGetTypeID, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-26-                       _AXUIElementIsAttributeSettable, _AXUIElementPerformAction, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd:27:                       _AXUIElementPostKeyboardEvent, _AXUIElementSetAttributeValue, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-28-                       _AXUIElementSetMessagingTimeout, _AXUnserializeCFType, _AXValueCreate, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-29-                       _AXValueGetType, _AXValueGetTypeID, _AXValueGetValue, _ApplicationTypeGet, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-30-                       _ApplicationTypeSet, _CGPointInIconRef, _CGRectInIconRef, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/HIServices.tbd-31-                       _CopyLabelColorAndName, _CopyProcessName, _CoreAppearanceGetFontCGStyleRef, 
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-56- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-57-#define kAXFocusedWindowChangedNotification		CFSTR("AXFocusedWindowChanged")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-58-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-59-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h:60:	@defined kAXFocusedUIElementChangedNotification
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-61-	@abstract Notification that the focused UI element has changed.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-62-	@discussion
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-63-		Value is the new focused UIElement or
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-64-		the Application UIElement if there's no focus
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-65- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h:66:#define kAXFocusedUIElementChangedNotification		CFSTR("AXFocusedUIElementChanged")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-67-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-68-/*-----------------------------------------*/
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-69-/*! @group Application Notifications       */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXNotificationConstants.h-70-/*-----------------------------------------*/
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-112-	kAXFrontmostAttribute
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-113-	kAXHiddenAttribute
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-114-	kAXMainWindowAttribute
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-115-	kAXFocusedWindowAttribute
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h:116:	kAXFocusedUIElementAttribute
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-117-	kAXExtrasMenuBarAttribute
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-118- 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-119-	// date/time-specific attributes
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-120-	kAXHourFieldAttribute
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-1005-#define kAXFrontmostAttribute				CFSTR("AXFrontmost")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-1006-#define kAXHiddenAttribute				CFSTR("AXHidden")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-1007-#define kAXMainWindowAttribute				CFSTR("AXMainWindow")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-1008-#define kAXFocusedWindowAttribute			CFSTR("AXFocusedWindow")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h:1009:#define kAXFocusedUIElementAttribute			CFSTR("AXFocusedUIElement") 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-1010-#define kAXExtrasMenuBarAttribute			CFSTR("AXExtrasMenuBar")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-1011-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-1012-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXAttributeConstants.h-1013-	@define kAXHeaderAttribute
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h-404-#define kAXMinimizeButtonSubrole			CFSTR("AXMinimizeButton")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h-405-#define kAXZoomButtonSubrole				CFSTR("AXZoomButton")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h-406-#define kAXToolbarButtonSubrole				CFSTR("AXToolbarButton")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h-407-#define kAXFullScreenButtonSubrole			CFSTR("AXFullScreenButton")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h:408:#define kAXSecureTextFieldSubrole			CFSTR("AXSecureTextField")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h-409-#define kAXTableRowSubrole					CFSTR("AXTableRow")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h-410-#define kAXOutlineRowSubrole				CFSTR("AXOutlineRow")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h-411-#define kAXUnknownSubrole					CFSTR("AXUnknown")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXRoleConstants.h-412-
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-203- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-204-extern AXError 	AXUIElementIsAttributeSettable (AXUIElementRef element, CFStringRef attribute, Boolean *settable);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-205-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-206-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:207: @function AXUIElementSetAttributeValue
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-208- @abstract Sets the accessibility object's attribute to the specified value.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-209- @discussion You can send and receive many different CFTypeRefs using the accessibility API.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-210- These include all CFPropertyListRef types, AXUIElementRef, AXValueRef, AXTextMarkerRef, AXTextMarkerRangeRef,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-211- CFNullRef, CFAttributedStringRef, and CRURLRef.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-212- @param element The AXUIElementRef representing the accessibility object.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-213- @param attribute The attribute name.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-214- @param value The new value for the attribute.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-215- 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:216: @result If unsuccessful, <code>AXUIElementSetAttributeValue</code> may return one of the following error codes, among others:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-217- <dl><dt><code>kAXErrorIllegalArgument</code></dt><dd>The value is not recognized by the accessible application or one of the other arguments is an illegal value.</dd>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-218- <dt><code>kAXErrorAttributeUnsupported</code></dt><dd>The specified AXUIElementRef does not support the specified attribute.</dd>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-219- <dt><code>kAXErrorInvalidUIElement</code></dt><dd>The AXUIElementRef is invalid.</dd>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-220- <dt><code>kAXErrorCannotComplete</code></dt><dd>The function cannot complete because messaging has failed in some way.</dd>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-221- <dt><code>kAXErrorNotImplemented</code></dt><dd>The process does not fully support the accessibility API.</dd></dl>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-222- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:223:extern AXError 	AXUIElementSetAttributeValue (AXUIElementRef element, CFStringRef attribute, CFTypeRef value);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-224-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-225-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-226- @function AXUIElementCopyMultipleAttributeValues
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-227- @abstract Returns the values of multiple attributes in the accessibility object.
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-575- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-576-CFTypeID AXObserverGetTypeID (void);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-577-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-578-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:579: @function AXObserverCreate
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-580- @abstract Creates a new observer that can receive notifications from the specified application.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-581- @discussion When an observed notification is received, it is passed to @link AXObserverCallback AXObserverCallback@/link.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-582- 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-583- @param application The process ID of the application.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-584- @param callback The callback function.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-585- @param outObserver On return, an AXObserverRef representing the observer object.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-586- 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:587: @result If unsuccessful, <code>AXObserverCreate</code> may return one of the following error codes, among others:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-588- <dl><dt><code>kAXErrorIllegalArgument</code></dt><dd>One or more of the arguments is an illegal value.</dd>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-589- <dt><code>kAXErrorFailure</code></dt><dd>There is some sort of system memory failure.</dd></dl>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-590- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:591:extern AXError AXObserverCreate (pid_t application, AXObserverCallback callback, AXObserverRef __nullable * __nonnull CF_RETURNS_RETAINED outObserver);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-592-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-593-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:594: @function AXObserverCreateWithInfoCallback
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-595- @abstract Creates a new observer that can receive notifications with an information dictionary from the specified application.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-596- @discussion When an observed notification is received, it is passed to @link AXObserverCallbackWithInfo AXObserverCallbackWithInfo@/link.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-597-     
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-598- @param application The process ID of the application.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-599- @param callback The callback function.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-600- @param outObserver On return, an AXObserverRef representing the observer object.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-601-     
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:602: @result If unsuccessful, <code>AXObserverCreateWithInfoCallback</code> may return one of the following error codes, among others:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-603-     <dl><dt><code>kAXErrorIllegalArgument</code></dt><dd>One or more of the arguments is an illegal value.</dd>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-604-     <dt><code>kAXErrorFailure</code></dt><dd>There is some sort of system memory failure.</dd></dl>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-605-*/
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:606:extern AXError AXObserverCreateWithInfoCallback (pid_t application, AXObserverCallbackWithInfo callback, AXObserverRef __nullable * __nonnull CF_RETURNS_RETAINED outObserver);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-607-    
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-608-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-609- @function AXObserverAddNotification
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-610- @abstract Registers the specified observer to receive notifications from the specified accessibility object.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-611- 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:612: @param observer The observer object created from a call to @link AXObserverCreate AXObserverCreate@/link.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-613- @param element The accessibility object for which to observe notifications.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-614- @param notification The name of the notification to observe.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-615- @param refcon Application-defined data passed to the callback when it is called.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-616- 
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-627-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-628- @function AXObserverRemoveNotification
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-629- @abstract Removes the specified notification from the list of notifications the observer wants to receive from the accessibility object.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-630- 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:631: @param observer The observer object created from a call to @link AXObserverCreate AXObserverCreate@/link.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-632- @param element The accessibility object for which this observer observes notifications.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-633- @param notification The name of the notification to remove from the list of observed notifications.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-634- 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-635- @result If unsuccessful, <code>AXObserverRemoveNotification</code> may return one of the following error codes, among others:
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-653- <pre>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-654- CFRunLoopAddSource(CFRunLoopGetCurrent(), AXObserverGetRunLoopSource(observer), kCFRunLoopDefaultMode);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-655- </pre>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-656- 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h:657: @param observer The observer object (created from a call to @link AXObserverCreate AXObserverCreate@/link) for which to get the run loop source.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-658- @result Returns the CFRunLoopSourceRef of the observer; NIL if you pass NIL in <code>observer</code>.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-659- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-660-extern CFRunLoopSourceRef AXObserverGetRunLoopSource (AXObserverRef observer);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Headers/AXUIElement.h-661-
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-303-exports:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-304-  - targets:         [ x86_64-macos, arm64e-macos ]
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-305-    symbols:         [ _AXAPIEnabled, _AXIsProcessTrusted, _AXIsProcessTrustedWithOptions, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-306-                       _AXMakeProcessTrusted, _AXObserverAddNotification, _AXObserverAddNotificationAsync, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd:307:                       _AXObserverCreate, _AXObserverCreateWithInfoCallback, _AXObserverGetRunLoopSource, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-308-                       _AXObserverGetTypeID, _AXObserverRemoveNotification, _AXObserverRemoveNotificationAsync, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-309-                       _AXSerializeCFType, _AXTextMarkerCreate, _AXTextMarkerGetBytePtr, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-310-                       _AXTextMarkerGetLength, _AXTextMarkerGetTypeID, _AXTextMarkerRangeCopyEndMarker, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-311-                       _AXTextMarkerRangeCopyStartMarker, _AXTextMarkerRangeCreate, 
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-317-                       _AXUIElementCopyParameterizedAttributeNames, _AXUIElementCopyParameterizedAttributeValue, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-318-                       _AXUIElementCreateApplication, _AXUIElementCreateSystemWide, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-319-                       _AXUIElementGetAttributeValueCount, _AXUIElementGetPid, _AXUIElementGetTypeID, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-320-                       _AXUIElementIsAttributeSettable, _AXUIElementPerformAction, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd:321:                       _AXUIElementPostKeyboardEvent, _AXUIElementSetAttributeValue, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-322-                       _AXUIElementSetMessagingTimeout, _AXUnserializeCFType, _AXValueCreate, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-323-                       _AXValueGetType, _AXValueGetTypeID, _AXValueGetValue, _ApplicationTypeGet, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-324-                       _ApplicationTypeSet, _CGPointInIconRef, _CGRectInIconRef, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Versions/A/ApplicationServices.tbd-325-                       _CopyLabelColorAndName, _CopyProcessName, _CoreAppearanceGetFontCGStyleRef, 
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-439-  SwiftName: CGEvent.__data(allocator:self:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-440-  SwiftPrivate: true
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-441-- Name: CGEventCreateCopy
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-442-  SwiftName: CGEvent.copy(self:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes:443:- Name: CGEventPostToPid
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-444-  SwiftName: CGEvent.postToPid(_:self:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-445-- Name: CGEventCreateSourceFromEvent
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-446-  SwiftName: CGEventSource.init(event:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-447-
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1035-- Name: CGEventSetFlags
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1036-  SwiftName: setter:CGEvent.flags(self:_:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1037-- Name: CGEventKeyboardGetUnicodeString
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1038-  SwiftName: CGEvent.keyboardGetUnicodeString(self:maxStringLength:actualStringLength:unicodeString:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes:1039:- Name: CGEventKeyboardSetUnicodeString
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1040-  SwiftName: CGEvent.keyboardSetUnicodeString(self:stringLength:unicodeString:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1041-- Name: CGEventGetIntegerValueField
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1042-  SwiftName: CGEvent.getIntegerValueField(self:_:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1043-- Name: CGEventSetIntegerValueField
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1057-- Name: CGEventTapIsEnabled
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1058-  SwiftName: CGEvent.tapIsEnabled(tap:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1059-- Name: CGEventTapPostEvent
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1060-  SwiftName: CGEvent.tapPostEvent(_:self:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes:1061:- Name: CGEventPost
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1062-  SwiftName: CGEvent.post(tap:self:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes:1063:- Name: CGEventPostToPSN
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1064-  SwiftName: CGEvent.postToPSN(processSerialNumber:self:)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1065-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1066-# CGEventSource
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CoreGraphics.apinotes-1067-- Name: CGEventSourceGetTypeID
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-201-   application frameworks may ignore the Unicode string in a keyboard event
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-202-   and do their own translation based on the virtual keycode and perceived
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-203-   event state. */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-204-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h:205:CG_EXTERN void CGEventKeyboardSetUnicodeString(CGEventRef __nullable event,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-206-    UniCharCount stringLength, const UniChar * __nullable unicodeString)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-207-    API_AVAILABLE(macos(10.4));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-208-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-209-/* Return the integer value of a field in an event. */
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-349-   This function posts the specified event immediately before any event taps
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-350-   instantiated for that location, and the event passes through any such
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-351-   taps. */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-352-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h:353:CG_EXTERN void CGEventPost(CGEventTapLocation tap, CGEventRef __nullable event)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-354-    API_AVAILABLE(macos(10.4));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-355-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-356-/* Post an event into the event stream for a specific application.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-357-
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-363-   This function posts the specified event immediately before any event taps
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-364-   instantiated for the specified process, and the event passes through any
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-365-   such taps. */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-366-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h:367:/* DEPRECATED; use CGEventPostToPid instead. */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h:368:CG_EXTERN void CGEventPostToPSN(void * __nullable processSerialNumber,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-369-    CGEventRef __nullable event)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-370-    API_AVAILABLE(macos(10.4));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-371-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h:372:CG_EXTERN void CGEventPostToPid( pid_t pid,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-373-    CGEventRef __nullable event)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-374-    API_AVAILABLE(macos(10.11));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-375-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-376-/* Gets a list of currently installed event taps.
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h-291-/* CFNumberRef encoding appropriate for use with CGWindowBackingType */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h-292-#define kCGWindowBackingCFNumberType kCFNumberSInt32Type
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h-293-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h-294-/* Checks whether the current process already has screen capture access */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h:295:CG_EXTERN bool CGPreflightScreenCaptureAccess(void) API_AVAILABLE(macos(10.15));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h-296-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h-297-/* Requests event listening access if absent, potentially prompting */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h-298-CG_EXTERN bool CGRequestScreenCaptureAccess(void) API_AVAILABLE(macos(10.15));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGWindow.h-299-
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-1968-                       _CGEventGetDoubleValueField, _CGEventGetFlags, _CGEventGetIntegerValueField, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-1969-                       _CGEventGetLocation, _CGEventGetTimestamp, _CGEventGetType, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-1970-                       _CGEventGetTypeID, _CGEventGetUnflippedLocation, _CGEventGetUnflippedWindowLocation, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-1971-                       _CGEventGetWindowLocation, _CGEventKeyboardGetUnicodeString, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd:1972:                       _CGEventKeyboardSetUnicodeString, _CGEventPost, _CGEventPostEventToPSN, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd:1973:                       _CGEventPostToPSN, _CGEventPostToPid, _CGEventSetDoubleValueField, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-1974-                       _CGEventSetFlags, _CGEventSetIntegerValueField, _CGEventSetLocation, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-1975-                       _CGEventSetSource, _CGEventSetTimestamp, _CGEventSetType, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-1976-                       _CGEventSetWindowLocation, _CGEventSourceButtonState, _CGEventSourceCounterForEventType, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-1977-                       _CGEventSourceCreate, _CGEventSourceFlagsState, _CGEventSourceGetKeyboardType, 
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-2589-                       _CGPointNearlyEqualToPointWithTolerance, _CGPointZero, _CGPostError, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-2590-                       _CGPostErrorWithArguments, _CGPostKeyboardEvent, _CGPostMouseEvent, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-2591-                       _CGPostScrollWheelEvent, _CGPreferencesCopyString, _CGPreferencesGetBoolean, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-2592-                       _CGPreferencesGetCGFloat, _CGPreferencesGetInteger, _CGPreflightListenEventAccess, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd:2593:                       _CGPreflightPostEventAccess, _CGPreflightScreenCaptureAccess, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-2594-                       _CGPrivateAPIVersion, _CGRectApplyAffineTransform, _CGRectApplyInverseAffineTransform, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-2595-                       _CGRectContainsPoint, _CGRectContainsRect, _CGRectCreateDictionaryRepresentation, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-2596-                       _CGRectDivide, _CGRectEqualToRect, _CGRectGetHeight, _CGRectGetMaxX, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/CoreGraphics.tbd-2597-                       _CGRectGetMaxY, _CGRectGetMidX, _CGRectGetMidY, _CGRectGetMinX, 
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h-670-/*
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h-671- *  PostEvent()   *** DEPRECATED ***
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h-672- *  
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h-673- *  Deprecated:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h:674: *    Use PostEventToQueue or CGEventPost instead.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h-675- *  
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h-676- *  Mac OS X threading:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h-677- *    Not thread safe
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/Carbon.framework/Versions/A/Frameworks/HIToolbox.framework/Versions/A/Headers/Events.h-678- *  
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h-681-                        usually sent from the AudioDevice's IO thread.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h-682-    @constant       kAudioDevicePropertyDeviceCanBeDefaultDevice
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h-683-                        A UInt32 where 1 means that the AudioDevice is a possible selection for
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h-684-                        kAudioHardwarePropertyDefaultInputDevice or
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h:685:                        kAudioHardwarePropertyDefaultOutputDevice depending on the scope.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h-686-    @constant       kAudioDevicePropertyDeviceCanBeDefaultSystemDevice
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h-687-                        A UInt32 where 1 means that the AudioDevice is a possible selection for
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h-688-                        kAudioHardwarePropertyDefaultSystemOutputDevice.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardwareBase.h-689-    @constant       kAudioDevicePropertyLatency
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-472-                        An array of the AudioObjectIDs that represent all the devices currently
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-473-                        available to the system.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-474-    @constant       kAudioHardwarePropertyDefaultInputDevice
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-475-                        The AudioObjectID of the default input AudioDevice.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h:476:    @constant       kAudioHardwarePropertyDefaultOutputDevice
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-477-                        The AudioObjectID of the default output AudioDevice.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-478-    @constant       kAudioHardwarePropertyDefaultSystemOutputDevice
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-479-                        The AudioObjectID of the output AudioDevice to use for system related sound
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-480-                        from the alert sound to digital call progress.
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-606-CF_ENUM(AudioObjectPropertySelector)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-607-{
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-608-    kAudioHardwarePropertyDevices                               = 'dev#',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-609-    kAudioHardwarePropertyDefaultInputDevice                    = 'dIn ',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h:610:    kAudioHardwarePropertyDefaultOutputDevice                   = 'dOut',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-611-    kAudioHardwarePropertyDefaultSystemOutputDevice             = 'sOut',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-612-    kAudioHardwarePropertyTranslateUIDToDevice                  = 'uidd',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-613-    kAudioHardwarePropertyMixStereoToMono                       = 'stmo',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-614-    kAudioHardwarePropertyPlugInList                            = 'plg#',
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-67-{
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-68-    kAudioHardwareServiceProperty_ServiceRestarted              = 'srst',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-69-    
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-70-	kAudioHardwareServiceDeviceProperty_VirtualMainVolume     = 'vmvc',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h:71:	kAudioHardwareServiceDeviceProperty_VirtualMasterVolume   API_DEPRECATED_WITH_REPLACEMENT("kAudioHardwareServiceDeviceProperty_VirtualMainVolume", macos(10.5, 10.5)) API_UNAVAILABLE(ios, watchos, tvos) = kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-72-    
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-73-	kAudioHardwareServiceDeviceProperty_VirtualMainBalance    = 'vmbc',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-74-	kAudioHardwareServiceDeviceProperty_VirtualMasterBalance   API_DEPRECATED_WITH_REPLACEMENT("kAudioHardwareServiceDeviceProperty_VirtualMainBalance", macos(10.5, 10.5)) API_UNAVAILABLE(ios, watchos, tvos) = kAudioHardwareServiceDeviceProperty_VirtualMainBalance,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-75-};

hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/documentation/coregraphics cgevent post keyboard unicode accessibility macOS ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:rfc-editor.org TLS 1.3 external PSK low entropy dictionary attack binder ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/support compare memberships free Apple Account personal team 7 days devices App IDs ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:opensource.apple.com usbmuxd protocol connect iPhone port ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:support.apple.com lock screen Mac keyboard shortcut Control Command Q sleep pmset ...
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'rg -n -C 10 "IOPMSleepSystem" /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h; rg -n -C 4 "CGPreflightPostEventAccess|CGRequestPostEventAccess|CGEventKeyboardSetUnicodeString" /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/*.h; rg -n -C 3 "VirtualMainVolume|kAudioDevicePropertyVolumeScalar|kAudioDevicePropertyMute" /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/*.h /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/*.h | head -n 240' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
68- */
69-IOReturn IOPMGetAggressiveness ( io_connect_t fb, unsigned long type, unsigned long * aggressiveness )
70-                            AVAILABLE_MAC_OS_X_VERSION_10_0_AND_LATER;
71-
72-/*! @function IOPMSleepEnabled
73-    @abstract Tells whether the system supports full sleep, or just doze
74-    @result Returns true if the system supports sleep, false if some hardware prevents full sleep.
75- */
76-boolean_t IOPMSleepEnabled ( void ) AVAILABLE_MAC_OS_X_VERSION_10_0_AND_LATER;
77-
78:/*! @function IOPMSleepSystem
79-    @abstract Request that the system initiate sleep.
80-    @discussion For security purposes, caller must be root or the console user.
81-    @param fb  Port used to communicate to the kernel,  from IOPMFindPowerManagement.
82-    @result Returns kIOReturnSuccess or an error condition if request failed.
83- */
84:IOReturn IOPMSleepSystem ( io_connect_t fb ) AVAILABLE_MAC_OS_X_VERSION_10_0_AND_LATER;
85-
86-/*! @function IOPMCopyBatteryInfo
87-     @abstract Request battery data from the system.
88-     @discussion This API is supported, but not recommended. Developers should prefer to use
89-     the IOPowerSources API. IOPowerSources provides more battery data, and notifications
90-     when battery state changes)
91-     @param masterPort The master port obtained from IOMasterPort(). Just pass MACH_PORT_NULL.
92-     @param info A CFArray of CFDictionaries containing raw battery data. Use these keys, defined in IOPM.h
93-            to read from the dictionary:
94-         <pre>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-201-   application frameworks may ignore the Unicode string in a keyboard event
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-202-   and do their own translation based on the virtual keycode and perceived
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-203-   event state. */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-204-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h:205:CG_EXTERN void CGEventKeyboardSetUnicodeString(CGEventRef __nullable event,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-206-    UniCharCount stringLength, const UniChar * __nullable unicodeString)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-207-    API_AVAILABLE(macos(10.4));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-208-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-209-/* Return the integer value of a field in an event. */
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-401-/* Requests event listening access if absent, potentially prompting */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-402-CG_EXTERN bool CGRequestListenEventAccess(void) API_AVAILABLE(macos(10.15));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-403-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-404-/* Checks whether the current process already has event synthesizing access */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h:405:CG_EXTERN bool CGPreflightPostEventAccess(void) API_AVAILABLE(macos(10.15));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-406-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-407-/* Requests event synthesizing access if absent, potentially prompting */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h:408:CG_EXTERN bool CGRequestPostEventAccess(void) API_AVAILABLE(macos(10.15));
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-409-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-410-CF_ASSUME_NONNULL_END
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-411-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreGraphics.framework/Versions/A/Headers/CGEvent.h-412-CF_IMPLICIT_BRIDGING_DISABLED
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1024-                        A UInt32 where a value of 0 means that there isn't anything plugged into the
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1025-                        jack associated withe given element and scope. This property is implemented
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1026-                        by an AudioJackControl, a subclass of AudioBooleanControl.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h:1027:    @constant       kAudioDevicePropertyVolumeScalar
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1028-                        A Float32 that represents the value of the volume control. The range is
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1029-                        between 0.0 and 1.0 (inclusive). Note that the set of all Float32 values
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1030-                        between 0.0 and 1.0 inclusive is much larger than the set of actual values
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1045-                        An AudioValueRange that contains the minimum and maximum dB values the
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1046-                        control can have. This property is implemented by an AudioControl object
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1047-                        that is a subclass of AudioVolumeControl.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h:1048:    @constant       kAudioDevicePropertyVolumeScalarToDecibels
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1049-                        A Float32 that on input contains a scalar volume value for the and on exit
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1050-                        contains the equivalent dB value. This property is implemented by an
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1051-                        AudioControl object that is a subclass of AudioVolumeControl.
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1061-                        An array of two UInt32s that indicate which elements of the owning object
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1062-                        the signal is being panned between. This property is implemented by an
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1063-                        AudioControl object that is a subclass of AudioStereoPanControl.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h:1064:    @constant       kAudioDevicePropertyMute
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1065-                        A UInt32 where a value of 1 means that mute is enabled making that element
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1066-                        inaudible. The property is implemented by an AudioControl object that is a
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1067-                        subclass of AudioMuteControl.
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1297-CF_ENUM(AudioObjectPropertySelector)
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1298-{
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1299-    kAudioDevicePropertyJackIsConnected                                 = 'jack',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h:1300:    kAudioDevicePropertyVolumeScalar                                    = 'volm',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1301-    kAudioDevicePropertyVolumeDecibels                                  = 'vold',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1302-    kAudioDevicePropertyVolumeRangeDecibels                             = 'vdb#',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h:1303:    kAudioDevicePropertyVolumeScalarToDecibels                          = 'v2db',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1304-    kAudioDevicePropertyVolumeDecibelsToScalar                          = 'db2v',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1305-    kAudioDevicePropertyStereoPan                                       = 'span',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1306-    kAudioDevicePropertyStereoPanChannels                               = 'spn#',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h:1307:    kAudioDevicePropertyMute                                            = 'mute',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1308-    kAudioDevicePropertySolo                                            = 'solo',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1309-    kAudioDevicePropertyPhantomPower                                    = 'phan',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/CoreAudio.framework/Versions/A/Headers/AudioHardware.h-1310-    kAudioDevicePropertyPhaseInvert                                     = 'phsi',
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-46-                        clients can be informed when the service has been reset for some reason.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-47-                        When a reset happens, any state the client has with AHS, such as cached data
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-48-                        or added listeners, must be re-established by the client.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h:49:    @constant       kAudioHardwareServiceDeviceProperty_VirtualMainVolume
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-50-                        A Float32 that represents the value of the volume control. The range is
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-51-                        between 0.0 and 1.0 (inclusive). This actual volume controls this property
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-52-                        manipulates depends on what the device provides. If the device has a true
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-67-{
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-68-    kAudioHardwareServiceProperty_ServiceRestarted              = 'srst',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-69-    
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h:70:	kAudioHardwareServiceDeviceProperty_VirtualMainVolume     = 'vmvc',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h:71:	kAudioHardwareServiceDeviceProperty_VirtualMasterVolume   API_DEPRECATED_WITH_REPLACEMENT("kAudioHardwareServiceDeviceProperty_VirtualMainVolume", macos(10.5, 10.5)) API_UNAVAILABLE(ios, watchos, tvos) = kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-72-    
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-73-	kAudioHardwareServiceDeviceProperty_VirtualMainBalance    = 'vmbc',
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/AudioToolbox.framework/Versions/A/Headers/AudioHardwareService.h-74-	kAudioHardwareServiceDeviceProperty_VirtualMasterBalance   API_DEPRECATED_WITH_REPLACEMENT("kAudioHardwareServiceDeviceProperty_VirtualMainBalance", macos(10.5, 10.5)) API_UNAVAILABLE(ios, watchos, tvos) = kAudioHardwareServiceDeviceProperty_VirtualMainBalance,

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n -C 5 \"RequestSystem|Restart|Shutdown|DisplaySleep|SleepSystem\" /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/*.h | head -n 260; ls -l /usr/bin/pmset /usr/bin/shortcuts /System/Library/CoreServices/Menu\\ Extras/User.menu/Contents/Resources/CGSession 2>&1; codesign -d --entitlements :- /usr/bin/pmset 2>&1 | head -n 100" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-73-    @abstract Tells whether the system supports full sleep, or just doze
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-74-    @result Returns true if the system supports sleep, false if some hardware prevents full sleep.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-75- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-76-boolean_t IOPMSleepEnabled ( void ) AVAILABLE_MAC_OS_X_VERSION_10_0_AND_LATER;
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-77-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:78:/*! @function IOPMSleepSystem
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-79-    @abstract Request that the system initiate sleep.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-80-    @discussion For security purposes, caller must be root or the console user.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-81-    @param fb  Port used to communicate to the kernel,  from IOPMFindPowerManagement.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-82-    @result Returns kIOReturnSuccess or an error condition if request failed.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-83- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:84:IOReturn IOPMSleepSystem ( io_connect_t fb ) AVAILABLE_MAC_OS_X_VERSION_10_0_AND_LATER;
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-85-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-86-/*! @function IOPMCopyBatteryInfo
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-87-     @abstract Request battery data from the system.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-88-     @discussion This API is supported, but not recommended. Developers should prefer to use
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-89-     the IOPowerSources API. IOPowerSources provides more battery data, and notifications
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-236-        <ul>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-237-                <li>CFSTR(<code>kIOPMAutoWake</code>) == wake machine, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-238-                <li>CFSTR(<code>kIOPMAutoPowerOn</code>) == power on machine, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-239-                <li>CFSTR(<code>kIOPMAutoWakeOrPowerOn</code>) == wake or power on,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-240-                <li>CFSTR(<code>kIOPMAutoSleep</code>) == sleep machine, 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:241:                <li>CFSTR(<code>kIOPMAutoShutdown</code>) == power off machine,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:242:                <li>CFSTR(<code>kIOPMAutoRestart</code>) == restart the machine.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-243-        </ul>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-244-    @result kIOReturnSuccess on success, otherwise on failure
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-245-*/
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-246-IOReturn IOPMSchedulePowerEvent(CFDateRef time_to_wake, CFStringRef my_id, CFStringRef type);
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-247-
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-290- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-291- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-292-#define kIOPMAssertPreventUserIdleSystemSleep               CFSTR("PreventUserIdleSystemSleep")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-293-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-294-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:295: * @define          kIOPMAssertPreventUserIdleDisplaySleep
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-296- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-297- * @abstract        Prevents the display from dimming automatically.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-298- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-299- * @discussion      Create this assertion with
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-300- *                      <code>@link IOPMAssertionCreateWithName @/link</code>
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-309- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-310- *                  While the display is prevented from dimming, the system cannot go into idle sleep.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-311- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-312- *                  This assertion has no effect if the system is in Dark Wake.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-313- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:314:#define kIOPMAssertPreventUserIdleDisplaySleep              CFSTR("PreventUserIdleDisplaySleep")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-315-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-316-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-317- * @define          kIOPMAssertPreventDiskIdle
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-318- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-319- * @abstract        Prevent attached disks from idling into lower power states.
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-545- * @discussion          This causes the display to power on and postpone display sleep,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-546- *                      up to the user's display sleep Energy Saver settings.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-547- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-548- *                      If you need to hold the display awake for a longer period and you know
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-549- *                      how long you'd like to hold it, consider taking assertion
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:550: *                      <code>@link kIOPMAssertPreventUserIdleDisplaySleep @/link</code> using
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-551- *                      <code>@link IOPMAssertionCreateWithDescription @/link</code> API instead.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-552- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-553- *                      No special privileges are necessary to make this call - any process may
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-554- *                      call this API. Caller must specify an AssertionName - NULL is not
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-555- *                      a valid input.
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1002- *                  Please use that instead.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1003- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1004-#define kIOPMAssertionTypePreventUserIdleSystemSleep        kIOPMAssertPreventUserIdleSystemSleep
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1005-    
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1006-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:1007: * @define          kIOPMAssertionTypePreventUserIdleDisplaySleep
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:1008: * @abstract        This assertion type is identical to <code>@link kIOPMAssertPreventUserIdleDisplaySleep @/link</code>
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1009- *                  Please use that instead.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1010- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:1011:#define kIOPMAssertionTypePreventUserIdleDisplaySleep       kIOPMAssertPreventUserIdleDisplaySleep
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1012-    
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1013-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1014- * @define          kIOPMAssertionTypePreventSystemSleep
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1015- * @deprecated      Deprecated in 10.9. This assertion is not supported in any OS X releases.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1016- * @abstract        This assertion is deprecated. Do not use it.
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1028- * @abstract        Please use assertion type <code>@link kIOPMAssertPreventUserIdleSystemSleep@/link</code> instead.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1029- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1030-#define kIOPMAssertionTypeNoIdleSleep                       CFSTR("NoIdleSleepAssertion")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1031-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1032-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:1033: * @define          kIOPMAssertionTypeNoDisplaySleep
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1034- * @deprecated      Deprecated in 10.7.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:1035: * @abstract        Please use assertion type <code>@link kIOPMAssertPreventUserIdleDisplaySleep@/link</code> instead.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1036- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h:1037:#define kIOPMAssertionTypeNoDisplaySleep                    CFSTR("NoDisplaySleepAssertion")
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1038-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1039-    
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1040-#pragma mark IOSystemLoadAdvisory
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1041-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLib.h-1042- * @functiongroup IOSystemLoadAdvisory
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-77- *   Useful only as a Capability.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-78- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-79- *   @constant kIOPMSleepCapability
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-80- *   Used only by certain IOKit Families (USB). Not defined or used by generic Power Management. Read your family documentation to see if you should define a powerstate using these capabilities.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-81- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:82: *   @constant kIOPMRestartCapability
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-83- *   Used only by certain IOKit Families (USB). Not defined or used by generic Power Management. Read your family documentation to see if you should define a powerstate using these capabilities.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-84- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-85- *   @constant kIOPMSleep
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-86- *   Used only by certain IOKit Families (USB). Not defined or used by generic Power Management. Read your family documentation to see if you should define a powerstate using these capabilities.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-87- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:88: *   @constant kIOPMRestart
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-89- *   Used only by certain IOKit Families (USB). Not defined or used by generic Power Management. Read your family documentation to see if you should define a powerstate using these capabilities.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-90- *
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-91- *   @constant kIOPMInitialDeviceState
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-92- *   Indicates the initial power state for the device. If <code>initialPowerStateForDomainState()</code> returns a power state with this flag set in the capability field, then the initial power change is performed without calling the driver's <code>setPowerState()</code>.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-93- *
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-102-	kIOPMPowerOn                    = 0x00000002,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-103-	kIOPMDeviceUsable               = 0x00008000,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-104-	kIOPMLowPower                   = 0x00010000,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-105-	kIOPMPreventIdleSleep           = 0x00000040,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-106-	kIOPMSleepCapability            = 0x00000004,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:107:	kIOPMRestartCapability          = 0x00000080,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-108-	kIOPMSleep                      = 0x00000001,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:109:	kIOPMRestart                    = 0x00000080,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-110-	kIOPMInitialDeviceState         = 0x00000100,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-111-	kIOPMRootDomainState            = 0x00000200
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-112-};
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-113-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-114-/*
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-143-	kIOPMStaticPowerValid           = 0x0800,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-144-	kIOPMSoftSleep                  = 0x0400,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-145-	kIOPMCapabilitiesMask =     kIOPMPowerOn | kIOPMDeviceUsable |
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-146-	    kIOPMMaxPerformance | kIOPMContextRetained |
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-147-	    kIOPMConfigRetained | kIOPMSleepCapability |
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:148:	    kIOPMRestartCapability
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-149-};
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-150-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-151-/*
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-152- * Support for old names of IOPMPowerFlag constants
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-153- */
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-345-	/*! kIOPMDriverAssertionReservedBit5
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-346-	 * Reserved for Thunderbolt.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-347-	 */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-348-	kIOPMDriverAssertionReservedBit5                = 0x20,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-349-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:350:	/*! kIOPMDriverAssertionPreventDisplaySleepBit
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-351-	 * When set, the display should remain powered on while the system's awake.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-352-	 */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:353:	kIOPMDriverAssertionPreventDisplaySleepBit      = 0x40,
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-354-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-355-	/*! kIOPMDriverAssertionReservedBit7
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-356-	 * Reserved for storage family.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-357-	 */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-358-	kIOPMDriverAssertionReservedBit7                = 0x80,
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-787-// Settings types used primarily with:
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-788-//      IOPMrootDomain::registerPMSettingController
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-789-// The values are identical to the similarly named keys for use in user space
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-790-// PM settings work. Those keys are defined in IOPMLibPrivate.h.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-791-#define kIOPMSettingWakeOnRingKey                   "Wake On Modem Ring"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:792:#define kIOPMSettingRestartOnPowerLossKey           "Automatic Restart On Power Loss"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:793:#define kIOPMSettingRestartOnPowerConnectKey        "Automatic Restart On Power Connect"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-794-#define kIOPMSettingWakeOnACChangeKey               "Wake On AC Change"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-795-#define kIOPMSettingSleepOnPowerButtonKey           "Sleep On Power Button"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-796-#define kIOPMSettingWakeOnClamshellKey              "Wake On Clamshell Open"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-797-#define kIOPMSettingReduceBrightnessKey             "ReduceBrightness"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:798:#define kIOPMSettingDisplaySleepUsesDimKey          "Display Sleep Uses Dim"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-799-#define kIOPMSettingTimeZoneOffsetKey               "TimeZoneOffsetSeconds"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-800-#define kIOPMSettingMobileMotionModuleKey           "MobileMotionModule"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-801-#define kIOPMSettingGraphicsSwitchKey               "GPUSwitch"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-802-#define kIOPMSettingProModeControl                  "ProModeControl"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-803-#define kIOPMSettingProModeDefer                    "ProModeDefer"
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-811-#define kIOPMSettingAutoPowerCalendarKey            "PowerByCalendarDate"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-812-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-813-// Debug seconds auto wake
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-814-// Used by sleep cycling debug tools
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-815-#define kIOPMSettingDebugWakeRelativeKey            "WakeRelativeToSleep"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h:816:#define kIOPMSettingDebugPowerRelativeKey           "PowerRelativeToShutdown"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-817-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-818-// Maintenance wake calendar.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-819-#define kIOPMSettingMaintenanceWakeCalendarKey      "MaintenanceWakeCalendarDate"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-820-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPM.h-821-
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-62-    @abstract Value for scheduled sleep.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-63-*/
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-64-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-65-#define kIOPMAutoSleep                                   "sleep"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-66-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h:67:    @define kIOPMAutoShutdown 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-68-    @abstract Value for scheduled shutdown.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-69-*/
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-70-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h:71:#define kIOPMAutoShutdown                               "shutdown"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-72-/*!
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h:73:    @define kIOPMAutoRestart 
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-74-    @abstract Value for scheduled restart.
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-75-*/
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-76-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h:77:#define kIOPMAutoRestart                                "restart"
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-78-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-79-/*
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-80- * Keys for evaluating the CFDictionaries returned by IOPMCopyScheduledPowerEvents()
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-81- */
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMKeys.h-82-/*!
--
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-28-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-29-#pragma once
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-30-
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-31-#define kPMSetAggressiveness            0
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-32-#define kPMGetAggressiveness            1
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h:33:#define kPMSleepSystem                  2
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-34-#define kPMAllowPowerChange             3
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-35-#define kPMCancelPowerChange            4
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h:36:#define kPMShutdownSystem               5
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h:37:#define kPMRestartSystem                6
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h:38:#define kPMSleepSystemOptions           7
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-39-#define kPMSetMaintenanceWakeCalendar   8
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-40-#define kPMSetUserAssertionLevels       9
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-41-#define kPMActivityTickle               10
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-42-#define kPMGetSystemSleepType           11
/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk/System/Library/Frameworks/IOKit.framework/Versions/A/Headers/pwr_mgt/IOPMLibDefs.h-43-#define kPMSetClamshellSleepState       12
ls: /System/Library/CoreServices/Menu Extras/User.menu/Contents/Resources/CGSession: No such file or directory
-rwxr-xr-x  1 root  wheel  369520 May 21 11:57 /usr/bin/pmset
-rwxr-xr-x  1 root  wheel  403856 May 21 11:57 /usr/bin/shortcuts
Executable=/usr/bin/pmset
warning: Specifying ':' in the path is deprecated and will not work in a future release
warning: binary contains an invalid entitlements blob. The OS will ignore these entitlements.

hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/documentation/screencapturekit "Persistent Content Capture" VNC macOS 26 ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/videos/play/wwdc2025 ScreenCaptureKit persistent content capture remote desktop VNC ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/documentation/coregraphics CGPreflightPostEventAccess CGRequestPostEventAccess ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:support.apple.com/guide/shortcuts-mac command line shortcuts run input output mac ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com "Building a custom peer-to-peer protocol" TLS PSK sample ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/forums App Sandbox Accessibility API control other applications AXUIElement Mac App Store Apple staff ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/forums CGEvent post secure input password field macOS accessibility synthetic keyboard ...
codex
The SDK/API check changes the shape of the review: Apple now explicitly documents that Network.framework TLS-PSK is limited to TLS 1.2 and the older `NWConnection` API, while its current peer-to-peer guidance is mutual TLS/PKI. Also, a Mac App Store host is incompatible with several core requirements because App Sandbox forbids assistive Accessibility control, arbitrary Apple events, and terminating other apps. Distribution is therefore an architecture decision, not a pricing question for later.
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'for f in docs/research/ik_ios.html docs/research/id629019487.html docs/research/id6740011610.html docs/research/id6790185433.html; do echo "$f"; rg -ni -o '"'.{0,120}(iKontroller|joystick|gyroscope|layout|store|keyboard|review|screen|touchpad|price|version|controller|button|tilt|multi).{0,180}' \""'$f" | head -n 90; done' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
docs/research/ik_ios.html
31:        <title>‎iKontroller App - App Store</title><!-- HEAD_svelte-h7hqm6_START --><meta name="version" content="2640.6.0-external"><!-- HEAD_svelte-h7hqm6_END --><!-- HEAD_svelte-1frznod_START --><link rel="preconnect" href="//www.apple.com/wss/fonts" crossorigin="anonymous"><link
31:-origin"><!-- HEAD_svelte-1frznod_END --><!-- HEAD_svelte-c6sxrk_START -->   <meta name="description" content="Download iKontroller by Richlen Murden on the App Store. See screenshots, ratings and reviews, user tips, and more apps like iKontroller.">  <link rel="canonical" href="https://apps.apple.com/us/app/i
31:kontroller/id6755539340">        <meta name="apple:title" content="iKontroller App - App Store"> <meta name="apple:description" content="Download iKontroller by Richlen Murden on the App Store. See screenshots, ratings and reviews, user tips, and more apps like iKontroller.
31:">   <meta property="og:title" content="iKontroller App - App Store"> <meta property="og:description" content="Download iKontroller by Richlen Murden on the App Store. See screenshots, ratings and reviews, user tips, and more apps like iKontroller."> <meta property="og:site_name" content="App Store"> <meta pro
31:perty="og:url" content="https://apps.apple.com/us/app/ikontroller/id6755539340"> <meta property="og:image" content="https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/73/da/27/73da276e-c667-df8c-c06a-771f6a885447/Placeholder.mill/1200x6
31:/73/da/27/73da276e-c667-df8c-c06a-771f6a885447/Placeholder.mill/1200x630wa.jpg"> <meta property="og:image:alt" content="iKontroller on the App Store"> <meta property="og:image:width" content="1200"> <meta property="og:image:height" content="630"> <meta property="og:image:type" content="image/jpg">  <meta prope
31:rty="og:locale" content="en_US">      <meta name="twitter:title" content="iKontroller App - App Store"> <meta name="twitter:description" content="Download iKontroller by Richlen Murden on the App Store. See screenshots, ratings and reviews, user tips, and more apps like iKontrolle
31:r."> <meta name="twitter:site" content="@AppStore"> <meta name="twitter:image" content="https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/73/da/27/73da276e-c667-df8c-c06a-771f6a885447/Placeholder.mill/1200x630wa.jpg"> <
31:meta name="twitter:image:alt" content="iKontroller on the App Store">    <script id="organization" type="application/ld+json">{"@context":"https://schema.org","@id":"https://apps.apple.com/#organization","@type":"Organization","name":"App Store","
31:url":"https://apps.apple.com","logo":"https://apps.apple.com/assets/app-store.png","sameAs":["https://www.wikidata.org/wiki/Q368215","https://twitter.com/AppStore","https://www.instagram.com/appstore/","https://www.facebook.com/appstore/"],"parentOrganizati
33:                    {"@context":"https://schema.org","@type":"SoftwareApplication","name":"iKontroller","description":"iKontroller transforms your iPhone and iPad into the perfect controller for your Mac.\n\nHow does iKontroller achieve this?\n\n• Touchpad\nHigh-precision touchpad with relative and absolute m
33:lick, double/triple click and long press. \n\n• Scroll region\nIt allows you to scroll vertically or horizontally.\n\n• Button\nYou can map a button to a specific key on your keyboard. Once mapped, pressing that button will trigger the corresponding key on your Mac.\n\n• Joystick\nYou can map a joystick t
33:o 4 specific keys on your keyboard. Once mapped, moving the joystick in any direction will trigger the corresponding key(s) on your Mac.\n\n• Gyrostick\nYou can map a gyrostick to 4 specific keys on your keyboard. Once mapped, tilting and rotating 
33:your device in any direction will trigger the corresponding key(s) on your Mac.\n\n\nHow does iKontroller connect to my Mac?\n• Wi-Fi network, Cellular network, USB-C cable or Lightning cable\n\n\nWhat does iKontroller require?\n• Local network permission\n• The companion app named „i
33:Kontroller Desktop“ on your Mac. App Store link: https://apps.apple.com/app/ikontroller-desktop/id6755576478?mt=12\n\n\nFor more info; visit iKontroller support: https://biskuitmarie.github.io/ikontroller-support/","image":"https://is1-ssl.mzstatic.com/image/thumb/Pu
33:operatingSystem":"Requires iOS 17.0 or later. Compatible with iPhone, iPad, and iPod touch.","offers":{"@type":"Offer","price":0,"priceCurrency":"USD"},"applicationCategory":"UtilitiesApplication","aggregateRating":{"@type":"AggregateRating","ratingValue":4.2,"reviewCount":5,"bestRating":"5","worstRating
37:n":2,"name":"Utilities","item":"https://apps.apple.com/us/iphone/charts/6002"},{"@type":"ListItem","position":3,"name":"iKontroller","item":"https://apps.apple.com/us/app/ikontroller/id6755539340"}]}
47:ss="navigation__header svelte-1csai9m"><div slot="logo" class="platform-selector-container svelte-qimv3m"><span id="app-store-icon-container" class="app-store-icon-container svelte-qimv3m" role="img" aria-label="App Store"><svg xmlns="http://www.w3.org/2000/svg" width="121" height="21" viewBox="0 0 121 2
47:__text-field" aria-hidden class="search-input__label svelte-hxuzp4">Search</label> <input aria-autocomplete="list" aria-multiline="false" aria-controls="search-suggestions" spellcheck="false" autocomplete="off" autocorrect="off" autocapitalize="off" type="search" inputmode="search" class="search-input__t
47:="navigation-item"> <a href="https://apps.apple.com/us/iphone/today" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/today" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> 
47:="navigation-item"> <a href="https://apps.apple.com/us/iphone/games" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/games" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> 
47:d="navigation-item"> <a href="https://apps.apple.com/us/iphone/apps" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/apps" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> <
47:"navigation-item"> <a href="https://apps.apple.com/us/iphone/arcade" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/arcade" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv">
55:pacity: 1;"></picture> </div> </div></div></div> <section class="svelte-kps97o"> <h1 class="svelte-kps97o"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 3);" role="text"> <span class="multiline-clamp__text svelte-1r39353">iKontroller</span> </div></h1> <p
55:p class="attributes svelte-kps97o">Free · In‑App Purchases · Designed for iPad. Not verified for macOS.</p> <div class="buttons-container svelte-kps97o">  <button aria-label="Share" class="svelte-1hg02ca  with-label">   <svg viewBox="0 0 86.639 110.16" aria-hidden="true"><path d="M15.318 110.16H71.32c10.2
55:933 0 1.98-.394 2.684-1.16l7.412-7.868 3.282-3.5-.321 7.351V68.11c0 2.07 1.803 3.822 3.875 3.822"></path></svg> Share </button></div></section></div></div> </section>   <section id="informationRibbon" data-test-id="shelf-wrapper" class="shelf svelte-1svznay   margin-top padding-top"> <div class="inforibbo
61:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
61:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-ProductBadge shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="she
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">5 Ratings</span> </div></div> <di
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Age Rating</span> </div></div> <d
61:iv class="badge-dd svelte-qmqa7g" role="definition"><span class="svelte-km1qy2">4+</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Years</span></sp
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Category</span> </div></div> <div
65:" decoding="async" width="48" height="48" fetchpriority="auto" style="opacity: 1;"></picture> </div></div>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Utilities</span>
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Developer</span> </div></div> <di
65:.9-16.665-17.9-9.345 0-16.769 8.057-16.717 17.9.052 10.445 7.372 18.202 16.717 18.253"></path></svg></div>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Richlen Murden</
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Language</span> </div></div> <div
65: class="badge-dd svelte-qmqa7g" role="definition"><span class="text-container svelte-qmqa7g">EN</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">+ 7 More</span><
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Size</span> </div></div> <div cla
65:ss="badge-dd svelte-qmqa7g" role="definition"><span class="text-container svelte-qmqa7g">21.6</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">MB</span></span>
65: </div></div></div></div></a> </div></li> </ul> <button aria-label="Next Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--right svelte-133ytgj" data-testid="shelf-button-right" style="--offset: 0px;"><svg xmlns="http://www.w3.org/2000/svg" viewBox=
65:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button></div> </section> </div></div> </section> <section id="product_media_phone_" data-test-id="shelf-wrapper" aria-label="iPhone App Previews and Screenshots" class="shelf svelte-1svz
67:            --grid-type: ScreenshotPhone;
71:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
71:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-ScreenshotPhone shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="
71:x" data-test-id="shelf-grid-list-item-0" data-index="0" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
75:x" data-test-id="shelf-grid-list-item-1" data-index="1" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
79:x" data-test-id="shelf-grid-list-item-2" data-index="2" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
83:x" data-test-id="shelf-grid-list-item-3" data-index="3" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
87:x" data-test-id="shelf-grid-list-item-4" data-index="4" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
91:ync" width="230" height="498" fetchpriority="auto" style="opacity: 1;"></picture> </div></div></div> </div></li> </ul> <button aria-label="Next Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--right svelte-133ytgj" data-testid="shelf-button-right" style="--offset: 0px;"><svg xmlns="
91:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button></div> </section> </div>  </section> <div class="expanded-media svelte-j9g7ud"><button class="expanded-media-header svelte-j9g7ud"><div class="all-platforms svelte-j9g7ud"><div cl
91:0-4.496 1.958-4.496 4.496 0 1.254.508 2.32 1.326 3.15l37.822 38.673c.891.953 1.99 1.42 3.275 1.42"></path></svg></div></button> </div> <div class="divider svelte-j9g7ud"></div> <section data-test-id="shelf-wrapper" class="shelf svelte-1svznay centered   padding-top padding-bottom"> <p class="svelte-158dia
91:6"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 5);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto" class="svelte-15
91:8dia6"><!-- HTML_TAG_START -->Build your ultimate controller. For gaming. For productivity. For Mac.
93:iKontroller transforms your iPhone and iPad into the perfect controller for your Mac.
95:How does iKontroller achieve this?
97:• Touchpad
98:High-precision touchpad with relative and absolute modes. Relative mode is used in games to move the camera around. Absolute mode is used to move your cursor around. 
107:• Button
108:You can map a button to a specific key on your keyboard. Once mapped, pressing that button will trigger the corresponding key on your Mac.
110:• Joystick
111:You can map a joystick to 4 specific keys on your keyboard. Once mapped, moving the joystick in any direction will trigger the corresponding key(s) on your Mac.
114:You can map a gyrostick to 4 specific keys on your keyboard. Once mapped, tilting and rotating your device in any direction will trigger the corresponding key(s) on your Mac.
117:How does iKontroller connect to my Mac?
121:What does iKontroller require?
123:• The companion app named „iKontroller Desktop“ on your Mac. App Store link: https://apps.apple.com/app/ikontroller-desktop/id6755576478?mt=12
126:For more info; visit iKontroller support: https://biskuitmarie.github.io/ikontroller-support/<!-- HTML_TAG_END --></span></span> </div> <button class="svelte-158dia6">more</button></p> </section> <section id="productRatings" data-test-id="shelf-wrapper" aria-label
126:="Ratings &amp; Reviews" class="shelf svelte-1svznay    padding-top">  <div class="title-action-wrapper svelte-1oivr99">  <a aria-label="Ratings &amp; Reviews" href="https://apps.apple.com/us/app/675553
126:9340?see-all=reviews&amp;platform=iphone" data-test-id="internal-link" class="svelte-jrkm1h"><div class="link-contents svelte-1oivr99"><h2 class="shelf-title svelte-1oivr99" data-test-id="shelf-title
126:">Ratings &amp; Reviews</h2> <span class="chevron-container svelte-1oivr99" data-test-id="shelf-see-all-chevron" aria-hidden="true">   <svg viewBox="0 0 51.108 87.687" aria-hidden="false"><path d="M51.1
126:">  <div role="text" class="numbers__star-graph__row row-0 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
126:v>  <div role="text" class="numbers__star-graph__row row-1 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
126:v>  <div role="text" class="numbers__star-graph__row row-2 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
126:v>  <div role="text" class="numbers__star-graph__row row-3 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
126:v>  <div role="text" class="numbers__star-graph__row row-4 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.other.one**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
126:%" data-testid="star-row-1"></div></div> </div></div></div> </div> </div> </li> </ul> </section> <section id="allProductReviews" data-test-id="shelf-wrapper" class="shelf svelte-1svznay    padding-top padding-bottom">   <div class="horizontal-shelf svelte-1jffhsr" data-test-id="horizontal-shelf"><section 
132:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
132:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-A shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="shelf-item-lis
132:0" data-index="0" aria-hidden="true"><div class="svelte-13b6ljx"><div class="container svelte-1b79zq6" aria-labelledby="review-13819023476-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div class="multiline-clamp svelte-1r39353" style="--mc-lin
132:eClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><h3 id="review-13819023476-title" class="title svelte-1b79zq6">Functional, practical and seamless</h3></span> </div> <div style="display: contents; --fill-color:var(--systemOrange); --star-size:
132:909 3.763l14.352 10.321-5.617 16.718c-.672 1.962-.43 3.333.672 4.166"></path></svg> </li> </ol></div></div> <div class="review-header svelte-1b79zq6"><time class="date svelte-1b79zq6" datetime="2026-03-06T09:26:45.000Z">Mar 6</time>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(-
132:-defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span class="author svelte-1b79zq6">TheRust_</span></span> </div></div></div> <div class="content svelte-1b79zq6">  <div class="truncate-wrapper sv
132:ktop as a trackpad. I’m not sure if it’s possible but one suggestion that would make this app perfect would be a pop up keyboard on the iPhone for when you enter a text box on Mac. That would elevate it from a great game controller to a complete customizable remote control for the Mac with so many uses.<!--
132:ia-hidden="true"><div data-testid="content-modal" class="content-modal-container svelte-1ih6d3u" dir="auto"><div class="button-container svelte-1ih6d3u"><button data-testid="content-modal-close-button" class="close-button svelte-1ih6d3u" type="button" aria-label="Close"><svg width="18" height="18" aria-hi
132:dden="true" viewBox="0 0 18 18" data-testid="content-modal-close-button-svg"><path d="M1.2 18C.6 18 0 17.5 0 16.8c0-.4.1-.6.4-.8l7-7-7-7c-.3-.2-.4-.5-.4-.8C0 .5.6 0 1.2 0c.3 0 .6.1.8.3l7 7 7-7c.2-.2.5-.3.8-.3.6 0 1.2.5 1.2 1.2 0 .3-.1.6-.4.8l-7 7 7 7c
132:.2.2.4.5.4.8 0 .7-.6 1.2-1.2 1.2-.3 0-.6-.1-.8-.3l-7-7-7 7c-.2.1-.5.3-.8.3"></path></svg></button> </div> <div class="header-container svelte-1ih6d3u"><h1 data-testid="content-modal-title" class="title svelte-1ih6d3u">Functional, practical and seamless</h1> </div> <div class="
132:content-container svelte-1ih6d3u"><div class="container svelte-1b79zq6 is-detail-view" aria-labelledby="review-13819023476-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div style="display: contents; --fill-color:var(--systemOra
132:909 3.763l14.352 10.321-5.617 16.718c-.672 1.962-.43 3.333.672 4.166"></path></svg> </li> </ol></div></div> <div class="review-header svelte-1b79zq6"><time class="date svelte-1b79zq6" datetime="2026-03-06T09:26:45.000Z">Mar 6</time>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(-
132:-defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span class="author svelte-1b79zq6">TheRust_</span></span> </div></div></div> <p><!-- HTML_TAG_START -->Honestly an amazing free app that works ins
132:ktop as a trackpad. I’m not sure if it’s possible but one suggestion that would make this app perfect would be a pop up keyboard on the iPhone for when you enter a text box on Mac. That would elevate it from a great game controller to a complete customizable remote control for the Mac with so many uses.<!--
docs/research/id629019487.html
31:        <title>‎Remote, Mouse and Keyboard App - App Store</title><!-- HEAD_svelte-h7hqm6_START --><meta name="version" content="2640.6.0-external"><!-- HEAD_svelte-h7hqm6_END --><!-- HEAD_svelte-1frznod_START --><link rel="preconnect" href="//www.apple.com/wss/fonts" crossorigin="anonymous"><link
31:_svelte-1frznod_END --><!-- HEAD_svelte-c6sxrk_START -->   <meta name="description" content="Download Remote, Mouse and Keyboard by Remote Sunrise LTD on the App Store. See screenshots, ratings and reviews, user tips, and more apps like Remote, Mouse…">  <link rel="canonical" href="https://apps.apple.com/us
31:/app/remote-mouse-and-keyboard/id629019487">        <meta name="apple:title" content="Remote, Mouse and Keyboard App - App Store"> <meta name="apple:description" content="Download Remote, Mouse and Keyboard by Remote Sunrise LTD on the App Store. See screenshots, ratings and reviews, user ti
31:ps, and more apps like Remote, Mouse…">   <meta property="og:title" content="Remote, Mouse and Keyboard App - App Store"> <meta property="og:description" content="Download Remote, Mouse and Keyboard by Remote Sunrise LTD on the App Store. See screenshots, ratings and reviews, user tips, and more ap
31:ps like Remote, Mouse…"> <meta property="og:site_name" content="App Store"> <meta property="og:url" content="https://apps.apple.com/us/app/remote-mouse-and-keyboard/id629019487"> <meta property="og:image" content="https://is1-ssl.mzstatic.com/image/thum
31:-8bef-77b7-699b-df9b8f3da6f0/Placeholder.mill/1200x630wa.jpg"> <meta property="og:image:alt" content="Remote, Mouse and Keyboard on the App Store"> <meta property="og:image:width" content="1200"> <meta property="og:image:height" content="630"> <meta property="og:image:type" content="image/jpg">  <meta prope
31:rty="og:locale" content="en_US">      <meta name="twitter:title" content="Remote, Mouse and Keyboard App - App Store"> <meta name="twitter:description" content="Download Remote, Mouse and Keyboard by Remote Sunrise LTD on the App Store. See screenshots, ratings and reviews, user tips, and more a
31:pps like Remote, Mouse…"> <meta name="twitter:site" content="@AppStore"> <meta name="twitter:image" content="https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/b0/7b/57/b07b577c-8bef-77b7-699b-df9b8f3da6f0/Placeholder.mill/1200x630wa.jpg"> <
31:meta name="twitter:image:alt" content="Remote, Mouse and Keyboard on the App Store">    <script id="organization" type="application/ld+json">{"@context":"https://schema.org","@id":"https://apps.apple.com/#organization","@type":"Organization","name":"App Store","
31:url":"https://apps.apple.com","logo":"https://apps.apple.com/assets/app-store.png","sameAs":["https://www.wikidata.org/wiki/Q368215","https://twitter.com/AppStore","https://www.instagram.com/appstore/","https://www.facebook.com/appstore/"],"parentOrganizati
33:                    {"@context":"https://schema.org","@type":"SoftwareApplication","name":"Remote, Mouse and Keyboard","description":"Remote, Mouse & Keyboard\n\nControl more from one app - now on iPhone, iPad, and Mac.\n\nRemote, Mouse & Keyboard turns your Apple devices into a simple, powerful 
33:es include Sony, TCL, Philips, and Xiaomi - just a few of the brands that use the platform.\n\n- Navigate with a smooth touchpad\n- Control volume, playback, and media\n- Type searches and passwords with the keyboard\n- Launch Apple TV apps quickly\n- Keep one remote ready across your devices\n\nOlder Apple
33:time PIN entry using a physical remote.\n\nMac and PC Control\n\nControl your computer over Wi-Fi with a remote, mouse, keyboard, and custom panels built for the apps you use.\n\n- Use your device as a wireless mouse and keyboard\n- Adjust volume, playback, and tracks\n- View your computer screen live\n- Ta
33:ke screenshots remotely\n- Launch or quit apps, open menus, and run shortcuts\n- Create custom panels and automation scripts\n- Schedule actions with timers\n\nRequires the free helper app 
33:'ll Love It\n\n- One app for iPhone, iPad, and Mac\n- Remote control for TVs, streamers, Apple TV, Mac, PC, and iPad\n- Touchpad, keyboard, media controls, shortcuts, and automation\n- Custom control panels for apps, websites, and workflows\n- Secure Wi-Fi and Bluetooth connections\n\nSystem Requirements\n\
33:or later with helper app\n- iPad control: Bluetooth connection\n\nIn-App Purchases and Subscriptions\n\nRemote, Mouse & Keyboard offers optional in-app purchases and subscriptions to unlock premium features, customization, and advanced automation.\nPayment will be charged to your Apple ID account at confirm
33:newal within 24 hours before the end of the current period.\nYou can manage or cancel subscriptions anytime in your App Store account settings.\n\nPrivacy Policy: https://rs.ltd/privacy\nTerms of Use: https://rs.ltd/terms\n\nTake Control\n\nOne app. All your screens. Ready on iPhone, iPad, and Mac.","ima
33:"Requires iOS 17.0 and watchOS 10.0 or later. Compatible with iPhone, iPad, and iPod touch.","offers":{"@type":"Offer","price":0,"priceCurrency":"USD"},"applicationCategory":"UtilitiesApplication","aggregateRating":{"@type":"AggregateRating","ratingValue":4.5,"reviewCount":14379,"bestRating":"5","worstRa
37:ties","item":"https://apps.apple.com/us/iphone/charts/6002"},{"@type":"ListItem","position":3,"name":"Remote, Mouse and Keyboard","item":"https://apps.apple.com/us/app/remote-mouse-and-keyboard/id629019487"}]}
47:ss="navigation__header svelte-1csai9m"><div slot="logo" class="platform-selector-container svelte-qimv3m"><span id="app-store-icon-container" class="app-store-icon-container svelte-qimv3m" role="img" aria-label="App Store"><svg xmlns="http://www.w3.org/2000/svg" width="121" height="21" viewBox="0 0 121 2
47:__text-field" aria-hidden class="search-input__label svelte-hxuzp4">Search</label> <input aria-autocomplete="list" aria-multiline="false" aria-controls="search-suggestions" spellcheck="false" autocomplete="off" autocorrect="off" autocapitalize="off" type="search" inputmode="search" class="search-input__t
47:="navigation-item"> <a href="https://apps.apple.com/us/iphone/today" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/today" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> 
47:="navigation-item"> <a href="https://apps.apple.com/us/iphone/games" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/games" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> 
47:d="navigation-item"> <a href="https://apps.apple.com/us/iphone/apps" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/apps" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> <
47:"navigation-item"> <a href="https://apps.apple.com/us/iphone/arcade" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/arcade" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv">
55:pacity: 1;"></picture> </div> </div></div></div> <section class="svelte-kps97o"> <h1 class="svelte-kps97o"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 3);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Remote, Mouse and Keyboard</span>
55:kps97o">for Apple TV, Mac, PC and iPad</p>  <p class="attributes svelte-kps97o">Free · In‑App Purchases</p> <div class="buttons-container svelte-kps97o">  <button aria-label="Share" class="svelte-1hg02ca  with-label">   <svg viewBox="0 0 86.639 110.16" aria-hidden="true"><path d="M15.318 110.16H71.32c10.2
55:933 0 1.98-.394 2.684-1.16l7.412-7.868 3.282-3.5-.321 7.351V68.11c0 2.07 1.803 3.822 3.875 3.822"></path></svg> Share </button></div></section></div></div> </section>   <section id="informationRibbon" data-test-id="shelf-wrapper" class="shelf svelte-1svznay   margin-top padding-top"> <div class="inforibbo
61:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
61:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-ProductBadge shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="she
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">14K Ratings</span> </div></div> <
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Age Rating</span> </div></div> <d
61:iv class="badge-dd svelte-qmqa7g" role="definition"><span class="svelte-km1qy2">4+</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Years</span></sp
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Category</span> </div></div> <div
65:" decoding="async" width="48" height="48" fetchpriority="auto" style="opacity: 1;"></picture> </div></div>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Utilities</span>
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Developer</span> </div></div> <di
65:.9-16.665-17.9-9.345 0-16.769 8.057-16.717 17.9.052 10.445 7.372 18.202 16.717 18.253"></path></svg></div>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Remote Sunrise L
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Language</span> </div></div> <div
65: class="badge-dd svelte-qmqa7g" role="definition"><span class="text-container svelte-qmqa7g">EN</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">+ 32 More</span>
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Size</span> </div></div> <div cla
65:ss="badge-dd svelte-qmqa7g" role="definition"><span class="text-container svelte-qmqa7g">148.3</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">MB</span></span>
65: </div></div></div></div></a> </div></li> </ul> <button aria-label="Next Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--right svelte-133ytgj" data-testid="shelf-button-right" style="--offset: 0px;"><svg xmlns="http://www.w3.org/2000/svg" viewBox=
65:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button></div> </section> </div></div> </section> <section id="product_media_phone_" data-test-id="shelf-wrapper" aria-label="iPhone App Previews and Screenshots" class="shelf svelte-1svz
67:            --grid-type: ScreenshotPhone;
71:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
71:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-ScreenshotPhone shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="
71:x" data-test-id="shelf-grid-list-item-0" data-index="0" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
75:x" data-test-id="shelf-grid-list-item-1" data-index="1" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
79:x" data-test-id="shelf-grid-list-item-2" data-index="2" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
83:x" data-test-id="shelf-grid-list-item-3" data-index="3" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
87:x" data-test-id="shelf-grid-list-item-4" data-index="4" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
91:x" data-test-id="shelf-grid-list-item-5" data-index="5" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
95:t-item svelte-13b6ljx placeholder" data-test-id="shelf-grid-list-item-9" data-index="9" aria-hidden="true"></li> </ul> <button aria-label="Next Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--right svelte-133ytgj" data-testid="shelf-button-right" style="--offset: 0px;"><svg xmlns="
95:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button></div> </section> </div>  </section> <div class="expanded-media svelte-j9g7ud"><button class="expanded-media-header svelte-j9g7ud"><div class="all-platforms svelte-j9g7ud"><div cl
95:0-4.496 1.958-4.496 4.496 0 1.254.508 2.32 1.326 3.15l37.822 38.673c.891.953 1.99 1.42 3.275 1.42"></path></svg></div></button> </div> <div class="divider svelte-j9g7ud"></div> <section data-test-id="shelf-wrapper" class="shelf svelte-1svznay centered   padding-top padding-bottom"> <p class="svelte-158dia
95:6"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 5);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto" class="svelte-15
97:Remote, Mouse &amp; Keyboard
101:Remote, Mouse &amp; Keyboard turns your Apple devices into a simple, powerful remote for TVs, streaming devices, Apple TV, Mac, Windows PC, and iPad. Use it from the couch, at your desk, during a presentation
109:- Navigate with a smooth touchpad
111:- Type searches and passwords with the keyboard
119:Control your computer over Wi-Fi with a remote, mouse, keyboard, and custom panels built for the apps you use.
121:- Use your device as a wireless mouse and keyboard
123:- View your computer screen live
124:- Take screenshots remotely
143:- Touchpad, keyboard, media controls, shortcuts, and automation
159:Remote, Mouse &amp; Keyboard offers optional in-app purchases and subscriptions to unlock premium features, customization, and advanced automation.
163:You can manage or cancel subscriptions anytime in your App Store account settings.
170:One app. All your screens. Ready on iPhone, iPad, and Mac.<!-- HTML_TAG_END --></span></span> </div> <button class="svelte-158dia6">more</button></p> </section> <section id="productRatings" data-test-id="shelf-wrapper" aria-label="Ratings &amp; Reviews" class="shelf svelte-1svznay    pad
170:ding-top">  <div class="title-action-wrapper svelte-1oivr99">  <a aria-label="Ratings &amp; Reviews" href="https://apps.apple.com/us/app/629019487?see-all=reviews&amp;platform=iphone" data-test-id="internal-link" class="svelte-jrkm1h"><div class="link-contents svelte-1oivr99"><
170:h2 class="shelf-title svelte-1oivr99" data-test-id="shelf-title">Ratings &amp; Reviews</h2> <span class="chevron-container svelte-1oivr99" data-test-id="shelf-see-all-chevron" aria-hidden="true">   <svg viewBox="0 0 51.108 87.687" aria-hidden="false"><path d="M51.1
170:">  <div role="text" class="numbers__star-graph__row row-0 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
170:v>  <div role="text" class="numbers__star-graph__row row-1 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
170:v>  <div role="text" class="numbers__star-graph__row row-2 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
170:v>  <div role="text" class="numbers__star-graph__row row-3 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
170:v>  <div role="text" class="numbers__star-graph__row row-4 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.other.one**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
170:%" data-testid="star-row-1"></div></div> </div></div></div> </div> </div> </li> </ul> </section> <section id="allProductReviews" data-test-id="shelf-wrapper" class="shelf svelte-1svznay    padding-top padding-bottom">   <div class="horizontal-shelf svelte-1jffhsr" data-test-id="horizontal-shelf"><section 
176:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
176:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-A shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="shelf-item-lis
176:0" data-index="0" aria-hidden="true"><div class="svelte-13b6ljx"><div class="container svelte-1b79zq6" aria-labelledby="review-9790120349-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div class="multiline-clamp svelte-1r39353" style="--mc-line
176:Clamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><h3 id="review-9790120349-title" class="title svelte-1b79zq6">Great app!</h3></span> </div> <div style="display: contents; --fill-color:var(--systemOrange); --star-size:12px;"><ol class="stars s
176:909 3.763l14.352 10.321-5.617 16.718c-.672 1.962-.43 3.333.672 4.166"></path></svg> </li> </ol></div></div> <div class="review-header svelte-1b79zq6"><time class="date svelte-1b79zq6" datetime="2023-04-05T16:30:39.000Z">04/05/2023</time>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: 
176:var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span class="author svelte-1b79zq6">Aimes93</span></span> </div></div></div> <div class="content svelte-1b79zq6">  <div class="truncate-wrapper sve
176:e the app for and its really great. I honestly only hoped for something that worked like a mouse so i could control the screen from my computer even though it would be difficult since its a bit far away for me to see the mouse on the screen. This app also has a keyboard function and a nice little portion 
176:, volume up, back, play/pause, forward. And that covers what i need most of the time.My only suggestion for this little keyboard thing is that, if you happen to click over to another keyboard, sometimes im confused about getting back to the play/pause button, which is what i use most of the time. But if i c
176:me  symbol only. And my brain doesnt think to click on that symbol because thats not what i want, i want the play/pause button. It’s quite difficult to describe without showing the app. I definitely recommend this app though! Very helpful!<!-- HTML_TAG_END --></p> </div>  </div></div>  <dialog data-testid
176:ia-hidden="true"><div data-testid="content-modal" class="content-modal-container svelte-1ih6d3u" dir="auto"><div class="button-container svelte-1ih6d3u"><button data-testid="content-modal-close-button" class="close-button svelte-1ih6d3u" type="button" aria-label="Close"><svg width="18" height="18" aria-hi
176:dden="true" viewBox="0 0 18 18" data-testid="content-modal-close-button-svg"><path d="M1.2 18C.6 18 0 17.5 0 16.8c0-.4.1-.6.4-.8l7-7-7-7c-.3-.2-.4-.5-.4-.8C0 .5.6 0 1.2 0c.3 0 .6.1.8.3l7 7 7-7c.2-.2.5-.3.8-.3.6 0 1.2.5 1.2 1.2 0 .3-.1.6-.4.8l-7 7 7 7c
176:.2.2.4.5.4.8 0 .7-.6 1.2-1.2 1.2-.3 0-.6-.1-.8-.3l-7-7-7 7c-.2.1-.5.3-.8.3"></path></svg></button> </div> <div class="header-container svelte-1ih6d3u"><h1 data-testid="content-modal-title" class="title svelte-1ih6d3u">Great app!</h1> </div> <div class="content-container svelte
176:-1ih6d3u"><div class="container svelte-1b79zq6 is-detail-view" aria-labelledby="review-9790120349-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div style="display: contents; --fill-color:var(--systemOran
176:909 3.763l14.352 10.321-5.617 16.718c-.672 1.962-.43 3.333.672 4.166"></path></svg> </li> </ol></div></div> <div class="review-header svelte-1b79zq6"><time class="date svelte-1b79zq6" datetime="2023-04-05T16:30:39.000Z">04/05/2023</time>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: 
docs/research/id6740011610.html
31:        <title>‎Control‎ - Mac Remote Control App - App Store</title><!-- HEAD_svelte-h7hqm6_START --><meta name="version" content="2640.6.0-external"><!-- HEAD_svelte-h7hqm6_END --><!-- HEAD_svelte-1frznod_START --><link rel="preconnect" href="//www.apple.com/wss/fonts" crossorigin="anonymous"><link
31:-c6sxrk_START -->   <meta name="description" content="Download Control‎ - Mac Remote Control by Ryan Whitney on the App Store. See screenshots, ratings and reviews, user tips, and more apps like Control‎ - Mac…">  <link rel="canonical" href="https://apps.apple.com/us/app/control-mac-remote-control/id6740
31:011610">        <meta name="apple:title" content="Control‎ - Mac Remote Control App - App Store"> <meta name="apple:description" content="Download Control‎ - Mac Remote Control by Ryan Whitney on the App Store. See screenshots, ratings and reviews, user tips, and more apps l
31:ike Control‎ - Mac…">   <meta property="og:title" content="Control‎ - Mac Remote Control App - App Store"> <meta property="og:description" content="Download Control‎ - Mac Remote Control by Ryan Whitney on the App Store. See screenshots, ratings and reviews, user tips, and more apps 
31:like Control‎ - Mac…"> <meta property="og:site_name" content="App Store"> <meta property="og:url" content="https://apps.apple.com/us/app/control-mac-remote-control/id6740011610"> <meta property="og:image" content="https://is1-ssl.mzstatic.com/image/th
31:8d029/Placeholder.mill/1200x630wa.jpg"> <meta property="og:image:alt" content="Control‎ - Mac Remote Control on the App Store"> <meta property="og:image:width" content="1200"> <meta property="og:image:height" content="630"> <meta property="og:image:type" content="image/jpg">  <meta property="og:locale" c
31:ontent="en_US">      <meta name="twitter:title" content="Control‎ - Mac Remote Control App - App Store"> <meta name="twitter:description" content="Download Control‎ - Mac Remote Control by Ryan Whitney on the App Store. See screenshots, ratings and reviews, user tips, and more apps
31: like Control‎ - Mac…"> <meta name="twitter:site" content="@AppStore"> <meta name="twitter:image" content="https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/1e/6d/51/1e6d5143-bf0a-585a-fc3f-5b55e858d029/Placeholder.mill/1200x630wa.jpg"> <
31:meta name="twitter:image:alt" content="Control‎ - Mac Remote Control on the App Store">    <script id="organization" type="application/ld+json">{"@context":"https://schema.org","@id":"https://apps.apple.com/#organization","@type":"Organization","name":"App Store","
31:url":"https://apps.apple.com","logo":"https://apps.apple.com/assets/app-store.png","sameAs":["https://www.wikidata.org/wiki/Q368215","https://twitter.com/AppStore","https://www.instagram.com/appstore/","https://www.facebook.com/appstore/"],"parentOrganizati
33:our local network, so you never have to install or run a companion app.\n\n【NEW】Control any app, video, or website with Keyboard controls. Re-arrange your keypad and add the commands (and shortcuts!) that are useful to you. \n\nAdditionally, Control always supports system-level volume controls and *direct* 
33:,"operatingSystem":"Requires iOS 17 or later. Compatible with iPhone, iPad, and iPod touch.","offers":{"@type":"Offer","price":0,"priceCurrency":"USD"},"applicationCategory":"UtilitiesApplication","aggregateRating":{"@type":"AggregateRating","ratingValue":5,"reviewCount":5,"bestRating":"5","worstRating":
47:ss="navigation__header svelte-1csai9m"><div slot="logo" class="platform-selector-container svelte-qimv3m"><span id="app-store-icon-container" class="app-store-icon-container svelte-qimv3m" role="img" aria-label="App Store"><svg xmlns="http://www.w3.org/2000/svg" width="121" height="21" viewBox="0 0 121 2
47:__text-field" aria-hidden class="search-input__label svelte-hxuzp4">Search</label> <input aria-autocomplete="list" aria-multiline="false" aria-controls="search-suggestions" spellcheck="false" autocomplete="off" autocorrect="off" autocapitalize="off" type="search" inputmode="search" class="search-input__t
47:="navigation-item"> <a href="https://apps.apple.com/us/iphone/today" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/today" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> 
47:="navigation-item"> <a href="https://apps.apple.com/us/iphone/games" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/games" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> 
47:d="navigation-item"> <a href="https://apps.apple.com/us/iphone/apps" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/apps" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> <
47:"navigation-item"> <a href="https://apps.apple.com/us/iphone/arcade" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/arcade" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv">
55:pacity: 1;"></picture> </div> </div></div></div> <section class="svelte-kps97o"> <h1 class="svelte-kps97o"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 3);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Control‎ - Mac Remote Control</sp
55:rol Mac Apps</p>  <p class="attributes svelte-kps97o">Free · Designed for iPad. Not verified for macOS.</p> <div class="buttons-container svelte-kps97o">  <button aria-label="Share" class="svelte-1hg02ca  with-label">   <svg viewBox="0 0 86.639 110.16" aria-hidden="true"><path d="M15.318 110.16H71.32c10.2
55:933 0 1.98-.394 2.684-1.16l7.412-7.868 3.282-3.5-.321 7.351V68.11c0 2.07 1.803 3.822 3.875 3.822"></path></svg> Share </button></div></section></div></div> </section>   <section id="informationRibbon" data-test-id="shelf-wrapper" class="shelf svelte-1svznay   margin-top padding-top"> <div class="inforibbo
61:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
61:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-ProductBadge shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="she
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">5 Ratings</span> </div></div> <di
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Age Rating</span> </div></div> <d
61:iv class="badge-dd svelte-qmqa7g" role="definition"><span class="svelte-km1qy2">4+</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Years</span></sp
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Category</span> </div></div> <div
65:" decoding="async" width="48" height="48" fetchpriority="auto" style="opacity: 1;"></picture> </div></div>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Utilities</span>
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Developer</span> </div></div> <di
65:.9-16.665-17.9-9.345 0-16.769 8.057-16.717 17.9.052 10.445 7.372 18.202 16.717 18.253"></path></svg></div>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Ryan Whitney</sp
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Language</span> </div></div> <div
65: class="badge-dd svelte-qmqa7g" role="definition"><span class="text-container svelte-qmqa7g">EN</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">English</span></
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Size</span> </div></div> <div cla
65:ss="badge-dd svelte-qmqa7g" role="definition"><span class="text-container svelte-qmqa7g">10.5</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">MB</span></span>
65: </div></div></div></div></a> </div></li> </ul> <button aria-label="Next Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--right svelte-133ytgj" data-testid="shelf-button-right" style="--offset: 0px;"><svg xmlns="http://www.w3.org/2000/svg" viewBox=
65:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button></div> </section> </div></div> </section> <section id="product_media_phone_" data-test-id="shelf-wrapper" aria-label="iPhone App Previews and Screenshots" class="shelf svelte-1svz
67:            --grid-type: ScreenshotPhone;
71:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
71:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-ScreenshotPhone shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="
71:x" data-test-id="shelf-grid-list-item-0" data-index="0" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
75:x" data-test-id="shelf-grid-list-item-1" data-index="1" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
79:x" data-test-id="shelf-grid-list-item-2" data-index="2" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
83:x" data-test-id="shelf-grid-list-item-3" data-index="3" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
87:x" data-test-id="shelf-grid-list-item-4" data-index="4" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
91:ync" width="230" height="498" fetchpriority="auto" style="opacity: 1;"></picture> </div></div></div> </div></li> </ul> <button aria-label="Next Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--right svelte-133ytgj" data-testid="shelf-button-right" style="--offset: 0px;"><svg xmlns="
91:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button></div> </section> </div>  </section> <div class="expanded-media svelte-j9g7ud"><button class="expanded-media-header svelte-j9g7ud"><div class="all-platforms svelte-j9g7ud"><div cl
91:0-4.496 1.958-4.496 4.496 0 1.254.508 2.32 1.326 3.15l37.822 38.673c.891.953 1.99 1.42 3.275 1.42"></path></svg></div></button> </div> <div class="divider svelte-j9g7ud"></div> <section data-test-id="shelf-wrapper" class="shelf svelte-1svznay centered   padding-top padding-bottom"> <p class="svelte-158dia
91:6"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 5);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto" class="svelte-15
93:【NEW】Control any app, video, or website with Keyboard controls. Re-arrange your keypad and add the commands (and shortcuts!) that are useful to you. 
111:Powered by AppleScript.<!-- HTML_TAG_END --></span></span> </div> <button class="svelte-158dia6">more</button></p> </section> <section id="productRatings" data-test-id="shelf-wrapper" aria-label="Ratings &amp; Reviews" class="shelf svelte-1svznay    padding-top">  <div class="title-action
111:-wrapper svelte-1oivr99">  <a aria-label="Ratings &amp; Reviews" href="https://apps.apple.com/us/app/6740011610?see-all=reviews&amp;platform=iphone" data-test-id="internal-link" class="svelte-jrkm1h"><div class="link-contents svelte-1oivr99"><h2 class="shelf-title svelte-1oivr99" data-test-id="shelf-title
111:">Ratings &amp; Reviews</h2> <span class="chevron-container svelte-1oivr99" data-test-id="shelf-see-all-chevron" aria-hidden="true">   <svg viewBox="0 0 51.108 87.687" aria-hidden="false"><path d="M51.1
111:">  <div role="text" class="numbers__star-graph__row row-0 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
111:v>  <div role="text" class="numbers__star-graph__row row-1 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
111:v>  <div role="text" class="numbers__star-graph__row row-2 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
111:v>  <div role="text" class="numbers__star-graph__row row-3 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.one.other**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
111:v>  <div role="text" class="numbers__star-graph__row row-4 svelte-z92vmb" aria-label="**ASE.Web.Platform.Shared.Ratings.Review.StarsAria.other.one**"> <div class="numbers__star-graph__row__stars svelte-z92vmb"> <div class="star"><svg class="icon" viewBox="0 0 64 64"><path d="M13.559 60.051c1.102.86 2.5.56
111:%" data-testid="star-row-1"></div></div> </div></div></div> </div> </div> </li> </ul> </section> <section id="allProductReviews" data-test-id="shelf-wrapper" class="shelf svelte-1svznay    padding-top padding-bottom">   <div class="horizontal-shelf svelte-1jffhsr" data-test-id="horizontal-shelf"><section 
117:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
117:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-A shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="shelf-item-lis
117:0" data-index="0" aria-hidden="true"><div class="svelte-13b6ljx"><div class="container svelte-1b79zq6" aria-labelledby="review-14371092527-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div class="multiline-clamp svelte-1r39353" style="--mc-lin
117:eClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><h3 id="review-14371092527-title" class="title svelte-1b79zq6">Safari Web Media control finally here!</h3></span> </div> <div style="display: contents; --fill-color:var(--systemOrange); --star-s
117:909 3.763l14.352 10.321-5.617 16.718c-.672 1.962-.43 3.333.672 4.166"></path></svg> </li> </ol></div></div> <div class="review-header svelte-1b79zq6"><time class="date svelte-1b79zq6" datetime="2026-07-31T15:46:32.000Z">Jul 31</time>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(
117:--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span class="author svelte-1b79zq6">Nate Tees</span></span> </div></div></div> <div class="content svelte-1b79zq6">  <div class="truncate-wrapper s
117:ot supported at the beginning. However, I want to give a big shout-out to the developer for being very responsive to my review and adding a new update to control media playing on Safari rather than just apps on the Mac.I tested it with a video playing on the web and it worked. I do want to note, though, t
117:le="--lines: 1; --line-height: var(--lineHeight, 16); --link-length: 4;"><!-- HTML_TAG_START -->Thanks for the positive review despite it not working as you'd hoped. I'm just seeing this now, but if you're interested, I'd love to know more about what you were trying to get working in Safari. Feel free to 
117:reach out via the support/feedback buttons in app, or at console-orbit1a@icloud.com.Best,RyanUpdate 07/26 - Thanks for the details. If you’re ever interested in trying again, I’ve just released an update that features uni
117:versal keyboard-based controls. So anything in Safari that you could control with a keyboard, you can now control from afar with Control. It works on most websites/videos I’ve tried. Cheers, Ryan.<!-- HTML_TAG_END --></p> </div> </div></div></div>  <dialog data-testid="di
117:ia-hidden="true"><div data-testid="content-modal" class="content-modal-container svelte-1ih6d3u" dir="auto"><div class="button-container svelte-1ih6d3u"><button data-testid="content-modal-close-button" class="close-button svelte-1ih6d3u" type="button" aria-label="Close"><svg width="18" height="18" aria-hi
117:dden="true" viewBox="0 0 18 18" data-testid="content-modal-close-button-svg"><path d="M1.2 18C.6 18 0 17.5 0 16.8c0-.4.1-.6.4-.8l7-7-7-7c-.3-.2-.4-.5-.4-.8C0 .5.6 0 1.2 0c.3 0 .6.1.8.3l7 7 7-7c.2-.2.5-.3.8-.3.6 0 1.2.5 1.2 1.2 0 .3-.1.6-.4.8l-7 7 7 7c
117:.2.2.4.5.4.8 0 .7-.6 1.2-1.2 1.2-.3 0-.6-.1-.8-.3l-7-7-7 7c-.2.1-.5.3-.8.3"></path></svg></button> </div> <div class="header-container svelte-1ih6d3u"><h1 data-testid="content-modal-title" class="title svelte-1ih6d3u">Safari Web Media control finally here!</h1> </div> <div cla
117:ss="content-container svelte-1ih6d3u"><div class="container svelte-1b79zq6 is-detail-view" aria-labelledby="review-14371092527-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div style="display: contents; --fill-color:var(--systemOra
117:909 3.763l14.352 10.321-5.617 16.718c-.672 1.962-.43 3.333.672 4.166"></path></svg> </li> </ol></div></div> <div class="review-header svelte-1b79zq6"><time class="date svelte-1b79zq6" datetime="2026-07-31T15:46:32.000Z">Jul 31</time>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(
117:--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span class="author svelte-1b79zq6">Nate Tees</span></span> </div></div></div> <p><!-- HTML_TAG_START -->I want to give a huge shout-out to the dev
117:ot supported at the beginning. However, I want to give a big shout-out to the developer for being very responsive to my review and adding a new update to control media playing on Safari rather than just apps on the Mac.I tested it with a video playing on the web and it worked. I do want to note, though, t
117: svelte-1b79zq6" datetime="2026-07-27T00:40:48.000Z">Jul 27</time></div> <!-- HTML_TAG_START -->Thanks for the positive review despite it not working as you'd hoped. I'm just seeing this now, but if you're interested, I'd love to know more about what you were trying to get working in Safari. Feel free to 
117:reach out via the support/feedback buttons in app, or at console-orbit1a@icloud.com.Best,RyanUpdate 07/26 - Thanks for the details. If you’re ever interested in trying again, I’ve just released an update that features uni
117:versal keyboard-based controls. So anything in Safari that you could control with a keyboard, you can now control from afar with Control. It works on most websites/videos I’ve tried. Cheers, Ryan.<!-- HTML_TAG_END --></div></p></div> </div> </div> </dialog> </div></li>   
117:1" data-index="1" aria-hidden="true"><div class="svelte-13b6ljx"><div class="container svelte-1b79zq6" aria-labelledby="review-12448454507-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div class="multiline-clamp svelte-1r39353" style="--mc-lin
117:eClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><h3 id="review-12448454507-title" class="title svelte-1b79zq6">Just what I needed</h3></span> </div> <div style="display: contents; --fill-color:var(--systemOrange); --star-size:12px;"><ol class
117:909 3.763l14.352 10.321-5.617 16.718c-.672 1.962-.43 3.333.672 4.166"></path></svg> </li> </ol></div></div> <div class="review-header svelte-1b79zq6"><time class="date svelte-1b79zq6" datetime="2025-03-22T00:21:41.000Z">03/22/2025</time>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: 
117:var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span class="author svelte-1b79zq6">adamarice</span></span> </div></div></div> <div class="content svelte-1b79zq6">  <div class="truncate-wrapper s
117:ia-hidden="true"><div data-testid="content-modal" class="content-modal-container svelte-1ih6d3u" dir="auto"><div class="button-container svelte-1ih6d3u"><button data-testid="content-modal-close-button" class="close-button svelte-1ih6d3u" type="button" aria-label="Close"><svg width="18" height="18" aria-hi
117:dden="true" viewBox="0 0 18 18" data-testid="content-modal-close-button-svg"><path d="M1.2 18C.6 18 0 17.5 0 16.8c0-.4.1-.6.4-.8l7-7-7-7c-.3-.2-.4-.5-.4-.8C0 .5.6 0 1.2 0c.3 0 .6.1.8.3l7 7 7-7c.2-.2.5-.3.8-.3.6 0 1.2.5 1.2 1.2 0 .3-.1.6-.4.8l-7 7 7 7c
117:.2.2.4.5.4.8 0 .7-.6 1.2-1.2 1.2-.3 0-.6-.1-.8-.3l-7-7-7 7c-.2.1-.5.3-.8.3"></path></svg></button> </div> <div class="header-container svelte-1ih6d3u"><h1 data-testid="content-modal-title" class="title svelte-1ih6d3u">Just what I needed</h1> </div> <div class="content-containe
117:r svelte-1ih6d3u"><div class="container svelte-1b79zq6 is-detail-view" aria-labelledby="review-12448454507-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div style="display: contents; --fill-color:var(--systemOra
117:909 3.763l14.352 10.321-5.617 16.718c-.672 1.962-.43 3.333.672 4.166"></path></svg> </li> </ol></div></div> <div class="review-header svelte-1b79zq6"><time class="date svelte-1b79zq6" datetime="2025-03-22T00:21:41.000Z">03/22/2025</time>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: 
117:var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span class="author svelte-1b79zq6">adamarice</span></span> </div></div></div> <p><!-- HTML_TAG_START -->I’ve been looking for this solution foreve
117:2" data-index="2" aria-hidden="true"><div class="svelte-13b6ljx"><div class="container svelte-1b79zq6" aria-labelledby="review-12452406044-title" dir="ltr"><div class="header svelte-1b79zq6"><div class="title-and-rating-container svelte-1b79zq6"> <div class="multiline-clamp svelte-1r39353" style="--mc-lin
117:eClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><h3 id="review-12452406044-title" class="title svelte-1b79zq6">Very helpful</h3></span> </div> <div style="display: contents; --fill-color:var(--systemOrange); --star-size:12px;"><ol class="star
docs/research/id6790185433.html
31:        <title>‎TouchNow Remote App - App Store</title><!-- HEAD_svelte-h7hqm6_START --><meta name="version" content="2640.6.0-external"><!-- HEAD_svelte-h7hqm6_END --><!-- HEAD_svelte-1frznod_START --><link rel="preconnect" href="//www.apple.com/wss/fonts" crossorigin="anonymous"><link
31:><!-- HEAD_svelte-c6sxrk_START -->   <meta name="description" content="Download TouchNow Remote by Po hin Ma on the App Store. See screenshots, ratings and reviews, user tips, and more apps like TouchNow Remote.">  <link rel="canonical" href="https://apps.apple.com/us/app/touchnow-remote/id6790185433">  
31:      <meta name="apple:title" content="TouchNow Remote App - App Store"> <meta name="apple:description" content="Download TouchNow Remote by Po hin Ma on the App Store. See screenshots, ratings and reviews, user tips, and more apps like TouchNow Remo
31:te.">   <meta property="og:title" content="TouchNow Remote App - App Store"> <meta property="og:description" content="Download TouchNow Remote by Po hin Ma on the App Store. See screenshots, ratings and reviews, user tips, and more apps like TouchNow Rem
31:ote."> <meta property="og:site_name" content="App Store"> <meta property="og:url" content="https://apps.apple.com/us/app/touchnow-remote/id6790185433"> <meta property="og:image" content="https://is1-ssl.mzstatic.com/image/thumb/PurpleS
31:6-060c-ef1c00214c43/Placeholder.mill/1200x630wa.jpg"> <meta property="og:image:alt" content="TouchNow Remote on the App Store"> <meta property="og:image:width" content="1200"> <meta property="og:image:height" content="630"> <meta property="og:image:type" content="image/jpg">  <meta property="og:locale" c
31:ontent="en_US">      <meta name="twitter:title" content="TouchNow Remote App - App Store"> <meta name="twitter:description" content="Download TouchNow Remote by Po hin Ma on the App Store. See screenshots, ratings and reviews, user tips, and more apps like TouchNow Re
31:mote."> <meta name="twitter:site" content="@AppStore"> <meta name="twitter:image" content="https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/5f/d8/6e/5fd86e69-3316-5306-060c-ef1c00214c43/Placeholder.mill/1200x630wa.jpg"> <
31:meta name="twitter:image:alt" content="TouchNow Remote on the App Store">    <script id="organization" type="application/ld+json">{"@context":"https://schema.org","@id":"https://apps.apple.com/#organization","@type":"Organization","name":"App Store","
31:url":"https://apps.apple.com","logo":"https://apps.apple.com/assets/app-store.png","sameAs":["https://www.wikidata.org/wiki/Q368215","https://twitter.com/AppStore","https://www.instagram.com/appstore/","https://www.facebook.com/appstore/"],"parentOrganizati
33:or iPad and control it with touch — play Mac games, work remotely, or fix a family member's computer.\n\nA FULL MACBOOK KEYBOARD\nEsc, F1–F12, arrow keys, ⌘⌥⌃⇧ combinations and caps lock. The iOS keyboard can't send a single one of these, and they're exactly what you need when driving a Mac. Modifiers are s
33:ticky, so combos work one-handed.\n\nTHREE CONTROL MODES\n• Game mode: fully customizable virtual gamepad + physical controller support\n• Trackpad mode: the whole screen becomes a precise trackpad, with a cursor loupe\n• Direct touch: tap exactly where you want, zero learning curve\n\nBUILT FOR PLAY\n• Pe
33:on 5 GHz Wi-Fi\n• 1080p 60fps streaming, HEVC encoding, adaptive jitter buffer\n• Auto-reconnect, keys never get stuck, controllers switch in automatically\n\nMORE\n• An illustrated guide on first launch, reopenable any time from Settings\n• Single-app window streaming: put just one Mac window on your phone w
33:hile the Mac screen carries on\n• Use your iPhone or iPad as a second display for your Mac — and touch it\n• Picture in Picture + Live Activity on the Lock Screen\n• Clipboard sync, audio streaming, 
33:Wake-on-LAN, multi-display switching\n\nPRIVATE BY DESIGN\n• End-to-end encrypted: peer-to-peer when possible, relayed only when a direct connection is impossible — and the relay cannot see your scr
33: Mac you want to control needs the free TouchNow Host (macOS 13 or later), from touchmac.app — it is not on the Mac App Store. Install it, scan the QR code once, and you're paired.\n\nTerms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/","image":"https://is1-ssl.mzstatic
33:operatingSystem":"Requires iOS 15.0 or later. Compatible with iPhone, iPad, and iPod touch.","offers":{"@type":"Offer","price":0,"priceCurrency":"USD"},"applicationCategory":"UtilitiesApplication","keywords":["Utilities","Productivity"],"genre":["Utilities","Productivity"],"author":{"@type":"Organization
47:ss="navigation__header svelte-1csai9m"><div slot="logo" class="platform-selector-container svelte-qimv3m"><span id="app-store-icon-container" class="app-store-icon-container svelte-qimv3m" role="img" aria-label="App Store"><svg xmlns="http://www.w3.org/2000/svg" width="121" height="21" viewBox="0 0 121 2
47:__text-field" aria-hidden class="search-input__label svelte-hxuzp4">Search</label> <input aria-autocomplete="list" aria-multiline="false" aria-controls="search-suggestions" spellcheck="false" autocomplete="off" autocorrect="off" autocapitalize="off" type="search" inputmode="search" class="search-input__t
47:="navigation-item"> <a href="https://apps.apple.com/us/iphone/today" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/today" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> 
47:="navigation-item"> <a href="https://apps.apple.com/us/iphone/games" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/games" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> 
47:d="navigation-item"> <a href="https://apps.apple.com/us/iphone/apps" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/apps" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv"> <
47:"navigation-item"> <a href="https://apps.apple.com/us/iphone/arcade" class="navigation-item__link svelte-1jq2j5b" role="button" data-testid="https://apps.apple.com/us/iphone/arcade" aria-pressed="false"><div class="navigation-item__content svelte-60ckbv"> <span class="navigation-item__icon svelte-60ckbv">
55:pacity: 1;"></picture> </div> </div></div></div> <section class="svelte-kps97o"> <h1 class="svelte-kps97o"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 3);" role="text"> <span class="multiline-clamp__text svelte-1r39353">TouchNow Remote</span> </div></h1
55:p class="attributes svelte-kps97o">Free · In‑App Purchases · Designed for iPad. Not verified for macOS.</p> <div class="buttons-container svelte-kps97o">  <button aria-label="Share" class="svelte-1hg02ca  with-label">   <svg viewBox="0 0 86.639 110.16" aria-hidden="true"><path d="M15.318 110.16H71.32c10.2
55:933 0 1.98-.394 2.684-1.16l7.412-7.868 3.282-3.5-.321 7.351V68.11c0 2.07 1.803 3.822 3.875 3.822"></path></svg> Share </button></div></section></div></div> </section>   <section id="informationRibbon" data-test-id="shelf-wrapper" class="shelf svelte-1svznay   margin-top padding-top"> <div class="inforibbo
61:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
61:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-ProductBadge shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="she
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Age Rating</span> </div></div> <d
61:iv class="badge-dd svelte-qmqa7g" role="definition"><span class="svelte-km1qy2">4+</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Years</span></sp
61:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Category</span> </div></div> <div
65:" decoding="async" width="48" height="48" fetchpriority="auto" style="opacity: 1;"></picture> </div></div>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Utilities</span>
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Developer</span> </div></div> <di
65:.9-16.665-17.9-9.345 0-16.769 8.057-16.717 17.9.052 10.445 7.372 18.202 16.717 18.253"></path></svg></div>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">Po hin Ma</span>
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Language</span> </div></div> <div
65: class="badge-dd svelte-qmqa7g" role="definition"><span class="text-container svelte-qmqa7g">EN</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">+ 9 More</span><
65:-container svelte-qmqa7g"><div class="badge svelte-qmqa7g"><div class="badge-dt svelte-qmqa7g" role="term"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353">Size</span> </div></div> <div cla
65:ss="badge-dd svelte-qmqa7g" role="definition"><span class="text-container svelte-qmqa7g">23.4</span>  <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 1);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto">MB</span></span>
65: </div></div></div></div></a> </div></li> </ul> <button aria-label="Next Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--right svelte-133ytgj" data-testid="shelf-button-right" style="--offset: 0px;"><svg xmlns="http://www.w3.org/2000/svg" viewBox=
65:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button></div> </section> </div></div> </section> <section id="product_media_phone_" data-test-id="shelf-wrapper" aria-label="iPhone App Previews and Screenshots" class="shelf svelte-1svz
67:            --grid-type: ScreenshotPhone;
71:        "> <div class="shelf-grid__body svelte-13b6ljx" data-testid="shelf-body">   <button disabled aria-label="Previous Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--left svelte-133ytgj" data-testid="shelf-button-left" style="--offset: 0px;"><
71:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button> <ul slot="shelf-content" class="shelf-grid__list shelf-grid__list--grid-type-ScreenshotPhone shelf-grid__list--grid-rows-1 svelte-13b6ljx" role="list" tabindex="-1" data-testid="
71:x" data-test-id="shelf-grid-list-item-0" data-index="0" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
75:x" data-test-id="shelf-grid-list-item-1" data-index="1" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
79:x" data-test-id="shelf-grid-list-item-2" data-index="2" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
83:x" data-test-id="shelf-grid-list-item-3" data-index="3" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
87:rcset="https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/300x650bb.webp 300w,https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/157x340bb.webp 157w,https://i
87:s1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/230x499bb.webp 230w,https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/600x1300bb.webp 600w,https://
87:is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/314x680bb.webp 314w,https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/460x998bb.webp 460w" type="im
87:rcset="https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/300x650bb-60.jpg 300w,https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/157x340bb-60.jpg 157w,https
87:://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/230x499bb-60.jpg 230w,https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/600x1300bb-60.jpg 600w,http
87:s://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/314x680bb-60.jpg 314w,https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/31/41/74/314174b5-a240-7e17-7ae2-260840de8a99/iphone-keyboard.png/460x998bb-60.jpg 460w" type
87:x" data-test-id="shelf-grid-list-item-4" data-index="4" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
91:x" data-test-id="shelf-grid-list-item-5" data-index="5" aria-hidden="true"><div class="svelte-13b6ljx"><div aria-label="Screenshot" class="svelte-1o528zw" style="--aspect-ratio: 0.4613733905579399;"><div class="artwork-container svelte-1o528zw   iphone-d74 portrait"><div data-testid="artwork-component" cl
95:t-item svelte-13b6ljx placeholder" data-test-id="shelf-grid-list-item-6" data-index="6" aria-hidden="true"></li> </ul> <button aria-label="Next Page" type="button" class="shelf-grid-nav__arrow shelf-grid-nav__arrow--right svelte-133ytgj" data-testid="shelf-button-right" style="--offset: 0px;"><svg xmlns="
95:.6 0 0 0-1.456 1.09L.675 12.774c-.301.775-.677 1.744-.677 2.495 0 .754.376 1.705.677 2.498L5.272 29.46Z"></path></svg></button></div> </section> </div>  </section> <div class="expanded-media svelte-j9g7ud"><button class="expanded-media-header svelte-j9g7ud"><div class="all-platforms svelte-j9g7ud"><div cl
95:0-4.496 1.958-4.496 4.496 0 1.254.508 2.32 1.326 3.15l37.822 38.673c.891.953 1.99 1.42 3.275 1.42"></path></svg></div></button> </div> <div class="divider svelte-j9g7ud"></div> <section data-test-id="shelf-wrapper" class="shelf svelte-1svznay centered   padding-top padding-bottom"> <p class="svelte-158dia
95:6"> <div class="multiline-clamp svelte-1r39353" style="--mc-lineClamp: var(--defaultClampOverride, 5);" role="text"> <span class="multiline-clamp__text svelte-1r39353"><span dir="auto" class="svelte-15
95:8dia6"><!-- HTML_TAG_START -->Connecting is now one step: tap the Home Screen widget, or just ask Siri. Control layouts switch automatically with whatever app is in front on your Mac.
99:A FULL MACBOOK KEYBOARD
100:Esc, F1–F12, arrow keys, ⌘⌥⌃⇧ combinations and caps lock. The iOS keyboard can't send a single one of these, and they're exactly what you need when driving a Mac. Modifiers are sticky, so combos work one-handed.
103:• Game mode: fully customizable virtual gamepad + physical controller support
104:• Trackpad mode: the whole screen becomes a precise trackpad, with a cursor loupe
110:• Auto-reconnect, keys never get stuck, controllers switch in automatically
114:• Single-app window streaming: put just one Mac window on your phone while the Mac screen carries on
116:• Picture in Picture + Live Activity on the Lock Screen
117:• Clipboard sync, audio streaming, Wake-on-LAN, multi-display switching
120:rypted: peer-to-peer when possible, relayed only when a direct connection is impossible — and the relay cannot see your screen
129: Mac you want to control needs the free TouchNow Host (macOS 13 or later), from touchmac.app — it is not on the Mac App Store. Install it, scan the QR code once, and you're paired.
131:se (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/<!-- HTML_TAG_END --></span></span> </div> <button class="svelte-158dia6">more</button></p> </section> <section id="productRatings" data-test-id="shelf-wrapper" aria-label="Ratings &amp; Reviews" class="shelf svelte-1svznay    pad
131:iv class="link-contents svelte-1oivr99"><h2 class="shelf-title svelte-1oivr99" data-test-id="shelf-title">Ratings &amp; Reviews</h2> </div></div>    <ul style="--grid-max-content-xsmall: 298px; --grid-column-gap-xsmall: 10px; --grid-row-gap-xsmall: 24px; --grid-small: 2; --grid-column-gap-small: 20px; --g
131:ass="grid svelte-7iyek8" data-test-id="grid"><li><div class="svelte-102wyj3">This app hasn’t received enough ratings or reviews to display an overview. </div> </li> </ul> </section> <section id="mostRecentVersion" data-test-id="shelf-wrapper" aria-label="What’s New" class="shelf svelte-1svznay    padding-
131:top padding-bottom"><div slot="title" class="title-container svelte-qq59rp"><button>  <div class="title-action-wrapper svelte-1oivr99">  <div class="link-contents svelte-1oivr99"><h2 class="shelf-title svelte-1oivr99" data-test-id="shelf-title">What’s New</h2> <s
131:6.55 1.796 0 3.334-.601 4.572-1.877l37.561-36.746c1.636-1.591 2.334-3.25 2.334-5.23"></path></svg></span></div></div> </button>  <dialog data-testid="dialog" class="svelte-1p01z7" id="" aria-hidden="true"><div data-testid="content-modal" class="content-modal-container svelte-1ih6d3u" dir="auto"><div class
131:="button-container svelte-1ih6d3u"><button data-testid="content-modal-close-button" class="close-button svelte-1ih6d3u" type="button" aria-label="Close"><svg width="18" height="18" aria-hidden="true" viewBox="0 0 18 18" data-testid="content-modal-close-button-svg"><path d="M1.2 18C.
131: 1.2 0 .3-.1.6-.4.8l-7 7 7 7c.2.2.4.5.4.8 0 .7-.6 1.2-1.2 1.2-.3 0-.6-.1-.8-.3l-7-7-7 7c-.2.1-.5.3-.8.3"></path></svg></button> </div> <div class="header-container svelte-1ih6d3u"><h1 data-testid="content-modal-title" class="title svelte-1ih6d3u">Version History</h1> </div> <div class="content-container s
131:class="svelte-epwvmp"><!-- HTML_TAG_START -->The in-app guide now uses the same name as the menu for the Second Display button. Plus minor improvements.<!-- HTML_TAG_END --> </span></p> <div class="metadata svelte-1t5dyc5"><span class="svelte-1t5dyc5">1.0.20</span> <time datetime="2026-09-27" class="svelt
132:- The top level is now just Pointer, Keyboard and Game Controller; everything controller-related lives under Game Controller
133:- Pointer gets a live preview: drag Cursor Size, Loupe Size or Magnification and see how it will look once connected<!-- HTML_TAG_END --> </span></p> <div class="metadata svelte-1t5dyc5"><span class="svelte-1t
133:"inner svelte-1t5dyc5"><p class="svelte-1t5dyc5">  <span class="svelte-epwvmp"><!-- HTML_TAG_START -->Laying out the on-screen controller is much easier now: lock buttons you've positioned, snap while dragging, and undo a step.
135:Before, you could only drag one button at a time, it was easy to nudge a finished one while adjusting its neighbour, and there was no way back. Now locked buttons won't move, dragging snaps to the centres of other butt
137:• Multi-select: move several at once, or align them six ways (left, right, top, bottom, centre horizontally, centre vertically)
139:- Pick a shape and the sides of the screen become the body - the same height as the picture, so the whole thing looks like one handheld
141:- Tap a button on the shell to rebind it - it shares one set of bindings with physical controllers
147:- Before you've paired, the screen follows the real order: send the install link to your Mac first, pair once it's installed
150:- A Live Activity could stay on screen after the app was closed<!-- HTML_TAG_END --> </span></p> <div class="metadata svelte-1t5dyc5"><span class="svelte-1t5dyc5">1.0.14</span> <time datetime="2026-08-17" class="svelte
150:nner svelte-1t5dyc5"><p class="svelte-1t5dyc5">  <span class="svelte-epwvmp"><!-- HTML_TAG_START -->Arranging your game controller is much easier: buttons no longer jump to your finger when you tap them, and a connected physical controller pauses while you arrange, so you can't accidentally control your Mac. 
150:Buttons and sticks now give haptic feedback.
154:  <span class="svelte-epwvmp"><!-- HTML_TAG_START -->Fixed text input occasionally failing inside games. The connecting screen is easier to read. Substantially improved VoiceOver, Dynamic Type and contrast support.<!-- HTML_TAG_END --> </span></p> <div class="metadata svelte-1t5dyc5"><span class="svelte-1

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'for f in docs/research/*.html; do echo "$f"; rg -o '"'<title>["'^<]+'"' \""'$f" | head -1; rg -o '"'\"name\":\"["'^"]+","description":"[''^"]+'"' \""'$f" | head -1 | cut -c1-12000; done' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
docs/research/id629019487.html
<title>‎Remote, Mouse and Keyboard App - App Store
"name":"Remote, Mouse and Keyboard","description":"Remote, Mouse & Keyboard\n\nControl more from one app - now on iPhone, iPad, and Mac.\n\nRemote, Mouse & Keyboard turns your Apple devices into a simple, powerful remote for TVs, streaming devices, Apple TV, Mac, Windows PC, and iPad. Use it from the couch, at your desk, during a presentation, or anywhere you want faster control.\n\nTV and Streaming Remote\n\nUse your iPhone, iPad, or Mac as a remote for supported TVs, streamers, and Apple TV.\n\nWorks with Apple TV plus supported Samsung, LG, Roku, Fire TV, Android TV, Hisense, and Vizio devices. Android TV and Google TV examples include Sony, TCL, Philips, and Xiaomi - just a few of the brands that use the platform.\n\n- Navigate with a smooth touchpad\n- Control volume, playback, and media\n- Type searches and passwords with the keyboard\n- Launch Apple TV apps quickly\n- Keep one remote ready across your devices\n\nOlder Apple TV models such as Gen 1-3 require one-time PIN entry using a physical remote.\n\nMac and PC Control\n\nControl your computer over Wi-Fi with a remote, mouse, keyboard, and custom panels built for the apps you use.\n\n- Use your device as a wireless mouse and keyboard\n- Adjust volume, playback, and tracks\n- View your computer screen live\n- Take screenshots remotely\n- Launch or quit apps, open menus, and run shortcuts\n- Create custom panels and automation scripts\n- Schedule actions with timers\n\nRequires the free helper app for Mac or Windows: https://rs.ltd/get\n\niPad Control\n\nUse your iPhone, iPad, or Mac to control another iPad over Bluetooth.\n\n- Type, navigate, and control playback\n- Adjust volume and media\n- Keep a second device useful in creative, work, or entertainment setups\n\nWhy You'll Love It\n\n- One app for iPhone, iPad, and Mac\n- Remote control for TVs, streamers, Apple TV, Mac, PC, and iPad\n- Touchpad, keyboard, media controls, shortcuts, and automation\n- Custom control panels for apps, websites, and workflows\n- Secure Wi-Fi and Bluetooth connections\n\nSystem Requirements\n\n- iPhone, iPad, or Mac\n- Supported Apple TV, Samsung, LG, Roku, Fire TV, Android TV, Hisense, and Vizio devices\n- Android TV and Google TV devices, including examples from Sony, TCL, Philips, Xiaomi, and more\n- Apple TV: all models supported\n- Mac: macOS 10.13 or later with helper app\n- Windows: Windows 7 or later with helper app\n- iPad control: Bluetooth connection\n\nIn-App Purchases and Subscriptions\n\nRemote, Mouse & Keyboard offers optional in-app purchases and subscriptions to unlock premium features, customization, and advanced automation.\nPayment will be charged to your Apple ID account at confirmation of purchase.\nSubscriptions renew automatically unless canceled at least 24 hours before the end of the current period.\nYour account will be charged for renewal within 24 hours before the end of the current period.\nYou can manage or cancel subscriptions anytime in your App Store account settings.\n\nPrivacy Policy: https://rs.ltd/privacy\nTerms of Use: https://rs.ltd/terms\n\nTake Control\n\nOne app. All your screens. Ready on iPhone, iPad, and Mac.
docs/research/id6740011610.html
<title>‎Control‎ - Mac Remote Control App - App Store
"name":"Control‎ - Mac Remote Control","description":"The simplest and fastest way to control media playback, volume, and more on your Mac. Control connects directly over your local network, so you never have to install or run a companion app.\n\n【NEW】Control any app, video, or website with Keyboard controls. Re-arrange your keypad and add the commands (and shortcuts!) that are useful to you. \n\nAdditionally, Control always supports system-level volume controls and *direct* playback controls for the following apps:\n• TV.app\n• Music.app\n• QuickTime Player\n• VLC\n• IINA\n• mpv\n• Spotify\n• Safari (experimental)\n\nNo subscriptions, no payments, no ads, no tracking. Control is privacy-first and doesn't collect any data. It connects directly across your local network, so your information never even touches the internet.\n\nNeed more Control? Send a request anytime. I'd love to make the app as useful as possible.\n\nNote: Control’s connection to your Mac is managed via built-in macOS permissions. Once accepted, Control will work forever with no additional setup. It requires being on the same network and enabling Remote Access. Some VPN clients may interfere, depending on settings.\n\nPowered by AppleScript.
docs/research/id6790185433.html
<title>‎TouchNow Remote App - App Store
"name":"TouchNow Remote","description":"Stream your Mac to your iPhone or iPad and control it with touch — play Mac games, work remotely, or fix a family member's computer.\n\nA FULL MACBOOK KEYBOARD\nEsc, F1–F12, arrow keys, ⌘⌥⌃⇧ combinations and caps lock. The iOS keyboard can't send a single one of these, and they're exactly what you need when driving a Mac. Modifiers are sticky, so combos work one-handed.\n\nTHREE CONTROL MODES\n• Game mode: fully customizable virtual gamepad + physical controller support\n• Trackpad mode: the whole screen becomes a precise trackpad, with a cursor loupe\n• Direct touch: tap exactly where you want, zero learning curve\n\nBUILT FOR PLAY\n• Peer-to-peer direct connection; median network round-trip time (RTT) about 8 ms on 5 GHz Wi-Fi\n• 1080p 60fps streaming, HEVC encoding, adaptive jitter buffer\n• Auto-reconnect, keys never get stuck, controllers switch in automatically\n\nMORE\n• An illustrated guide on first launch, reopenable any time from Settings\n• Single-app window streaming: put just one Mac window on your phone while the Mac screen carries on\n• Use your iPhone or iPad as a second display for your Mac — and touch it\n• Picture in Picture + Live Activity on the Lock Screen\n• Clipboard sync, audio streaming, Wake-on-LAN, multi-display switching\n\nPRIVATE BY DESIGN\n• End-to-end encrypted: peer-to-peer when possible, relayed only when a direct connection is impossible — and the relay cannot see your screen\n• QR / PIN encrypted pairing, end-to-end encryption, allowlist-only connections\n• While being controlled, the Mac shows a persistent red banner and keeps a full connection history\n• No account, no tracking, no cloud recording\n\nPRICING\nEverything is free forever on your local network (same Wi-Fi). The only paid item is the Remote Access subscription (monthly or yearly), needed only when you're away and want to reach your Mac. Features that are free today will never move behind the paywall.\n\nGETTING STARTED\nThe Mac you want to control needs the free TouchNow Host (macOS 13 or later), from touchmac.app — it is not on the Mac App Store. Install it, scan the QR code once, and you're paired.\n\nTerms of Use (EULA): https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
docs/research/ik_ios.html
<title>‎iKontroller App - App Store
"name":"iKontroller","description":"iKontroller transforms your iPhone and iPad into the perfect controller for your Mac.\n\nHow does iKontroller achieve this?\n\n• Touchpad\nHigh-precision touchpad with relative and absolute modes. Relative mode is used in games to move the camera around. Absolute mode is used to move your cursor around. \n\n• Left region & Right region / Combined Left & Right region\nLeft region allows you to perform the left single click, double/triple click and long press. \nRight region allows you to perform the right single click, double/triple click and long press. \n\n• Scroll region\nIt allows you to scroll vertically or horizontally.\n\n• Button\nYou can map a button to a specific key on your keyboard. Once mapped, pressing that button will trigger the corresponding key on your Mac.\n\n• Joystick\nYou can map a joystick to 4 specific keys on your keyboard. Once mapped, moving the joystick in any direction will trigger the corresponding key(s) on your Mac.\n\n• Gyrostick\nYou can map a gyrostick to 4 specific keys on your keyboard. Once mapped, tilting and rotating your device in any direction will trigger the corresponding key(s) on your Mac.\n\n\nHow does iKontroller connect to my Mac?\n• Wi-Fi network, Cellular network, USB-C cable or Lightning cable\n\n\nWhat does iKontroller require?\n• Local network permission\n• The companion app named „iKontroller Desktop“ on your Mac. App Store link: https://apps.apple.com/app/ikontroller-desktop/id6755576478?mt=12\n\n\nFor more info; visit iKontroller support: https://biskuitmarie.github.io/ikontroller-support/

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "rg -n -o 'Version [0-9.]+|>[0-9]+\\.[0-9]+(\\.[0-9]+)?</span>|What.s New.{0,2500}|Kontroller Store|grid|layout|lock|undo|multi-select|Gold|\\"'$[0-9]+'"\\.[0-9]+' docs/research/ik_ios.html | tail -n 120" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:layout
209:Gold
209:Gold
209:Gold
209:layout
209:grid
209:layout
209:lock
209:layout
209:lock
209:lock
209:lock
209:lock
209:lock
209:layout
209:layout
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:multi-select
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:Gold
209:Gold
209:lock
209:Gold
209:lock
209:Gold
209:lock
209:Gold
209:Gold
209:lock
209:Gold
209:lock
209:Gold
209:Gold
209:$0.99
209:$0.99
209:$0.99
209:Gold
209:$0.99
209:$0.99
209:Gold
209:Gold
209:lock
209:Gold
209:lock
209:Gold
209:lock
209:Gold
209:Gold
209:lock
209:Gold
209:lock
209:Gold
209:Gold
209:$14.99
209:$14.99
209:$14.99
209:Gold
209:$14.99
209:$14.99
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock
209:lock

hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc 'command -v lynx || command -v w3m || command -v links || true' in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
hook: PreToolUse
hook: PreToolUse Completed
exec
/bin/zsh -lc "nl -ba docs/PRD.md | sed -n '1,430p'" in /Users/hatim/Desktop/ferry
 succeeded in 0ms:
     1	# Ferry: product requirements
     2	
     3	| | |
     4	|---|---|
     5	| Product | Ferry, an iPhone and iPad app that controls a Mac, plus Ferry Host, the Mac app it talks to |
     6	| Owner | Hatim Alshehri |
     7	| Status | Draft v0.1, 2026-10-10, under review |
     8	| Design source | Loom's UI contract (`~/Desktop/Loom/loom-site/docs/DESIGN.md`), applied to native iOS and macOS |
     9	| Benchmark | iKontroller 2.3 (iOS app plus iKontroller Desktop for Mac) |
    10	
    11	## 1. Summary
    12	
    13	Ferry turns an iPhone or iPad into the full set of hands for a Mac: trackpad, keyboard, live screen with direct touch, media and sound, apps and windows, system actions, Mac Shortcuts, clipboard and files, and custom controller layouts for games and presentations. A small Mac app, Ferry Host, sits in the menu bar, pairs once with a code, and carries out what the phone asks.
    14	
    15	iKontroller is a layout builder for gaming-style control: touchpad, mapped buttons, joysticks and a tilt stick. Ferry matches all of that and adds the things iKontroller has no answer for: a real Mac keyboard with every key and modifier, a keyboard that opens by itself when a Mac text field is focused (the exact request in iKontroller's top review), a live screen you can touch, media and volume, app switching and launching, lock and sleep, Mac Shortcuts, clipboard, and layouts that switch on their own with the app in front.
    16	
    17	The look is Loom's: paper and deep green, Thmanyah type, the weave as texture and as the only working indicator, calm screens with one place per signal.
    18	
    19	## 2. Who it is for and the jobs
    20	
    21	1. **The couch.** The Mac is on the TV or across the room. Play, pause, volume, scrub, pick the next video, type a search.
    22	2. **The presenter.** Next slide, previous slide, black screen, see what the audience sees.
    23	3. **The desk with a second device.** Phone as an extra trackpad, macro pad or shortcut deck beside the keyboard.
    24	4. **The player.** WASD, a joystick, tilt to steer, a touchpad for camera look, on a custom layout.
    25	5. **The helper.** "Lock my Mac", "put it to sleep", "what is on the screen", "send this photo to my Mac", from another room.
    26	
    27	## 3. Competition
    28	
    29	All facts below were read from the App Store pages on 2026-10-10 (saved in `docs/research/`) and from the iKontroller Desktop 2.3 bundle installed on this Mac.
    30	
    31	| | iKontroller 2.3 | TouchNow Remote | Remote, Mouse and Keyboard | Control (Ryan Whitney) | **Ferry v1** |
    32	|---|---|---|---|---|---|
    33	| Touchpad, clicks, scroll | Yes (relative and absolute) | Yes | Yes | No | Yes, with real trackpad gestures |
    34	| Mapped buttons, joystick, tilt stick | Yes (core feature) | Game mode | Custom panels | Keypad | Yes, plus any Ferry action on a button |
    35	| Full Mac keyboard (Esc, F-keys, modifiers) | Single mapped keys only | Yes, sticky modifiers | Keyboard | Keypad | Yes, sticky modifiers |
    36	| Keyboard opens on Mac text focus | No (top review asks for it) | Not listed | Not listed | No | **Yes** |
    37	| Live screen with touch | No | Yes, 1080p60 | "View your computer screen live" | No | Yes |
    38	| Media and volume | Through mapped keys | Not listed | Yes | Yes, AppleScript | Yes |
    39	| Apps (switch, launch, quit) | No | No | Launch or quit apps | No | Yes |
    40	| Mac Shortcuts | No | No | Shortcuts and scripts | Shortcuts on keypad | Yes, the whole Shortcuts library |
    41	| Clipboard | No | Clipboard sync | Not listed | No | Yes |
    42	| Layout switches with front app | No | Yes | Not listed | No | Yes |
    43	| Connection | Wi-Fi, cellular, USB-C, Lightning | Peer-to-peer, relay when away (paid) | Same Wi-Fi only | Same network, Remote Access | Wi-Fi, USB cable, any routable address (Tailscale) |
    44	| Pairing | Code entry, block list | QR or PIN, allowlist, red banner on Mac | Not listed | macOS Remote Access | Code or QR, trusted list, visible control indicator, kill switch |
    45	| Price | Free, Gold $14.99 or $0.99/month | Free locally, Remote Access $2.99 or $19.99 | Free, Pro up to $39.99 | Free | Decided later (section 14) |
    46	
    47	What this says:
    48	- iKontroller owns custom layouts and is thin everywhere else. Ferry has to equal its layout builder and then cover the rest of the Mac.
    49	- TouchNow is the strongest all-rounder, built around streaming. Ferry's edge over it is the keyboard that follows text focus, apps, Shortcuts, and the per-app layouts with Ferry actions inside them.
    50	- Nobody in this set treats Arabic as a first-class input. Ferry types Unicode text, so Arabic, emoji and dictation go through untouched.
    51	
    52	## 4. Goals, non-goals and how we measure
    53	
    54	**Goals for v1**
    55	1. Everything iKontroller 2.3 does, at equal or better quality (section 6.11 lists the parity items one by one).
    56	2. A complete Mac remote beyond iKontroller: keyboard, screen, media, apps, system, Shortcuts, clipboard.
    57	3. Feels local: pointer moves within one frame of the finger on the same Wi-Fi.
    58	4. Safe: nothing controls the Mac without a pairing the owner approved, and the Mac always shows when it is being controlled.
    59	5. Loom-grade design on both apps.
    60	
    61	**Non-goals for v1**
    62	- Reaching the Mac from outside the local network through our own relay. (A Tailscale address typed by hand works; a relay service comes later.)
    63	- Windows or Linux hosts.
    64	- Android.
    65	- Unlocking the Mac's login screen from the phone.
    66	- A public layout store with accounts.
    67	- Audio streaming from the Mac.
    68	
    69	**Measures**
    70	
    71	| Measure | Target | How it is measured |
    72	|---|---|---|
    73	| Control round trip on the same 5 GHz Wi-Fi | p50 ≤ 10 ms, p95 ≤ 25 ms | Ping frames on the control channel, shown in Diagnostics |
    74	| Screen view | 30 fps at the Mac's native aspect, 60 fps when the link allows | Frame counter on the phone |
    75	| Screen glass to glass | ≤ 150 ms on LAN | Phone screenshot of a millisecond clock on the Mac, compared with the Mac clock |
    76	| Reconnect after Wi-Fi drop or returning to the app | ≤ 2 s, no tap needed | Timed in tests |
    77	| Stuck keys | Zero. Every held key and button is released on the Mac within 500 ms of losing the phone | Heartbeat timeout test |
    78	| Ferry Host idle cost | < 1% CPU, < 80 MB memory | Activity Monitor sample over 5 minutes |
    79	
    80	## 5. Principles
    81	
    82	1. **Hands first.** The trackpad is the home screen. Everything else is one tap away and never in the way of the finger.
    83	2. **Text is text.** Typing sends characters, so any language, emoji, dictation and autocorrect just work. Raw key codes are used only where a key has no character (Esc, arrows, F-keys) or where a game needs a physical key.
    84	3. **The Mac decides what it allows.** Pairing, permissions and the kill switch live on the Mac.
    85	4. **One place per signal.** Connection state lives in one spot on each app. Rust appears only when something failed.
    86	5. **Nothing leaves the room.** No accounts, no analytics, no cloud. All traffic is encrypted between the two devices.
    87	
    88	## 6. Features
    89	
    90	Priority: **P0** ships in v1 and blocks release. **P1** ships in v1 and is built after the P0 set. **P2** is planned after v1.
    91	
    92	### 6.1 Pairing and trust
    93	
    94	| ID | Requirement | Pri |
    95	|---|---|---|
    96	| PAIR-1 | Ferry Host advertises itself on the local network. The phone lists nearby Macs by their computer name. | P0 |
    97	| PAIR-2 | To pair, the phone asks; the Mac shows a 6-digit code and the phone's name; the user types the code on the phone. The code expires after 2 minutes; 5 wrong codes end the attempt. | P0 |
    98	| PAIR-3 | The Mac's pairing window also shows a QR code. Scanning it pairs with no typing. | P1 |
    99	| PAIR-4 | After pairing, both sides keep a long-term secret in the Keychain. Later connections are encrypted and authenticated with it, with no code. | P0 |
   100	| PAIR-5 | Ferry Host keeps a trusted list and a blocked list. Forgetting a phone deletes its secret; blocking also refuses its future pairing requests. | P0 |
   101	| PAIR-6 | Ferry Host keeps a connection history (phone, start, end). | P1 |
   102	| PAIR-7 | A phone can be paired with several Macs and switch between them. | P0 |
   103	
   104	### 6.2 Connection
   105	
   106	| ID | Requirement | Pri |
   107	|---|---|---|
   108	| CONN-1 | Wi-Fi discovery (Bonjour) and direct connection on the local network. | P0 |
   109	| CONN-2 | Manual address entry (IP or hostname plus port) for networks where discovery is blocked, and for Tailscale. | P0 |
   110	| CONN-3 | USB cable: when the phone is plugged into the Mac, Ferry Host reaches the phone through the cable and prefers it over Wi-Fi. | P1 |
   111	| CONN-4 | Automatic reconnect after a drop or when the app returns to the foreground, within 2 s. | P0 |
   112	| CONN-5 | Heartbeat both ways. If the phone goes silent for 500 ms, Ferry Host releases every held key and mouse button. | P0 |
   113	| CONN-6 | Link quality (good, fair, poor) from measured round trip and loss, shown as the colour of the connection dot. Diagnostics shows the numbers. | P0 |
   114	
   115	### 6.3 Trackpad
   116	
   117	| ID | Requirement | Pri |
   118	|---|---|---|
   119	| PAD-1 | One finger moves the pointer with an acceleration curve. Speed is adjustable. | P0 |
   120	| PAD-2 | Tap to click; two-finger tap to right click; tap then hold and move to drag; a drag lock option. | P0 |
   121	| PAD-3 | Two-finger scroll in pixels with momentum after release, following the Mac's natural scrolling setting. | P0 |
   122	| PAD-4 | Three-finger swipe up for Mission Control, down for App Exposé, left and right to change Space. | P0 |
   123	| PAD-5 | Pinch to zoom, sent as ⌘+ and ⌘−. | P1 |
   124	| PAD-6 | Optional left and right click buttons along the bottom edge. | P0 |
   125	| PAD-7 | Haptic tick on click and on drag start. | P0 |
   126	| PAD-8 | Relative mode for games: pointer deltas are sent as raw motion so camera look works. | P0 |
   127	| PAD-9 | Landscape layout with the trackpad filling the screen. | P0 |
   128	
   129	### 6.4 Keyboard
   130	
   131	| ID | Requirement | Pri |
   132	|---|---|---|
   133	| KEY-1 | The iOS keyboard types into the Mac as Unicode text: any language, emoji, autocorrect and dictation. Return, delete, tab and arrows map to their keys. | P0 |
   134	| KEY-2 | A Mac key row above the keyboard: Esc, Tab, ⌘ ⌥ ⌃ ⇧ (tap for one press, double tap to lock), arrows, forward delete, Home, End, Page Up, Page Down, and an F1 to F12 strip. | P0 |
   135	| KEY-3 | **Follow focus.** When a text field gets focus on the Mac, the phone opens the keyboard. Setting: automatic, ask, or off. | P0 |
   136	| KEY-4 | **Edit on phone.** For the focused Mac field, pull its text into a phone editor, edit with iOS selection, paste and dictation, and send it back. | P1 |
   137	| KEY-5 | Shortcut strip: copy, paste, cut, undo, redo, select all, find, Spotlight, new tab, close window, quit app, screenshot. Editable. | P0 |
   138	| KEY-6 | A full Mac-layout keyboard drawn by Ferry for key-exact input in games and shortcuts. | P1 |
   139	| KEY-7 | Autocorrect and auto-capitalisation can be turned off for typing code or passwords. | P0 |
   140	
   141	### 6.5 Screen
   142	
   143	| ID | Requirement | Pri |
   144	|---|---|---|
   145	| SCR-1 | Live view of a Mac display, hardware encoded on the Mac and decoded on the phone. | P0 |
   146	| SCR-2 | Direct touch: tap clicks at that point, long press right clicks, drag drags, two fingers scroll. | P0 |
   147	| SCR-3 | Pinch and pan to zoom the view on the phone without touching the Mac. | P0 |
   148	| SCR-4 | Display picker for Macs with more than one display. | P1 |
   149	| SCR-5 | Quality: automatic, with a choice of Saver, Balanced, Sharp. | P0 |
   150	| SCR-6 | The key row and keyboard are available over the screen. | P0 |
   151	| SCR-7 | Streaming runs only while the Screen view is open and the app is in the foreground. | P0 |
   152	| SCR-8 | Trackpad-over-screen mode: drive a cursor on the streamed image with relative motion. | P1 |
   153	| SCR-9 | Stream a single window. | P2 |
   154	
   155	### 6.6 Media and sound
   156	
   157	| ID | Requirement | Pri |
   158	|---|---|---|
   159	| MED-1 | Play or pause, next, previous through the Mac's media keys, so they reach whatever app is playing. | P0 |
   160	| MED-2 | Volume slider and mute that read and set the real output volume, and update when the Mac changes it. | P0 |
   161	| MED-3 | Display brightness up and down. | P0 |
   162	| MED-4 | Output device picker (speakers, AirPods, display). | P1 |
   163	| MED-5 | Now Playing title, artist and artwork for Music and Spotify. | P1 |
   164	| MED-6 | Seek and playback position. | P2 |
   165	
   166	### 6.7 Apps and windows
   167	
   168	| ID | Requirement | Pri |
   169	|---|---|---|
   170	| APP-1 | Running apps with icons, front app first. Tap to switch; hide; quit; force quit with confirmation. | P0 |
   171	| APP-2 | Launch any installed app, with search and pinned favourites. | P0 |
   172	| APP-3 | Open a URL on the Mac from a link typed or pasted on the phone. | P0 |
   173	| APP-4 | Windows of the front app: bring forward, minimise, close, full screen. | P1 |
   174	| APP-5 | Tile the front window left, right or full. | P1 |
   175	| APP-6 | Mission Control, App Exposé, Show Desktop and Space switching as buttons. | P0 |
   176	
   177	### 6.8 System
   178	
   179	| ID | Requirement | Pri |
   180	|---|---|---|
   181	| SYS-1 | Lock the Mac. | P0 |
   182	| SYS-2 | Sleep the display. Sleep the Mac. | P0 |
   183	| SYS-3 | Restart and shut down, each with a confirmation on the phone. | P1 |
   184	| SYS-4 | Keep the Mac awake while a toggle is on. | P0 |
   185	| SYS-5 | Mac battery level and charging state, for laptops. | P1 |
   186	| SYS-6 | Light and dark appearance toggle. | P1 |
   187	| SYS-7 | Screenshot of the Mac sent to the phone (save to Photos or share). | P1 |
   188	| SYS-8 | Wake on LAN for a sleeping Mac that allows network wake. | P2 |
   189	
   190	### 6.9 Mac Shortcuts
   191	
   192	| ID | Requirement | Pri |
   193	|---|---|---|
   194	| SC-1 | List the Mac's Shortcuts library and run any shortcut, with optional text input and its text output shown on the phone. | P0 |
   195	| SC-2 | Pin shortcuts; pinned shortcuts can be placed on layouts as buttons. | P0 |
   196	
   197	### 6.10 Clipboard and files
   198	
   199	| ID | Requirement | Pri |
   200	|---|---|---|
   201	| CLIP-1 | Send the phone's clipboard to the Mac (text, link, image). | P0 |
   202	| CLIP-2 | Bring the Mac's clipboard to the phone. | P0 |
   203	| FILE-1 | Send photos and files from the phone to the Mac's Downloads folder, with progress. | P1 |
   204	| FILE-2 | Browse Mac folders and fetch a file to the phone. | P2 |
   205	
   206	### 6.11 Layouts (iKontroller parity and beyond)
   207	
   208	Parity items, each matched to the iKontroller 2.3 description and release notes:
   209	
   210	| ID | Requirement | iKontroller equivalent | Pri |
   211	|---|---|---|---|
   212	| LAY-1 | Touchpad control, relative or absolute. | Touchpad, relative and absolute | P0 |
   213	| LAY-2 | Left and right click regions with single, double, triple click and long press; a combined region. | Left region, right region, combined | P0 |
   214	| LAY-3 | Scroll region, vertical or horizontal. | Scroll region | P0 |
   215	| LAY-4 | Button mapped to a key. | Button | P0 |
   216	| LAY-5 | Joystick mapped to four keys. | Joystick | P0 |
   217	| LAY-6 | Tilt stick (gyroscope) mapped to four keys, with sensitivity and recentring. | Gyrostick | P0 |
   218	| LAY-7 | Editor with a snap grid, size, width and height per control. | Grid system, size controls (2.2) | P0 |
   219	| LAY-8 | Layout background colour, chosen from the Ferry palette. | Background colour (2.0) | P0 |
   220	| LAY-9 | Floating menu button with size, fade delay and resting opacity settings. | FAB settings (2.3) | P1 |
   221	| LAY-10 | Layouts adapt to other iPhone and iPad sizes. | Layout adaptation (2.3) | P0 |
   222	| LAY-11 | Works with every Mac keyboard layout. | All keyboard layouts (2.3) | P0 |
   223	| LAY-12 | Share and import layouts as files. (iKontroller has an online store; Ferry v1 shares files, store is P2.) | Kontroller Store (2.0) | P1 |
   224	
   225	Beyond iKontroller:
   226	
   227	| ID | Requirement | Pri |
   228	|---|---|---|
   229	| LAY-13 | A button can fire a key combination, a sequence, or any Ferry action (media, volume, app, shortcut, system). | P0 for combos and actions, P1 for sequences |
   230	| LAY-14 | Joystick and tilt stick can drive the pointer as well as keys. | P1 |
   231	| LAY-15 | Slider control bound to volume, brightness or scroll. | P1 |
   232	| LAY-16 | Link a layout to Mac apps; it opens by itself when that app comes to the front. | P1 |
   233	| LAY-17 | Starter layouts: Presentation, Video, Game (WASD), Meeting, Code. | P1 |
   234	| LAY-18 | Physical game controller connected to the phone, mapped to keys. | P2 |
   235	
   236	### 6.12 Ferry Host (Mac)
   237	
   238	| ID | Requirement | Pri |
   239	|---|---|---|
   240	| HOST-1 | Menu bar app with no Dock icon. The menu shows status, Pair a phone, paired phones, Pause control, permissions, Settings, Quit. | P0 |
   241	| HOST-2 | First run walks through the permissions (Accessibility, Screen Recording, Local Network, Automation on first use) with a live check next to each. | P0 |
   242	| HOST-3 | While a phone is in control, the menu bar mark changes and an optional floating pill names the phone, with Stop. | P0 |
   243	| HOST-4 | Pause control from the menu, and a global hotkey (⌃⌥⌘P) that pauses or resumes. | P0 for the menu, P1 for the hotkey |
   244	| HOST-5 | Start at login. | P0 |
   245	| HOST-6 | Settings: paired and blocked phones, history, start at login, indicator pill, pointer speed multiplier. | P0 |
   246	| HOST-7 | Ferry Host sends the front app's identity to the phone when it changes (for LAY-16 and for Follow focus). | P0 |
   247	
   248	### 6.13 Ferry on the phone: settings
   249	
   250	Pointer speed, scroll speed, tap to click, drag lock, haptics, Follow focus mode, autocorrect, screen quality, appearance (Paper, Night, follow system), paired Macs (rename, forget), Diagnostics (round trip, loss, frame rate, log export), About. P0, except Diagnostics log export at P1.
   251	
   252	## 7. Screens
   253	
   254	**iPhone and iPad**
   255	1. **Welcome.** The Ferry mark drawing itself, one line, Find your Mac.
   256	2. **Find your Mac.** Nearby Macs as rows; Add by address; Scan code.
   257	3. **Enter the code.** Six boxes, the Mac's name, what to look for on the Mac.
   258	4. **Home: Trackpad.** The weave as the touch surface. Top band: Mac name and the connection dot. Bottom: the mode bar.
   259	5. **Keyboard sheet.** The key row and shortcut strip over the iOS keyboard; opens from any mode and by itself on Mac text focus.
   260	6. **Screen.** The Mac's display edge to edge, touch to click, pinch to zoom, quality and display in a small menu.
   261	7. **Media.** Now Playing card, transport, volume, output, brightness.
   262	8. **Apps.** Running apps, then all apps with search; windows of the front app.
   263	9. **Layouts.** The chosen layout full screen, layouts list, editor with grid and control inspector.
   264	10. **More.** System actions, Shortcuts, clipboard, files, Settings.
   265	11. **Mac switcher.** From the Mac name in the top band.
   266	
   267	Mode bar: Trackpad, Screen, Media, Apps, Layouts. The keyboard has its own button on the band so it is reachable from every mode; More lives on the band too.
   268	
   269	**Mac**
   270	1. **Menu.** Status line, Pair a phone, phones, Pause control, permissions, Settings, Quit.
   271	2. **First run.** Three steps with live checks.
   272	3. **Pair a phone.** The code in large serif figures, the QR, the phone name when one asks.
   273	4. **Control pill.** Floating at the top centre while controlled.
   274	5. **Settings.** Phones, history, general.
   275	
   276	## 8. Design: Loom's contract on native
   277	
   278	Taken as is from Loom's `DESIGN.md`:
   279	- **Tokens.** `paper #F6F3EB`, `paper-2 #FBF9F4`, `ink #284734`, `ink-2 #1F3328`, `sage #8FA394`, `rule #DAD5C8`, `tint-1 #E3E7DF`, `tint-2 #C9D3CA`, `tint-3 #A9B8AC`, `rust #9C4A2E` (failures only), pressed ink `#1f3a2a`. Nothing outside the table.
   280	- **Type.** Thmanyah Serif Display Light for titles and the pairing code; Thmanyah Sans 400 and 500 for everything else; SF Mono only for addresses and diagnostics. Sizes from Loom's table converted to points, plus iOS Dynamic Type scaling on text screens.
   281	- **The weave.** The dot weave at 22 pt spacing is the trackpad surface. The mark's thread draw is the only working indicator (connecting, pairing, loading the screen). No spinners, no pulsing dots.
   282	- **Shape.** 2 pt corners on cards, buttons and keys.
   283	- **Motion.** Structural moves on Loom's curve `(.22, .8, .2, 1)` over 0.34 s; small feedback 0.15 s. Reduce Motion stops every animation and shows the mark whole.
   284	- **Calm.** Connection state lives only in the top band dot (phone) and the menu bar mark (Mac). At most one pill per row. Secondary controls stay quiet.
   285	- **Copy.** Short declarative sentences, the action on the button ("Pair", "Send to Mac", "Lock"), no exclamation marks, no em-dashes, no "AI".
   286	- **Focus and accessibility.** A visible focus ring in ink; every icon button has a label.
   287	
   288	Where Ferry goes past the contract (each one deliberate):
   289	- **Night.** Loom has no dark mode. A remote is used in dark rooms, so Ferry adds Night built only from Loom tokens: background `ink-2`, raised surfaces `ink`, text `paper`, quiet text `sage`, lines `rgba(paper, .12)`. No new colours.
   290	- **System sheets** keep iOS's own corner radius, because iOS draws them.
   291	- **The mark.** Ferry needs its own mark so it is not mistaken for Loom: the same thread language, built as one long thread crossing between two small weave blocks (the ferry crossing). Drawn in the design sketch for sign-off.
   292	- **The keyboard row** uses tinted key caps (`tint-1` on Paper, `ink` on Night) because keys need edges to be hit reliably.
   293	
   294	## 9. Architecture
   295	
   296	```
   297	iPhone / iPad                                   Mac
   298	┌──────────────────────┐                        ┌───────────────────────────┐
   299	│ Ferry (SwiftUI)      │   control channel      │ Ferry Host (SwiftUI+AppKit)│
   300	│  Modes, Layouts      │ ◀──TLS-PSK over TCP──▶ │  Session, Pairing          │
   301	│  Input engine        │   (frames, JSON+bin)   │  Injector (CGEvent)        │
   302	│  Video decoder       │                        │  Focus watcher (AX)        │
   303	│  (AVSampleBuffer     │   video channel        │  Capture (ScreenCaptureKit)│
   304	│   DisplayLayer)      │ ◀──TLS-PSK over TCP─── │  Encoder (VideoToolbox)    │
   305	│                      │                        │  Media, Apps, System,      │
   306	│ FerryKit (shared)    │   USB: usbmuxd tunnel  │  Shortcuts, Clipboard      │
   307	└──────────────────────┘                        │ FerryKit (shared)          │
   308	                                                └───────────────────────────┘
   309	```
   310	
   311	- **FerryKit**, a local Swift package used by both apps: wire protocol, framing, message types, pairing crypto, layout model.
   312	- **Transport.** Network.framework. Discovery by Bonjour service `_ferry._tcp`. TCP with no-delay, wrapped in TLS with a pre-shared key, the pattern Apple uses in its peer-to-peer sample. Two connections per session: **control** (input, commands, events) and **video**, so a large frame never delays a click.
   313	- **Pairing crypto.** The first connection uses a key derived from the 6-digit code and the Mac's identity (HKDF-SHA256). Inside it the Mac issues a random 32-byte device secret and a device ID. Every later connection uses the device ID as the PSK identity and the secret as the key. The code channel is short-lived and attempt-limited (PAIR-2).
   314	- **Frames.** `u32 length · u8 type · payload`. Hot-path messages (pointer, scroll, key, button) are compact binary. Everything else is JSON through Codable, carrying a protocol version so older apps can refuse cleanly.
   315	- **Input injection.** CGEvent for pointer, buttons, scroll (pixel units, phases and momentum) and keys; Unicode strings for typed text; system-defined events for media and brightness keys; Core Audio for volume and output device.
   316	- **Focus watcher.** Accessibility observers on the front app report when a text-capable element gains or loses focus, and read or set its value for Edit on phone.
   317	- **Screen.** ScreenCaptureKit stream of the chosen display, VideoToolbox H.264 hardware encoding with bitrate set from link quality, sent as length-framed access units; the phone decodes into `AVSampleBufferDisplayLayer`. The sender keeps only the newest frame when the socket backs up and asks for a keyframe on recovery.
   318	- **Apps and windows.** `NSWorkspace` for running and installed apps and icons; Accessibility for windows.
   319	- **System.** Lock through the system lock shortcut; display sleep and Mac sleep through `pmset`; restart and shut down through System Events (Automation); keep awake through an IOKit power assertion; battery through IOKit power sources.
   320	- **Shortcuts.** The `shortcuts` command line tool that ships with macOS (`list`, `run` with input and output files).
   321	- **USB.** Ferry Host talks to `usbmuxd` (the socket iTunes and Xcode use) to open a tunnel to a port the phone app listens on while plugged in.
   322	- **State on the phone.** Paired Macs and secrets in the Keychain; layouts as JSON files in the app's documents; settings in `UserDefaults`.
   323	
   324	## 10. Quality bar
   325	
   326	- **Latency** as in section 4. Pointer moves are coalesced to the display refresh on the phone and sent immediately.
   327	- **Reliability.** Reconnect without a tap; no stuck keys; the screen stream recovers from loss without restarting the session.
   328	- **Battery.** No background work on the phone except finishing a file send. Screen streaming stops when the app leaves the foreground.
   329	- **Privacy.** No accounts, analytics or third-party SDKs. Every byte between the devices is encrypted.
   330	- **Accessibility.** VoiceOver labels on every control; Dynamic Type on list and text screens; Reduce Motion honoured.
   331	- **Languages.** English and Arabic. Arabic mirrors lists and menus; the trackpad, key row and layouts keep their physical geometry.
   332	- **Devices.** iPhone and iPad, portrait and landscape. iOS 17 or later. macOS 14 or later, Apple silicon and Intel.
   333	
   334	## 11. Constraints and risks
   335	
   336	| Risk | Effect | Plan |
   337	|---|---|---|
   338	| Free Apple ID signing | iPhone install expires after 7 days; some capabilities need the paid program | v1 uses no capability that needs a paid account. Each capability is checked when first added to the project. Reinstall by cable when it expires. |
   339	| macOS privacy permissions | Ferry Host does nothing until Accessibility and Screen Recording are granted in System Settings | First-run checklist with live status. Sign every build with the same Apple Development identity so grants survive rebuilds. |
   340	| Synthetic gestures | macOS has no public way to post trackpad gesture events | Three-finger swipes and pinch become the matching shortcuts and the Mission Control app. |
   341	| Now Playing on recent macOS | The private Now Playing interface is closed to third-party apps on recent macOS (to confirm on 26.5 during the build) | Media keys for control everywhere; Music and Spotify metadata through their AppleScript support (MED-5). |
   342	| Secure text fields | Password fields on the Mac turn on secure input | Typing still posts; Follow focus does not read secure fields. |
   343	| Local network permission on both OSes | Discovery fails silently if refused | Clear prompts and a recovery screen that links to Settings. |
   344	| Screen recording reminders | macOS periodically asks the user to reconfirm screen recording for apps (to confirm on 26.5) | Explain it in first run; Screen view shows a clear message when the grant is missing. |
   345	| Testing moves the real cursor | Automated tests on this Mac drive the real pointer and keyboard | Run input tests in short, announced windows, against a test app that records what it receives. |
   346	
   347	## 12. Milestones
   348	
   349	Each milestone ends with a real-app test (section 13), my own review and a Codex review of the code.
   350	
   351	| # | Scope | Exit test |
   352	|---|---|---|
   353	| M0 | Repo, XcodeGen project with both apps, FerryKit, tokens and fonts in both apps, `make build test` | Both apps build for simulator, device and Mac; FerryKit unit tests pass |
   354	| M1 | Discovery, pairing, encrypted sessions, reconnect, heartbeat; trackpad (PAD-1 to PAD-9) | The simulator app pairs with the running Ferry Host; an idb swipe moves the real Mac pointer by the expected amount; clicks and scrolls arrive at the probe app |
   355	| M2 | Keyboard (KEY-1, 2, 3, 5, 7) | idb types English and Arabic; the probe app receives exactly that text; focusing a Mac text field opens the phone keyboard |
   356	| M3 | Media, apps, system, Shortcuts, clipboard (P0 rows) | Each action checked on the Mac: volume read back, front app read back, a test shortcut's output, the pasteboard's contents |
   357	| M4 | Screen (SCR P0 rows) | The simulator shows the Mac display; a tap on a known spot clicks a known button in the probe app; frame rate and latency recorded |
   358	| M5 | Layouts (LAY P0 rows) | A layout built in the editor; joystick and buttons fire the expected keys in the probe app |
   359	| M6 | P1 rows, Ferry Host first run and pill, Night, Arabic, iPad | Screenshots in both appearances and both languages; install on the iPhone "Eight" by cable; real Wi-Fi latency measured on the device |
   360	
   361	## 13. Test plan
   362	
   363	- **Real apps only.** Tests run the built Ferry Host and the built iOS app. No mocked transport.
   364	- **Ferry Probe**, a small Mac test app built alongside (never shipped). It records the keys, text, clicks with coordinates and scrolls it actually receives, to a log file. It is the independent witness that injected input reached a real app.
   365	- **iOS Simulator driven with idb** (`idb ui describe-all`, `tap`, `swipe`, `text`), the setup already used for Slite.
   366	- **FerryKit unit tests** for framing, every message round trip, pairing key derivation, layout encoding.
   367	- **Device pass** on the iPhone over Wi-Fi and USB for gyroscope, haptics, real latency and battery.
   368	
   369	## 14. Open questions for Hatim
   370	
   371	1. **Distribution.** Personal use first, or an App Store product later? This decides pricing and when the paid developer account is worth it.
   372	2. **Paid Apple developer account.** It removes the 7-day reinstall and opens TestFlight.
   373	3. **Desktop folder colour.** Teal (personal) or red (commercial venture).
   374	
   375	## Appendix A. Review log
   376	
   377	(Filled in during review rounds.)

hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/documentation/videotoolbox RequireHardwareAcceleratedVideoEncoder H264 dimensions macOS ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/documentation/coreaudio AudioHardwareDevice volume controls mute macOS 26 ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/documentation/technotes/tn3179 macOS local network privacy introduced macOS 15 permission status API ...
hook: PreToolUse
hook: PreToolUse Completed
web search: 
web search: site:developer.apple.com/documentation/iokit IOPMSleepSystem request system initiate sleep console user ...
codex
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
hook: Stop
hook: Stop Completed
tokens used
248,069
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
