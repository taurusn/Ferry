<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/hero-dark.png">
    <img src="docs/images/hero-light.png" width="880" alt="The Ferry mark and name above three iPhone screens: the running apps on the Mac, media controls, and the list of layouts.">
  </picture>
</p>

<p align="center">
  <strong>Your iPhone becomes the trackpad, keyboard, screen and remote for your Mac.</strong><br>
  An iPhone and iPad app, plus Ferry Host in the Mac's menu bar. Direct connections, encrypted end to end, no accounts.
</p>

<p align="center">
  <a href="#the-keyboard-opens-by-itself">Keyboard</a> ·
  <a href="#what-it-does">What it does</a> ·
  <a href="#pairing-and-privacy">Privacy</a> ·
  <a href="#build-it">Build it</a> ·
  <a href="#status">Status</a> ·
  <a href="docs/PRD.md">PRD</a>
</p>

> [!NOTE]
> **A personal build, source only.** Every Launch feature but one is built. The core flows are checked end to end in the simulator against the real Ferry Host. Ferry is installed and paired on one iPhone 15 Pro, and the checks only a physical iPhone can do are still open. There is no public download yet. See [Status](#status).

## The keyboard opens by itself

Click into a text field on the Mac and the phone opens its keyboard, naming the app and the field.

<p align="center">
  <img src="docs/images/follow-focus.png" width="880" alt="A TextEdit note on the Mac next to the phone, whose key row reads Typing into TextEdit, text entry area.">
</p>

Words arrive as text, so Arabic and emoji reach any Mac app that accepts them. Corrections on the phone only delete text Ferry itself typed since you last clicked, moved the caret or switched apps. Autocorrect never eats what was already there.

The key row adds what iOS lacks: <kbd>esc</kbd> <kbd>tab</kbd> <kbd>⌘</kbd> <kbd>⌥</kbd> <kbd>⌃</kbd> <kbd>⇧</kbd>, arrows, F-keys and a strip of common shortcuts. It opens only when focus moves and never for password fields. You can set it to Ask or Off.

## What it does

Everything below is built. What has been checked on a physical iPhone so far is listed under [Status](#status).

### Trackpad

One finger moves the pointer and a tap clicks. Two fingers scroll with momentum and follow the Mac's natural scrolling. Press and hold to drag. Modifier keys sit on top for ⌘-click and ⇧-click. Three-finger swipes open Mission Control and change Spaces.

<p align="center"><img src="docs/images/pad.png" width="880" alt="Two phone screens: the empty woven trackpad with Click and Right click, and the same pad with the Mac key row open."></p>

### Screen

The Mac's display, live on the phone. Drive it with the trackpad under the picture, or switch to Touch and tap where you want to click. Pinch to zoom: the zoomed area follows the pointer and stays sharp. Several displays are supported.

While a phone is in control, a pill at the top of the Mac says which phone and what it is using, with a Stop button.

<p align="center"><img src="docs/images/screen.png" width="880" alt="The phone showing the Mac's desktop above a trackpad; next to it the Mac's pill: iPhone 17 Pro is controlling this Mac, Pointer, screen, Stop."></p>
<p align="center"><sub>A simulator capture with the desktop blurred. The frame rate shown is Ferry's live readout, not a measurement on the iPhone.</sub></p>

### Media and apps

Play, pause and skip in Music, Spotify, Safari and most other players. Volume, output and brightness sit below, with Now Playing for Music and Spotify. When an output has no software volume, as on most HDMI TVs, the slider says so and stays disabled. The app switcher lists what is open with real icons. Switch, launch, hide or quit from there.

<p align="center"><img src="docs/images/media-apps.png" width="880" alt="Two phone screens: Media with transport, volume, output and brightness; Apps listing the Mac's open apps with their icons and window counts."></p>

### Layouts

Make your own controller from buttons, a joystick, a tilt stick, touch and scroll regions and sliders on a snap grid. Five or more controls can be held at once. A button can send a key, a combination, a sequence or a Ferry action. A layout can open by itself when its app comes to the front. Starters for presentations, video and WASD games are included, and layouts travel as `.ferrylayout` files.

<p align="center"><img src="docs/images/layouts.png" width="880" alt="The Presentation layout with Next slide, Back, Black screen and Start from here; beside it the Game layout in landscape with a WASD joystick, a Look region and buttons."></p>

### The rest of the Mac

Lock, screen off, sleep, keep awake, restart and shut down. Run any Mac Shortcut. Paste the phone's clipboard on the Mac or copy the Mac's to the phone. Send photos and files to Downloads. Siri and the Action button can play, pause, change the volume, lock the Mac or run a pinned Shortcut without opening the app.

<p align="center"><img src="docs/images/more.png" width="880" alt="The More sheet with system tiles, Shortcuts, clipboard and files; beside it the phone's Settings for pointer and keyboard."></p>

### Night and Arabic

Paper and Night are built from one set of colours and follow the phone, or you pick one. The phone app ships in English and Arabic. Lists and menus mirror, while the pad and keys keep their physical layout.

<p align="center"><img src="docs/images/night-arabic.png" width="880" alt="Layouts in Night on a dark green ground beside the More sheet in Arabic on paper."></p>

## Pairing and privacy

Pairing starts at the Mac. Ferry Host shows a QR code carrying its public key and a one-time token that expires after two minutes. Once the phone scans it, both screens show the same six digits, and nothing is trusted until you click Allow on the Mac and choose what that phone may do.

<p align="center"><img src="docs/images/pairing.png" width="880" alt="An iPad showing Check the code, 650 332, waiting for Allow on the Mac."></p>
<p align="center"><sub>Only the iPad side is shown: Ferry Host keeps its pairing window out of screenshots and screen sharing.</sub></p>

- **Each phone gets its own permissions.** On by default: Input, Media, Apps, Lock and display off, Sleep and keep awake. Off until you turn them on: Screen, Clipboard, Files, Shortcuts, Restart and shut down. Input lets a phone do anything a person at the keyboard can, and the Allow sheet says so.
- **The Mac stays in charge.** The pill shows whenever a phone is connected. <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>P</kbd> pauses control from the Mac's keyboard. Touching the Mac's own keyboard or trackpad pauses the phone for two seconds.
- **Every byte is encrypted.** Each connection runs Noise IK (`Noise_IK_25519_ChaChaPoly_SHA256`) built on Apple's CryptoKit, with no third-party code, checked against the published cacophony test vectors. Keys stay in each device's Keychain and never sync. An independent review of this code is a gate for any public release.
- **No Ferry account or cloud service.** No analytics and no third-party SDKs either. The phone connects straight to the Mac: on the same Wi-Fi, over the iPhone's Personal Hotspot, or at a saved address such as a Tailscale one.

**What Ferry cannot do.** Unlock the login screen or FileVault, type into admin password sheets, capture protected video, control apps that hide from Accessibility, or drive games that read raw hardware input. Brightness works on built-in and Apple displays only. Where Ferry can tell, the phone shows "not available here" in place of a control that would do nothing.

Ferry was built to beat iKontroller: it matches every iKontroller 2.3 control and adds the rest of the Mac. The comparison, from the store pages as read on 2026-10-10, is in [PRD section 3](docs/PRD.md#3-competition).

## Build it

**You need:** a Mac with Xcode 26 (built with 26.6) and [XcodeGen](https://github.com/yonaskolb/XcodeGen); an iPhone or iPad on iOS 18 or later; macOS 15 or later on the Mac. Tested on iOS 26.5 (iPhone 15 Pro) and macOS 26.5 (MacBook Air M4). The iPad layout is checked in the simulator only; older systems and Intel Macs are untested.

```sh
brew install xcodegen
make test       # FerryKit unit tests
make host-app   # build Ferry Host into /Applications and open it
make device     # build Ferry and install it on the iPhone over the cable
```

1. **Your own Apple account:** set `DEVELOPMENT_TEAM` and the bundle identifiers in `project.yml`, and `DEVICE` in the `Makefile` to your phone's identifier (Xcode, Window, Devices and Simulators).
2. **First run on the Mac:** Ferry Host asks for Accessibility and Screen Recording. Turn both on in System Settings, then quit and reopen Ferry Host.
3. **Pair:** open Ferry on the phone, choose Find your Mac, then Pair a phone in Ferry Host's menu.

A free Apple account makes phone installs last 7 days. Ferry shows the days left in its Settings, and `make device` reinstalls it. `make host` runs Ferry Host from the terminal with test hooks and borrows the terminal's permissions: use it for tests, and `make host-app` for daily use. Everything else is in [docs/BUILD.md](docs/BUILD.md).

### When something does not work

- **The phone shows connected but the pointer does not move.** Ferry Host has no Accessibility permission of its own, usually because it was opened from Finder after earlier runs from the terminal. Turn it on in System Settings, then reopen Ferry Host.
- **The setup window still says Open Settings after the switches are on.** Ferry Host reads two of the answers once per launch. Quit and reopen it.
- **Ferry stops opening on the iPhone after about a week.** The free install expired. Connect the phone and run `make device`.

More detail, including the log line that confirms the first case, is in [docs/BUILD.md](docs/BUILD.md#when-something-does-not-work).

## How it is built

| Folder | What it is |
|---|---|
| `Ferry/` | The iPhone and iPad app, SwiftUI |
| `FerryHost/` | The Mac menu bar app, SwiftUI and AppKit: sessions, input, screen capture, policy |
| `FerryKit/` | The shared Swift package: wire protocol, Noise, sessions, the typing diff engine, layouts |
| `FerryProbe/` | A Mac test app that records exactly what input arrives; never shipped |

No third-party dependencies. FerryKit has 229 tests, including the published Noise vectors and 2,000 seeded fault sessions per run over a lossy in-memory link. End-to-end runs pair the simulator with the real Ferry Host. They read the result from outside the sender, mostly through Ferry Probe.

The plan and every decision are in the [PRD](docs/PRD.md), whose Appendix A logs each review and what changed while building. Every code review is in [docs/reviews](docs/reviews).

The design follows Loom's UI contract: paper and deep green, Thmanyah type, the woven dot ground, and the Ferry mark drawing itself as the only loading indicator. The 20-screen sketch is in [docs/design](docs/design). The images on this page come from the running apps and are rebuilt by `scripts/readme_images.py`.

## Status

- [x] Every Launch feature in the PRD, except the editable shortcut strip
- [x] Checked end to end in the simulator against the real Ferry Host: pairing with matching codes, pointer, clicks, typing, Follow focus, local input pausing the phone, held input released after a lost link, Apps, Screen, sending a file, Night and Arabic
- [x] Installed and paired on an iPhone 15 Pro, 2026-10-11
- [ ] iPhone-only checks: tilt stick, haptics, five fingers at once, dictation, Siri and the Action button from a locked phone, real Wi-Fi
- [ ] The PRD's targets measured on the iPhone: input latency, screen frame rate, reconnect time
- [ ] Arabic: a few strings still show in English (window counts and "In front" in Apps, the starter layout names)
- [ ] Later: the editable shortcut strip, Control Center and a Live Activity, Edit on phone, window tiling, audio and single-window streaming
- [ ] Release: a paid Apple account, notarised builds, TestFlight, and the independent review of the Noise and pairing code

<sub>Ferry is a personal project by Hatim Alshehri. There is no license yet.</sub>
