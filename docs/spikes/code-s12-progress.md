# Spike S12: where "step 4 of 8" can come from

Run 2026-11-10 06:59 to 07:01 +03, Claude Code 2.1.322. Scripts `spikes/code-s12/scan_tasks.py`, `ferry_progress_mcp.py`, `run_s12.py`; output `spikes/code-s12/out/`.

## Results

| Question | Answer | Evidence |
|---|---|---|
| How often do Hatim's sessions keep a task list? | **Never.** 198 transcripts since 2026-09-01 across the three accounts hold no call to `TaskCreate`, `TaskUpdate`, `TaskList` or `TodoWrite`. The only task-named tool is `TaskStop` (320 calls, stopping background tasks); `ExitPlanMode` appears 8 times. Since 10-20: 52 main sessions with 3 or more prompts, 35 of them with 40 or more, none with a task list. | `scan_tasks.py` (counts only) |
| Why | The task tools are on by default only for Opus 4.7, Sonnet 4.6, Haiku 4.5 and older models; on newer ones Claude Code leaves them out unless `CLAUDE_CODE_ENABLE_TODO_TOOLS=1` or `--allowedTools TaskCreate` opts in, because "Claude keeps track of multi-step work without a written checklist" (tools reference, "Task tool availability", read 2026-11-10). Hatim runs Opus 5.5, and the TaskCreated hook "doesn't fire" without the tools (`docs-hooks.md` line 2685). Spike S2's headless runs said the same. | `docs/research/code/claude-code/docs-hooks.md`; tools reference |
| Does a Ferry tool reach Ferry? | Yes. A stand-in MCP server (stdio, one tool `report_progress`) received the call with every field: step, done 3, total 8, next visible, estimate. 4.9 s run. | `out/R1.json` |
| Does Claude report without being asked each time? | Yes, with one standing line in the system prompt ("When work has more than one step, call the ferry report_progress tool when a step finishes…") on a three-step job: three calls, 1 of 3, 2 of 3, 3 of 3, each with the step and what comes next. | `out/R2.json` |

## What this changes in the spec

- **CODE-PROG-1's main source moves.** For Hatim's models the task list is empty, so counted steps come first from Claude's own reports through Ferry's `report_progress` (CODE-PROG-6), shown as "Claude's count" with the dotted ring; from the task tools only where a session has them (an older model, or `CLAUDE_CODE_ENABLE_TODO_TOOLS=1`, which Ferry offers per account and leaves off, because it changes his sessions and costs context); and running subagents and background tasks count as lanes. With none of these, Ferry shows no number, only the latest step and the elapsed time.
- **CODE-PROG-6 becomes the main path**, with the one CLAUDE.md line added on the owner's click, as written.

## Not covered

- Opus 5.5 with the line in CLAUDE.md rather than the system prompt; the rule is Haiku for spikes, so this is measured in C2 on a real session with Hatim's go.
- How often a long session reports in practice (once a minute at most is asked); the watchdog's reminder (CODE-WATCH-7) covers a session that stops reporting.
