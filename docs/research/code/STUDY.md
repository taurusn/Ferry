# Ferry Code: the study

2026-11-10, before any design or code. Three parts: what Claude Code itself offers (read on this Mac and in its docs), a spike on the riskiest question, and the competitors. Details: `claude-code/` (saved docs), `../../spikes/code-approvals.md`, `competitors.md`.

## Two-minute read

| Question | Answer | Source |
|---|---|---|
| Can Ferry see every session on the Mac? | Yes. `claude agents --json` lists every live session, interactive or background, with its folder, status (busy, waiting, idle) and what it waits for (permission prompt, input needed). Claude Code documents it as the supported way to read state from outside. Read live: three sessions on this Mac at 03:00. | 1, 2 |
| Can Ferry answer prompts from sessions started in iTerm? | Yes, through an HTTP `PermissionRequest` hook Ferry Host listens to. Questions and plans go through the same hooks with the answer in `updatedInput`. | 3, 4 |
| Does the Mac lose its prompt while the phone holds it? | No. The terminal shows the same prompt; the first answer wins; an answer at the Mac leaves Ferry's copy open, so Ferry must notice and withdraw it. | 4 |
| Can Ferry start sessions? | Yes: `claude --bg` with a prompt in any folder, under either account; `claude attach` opens one in a terminal Ferry owns. New folders ask for trust first, defaulting to "No, exit". | 1, 2, 4 |
| Two accounts? | Each account is its own config folder with its own sessions and sign-in. Hatim's launches: Personal `CLAUDE_CONFIG_DIR=~/.claude-personal claude --resume --dangerously-skip-permissions --chrome` (Claude Max) and HUMAIN `CLAUDE_CONFIG_DIR=~/.claude-humain claude --resume` (Claude Team), which Ferry's profile also starts with skip and Chrome at his request. The plain `~/.claude` (a Team sign-in) has live sessions too and must run with no variable set. The switch belongs at the top of the New session sheet, and Resume is a first-class tab. | 2, 5, 8 |
| What still asks | Auto mode is the default, and Hatim skips permissions on both accounts, so most tools never ask. What still asks in every mode: questions, plan approvals, explicit ask rules, MCP tools that need interaction, and `rm` on a critical path, which in skip mode counts down two minutes in the terminal and is then denied. Answering is rare and matters when it happens. | 4, 9 |
| Slash commands? | Each session's full list (built-ins, skills, plugins, MCP prompts, with argument hints and aliases) and its models come back from the stream-json `initialize` request; Hatim wants every one reachable from Ferry. | 10, 5 |
| Why not Anthropic's Remote Control? | Off on the Team sign-in by organisation policy (printed in every spike session, which ran on the plain `~/.claude`); Personal is Claude Max and was not tested. It routes through Anthropic, needs a claude.ai plan, sees only sessions put into it, and its iOS notification shows only the tool name with only Deny. | 4, 6, 8 |
| What competitors miss | They see only sessions they launch, route through their servers, and handle the approval race badly (Moshi blocks the Mac until the phone times out; CloudCLI cancels after 55 s). | 6 |
| Lock-screen prompts without a cloud? | Possible at home through Apple's Local Push Connectivity on matching Wi-Fi, if Apple grants the `app-push-provider` entitlement; Apple describes it for networks without APNs, so it may be refused. Away from home needs the relay. | 7 |

## Words used here

- **Session**: one Claude Code conversation, running in a terminal (interactive) or under Claude Code's background supervisor (background).
- **Hook**: a call Claude Code makes at a set moment (before a tool runs, when it needs permission, when a turn ends). An HTTP hook posts the event to a web address and can answer with a decision.
- **Permission prompt**: Claude Code asking before it runs a command, edits a file or uses a tool.
- **Auto mode**: Claude Code's default now: a classifier approves lower-risk actions and blocks the rest without asking.
- **Background session**: one started with `claude --bg` or sent there with `/bg`; it keeps running without a terminal and can be attached later.
- **Config folder**: where an account's sign-in, settings and sessions live; `CLAUDE_CONFIG_DIR` picks it.
- **Pseudo-terminal (PTY)**: a terminal a program can own, so Ferry Host can run `claude attach` and pass the screen to the phone.

## Sources

1. `claude --help`, `claude agents --help`, `claude remote-control --help`, Claude Code 2.1.321, run on this Mac 2026-11-10.
2. https://code.claude.com/docs/en/agent-view.md, saved as `claude-code/docs-agent-view.md`, read 2026-11-10 (lines 129 to 150, 789 to 900).
3. https://code.claude.com/docs/en/hooks.md, saved as `claude-code/docs-hooks.md`, read 2026-11-10 (lines 499 to 539, 1954 to 2072, 2128 to 2230, 2516 to 2610).
4. Spike S1, `docs/spikes/code-approvals.md`, evidence in `spikes/code-hook/out/`, run 2026-11-10 03:17 to 03:22.
5. Hatim, 2026-11-10: "sometimes i need to switch between accounts when i open new session ... one for personal account and one for humain account"; vault daily 2026-10-31 (the HUMAIN config folder).
6. `competitors.md`, 31 sources in `sources/`, read 2026-11-10.
7. Apple, Local Push Connectivity and NEAppPushProvider, saved as `claude-code/apple/*.json`, read 2026-11-10.
8. Hatim, 2026-11-10, the two launch commands; `claude auth status` and each folder's `.claude.json` `oauthAccount.organizationType` read on this Mac (claude_max for Personal, claude_team for HUMAIN and the plain folder).
9. https://code.claude.com/docs/en/permission-modes.md, saved as `claude-code/docs-permission-modes.md`, read 2026-11-10 (lines 34 to 46, 787 to 945).
10. https://code.claude.com/docs/en/agent-sdk/typescript.md and commands.md, saved as `claude-code/docs-sdk-typescript.md` and `docs-commands.md`, read 2026-11-10.

## Status asks (read from Hatim's transcripts, 2026-11-10)

Read from the user prompts in `~/.claude*/projects/*/*.jsonl`, short prompts starting with "status", "status now", "status in a table" or "what's left", de-duplicated by time and text.

| Measure | Value |
|---|---|
| Distinct status asks, 2026-10-22 to 11-07 | 72 |
| Busiest day | 14 (2026-11-03) |
| Closest together | "status now" at 20:05, 20:06 and 20:09 on 2026-11-07 |
| Replies that used a table | 25 of 71 |
| Replies with a percentage | 25 of 71 |

What the replies carried, again and again (three read in full from 2026-11-07): where the work is now; what changed since the last check ("Not much has changed since the last check two minutes ago"); what comes next and when the first visible result lands ("likely within the next half hour"); that nothing is stuck ("normal for this stage; nothing is stuck"); working memory ("30% of its working memory"); and the age of saved progress notes ("11 minutes old, still inside the 20-minute rule"). Ferry's CODE-PROG features answer exactly these, counted rather than asked.

Claude Code supports counting them: `TaskCreated` and `TaskCompleted` hooks carry `task_id` and `task_subject` (`claude-code/docs-hooks.md` lines 2683 to 2760); the status line's `context_window.used_percentage` and `cost.total_duration_ms` show the same working-memory and time figures (`claude-code/docs-statusline.md` lines 181 to 186).
