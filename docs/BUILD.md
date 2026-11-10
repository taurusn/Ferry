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
  scripts/                 hostctl (test hooks), readme_images (README pictures)
  docs/                    PRD, this file, reviews, design sketch, images/ for the README
  README.md                the GitHub front page
```

## Conventions

- Swift 6 language mode with complete concurrency checking in every target.
- Design tokens live in one file per app (`Design/Tokens.swift`), mirroring PRD section 8; no colour literals anywhere else.
- Bundle IDs: `com.hatim.ferry` (iOS), `com.hatim.ferry.host` (macOS), `com.hatim.ferry.probe`.
- Signing: Apple Development identity of team `2U8YZJV343` (a paid Apple Developer membership since 2026-10-17, free Personal Team before; 94CUPX29LJ is only the certificate's personal ID) for all targets, automatic provisioning for iOS. Same identity on every Mac build so permission grants survive.
- The Xcode project is generated (`make gen`) and never committed.
- No third-party dependencies.

## Commands

| Command | Does |
|---|---|
| `make gen` | Generate `Ferry.xcodeproj` from `project.yml` |
| `make test` | FerryKit unit tests (`swift test`) |
| `make build` | Build all three targets (simulator, device, macOS) |
| `make host` | Build and launch Ferry Host from the shell with test hooks; its log is `~/Library/Logs/Ferry Host.log` |
| `make host-app` | Build, copy to /Applications and open Ferry Host as a real app (daily use, exit runs) |
| `make probe` | Build and launch Ferry Probe, logging to `build/logs/probe.jsonl` |
| `make sim` | Build, install and launch Ferry on the iPhone 17 Pro simulator |
| `make device` | Build, install and launch Ferry on the iPhone "Eight" over the cable (`DEVICE=<name>` for another) |
| `python3 scripts/readme_images.py` | Rebuild the README pictures in `docs/images/` from the captures in `build/readme/shots/` (how to take them: the script's header) |
| `swift scripts/hostctl.swift pair` | Test hooks (Debug host started with `make host`): `pair`, `allow-all`, `allow-default`, `decline`, `pause`, `stop` |

## Test runs on this Mac

- Launching Ferry Host's binary directly from the shell makes macOS attribute permission checks to the terminal, which already holds Accessibility and Screen Recording. Normal use (`open`, login item) needs Ferry Host's own grants once.
- One Ferry Host runs at a time. A second copy (another build, or the binary started from the shell while the app runs) finds the lock on `~/Library/Application Support/Ferry Host/host.lock` held, writes `another Ferry Host is running, so this one quits` to the log and exits. `make host` and `make host-app` quit the running copy first. If some other program holds port 47800, Ferry Host listens on a fallback port instead and keeps it across launches (`defaults read com.hatim.ferry.host fallbackPort`); phones still find it by Bonjour. A lock that cannot be taken at all (say the folder is not writable) stops startup, with the reason in the menu and a `start failed` log line.
- The simulator's Ferry is a paired phone too: launched while the iPhone uses Ferry, it connects and becomes the phone in control, and the iPhone shows "Another phone is in control" (2026-10-13). For layout checks that need no Mac, launch it pointed at nothing: `xcrun simctl launch --terminate-running-process <sim> com.hatim.ferry -FerryTestEndpoint 127.0.0.1:9`.
- Input tests move the real pointer and keyboard. Run them only when the Mac is idle (`secondsSinceLastEventType` over 60 s) and keep them short.

## When something does not work

- **The phone shows connected but the pointer does not move.** Ferry Host is running without its own Accessibility grant, usually because it was opened from Finder or Spotlight after earlier runs from the shell. macOS drops every event it posts while the session stays up, and the host log has no `focus` lines. To confirm, `/usr/bin/log show --last 5m --style compact --predicate 'process == "WindowServer" AND eventMessage CONTAINS "prohibited from synthesizing"'` prints one line per dropped event. Fix: turn on Ferry Host in System Settings > Privacy & Security > Accessibility, then reopen it.
- **The setup window still says Open Settings after the switches are on.** Ferry Host reads the post-event and Screen Recording answers once per launch (`CGPreflightPostEventAccess`, `CGPreflightScreenCaptureAccess`; seen on macOS 26.5). Quit and reopen it.
- **Ferry stops opening on the iPhone.** Its provisioning profile ran out: a year on the paid team (the 2026-10-18 install runs to 2027-10-18), 7 days on a free account. Connect the phone by cable and run `make device`; `-allowProvisioningUpdates` fetches a fresh profile.
