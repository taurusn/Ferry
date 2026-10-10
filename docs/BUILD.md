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
- Signing: Apple Development identity of team `2U8YZJV343` (free Personal Team; 94CUPX29LJ is only the certificate's personal ID) for all targets, automatic provisioning for iOS. Same identity on every Mac build so permission grants survive.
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
| `swift scripts/hostctl.swift pair` | Test hooks (Debug host started with `make host`): `pair`, `allow-all`, `allow-default`, `decline`, `pause`, `stop` |

## Test runs on this Mac

- Launching Ferry Host's binary directly from the shell makes macOS attribute permission checks to the terminal, which already holds Accessibility and Screen Recording. Normal use (`open`, login item) needs Ferry Host's own grants once.
- Input tests move the real pointer and keyboard. Run them only when the Mac is idle (`secondsSinceLastEventType` over 60 s) and keep them short.
