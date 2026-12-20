# Ferry

**Answer a coding agent on your Mac from your iPhone.** When a question needs a closer look, switch to the Mac screen, type into the focused window and return to the same conversation.

![Ferry on iPhone showing the session list, a Claude question over the Mac screen and the keyboard typing in Notes](docs/images/overview.jpg)

[Sessions](docs/images/sessions.png) · [Answer a question](docs/images/question.png) · [Keyboard](docs/images/keyboard.png) · [Watch a draft survive a chat switch (21s)](docs/design/native-continuity.mp4)

Ferry pairs an iPhone or iPad with a menu bar app on the Mac. You decide which controls each device gets. No Ferry account is required.

[Code](#code) · [Mac controls](#what-it-does) · [Pairing and privacy](#pairing-and-privacy) · [Build](#build-it) · [Architecture](#how-it-is-built) · [Verification](#status)

## Code

You're attaching a brief to a Codex reply when Claude asks how many photos the picker should allow. Open **Needs you**, answer Claude and come back. The draft, photos and files are still in the Codex conversation.

<p align="center">
  <img src="docs/images/attachment.jpg" width="37%" alt="A draft in Codex with a photo and a document ready to send">
  &nbsp;&nbsp;
  <img src="docs/images/code-reply.png" width="37%" alt="A Claude reply waiting for the current turn with a Cancel action">
</p>

*Simulator captures with sample sessions. The first shows a Codex attachment. The second shows the Claude queue in the classic interface.*

### What happens when you switch chats

- **Drafts belong to a conversation.** The [composer store](FerryKit/Sources/FerryKit/Code/CodeComposers.swift) keeps an in-memory editor for each session. An upload that finishes after you switch chats still belongs to its original editor. [Regression tests](FerryKit/Tests/FerryKitTests/CodeComposersTests.swift) cover drafts with only a file attached.
- **Files land on your Mac.** With Files permission, choose up to eight documents. [Ferry](Ferry/Modes/Code/CodeModel.swift) copies them to Downloads and includes their Mac paths in the Codex prompt. A file can remain there even if the reply fails. [Ferry Host](FerryHost/Code/CodexSessions.swift) associates uploaded photos with the sending client and thread.
- **A pending reply has a reason.** If a Claude turn is busy or there's a draft in the Mac terminal, you can inspect the Mac screen before deciding whether to wait or cancel.

### Permissions

In **Ferry Host → Settings → Phones**, choose what each phone may do. Code permissions start off.

| Session | What the phone can do | What to enable on the Mac |
|---|---|---|
| Codex | Read open sessions and send text, photos or files to threads loaded by the local Codex app server. Standalone terminal sessions are view-only. | **Codex: see sessions**, then **Codex: reply**. Enable **Files** for documents. |
| Claude Code | Follow conversations and answer questions. With Steer, send text and photos, start or resume sessions and interrupt a turn. | **Claude Code: see and answer**, then **Claude Code: steer**. Connect Claude Code in Host settings for approval cards. |
| Claude terminal | Open the terminal of a supported background session. | **Claude Code: terminal** in addition to Steer |

Codex approvals stay on the Mac. Locking the Mac hides Codex and disables steering and terminal access. Claude questions have a separate opt-in for answering while locked.

### When a Claude reply waits

Each pending reply shows its own reason. Leaving the chat keeps the reply pending. Reopening it or reconnecting checks the Mac for the latest state.

- **Claude is working or asking a question.** The reply can wait for that turn or answer. A second reply waits behind the first.
- **The Mac prompt might contain a draft.** In a narrow iTerm pane, a suggestion can look like typed text. Switch away from iTerm so Ferry can check again. The **Switch Mac to Finder** button does this from a phone with Apps permission. Ferry leaves a real draft in place.
- **You changed your mind.** Tap **Cancel** on that reply. If Ferry stopped before typing, use **Edit reply** to return it to the composer.
- **Delivery is uncertain.** Check the conversation and the Mac prompt before trying again. Ferry does not resend automatically.

The queue lives in memory. After the phone app quits, Ferry can recover a preview and photo count for replies still pending on the Mac. Keep the app open if you need the original photos for editing. See the [queue review and tests](docs/reviews/code-queue-2026-12-13.md).

## The keyboard opens by itself

Click into a text field on the Mac and the phone opens its keyboard, naming the app and the field.

<p align="center">
  <img src="docs/images/follow-focus.png" width="880" alt="A TextEdit note on the Mac next to the phone, whose key row reads Typing into TextEdit, text entry area.">
</p>

Words arrive as text, so Arabic and emoji reach any Mac app that accepts them. Corrections on the phone only delete text Ferry itself typed since you last clicked, moved the caret or switched apps. Autocorrect never eats what was already there.

The key row includes <kbd>esc</kbd> <kbd>tab</kbd> <kbd>⌘</kbd> <kbd>⌥</kbd> <kbd>⌃</kbd> <kbd>⇧</kbd>, arrows, F-keys and a strip of common shortcuts. It opens only when focus moves and never for password fields. You can set it to Ask or Off.

## What it does

The phone also works as a trackpad, keyboard and remote display. Choose which controls stay in the bottom bar in **More → Settings**.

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

- **Each phone gets its own permissions.** Input, Media, Apps, Lock and display off, Sleep and keep awake start enabled. Screen, Clipboard, Files, Shortcuts, Restart and shut down, Code and remote access through a relay require separate grants. Input lets a phone do anything a person at the keyboard can, and the Allow sheet says so.
- **The Mac stays in charge.** The pill shows whenever a phone is connected. <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>P</kbd> pauses control from the Mac's keyboard. Touching the Mac's own keyboard or trackpad pauses the phone for two seconds.
- **Ferry sessions use end-to-end encryption.** Each paired connection runs Noise IK (`Noise_IK_25519_ChaChaPoly_SHA256`) built on Apple's CryptoKit, with no third-party code, checked against the published cacophony test vectors. Keys stay in each device's Keychain and never sync. An independent review of this code is a gate for any public release.
- **Direct connections come first.** The phone tries Wi-Fi, Personal Hotspot and saved addresses. For other networks, configure **Reach this Mac from away** and grant **Allow from away** to the phone. The optional [relay](docs/design/away-relay.md) forwards encrypted session traffic and cannot pair a new device.
- **Claude alerts are optional.** Lock Screen alerts and Live Activity updates use Apple Push Notification service. The Mac needs an APNs signing key for the app. Keep that key outside the repository.

**Limits.** Ferry cannot unlock the login screen or FileVault, type into admin password sheets, capture protected video, control apps that hide from Accessibility, or drive games that read raw hardware input. Brightness works on built-in and Apple displays only. Where Ferry can tell, the phone shows "not available here" in place of a control that would do nothing.

## Build it

**0.2.2 · Build 4** is a source build. Install matching versions on both devices. The phone uses the native tab interface on iOS 26 and the classic layout on earlier supported versions.

For a quick tour with a configured iOS 26 simulator, run `make preview`. The debug fixture uses a sample desktop and conversations. Open **Code** and start a reply, then switch chats and come back.

Use Xcode 26 and [XcodeGen](https://github.com/yonaskolb/XcodeGen) on macOS 15 or later. The phone and tablet targets require iOS or iPadOS 18 or later.

1. In `project.yml`, set your development team, app and extension bundle IDs, and shared Keychain group. Check the matching identifiers in the app and host before enabling push notifications.
2. Choose your phone identifier in the `Makefile` or pass `DEVICE` to `make device`. Find it in Xcode under **Window → Devices and Simulators**.
3. Build and install both apps.

```sh
brew install xcodegen
make test
make host-app
make device DEVICE=your-device-identifier
```

Grant Ferry Host Accessibility and Screen Recording in System Settings, then reopen it. On the phone choose **Find your Mac**. Choose **Pair a phone** in the Mac menu and compare the six digits before allowing the device.

A free Apple account makes phone installs last 7 days. Ferry shows the days left in its Settings, and `make device` reinstalls it. `make host` runs Ferry Host from the terminal with test hooks and borrows the terminal's permissions. Use it for tests and `make host-app` for daily use. Everything else is in [docs/BUILD.md](docs/BUILD.md).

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
| `FerryHook/` | Helper that connects Claude Code hooks to Ferry Host |
| `FerryNotify/` and `FerryWidgets/` | Notification service extension and Live Activity |
| `relay/` | Optional Python relay and loopback tests |
| `FerryProbe/` | Local Mac test app that records which input arrives |

The Apple apps use system frameworks and the local FerryKit package. Run `make test` for FerryKit and `python3 -I relay/test_relay.py` for the relay tests with Python 3.11 or later. Neither command needs a live coding session.

See the [product requirements](docs/PRD.md), [Code requirements](docs/PRD-code.md), [design sketches](docs/design) and [build guide](docs/BUILD.md).

## Status

For 0.2.2, the Mac host built and 436 FerryKit tests across 43 suites plus 14 relay tests passed. The phone app, notification extension and widgets passed Swift type-checking against the simulator SDK. This check did not include a simulator launch or a physical iPhone round trip with attachments.

<details>
<summary>Earlier device checks · 0.2.1 · December 13, 2026</summary>


| Check | Result |
|---|---|
| Mac and physical iPhone 15 Pro | Installed build 3 on both, launched Code and verified the connection |
| Codex | Listed live sessions in the simulator and tested a text reply against an isolated local server |
| Claude queue | Verified cancellation, reconnect and repeated text in tests. Checked English and Arabic in the simulator and recorded actual input in isolated test terminals. |
| Automated tests | 425 FerryKit tests across 42 suites and 14 relay tests passed |

</details>

The queue controls still need a full round trip from a physical phone to a live Claude session. Tilt, haptics, dictation, locked-phone shortcuts and performance measurements also need device testing. A public release would need notarisation, distribution testing and independent review of the pairing and encryption code.

<sub>Ferry is a personal project by Hatim Alshehri. There is no license yet.</sub>
