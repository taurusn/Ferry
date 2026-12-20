# Ferry on iOS 26

[Latest walkthrough](native-continuity.mp4) · [Session drafts, reply recovery and checks](../reviews/native-continuity.md)

The latest build keeps an unfinished draft as you switch between sessions. The first preview below blocked jumps from Pending. That restriction is gone. Try Check on Screen to see the Mac and return to Code.

![Pad, Screen and Code running on the iPhone 17 Pro simulator](native-v1.png)

[Watch the 30-second simulator walkthrough](native-v1.mp4)

## Try it

Run `make preview` from the Ferry checkout with Xcode 26 and the iOS 26 simulator. The default simulator is configured in the Makefile. Override `SIM` with a different iOS 26 simulator UDID if needed. Run the same command again to reset the sample. Opening the app from its icon after quitting starts the usual pairing flow.

- In Pad, drag to move the sample pointer. Pull the green handle inward for Mac shortcuts. Tap the woven surface to close the tray.
- In Screen, tap Keys and type into the note. Tap Done, then Pad to bring up the trackpad. The speech bubbles open a sample Claude question over the desktop.
- In Code, tap Pending to see a Claude reply waiting for a draft on the Mac. Use Open chat or cancel that one reply. The Codex chat keeps its draft across tab changes.

The Mac, note, sessions and receipts are samples. The preview uses the real iOS controls and keyboard. It does not exercise streaming, Mac shortcuts, real delivery or control of another computer. Media and Apps have no sample content. Live use preserves the incoming stream’s aspect ratio, so a desktop in portrait can have space above and below the picture.

## CHECKPOINT · 2026-12-14 00:36 Riyadh

Ready for Hatim to try on feature/ferry-native. No jobs running. The simulator is reset to Pad. Next, review the keyboard and tab layout in hand. Local edits only. The shell is in Ferry/Modes/NativeShell.swift, Mac input in Pad.swift and Keyboard.swift, the display in Screen.swift and the simulator target in SampleMac.swift. CodeActivity.swift uses CodeModel receipts. The exercise is seeded in CodeFixture.swift. The launch command is in the Makefile. The original iOS 18 interface stays available below iOS 26. The preview did not change the signed apps or the host.

Self-review found that dismissing the keyboard brought back the tab bar over Screen. Screen now owns the whole view and passed a retest after keyboard dismissal and after answering the question. A draft survived switching through Screen and Pad. The Pending sheet blocked a jump with a draft and then opened the intended conversation with the draft cleared. Cancel waited for the matching sample receipt. Tested both the system keyboard and deletion on the note. Retested zoom at 1.5× against a bright area, checked landscape and mirrored the edge gesture and queue sheet in Arabic. Build and screenshot evidence lives in build/next/native.

All 425 FerryKit tests passed. Both Debug and optimized Release simulator builds passed. Release executable had no sample fixture identifiers. The 22 new translations preserved 951 existing catalog entries. No independent review. Night checks caught white icons on light buttons. Fixed and retested the arrow, question count, tray, queue and composer in Night. System appearance follows the simulator in both directions while the app is running. Untested on a real phone or against an active Mac, including physical multi-touch and the iOS 18 fallback.

## What to prove

| Use | Design | Proof |
| --- | --- | --- |
| Pad | The woven pad reaches the edges. Keep Mac controls in reach with the system tab bar, a keyboard button and a pull tab for the shortcut tray. | Tap, drag and open the tray. Check the Mac keyboard and close it. |
| Screen | Remote picture with its aspect ratio preserved, controls over it, trackpad or system keyboard on request. | Use both controls without leaving the view. Review a Claude question over Screen. |
| Code | Reopen the same conversation after switching modes. See working sessions, requests and unsent replies in context. | See a Claude wait reason from a different conversation, cancel the sample, switch tabs with a draft. |
| Compatibility | Preserve iOS 18 and later controls and granted capabilities. Keep sample data in Debug only. | Build against the existing deployment target. Exercise English and Arabic. |

## Design and review

The gesture and result illustrations in ferry-explained.html and the interactive ferry-next.html are the visual references. Use the Loom faces, paper, ink and weave. Follow the native tab bar and toolbar patterns used in Apple's apps. Reuse the existing UIKit trackpad and text input, SwiftUI navigation, sheets, pickers and the real host permissions. Compare the current MainShell, which changes to Code and tears down Screen when Review is tapped, to a question sheet above the current view.

Three self-review passes before implementation, no independent sign-off.

- Interaction. Preserve a visible way to open the keyboard and the existing buttons for people who cannot swipe. Keep lower frequency buttons in the tray.
- State. A pending reply and an active session are different. Do not infer work from a queue or present a Codex approval on the phone. Keep the status reason tied to its actual receipt.
- Input. Keep the control surface clear of overlays and retain the release path for held input. Keep the sample desktop isolated from real sessions. Test dismissal, zoom and safe areas.
