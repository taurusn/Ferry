# Lane c4: Ferry Code milestone C4, and what is left before Hatim's own use

Started 2026-11-10 by the lead (session 47e42d38, past its context line; it only relays). Hatim: "please finish the work". He is at the Mac but asked for autonomy: decide, record in your log, continue; ask nothing. **Do not create agents. No commits, no pushes.** Plain commands only: absolute paths, no `cd` chains, no `$(...)`; multi-step work in a script under `docs/lanes/c4/`.

## Read first
`/Users/hatim/Desktop/ferry/CLAUDE.md`; `docs/CHECKPOINT-code.md`; `docs/PRD-code.md` sections 6.8, 6.9, 7, 8, 10, 12 (C4 row) and Appendix C (C1 to C3 build logs); the lane logs `docs/lanes/c2-mac/LOG.md`, `c2-phone/LOG.md`, `c3/LOG.md`; the sketch `docs/design/code-screens.src.html` (figures 05, 15, 16, 17 states, the Night and Arabic figures, the Mac figures).

## State you start from
- C1 to C3 built, tested, installed: Ferry Host (Debug) in /Applications, Ferry on the iPhone "Eight".
- Hatim clicked Connect: Ferry's hooks are in his shared `~/.claude/settings.json`. So every PermissionRequest in all his sessions reaches Ferry Host, which holds it while any paired phone has the Claude Code grant (the simulator phone "iPhone 17 Pro" has Answer and Steer from the tests). Never edit `~/.claude/settings.json` yourself.
- His iPhone ("iPhone", iPhone 15 Pro) has no Claude Code switch yet: turning it on is his click (the safety check refuses grants from a script).

## Build (C4 and the open items)
1. **CODE-NOTE-1 and CODE-LIST-5**: inside Ferry, on every mode, a banner under the top band when a session starts needing you (once per item), and a small Code chip in the top band with the waiting count; a tap opens the oldest waiting card.
2. **CODE-HOST-4 History**: Ferry Host records every answer, reply, start, stop, interrupt and terminal open (phone, account, session, tool and input digest, decision, time); Settings shows it.
3. **The phone's Settings**: a Claude Code section (what this phone may do, read only, with where to change it at the Mac) and the bottom bar settings of figure 05 (five slots; Layouts in More with Pin to bar; pinning asks which mode moves to More).
4. **A send during a reconnect** (C2 build log): `codeSay` and the other code commands wait up to 5 s for the session to come back before failing.
5. **Arabic** for every Code string on the phone and the new Mac strings, through the project's translation file (`docs/loc/ar-translations.json`, see CLAUDE.md and how earlier Arabic passes were done in the PRD's build log); Claude's words, commands, paths and code keep their own direction; check RTL layouts.
6. **Night** pass over every Code screen.
7. **Lock-screen alerts (CODE-NOTE-2)** need Hatim's APNs key (.p8), which only he can make and place: do not build the push path; record it as waiting on the key (spike S13).
8. **Exit test (PRD section 12, C4)**: screenshots of every Code screen in Paper and Night, English and Arabic, from the simulator (fixture where a live state is hard to reach), checked by eye against the sketch; the section 4 measures that can be taken on the simulator against the real Mac (prompt to card, tap to answer, withdraw), each with its method. The measures on the iPhone itself need Hatim: write a 15-minute checklist for him (`docs/lanes/c4/IPHONE-CHECKLIST.md`) instead.
9. At the end, turn the simulator phone's Claude Code grant off through the Debug test host (`spikes/code-c1/host.sh`, then `build/hostctl "code-grant:iPhone 17 Pro:"`) so Ferry stops holding Hatim's prompts for a phone nobody watches; then put the new Debug Ferry Host in /Applications and open it (stop the test host by exact PID first), and install Ferry on Eight (`xcrun devicectl device install app --device 00008130-000E719C2E3A001C build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app`).

## Rules
- Builds only through `scripts/lanes/xb.sh` (lock). `df -h /System/Volumes/Data` before each build; under 3 GB stop and report.
- Simulator 0D2AF19A-F817-4291-A412-58FBC04C1EA7 only, by idb or simctl; never raise the Simulator app. **Screenshot before every tap**: if Ferry opens its Mac keyboard (Follow focus with iTerm in front), keys go into Hatim's iTerm; close it with Done first.
- Haiku only for any test session; stop and `claude rm` every session you start; test folders under `~/Desktop/.ferry-c4`, removed at the end; never answer a trust dialog.
- Records at the end: `docs/CHECKPOINT-code.md` (C4 section and what is left), `docs/PRD-code.md` Appendix C (C4 build log) and its status line, the vault daily note `~/vault/wiki/daily/2026-11-10.md` (or the day's note after midnight), `~/vault/log.md`, the Ferry vault note, `~/.claude/projects/-Users-hatim/memory/project_ferry.md`. Times from `date`.
- Keep `docs/lanes/c4/LOG.md` with a `## CHECKPOINT` block at the top, rewritten at each milestone and at least every 20 minutes.

## Report (under 250 words)
What is built and checked with evidence paths, what waits on Hatim (his iPhone switch, his push key, the checklist), and what is still not done.
