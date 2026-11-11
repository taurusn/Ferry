# Lane phonefix log: two iPhone bugs in Code mode

## CHECKPOINT
- 20:58 FIXED AND CHECKED ON THE SIMULATOR; Eight install pending (`docs/lanes/phonefix/install_eight.sh` in the background, a try every 2 minutes for 30 minutes from 20:57, result in `build/phonefix/install-eight.txt`; Eight unreachable at 20:55, 20:56, 20:57). The iPhone build in build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app (20:57) has every fix below.
- Bug 1, Hatim's words (17:22Z): "when I opened the code page and open the keyboard to start writing I can't see the text am writing". The reply field was never hidden (simulator with the software keyboard really up, same iOS 26.5 23F77 as Eight: shots 12, 14, 16, 19). What typed blind was **Keys on the bar**: it opened Ferry's Mac keyboard on the Code page and the text went to the Mac's front app, nothing shown (shot 21, before). Fixes: Keys inside a session goes where it takes typing (`CodeSessionView.keys()`: terminal keyboard, reply field, Type at the Mac, or the waiting card); `CodeModel.composing`, `openNew`, `openPalette` close the Mac keyboard (`closeMacKeyboard`, set by AppModel); the Mac key row echoes what was typed since the last Return (`AppModel.typedEcho`, `KeyAccessory.echoLine`, only with a Mac-reported field, never a password field). Shots after: 31, 33 (Keys to reply, Paper, Night), 39, 41 (Type at the Mac echo, Paper, Night), 45 (reply takes the keys from an open Mac keyboard), 47 (New prompt, Night).
- Bug 2: lane rest's code (switcher always, `terminalAppPane`, `openTerminalNext`) checked: 35 (iTerm Terminal side), 36, 37 (Bring here, lands on the live terminal; fixture says not connected), 49 (Arabic), 53 (Terminal app, Night, one sentence instead of two).
- Arabic for the five new sentences: `docs/lanes/phonefix/ar-phonefix.json`, merged by `merge_ar.py` (backups build/backups/*.pre-phonefix-*).
- Simulator restored 20:58: DevicePreferences ConnectHardwareKeyboard 1, device keyboard prefs true (`softkb.sh restore`), appearance light, text size large, Ferry terminated, lock removed. Nothing committed; no pushes.

## How to get the software keyboard on the headless simulator
A hardware keyboard attaches at every boot (backboardd "Hardware keyboard attached") whatever the Simulator prefs say. `docs/lanes/phonefix/softkb.sh` sets AutomaticMinimizationEnabled and HardwareKeyboardLastSeen false and reboots; then a tapped field brings the software keyboard up. Any `idb ui text` sends hardware key events and hides it again (and iOS sets both prefs back to true): type with `docs/lanes/phonefix/softtype.py "<text>"`, which taps the keys.

## Log
- 20:27 Read CLAUDE.md, docs/CHECKPOINT-code.md, docs/lanes/rest/LOG.md. Disk 9.3 GiB free. Build lock free. Simulator 0D2AF19A booted.
- 20:28 Read MainShell.swift, CodeView.swift, CodeSessionView.swift: no ignoresSafeArea(.keyboard) in the Code path; MainShell's content stack is `.frame(maxHeight: .infinity).clipped()` with the mode bar hidden while `code.composing`.
- 20:29 to 20:35 Hardware keyboard off (global pref already 0; per-device pref 1 set to 0); rebooted by simctl; Safari's address bar and Ferry's composer still had no software keyboard; device log showed a hardware keyboard attached at boot. AutomaticMinimizationEnabled false + reboot: the software keyboard shows. Stopping idb_companion to test it as the attacher was refused by the permission check; not needed.
- 20:36 Found lane rest working on the same two bugs (its LOG 20:32); messaged rest and the lead (ownership as above).
- 20:37 to 20:42 Fixture checks with the software keyboard: composer above the keys, typed text visible (12); New sheet Name field above the keys (14); text size XXXL composer still visible (16); text size back to large.
- 20:43 to 20:45 Found Hatim's own words in the session transcript (the lead's paraphrase said "composer"); reproduced the blind typing with Keys on the Code page (shot 21).
- 20:46 to 20:49 Built Keys routing, Mac keyboard closing, echo; simulator BUILD SUCCEEDED; shots 31 to 45.
- 20:52 Launch trap with the fixture's New sheet: `CodeModel.openNew` read `AppModel.shared` inside AppModel's own init (dispatch_once); replaced by a closure AppModel sets. Rebuilt.
- 20:53 to 20:57 iPhone builds need `generic/platform=iOS` while Eight is unreachable. Arabic merged; Terminal-app wording made one sentence; simulator and iPhone rebuilt (BUILD SUCCEEDED both); install loop started 20:57.
- 20:58 Records: PRD-code Appendix C "Lane phonefix", CHECKPOINT-code stretch. Simulator restored.
