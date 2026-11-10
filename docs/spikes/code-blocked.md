# Spikes S5, S10, S11, S13: what is known and what needs Hatim

Written 2026-11-10 07:11 +03, while Hatim was away from the laptop. None of these can run from the Mac alone; each needs his iPhone, his Apple developer account, or Linen's iPhone app. Disk was at 3.1 GB free with swap at 4.2 GB, so no simulator or iOS build was attempted either way.

| Spike | State | What is known now | What it needs from Hatim |
|---|---|---|---|
| **S5** Local Push entitlement | **Dropped** in review round 2 (R2-4) | Alerts go through Apple's push from the Mac instead (CODE-NOTE-2); Local Push is Later (CODE-NOTE-6) | Nothing |
| **S10** an island button answering over the local link | Not run | `LiveActivityIntent` runs in the app's process without opening it; island and widget buttons are inactive while the phone is locked (Apple, saved in `docs/research/code/claude-code/apple/`). Ferry already has App Intents for Siri (parent PRD INT-1) | His iPhone ("Eight") on the desk, an iOS build with a widget extension (needs about 10 GB free: today 3.1 GB), then 15 minutes of taps |
| **S11** Linen's link from Ferry, and Linen opening a file on the iPhone | Half known | On the Mac, Linen 2.0 registers the `linen` URL scheme ("Linen command"); Ferry's iPhone app registers `ferry` and handles opened links (`Ferry/Info.plist`, `FerryApp.swift` line 13). Linen's iPhone `linen://open` and Send to session are asks in Linen's PRD-2 section 16, not built | Linen's own review of section 16, then Linen 2.1 on the iPhone |
| **S13** pushes from the Mac through Apple | Not run | Priority 5 Live Activity updates "don't count toward the budget" (Apple, saved); the alert path is a standard notification service extension | An APNs auth key (.p8) made in his Apple developer account and placed in the Mac's keychain by him (secrets are his to paste); the iPhone for delivery, at home and on cellular |

## Also waiting on Hatim, from the spikes that did run

- **S8**: a Personal start in a project folder needs that folder trusted once in Personal. The harness tried to answer Claude Code's trust dialog for him and the session's safety check refused it, rightly.
- **S7**: the countdown in skip mode itself, in each of his accounts, needs his settings (and so his hooks) on.
- **S9**: which Chrome profile each account drives needs a Chrome tool called with him present.
- **S2**: two PermissionRequest hooks at once (his iTerm status hook beside Ferry's) on his real settings.

These four fit naturally into C1 and C2 with his go.
