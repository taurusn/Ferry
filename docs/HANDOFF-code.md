# Ferry Code: hand-off to a new lead session (2026-11-11 18:50)

The previous lead (session 47e42d38, Personal account) ran far past its context line and handed off at Hatim's ask. Read this file, then `docs/CHECKPOINT-code.md` (its last sections are the newest), then `docs/PRD-code.md` (status line, sections 6 to 12, and Appendix C, the build log of C1 to C4, the lanes rest, phonefix and push).

## Load first
- Vault: run /obsidian-world; read `~/vault/wiki/projects/Ferry.md` (Code section), `~/vault/wiki/daily/2026-11-10.md` and `2026-11-11.md`, `~/vault/wiki/concepts/Product build method.md`.
- Memory (`~/.claude/projects/-Users-hatim/memory/`): `project_ferry.md`, `feedback_answers_as_tables.md`, `feedback_no_ai_prose_tells.md`, `feedback_no_commits_without_go.md`, `feedback_engineer_decisive.md`, `feedback_reach_the_north_star.md`, `feedback_checkpoint_rules.md`, `feedback_timestamps_from_clock.md`, `feedback_vault_on_the_fly.md`, `feedback_plain_commands_no_prompts.md`, `reference_claude_accounts.md`, `reference_mac_disk_space.md`, `feedback_context_handoff_before_compact.md`.
- Ferry: `CLAUDE.md`, `docs/BUILD.md`.

## Where it stands
| Part | State |
|---|---|
| C1 to C4 (answer, follow, reply, start, terminal, chip and banner, history, settings, Arabic, Night) | Built, tested on real Haiku sessions, installed on Hatim's iPhone "Eight"; a real question answered from his phone (11-10 18:04) |
| Lane rest (review: 2 P1 fixed; Bring here; slash command palette; quick controls; report_progress tool and watchdog) | Built and tested on the Mac; phone screens checked on fixtures only |
| Lane phonefix (Keys types into the open session with a live echo; Conversation/Terminal switcher on every session) | Installed on Eight 11-11 10:29 |
| Lane push (APNs alerts encrypted to the phone, notification service extension, Live Activity, Mac settings Off/Counts only/Words) | On Eight: alerts arrive with Ferry closed; Deny (11:10:50) and Allow once (18:42:09, phone unlocked, no Face ID prompt) from the alert's menu reach the Mac; Live Activity registered. Records: `docs/spikes/code-s13-push.md`, `docs/lanes/push/LOG.md` |
| Commits | `456cc34` (C1 to C4), `6a6b4dd` (rest and phonefix work). **Push lane work and the tap fix are not committed**: a commit needs Hatim's explicit go (one go, one commit). Never push. |

## Running at hand-off
Lane **push** (an agent of the old session) is building one fix: tapping an alert, or its Open in Ferry action, opens that ask's **session view** in Code with **that ask's card** on top (today a tap only switches to the Code tab; Hatim saw a card but no session page, 18:46). It checks on the simulator, installs on Eight, records in its log, then stops. Read `docs/lanes/push/LOG.md` for whether it finished; if not, finish it yourself (`Ferry/App/PushAgent.swift` `openAsk`, Ferry/Modes/Code).

## Next, in order
1. **Tap test with Hatim**: one fresh real alert (the lane's script and steps are in `docs/lanes/push/LOG.md` and `spikes/code-push/`); he taps it; expect that ask's session with its card. Record it.
2. Ask Hatim for the **commit go** for everything after `6a6b4dd`.
3. The **Dynamic Island** buttons (S10): decided by the old lead, his to override: the island shows "1 approval waiting" with Deny and Open in Ferry, no Allow, because Live Activity content is not encrypted and the spec keeps commands off Lock Screen surfaces (CODE-ISL-6). Build with Hatim holding the phone.
4. Not run yet: Time Sensitive alerts, the 2-hour priority-5 Live Activity run, a cellular test, Allow once with Face ID on a locked phone, the rest of `docs/lanes/c4/IPHONE-CHECKLIST.md`.
5. Hatim's own clicks, still open: Ferry Host Settings, Progress tool, Add…; under Personal, `claude auth login` before 11-12 to 11-15 and `claude` once in a project folder (Personal trusts no folder; Claude Code never trusts Home).

## Rules that held
- The safety check refuses, from a script: writing hooks or MCP entries into `~/.claude/settings.json`, granting a phone's permissions, answering trust dialogs. Those are Hatim's clicks.
- Test sessions: Haiku only, in `~/Desktop/.ferry-<x>` (HUMAIN trusts Desktop folders), stopped and `claude rm` at the end. His settings allow `Bash` outright, so only removals of the working folder or questions always ask.
- Simulator 0D2AF19A only, by idb or simctl; screenshot before every tap (Ferry's Mac keyboard can open toward iTerm and type into his session).
- Builds through `scripts/lanes/xb.sh` (lock); disk check first.
- The APNs key `ND8QW9Q7QF` lives at `~/Library/Application Support/Ferry Host/apns/` (only copy; never print, log or commit it).
- Times from `date`. Vault on the fly. Checkpoint after every step. Hand off at 80% context (`~/Desktop/Kit/ctx-meter/ctx.py`).
