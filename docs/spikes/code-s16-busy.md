# Spike S16: an interactive session reads "busy" between turns (2026-11-16 12:09 to 12:20, lane busy-fix)

**Question.** Hatim's reply at 11:58 was held as "Waits until Claude's question is answered" while session d196019c sat at its prompt (Ferry Host log: `11:58:14.975 code say d196019c start iTerm chars=63`, `11:58:15.275 code say d196019c waits: busy`). Does Claude Code report an interactive session as `busy` between turns while it has background work, and what does report the turn?

**Setup.** `spikes/code-busy/spike.py`: a throwaway interactive Claude Code 2.1.325 session (Haiku, the plain sign-in, `--setting-sources local` so Hatim's settings and Ferry's real hooks stay out, logging hooks only, `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` as his settings set it) in a pseudo-terminal the script owns, in `build/busy/ws` (inside the trusted repo, so no trust prompt). Never Hatim's iTerm windows or sessions. A sampler read `claude agents --json --all` and the session's own status file (`~/.claude/sessions/<pid>.json`, the file the list is built from) every second; hooks logged UserPromptSubmit, Stop, SubagentStop, PreToolUse, PostToolUse. Raw output in `spikes/code-busy/out/` (local only).

## Answer

**Proven.** Claude Code's session file has a fourth status, `shell`: the turn has ended and background shells are still running. `claude agents --json` reports `shell` as `busy`. A background subagent keeps the file at `busy` after the turn's Stop. An idle in-process teammate does not (the session reads `idle`). A question dialog reads `waiting` in both, background shell or not. An interrupt (Esc) fires no Stop hook; the file goes `idle` (or back to `shell`) at once. Every turn end writes a mark in the transcript (`stop_hook_summary` and or `turn_duration`, an `end_turn` or synthetic assistant entry, or `[Request interrupted by user`); every turn start writes a prompt, a `queue-operation` dequeue or a `scheduled_task_fire` first.

So Ferry's gate 0 ("Claude at rest": the list does not say busy) held Hatim's reply because session d196019c had a background Bash running (the Tack server, `run_in_background`, from about 07:58). His transcript: the turn ended 11:57:34 (`stop_hook_summary`), Ferry read `busy` at 11:58:15, and the next turn began at 11:58:49 (his own message typed at the Mac). The teammate "ar-stage" was not the cause (phase t).

## Rows (exact, from `out/*/events.log`)

| Phase | Time | `claude agents` row (status) | Session file | Note |
|---|---|---|---|---|
| a, plain turn | 12:09:43.909 | `busy` | `busy` 12:09:43.835 | prompt sent 12:09:43.773 |
| a | 12:09:45.887 | `idle` | `idle` 12:09:45.694 | Stop hook 12:09:45.684 |
| a, 5 s after Stop | 12:09:50.978 | `{"pid": 42600, "kind": "interactive", "sessionId": "b59375ff-…", "name": "ws-af", "status": "idle"}` | `idle` | nothing running |
| b, background Bash `sleep 300` | 12:09:53.979 | `busy` | **`shell`** 12:09:53.923 | Stop hook 12:09:53.914 |
| b, 5, 15, 30 s after Stop | 12:09:59.092, 12:10:09.223, 12:10:24.360 | `{"pid": 42600, "kind": "interactive", "sessionId": "b59375ff-…", "name": "ws-af", "status": "busy"}` | `shell` 12:09:53.923 | no turn; the transcript's last entries are `end_turn` "STARTED", `stop_hook_summary`, `turn_duration` |
| b, sleep killed by exact pid 12:10:24.398 | 12:10:25.263 | `busy` | `busy` 12:10:24.407 | the task notice starts a real turn: UserPromptSubmit 12:10:24.466 |
| b | 12:10:27.273 | `idle` | `idle` 12:10:26.453 | Stop 12:10:26.448 |
| c2, background subagent (`python3 -c 'import time; time.sleep(35)'` in its own foreground) | 12:13:49.168, 12:13:59.331, 12:14:09.495 (5, 15, 25 s after Stop 12:13:43.596) | `{"pid": 46364, "kind": "interactive", "sessionId": "2df22aaf-…", "name": "ws-f6", "status": "busy"}` | `busy` 12:13:40.505 (not rewritten at Stop) | the transcript's last decisive entries: `end_turn` "LAUNCHED", `stop_hook_summary`, `turn_duration` |
| c2, hand-back turn | 12:14:21.267 to 12:14:22.447 | `busy` | `busy` (not rewritten) | UserPromptSubmit and Stop hooks; transcript: `queue-operation` dequeue, then meta user entries, then the answer |
| c2 | 12:14:22.947 | `idle` | `idle` 12:14:22.460 | |
| t, teammate "idler" spawned and idle | 12:11:48.579, 12:12:03.733, 12:12:28.905 | `{"pid": 44700, "kind": "interactive", "sessionId": "9a1d36c6-…", "name": "ws-4d", "status": "idle"}` | `idle` 12:11:47.654 | an idle teammate keeps nothing busy |
| t, after TaskStop | 12:12:36.509, 12:12:51.666 | `idle` | `idle` 12:12:31.299 | |
| w, background Bash running, then AskUserQuestion | 12:19:58.284 | `busy` | `shell` 12:19:53.869 | between turns |
| w, the question dialog open | 12:20:06.152 | `{"pid": 50776, "kind": "interactive", "sessionId": "af6a3a21-…", "name": "ws-1c", "status": "waiting", "waitingFor": "input needed"}` | `waiting` 12:20:03.961 | asking wins over the shell |
| w, Esc on the dialog | 12:20:07.233 | `busy` | `shell` 12:20:06.221 | no Stop hook; transcript `[Request interrupted by user for tool use]`, `turn_duration` |
| i, foreground tool, then Esc 12:15:32.752 | 12:15:33.714 | `idle` | `idle` 12:15:32.829 | no Stop hook; transcript `[Request interrupted by user for tool use]`, no `turn_duration` |

Phase c (12:10:51) showed the same as c2 with a subagent that backgrounded its own `sleep 40` (Claude Code refuses a standalone `sleep 40` in the foreground): the file read `busy` while the subagent ran and `shell` once only its background sleep was left.

## Also seen

- The transcript writes the prompt line 30 to 40 ms before the session file turns `busy` (12:13:40.473 against 12:13:40.505), so a fresh read never sees a new turn in the file before the transcript.
- After a turn that a hand-back started, Claude Code appended a dequeued `<task-notification>` user line (12:14:22.458) and meta lines with no turn after them; the list read `idle`. A transcript rule alone would read that as a turn starting.
- Local commands (`/exit`) write `<command-name>` and `<local-command-stdout>` user lines without a turn.
- API failures end the turn with a synthetic assistant entry (`model: "<synthetic>"`, `isApiErrorMessage: true`, seen in Hatim's transcript 81e6a07b on 2026-11-14).

## What Ferry does with it (lane busy-fix)

Claude is "in a turn" only when Claude Code's own session file says `busy` (or, without the file, the list does) **and** the transcript's newest turn mark is not an end. `shell` and `idle` are at rest; `waiting` from the list or the file is asking. FerryKit `CodeTurn` holds the rule and its tests; `docs/lanes/busy-fix/LOG.md` has the audit of every reader.
