# Spike S2: questions and plans from outside, fail-open, hooks added mid-session, and what hooks cost

Run 2026-11-10 06:27 to 06:32 +03 on the MacBook Air M4, Claude Code 2.1.322, Haiku 5.5, the plain `~/.claude` sign-in (Claude Team; it trusts the Ferry repository, as in spike S1). Hooks lived in `spikes/code-ws/.claude/settings.local.json` and every session ran with `--setting-sources local`, so Hatim's own hooks stayed out.

The parts are the design's own: `spikes/code-hook2/ferry_hook.c` is a prototype of Ferry's helper (exec-form command hook, Unix socket, prints nothing and exits 0 when the host is absent, never exits 2, async mode gives up after 200 ms); `harness.py` plays Ferry Host on a Unix socket and runs real interactive sessions in a pseudo-terminal rendered with `pyte`; `run_s2.py` and `run_s2_cost.py` are the cases. Raw output per case in `spikes/code-hook2/out/s2-<case>/` (events.log, screens.txt, result.json, hook-input.json).

## Results

| Case | What happened | Verdict |
|---|---|---|
| **Q1** a question, answered by the host after an 8 s hold | PermissionRequest fired for `AskUserQuestion` 4.9 s after start. The terminal showed the question during the hold. The host answered with `updatedInput` (the questions echoed plus `answers: {"Which colour?": "Blue"}`); the tool result read `"Which colour?"="Blue"` and Claude replied "Blue". | Questions work through PermissionRequest, with the terminal still in charge |
| **Q2** the same, the person presses Enter at +5 s, the host answers "Blue" at +20 s | The terminal's answer (the first option, Red) went through at once; the host's later answer was written and ignored; the tool result and the reply were "Red". | First answer wins for questions too |
| **P1** plan mode, the host approves after a 6 s hold | PermissionRequest fired for `ExitPlanMode` with the plan's Markdown and file path injected into `tool_input`. The terminal showed the plan during the hold. Approval by echoing `tool_input` in `updatedInput` ended plan mode, and the next step (a Bash call) came to the host as its own PermissionRequest. | Plans work through PermissionRequest |
| **F1** hooks connected, no host listening | The helper found no socket and exited 0; the terminal's own prompt appeared 2.5 s after start, as without Ferry; Enter allowed it; no hook error anywhere. | Fail-open holds |
| **F2** the blocking hook points at a helper that does not exist | Same as F1: the normal prompt, no notice on screen, no hook failure record in the transcript. | A missing helper is silent in 2.1.322 |
| **H1** the hook file written after the session started | The next permission request reached the host 1.8 s after the second prompt. | Hook changes reach running sessions |
| **A1** `claude -p`, async PostToolUse, TaskCreated, TaskCompleted, Stop, SessionStart | The host received SessionStart, four PostToolUse and Stop; no hook error; the run took 7.2 s. The "broken pipe" lines in the log are the host replying to a helper that, correctly, did not wait. | Async hooks deliver |
| **M1** the same with every async hook pointing at a missing helper | The run finished normally (6.7 s); no hook error recorded. | Silent |
| **B** helper microbenchmark, 200 runs with a 2 KB payload | p50 / p95: a bare `/usr/bin/true` spawn 1.21 / 1.33 ms; helper async with the host up 1.53 / 1.67 ms; helper blocking with an empty reply 1.68 / 3.38 ms; helper with no socket 1.50 / 1.62 ms; exit code always 0. | Far under section 4's 20 ms and 10 ms |

## What this changes in the spec

- **CODE-ASK-4 and ASK-5 are proven** for the hook path: questions and plans arrive at PermissionRequest, the terminal shows them during the hold, `updatedInput` answers them, and first answer wins.
- **Risk 3 and CODE-SET-4 were wrong on one point.** Hooks added to the settings file reach sessions that are already running (H1). A session started before Connect can be answered once the file changes; "Answer this one at the Mac" is needed only when a session has sent nothing after Connect because a policy blocks user hooks. (Shown with the workspace's local settings file; Ferry writes the shared user file, which Claude Code also watches; C1 confirms it on that file with Hatim's go.)
- **Review 2's R2-3 overstated the harm.** A missing helper produces no hook error on PermissionRequest or on async events in 2.1.322 (F2, M1). The stable helper path stays, because a missing helper silently switches Ferry off; Ferry Host's hook health (CODE-SET-4) now also checks that the helper at the stable path exists and runs.
- **The cost is measured**: under 2 ms per hook call at p95 for async events and with Ferry Host absent. Section 4's targets hold with a wide margin; the remaining cost is Claude Code's own process spawn.
- **Task tools did not exist in the headless runs** (Haiku: "I don't have task-list tools in this session"), so TaskCreated never fired there. Whether interactive sessions keep task lists is S12's question; CODE-PROG-1 must work from the transcript too.

## Not covered

- The same cases on Hatim's Personal and HUMAIN sign-ins (only trust and policy differ, and S8 covered those).
- Two PermissionRequest hooks at once (Hatim's own iTerm status hook beside Ferry's): his hooks were kept out on purpose. C1 runs it on the real settings with his go.
