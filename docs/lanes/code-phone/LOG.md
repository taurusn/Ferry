# Lane code-phone: Ferry Code C1, the phone side

## CHECKPOINT (2026-11-10 12:53): lane done
- State: phone side of C1 built and checked against the demo fixture on the simulator (16 screenshots in build/code-c1/phone/). Not yet run against a real Ferry Host.
- Files: Ferry/Modes/Code/{CodeModel,CodeFixture,CodeParts,CodeView,CodeCards}.swift (new); Ferry/App/AppModel.swift, Ferry/Modes/MainShell.swift, Ferry/Modes/More.swift, Ferry/Connection/MacConnection.swift (edited). Scripts: docs/lanes/code-phone/gen.sh, shot.sh.
- Next (main lane): end-to-end with the real host; Arabic strings at C4; the trust card is ready but not wired (C2).
- Rerun: docs/lanes/code-phone/gen.sh; scripts/lanes/xb.sh -scheme Ferry -configuration Debug -destination 'platform=iOS Simulator,id=0D2AF19A-F817-4291-A412-58FBC04C1EA7' build; shot.sh <name> open=<askID|first> [appearance=dark] [withdraw=3] [grant=answer].

## Log
- 12:42 started (forked from the main lane).
- 12:45 wrote CodeModel, CodeFixture, CodeParts, CodeView, CodeCards; wired AppModel (Mode.code, barModes), MainShell, More (Layouts row), MacConnection (supportsCode, .code event, locked rule, reset on revoke).
- 12:48 gen.sh (xb.sh runs xcodebuild only, so `xb.sh gen` cannot work); simulator build succeeded first time.
- 12:49 to 12:51 screenshots 01 to 09 in build/code-c1/phone/; read each. Fixes: Markdown bold invisible in Thmanyah (no bold face), working mark too small, group count (sessions) vs "4 waiting" (asks).
- 12:52 rebuilt; bold headline in Medium, working mark 20x9, "1 more waiting".
- 12:52 idb drive: pick option, Next, two checks, Send; fixture answered, card showed "Sent", advanced to the next ask after 1.5 s.
- 12:53 outcome wording per kind (question, plan, permission); More shows Layouts; app terminated on the simulator, appearance back to light.
