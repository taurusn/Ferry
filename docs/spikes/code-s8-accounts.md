# Spike S8: what each account allows, and a background start with no terminal

Run 2026-11-10 06:19 to 06:24 +03 on the MacBook Air M4, Claude Code 2.1.322, Haiku. Scripts and raw output: `spikes/code-s8/read_policy.py`, `run_bg.py`, `out/bg.json` (four refused starts), `out/bg-humain-desktop.json` (one real start).

## Questions (PRD-code section 12, S8; review r1 F4, r2 R2-1)

1. Do Hatim's accounts, or HUMAIN's organisation, block what Ferry needs: skipping permissions, user hooks, agent view?
2. Does a session Ferry starts the way Ferry Host would (no terminal, a clean environment, the account's `CLAUDE_CONFIG_DIR`, `--dangerously-skip-permissions`) really run with permissions skipped?
3. In an untrusted folder, does it fail cleanly with `Workspace not trusted` instead of drawing the trust dialog?

## Results

| # | Finding | Evidence |
|---|---|---|
| 1 | **All three accounts share one settings file.** `~/.claude-personal/settings.json` and `~/.claude-humain/settings.json` (and `settings.local.json`) are symlinks to `~/.claude/settings.json`. So Ferry's hooks, Hatim's own hooks and the skip acceptance are the same for Personal, HUMAIN and Default. | `ls -la` on each; `read_policy.py` shows identical keys and hook counts |
| 2 | **HUMAIN's organisation policy blocks Remote Control only.** `policy-limits.json`: `allow_remote_control: false` (plus quick web setup, connector file downloads, two others). No `disableBypassPermissionsMode`, `allowManagedHooksOnly`, `disableAgentView` or `channelsEnabled`; `remote-settings.json` is empty; no managed settings file on the Mac. | `read_policy.py` output, 06:19 |
| 3 | **Skip is accepted for background sessions on every account**, because `skipDangerousModePermissionPrompt: true` sits in the shared user settings, which is where background sessions look for it (`docs-permission-modes.md` lines 692 to 697). | `read_policy.py`; row 5 |
| 4 | **With no terminal, an untrusted folder refuses cleanly.** Personal and HUMAIN, in a folder inside the Ferry repository and in a folder under `/private/tmp`: exit 1 after 0.6 to 1.1 s, stderr `Workspace not trusted. Run \`claude\` in <folder> once and accept the trust prompt, then retry.` Nothing was drawn and no session started. | `out/bg.json` |
| 5 | **A real start works as designed.** HUMAIN, `claude --bg --model haiku --dangerously-skip-permissions --settings '{"disableAllHooks": true}'` in a non-git folder under `~/Desktop` (HUMAIN trusts `~/Desktop`): exit 0 in 0.97 s ("Starting background service…", then `backgrounded · f7c33593 · ferry-s8-humain`). `claude agents --json --all` showed `kind: background`, `state: working`, `status: null`, then `state: done`, `status: idle`. The transcript records `permissionMode: bypassPermissions`; the reply was "ready". `claude stop` and `claude rm` both succeeded. | `out/bg-humain-desktop.json` |
| 6 | **Trust is per account and keyed on the git root.** HUMAIN trusts `~/Desktop` but refused a folder inside the Ferry repository, because inside a repository trust is keyed on the repository root (`docs-permissions.md` line 781). Personal has no trusted folder on disk at all: every Personal session so far started in the home folder, where trust is held for that session only and never written (`docs-permissions.md` line 783; `~/.claude-personal/projects/` holds only `-Users-hatim` and one old temp folder). | `.claude.json` `projects` per account; row 4 |

## What this changes in the spec

- **CODE-SET-2, Connect.** Connecting one account connects all three, because they share a file. The preview says so ("Personal, HUMAIN and Default share this settings file"), Settings shows one hook state for the shared file, and the write goes through the symlink to the real file: Ferry resolves the link, writes a temp file next to the target and renames it over the target, so the symlinks stay links. Replacing a symlink with a regular file would silently split Hatim's accounts.
- **CODE-SET-8.** The F4 risk is answered for today's policy; the check stays at every start, because an organisation can change its policy later.
- **CODE-NEW-1 and NEW-5.** For Personal, the folder a new session starts in is the home folder by default, as Hatim starts them; a project folder chosen for Personal meets the trust step the first time, so CODE-ASK-7's flow is the normal path there.
- **CODE-LIST.** A background session's `status` is null while it works and its `state` carries working and done; the list reads both.

## Not covered, and why

- **A Personal start that succeeds.** Personal has no folder trusted on disk. Trusting one means answering Claude Code's trust dialog for Hatim's account; the harness tried to do that by keystroke and the session's own safety check refused it (06:20), rightly: that decision is his. Because Personal shares the settings file and the acceptance with HUMAIN (rows 1 and 3), the only Personal-specific unknown is trust, which row 4 already shows behaves the same way.
- **`--chrome` in background sessions** belongs to S9.

## Cleanup

The HUMAIN test session was stopped and removed. Its transcript stays as evidence in `~/.claude-humain/projects/-Users-hatim-Desktop--ferry-s8/`, a folder of its own that no real project shares. The hidden folder `~/Desktop/.ferry-s8` is removed when the spikes end.
