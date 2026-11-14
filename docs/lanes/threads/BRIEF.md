# Lane threads-ferry: brief (2026-11-14 19:45)

You are one of two lanes working Hatim's open threads. The lead is the main Claude session; the other lane works on Linen in `~/Developer/Satr`. Do NOT create agents, subagents, or use the Agent tool for any reason; do all the work yourself.

## Read first (in this order)
1. `~/Desktop/ferry/CLAUDE.md` (repo rules), `docs/BUILD.md`, then `docs/PRD-code.md` sections on the session view (CODE-READ-*), the design contract, and Appendix C (build log).
2. `docs/CHECKPOINT-code.md` (section "New lead" is the latest state) and `docs/HANDOFF-code.md`.
3. `~/vault/wiki/concepts/Product build method.md`: the way we work. Follow it.
4. The board these threads come from: `~/vault/wiki/reviews/2026-11-14 - Open threads map.canvas` (JSON; the Ferry group).
5. `docs/design/code-screens.html` (the settled look of the Code screens).

Baseline: everything was committed locally at `8d92d68` (not pushed). Car work (`docs/PRD-car.md`, `docs/research/car/`, `spikes/car-gate/`) and `docs/research/backend/` are untracked and not yours: leave them alone.

## The work, in this order
**T1. Photos in a Code session** (top of the Ferry list). On the iPhone, in a session's composer, Hatim takes a photo or picks one from his library and it arrives in that Claude Code session as an image Claude can see, with his words. Use Apple's own controls: `PhotosPicker` for the library and the system camera (`UIImagePickerController` with `.camera`, wrapped) for taking one. Riskiest unknown first, as a spike on a real Haiku session: how an image reaches a running session through Ferry Host (for example the Mac saves it to a private folder outside any repo and the reply carries its absolute path, or a bracketed paste through the attach terminal, or what Claude Code itself does with a dropped image). Prove Claude actually received the image (it describes something only the image contains), not that the text arrived. Mind size (downscale on the phone, cap the bytes), privacy (owner-only folder, cleanup policy), and the Steer and lock rules the reply path already follows.

**T2. The session page reads well** (Hatim, 19:4x by voice, his words: "make sure that code session page in my iPhone in Ferry looks good ... for reading ... the text and the command and the table looks the same"). Today every message shows in the same font and size, so commands read like ordinary words, and Claude's Markdown tables arrive as jumbled text. Make the conversation view a good reading surface: Claude's prose at reading size, headings, lists, quotes, inline code and code blocks in the mono face with a quiet ground, tool lines ("Ran make test", "Edited docs/PRD.md +12 -3") clearly distinct from prose, your own prompts distinct from Claude's replies, and Markdown tables drawn as real tables (wide ones scroll sideways inside their block; the page itself never scrolls sideways). Right-to-left Arabic paragraphs keep their own direction. Night and Paper from the same tokens (`Design/Tokens.swift` only; no hand-mixed colours). Look at real transcripts with tables, code, long commands and Arabic (seed them through `CodeFixture` so every state draws on every run), and also look for rough edges he did not name (spacing, line length, how long tool output folds, the header, the composer). Screenshot each state at the phone's width, Night and Paper, English and Arabic, and judge the screenshots yourself before calling it done.

**T3. Apple's own back buttons.** The navigation bar is hidden and the Code screens (and `Ferry/Modes/More.swift`) draw their own `chevron.backward` buttons. Standing rule (Hatim, 2026-11-14): every iPhone control is the native iOS one by default (navigation bar and back button, toolbar buttons, menus, sheets, pickers, camera); a custom one is allowed only where iOS has nothing equivalent, with the reason written in the PRD build log. Switch the Code screens and More to the system navigation bar and back button, then audit every other Code screen control against this rule and fix or justify each.

Each item follows the method: reproduce first and save the evidence, write the exit test, fix, prove it in the real app (the simulator against the real Ferry Host and a real Haiku session; then the iPhone when it is reachable), write a PRD build-log entry when reality disagrees with the plan. New phone strings ship in English and Arabic (`docs/loc/ar-translations.json`). The lead runs one fresh-eyes review of your work at the end; fix what it finds.

## Shared Mac rules (the other lane and Hatim use the same machine)
- **Disk is tight** (about 3.5 GB free at 19:45). Every `xcodebuild`, `xcodegen`, `make build/test/sim/device` goes through `~/.lanes/xlock.sh <command...>` (one heavy build at a time across both lanes, refuses under 1.5 GB). Never create a simulator. Never delete anything outside your own build output and scratch; if the disk drops under 2 GB, stop and tell the lead in your log.
- **One simulator**, the booted iPhone 17 Pro `0D2AF19A-F817-4291-A412-58FBC04C1EA7`, shared in turns of about 10 minutes: take `~/.lanes/sim.lock` by hand only when a run starts (`set -o noclobber; echo threads-ferry > ~/.lanes/sim.lock`), `rm` it when done. Never a background loop holding it.
- **One iPhone** ("Eight", hardware ID in the Makefile `DEVICE`): same with `~/.lanes/eight.lock`. It is unreachable right now; installs wait until it shows as available in `xcrun devicectl list devices`. Anything that needs Hatim's hand on the phone (taking a photo, a tap test) goes into your log under "Needs Hatim" with exact steps; the lead asks him.
- **Never steal Hatim's focus**: drive the simulator only through idb and simctl; no osascript menu clicks, no `open -a Simulator`, no `activate`. Ferry's Mac key and click tests: check `build/idle` and that Ferry Probe is frontmost first (repo rule).
- Stop processes only by exact PID, never `pkill`. Never `rm` with a glob.
- Lanes never start a run in the background and wait for it: run checks in the foreground, one per Bash call, timeout up to 600000 ms. Stage your checks: quick targeted ones per iteration, the full test set once at the end.
- No commits and no pushes: the lead asks Hatim. Do not touch the vault: the lead writes it.

## Checkpoints and reporting
- Log: `docs/lanes/threads/LOG.md`, with a `## CHECKPOINT` block at the top (state, files touched, half-done edit, exact next step, how to rerun), rewritten at every milestone and at least every 20 minutes. Get every time from `date`.
- Read `docs/lanes/threads/LEAD-NOTES.md` at every milestone; the lead's instructions land there.
- Never leave a half-done edit across a pause: the tree compiles at every save.
- Hand off when about 20% of your context is left: finish the current item, write the handoff into the CHECKPOINT block, stop.
- Final report to the lead: per item, what is verified (with the evidence path and numbers), what is not, what needs Hatim, and every file you changed. Say plainly if anything failed.
