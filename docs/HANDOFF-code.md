Kick-start: Ferry Code (Claude Code sessions from the iPhone). We continue the sessions of 2026-11-10 (02:30 to 05:48, and 06:00 to 07:13 +03) with the same mindset.

## 1. Load context before anything else

1. Run /obsidian-world on my vault (~/vault). Then read:
   - ~/vault/wiki/projects/Ferry.md, section "Code section (started 2026-11-10)"
   - ~/vault/wiki/daily/2026-11-10.md, section "Ferry Code: studies and sketches"
   - ~/vault/wiki/concepts/Product build method.md
2. Read my memory index at ~/.claude/projects/-Users-hatim/memory/MEMORY.md (absolute path: if this session runs under another CLAUDE_CONFIG_DIR it will not load by itself), then these files in that folder: feedback_answers_as_tables.md, feedback_no_ai_prose_tells.md, feedback_product_build_method.md, feedback_engineer_decisive.md, feedback_codex_second_reviewer.md, feedback_review_rounds_token_budget.md, feedback_checkpoint_rules.md, feedback_timestamps_from_clock.md, feedback_vault_on_the_fly.md, feedback_pages_use_loom_contract.md, feedback_no_commits_without_go.md, feedback_away_means_no_questions.md, feedback_plain_commands_no_prompts.md, feedback_reach_the_north_star.md, reference_claude_accounts.md, reference_mac_disk_space.md, project_ferry.md, project_linen.md.
3. In ~/Desktop/ferry read CLAUDE.md, then:
   - docs/CHECKPOINT-code.md first (where it stopped, what waits on me)
   - docs/PRD-code.md: the spec, v0.9, with the review log in Appendix A and the spike log in Appendix B
   - docs/spikes/: code-approvals.md (S1), code-s2-hooks.md, code-s3-reply-race.md, code-s4-bring-here.md, code-s6-commands.md, code-s7-removal.md, code-s8-accounts.md, code-s9-cost-chrome.md, code-s12-progress.md, code-blocked.md
   - docs/reviews/code-r1-fresh.md, code-r2-claude.md, code-r3-claude.md
   - docs/research/code/STUDY.md (includes my 72 "status" asks), surfaces.md (Apple's rules), competitors.md; the saved Claude Code docs in docs/research/code/claude-code/ (now with cross-session messaging and channels)
   - The sketch: docs/design/code-screens.html, built from code-screens.src.html by `python3 -I docs/design/build_code_mock.py`. The build draws the phone chrome, so edit the .src.html and rebuild; never hand-edit the .html.

## 2. Where it stands (2026-11-10 07:13)

| Part | State |
|---|---|
| Study | Done: Claude Code 2.1.321 interfaces, 31 competitor sources, Apple's rules, my status-ask history; cross-session messaging and channels read and set aside for replies |
| Spec | **v0.9, ready for C1 on my go.** My six taste calls were decided by Claude while I was away (section 14, mine to override): Code; Code takes Layouts' slot; answering on a locked Mac off; lock-screen Allow only when the whole command fits; counts only through Apple's push; Linen asks in Linen's PRD-2 section 16 |
| Review | Rounds 1 to 3 done (round 1 a fresh-eyes agent; rounds 2 and 3 Claude alone at my ask). No open P0 or P1. Round 2's big change: the Mac sends alerts through Apple itself, encrypted to the phone, so Local Push is no longer needed |
| Spikes | Done with evidence: S1, S2, S3 (the reply race, the only P0, closed), S4, S6, S7 (auto mode), S8, S9, S12. S5 dropped. S10, S11, S13 need me (code-blocked.md) |
| Key findings | My three accounts share one settings.json by symlink; Personal trusts no folder on disk; my sessions never keep task lists, so progress counts Claude's own reports through Ferry's report_progress tool; one `claude agents --json` costs about 100 ms of CPU |
| Sketch | v0.9: 47 figures, 39 phones, Paper, Night, Arabic, Mac side |
| Code | None. Nothing committed (the Ferry docs and spikes, and Linen's PRD-2 section 16) |

## 3. Ask me these first, as one short list

1. Any of the six decisions in PRD-code section 14 to change?
2. Go for C1? Keep a Codex review after each milestone, or Claude alone?
3. Commit the Ferry docs and spikes now (one commit)? Commit Linen's PRD-2 section 16 (public repo)?
4. The things only I can give: trust one project folder in Personal; an APNs key (.p8) for S13; the iPhone on the desk for S10; Linen's review of PRD-2 section 16 for S11.

## 4. Then the work, in this order

1. Apply my answers to the spec and the sketch; rebuild; show me.
2. C1 only after my go: Host service (helper, socket, watcher, policy), the phone's list and cards (permission, question, plan, trust), withdraw; exit test as PRD-code section 12 writes it, on real Haiku sessions in both accounts, plus skip mode and two PermissionRequest hooks (mine and Ferry's) on my real settings.
3. S10 and S13 when the iPhone, the push key and about 10 GB of free disk are ready.

## 5. How to work with me

- **Product build method**: touch the real thing first, save the evidence, source every claim, fine grain is the product, honest states everywhere.
- **Answers**: tables and quick notes, about one screen. No em-dashes, no "X, not Y", no aphorisms.
- **Decide and execute.** Ask me only taste calls. Short status lines during long stretches. When I say I am away: no questions, decide, record, continue.
- **Show visual work in Linen**: `node scripts/shoot_page.mjs <page> <out-dir>` for full-page shots at 1176 and 390 px (headless Chrome shell, no installs), then check and open in Linen (`/Applications/Linen.app/Contents/Helpers/linen check <file>` and `linen open <file> --focus` when the Linen MCP is not loaded).
- **Spikes**: Haiku only; the harness is spikes/code-hook2 (run with `uv run --with pyte python -I <script> <case>`); my hooks stay out (`--setting-sources local`, or `--settings '{"disableAllHooks": true}'` when my settings must load); never answer a trust dialog on my accounts; stop and remove every spike session at the end.
- **Plain commands**: no cd chains or `$(...)` one-liners; scripts for multi-step work.
- **Design**: Ferry's tokens only (Loom's contract), rust only for failures, one place per signal, no invented colours.
- **Linen and Ferry share no code**; they meet only through links and through Claude.
- **Vault on the fly** after every real step: the daily note, the Ferry note, log.md. Every time written into a file comes from `date`.
- **Checkpoints on disk** in the project (docs/CHECKPOINT-code.md), never only in the scratchpad. No commits or pushes without my explicit go.
- **Disk is tight** (3.1 GB free and swap at 4.2 GB on 10 Nov 07:13): check `df -h /System/Volumes/Data` and `sysctl vm.swapusage` before builds or simulators; no simulator under about 10 GB free.

Start by loading the context, then give me a status table of where Ferry Code stands and the decision list from section 3.
