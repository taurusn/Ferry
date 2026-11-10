# Spike S1: answering Claude Code's prompts from outside the terminal

Run 2026-11-10 03:17 to 03:22 +03 on the MacBook Air M4, Claude Code 2.1.321, Haiku 5.5, account on a Claude Team plan. Script and raw evidence: `spikes/code-hook/run_spike.py`, `spikes/code-hook/out/{A,B,C}/` (rendered terminal at each moment, the hook's input, an event log).

## Question

Ferry Host would receive every Claude Code permission prompt through an HTTP `PermissionRequest` hook and hold it while the phone decides. Does the person at the Mac still see the prompt in the terminal during that wait, and what happens when both answer?

## Method

A real interactive `claude` session in a pseudo-terminal (110 × 36), rendered by `pyte` so the screen can be read at each moment. A local HTTP server plays Ferry Host. The session runs with `--permission-mode default` (prompts on), `--setting-sources local` (Hatim's own hooks left out) and a settings file with one `PermissionRequest` HTTP hook (timeout 60 s). The prompt asks Claude to `touch` a marker file in the spike folder.

## Results

| Case | What the hook did | What the terminal did | Outcome |
|---|---|---|---|
| A | Held 12 s, then answered allow | Showed the full prompt from +1 s: the command, its description and four options (Yes; Yes, and always allow access to this folder; Yes, and switch to auto mode; No; Tab to amend) | The command ran when the hook answered; the terminal printed "Allowed by PermissionRequest hook" |
| B | Held 30 s, then answered allow | Same prompt; the person pressed Enter at +5 s | The command ran at once. The hook's request stayed open; its answer 25 s later was written and ignored. Nothing ran twice. |
| C | Held 12 s, then answered `{}` (no decision) | Same prompt, still open after the hook answered | The person answered in the terminal; the command ran |

The hook's input carried `session_id`, `transcript_path`, `cwd`, `permission_mode`, `effort`, `tool_name`, `tool_input` (with Claude's own one-line `description` of the command), `prompt_id`, `scratchpad_dir` and two `permission_suggestions` (add this folder for the session; switch the session to accept edits).

## What this means for Ferry

1. **Both places ask at once, first answer wins.** The phone never takes the prompt away from the Mac. Principle 3 ("The Mac decides") holds without extra work.
2. **An answer at the Mac does not cancel the phone's copy.** Ferry Host must notice it another way (the session's status in `claude agents --json` leaving `waiting`, or a `PostToolUse` / `PermissionDenied` / `Stop` hook for the same session) and withdraw the card on the phone with "Answered on the Mac".
3. **Giving up is safe.** When the phone does not answer in time, Ferry Host returns no decision and the terminal prompt carries on as if Ferry were not there.
4. **The phone's buttons come from the hook.** "Allow always" and "Switch to accept edits" map to `permission_suggestions`; "Deny" can carry a message back to Claude, which covers the terminal's "Tab to amend".

## Other things the spike showed

- **Auto mode is the default now.** The first run (no `--permission-mode`) never prompted: the session started with "Auto mode is now Claude Code's default permission mode", and the classifier approved the `touch` itself. Permission prompts are rarer; questions, plan approvals and auto-mode blocks matter as much.
- **Anthropic's Remote Control is off for this sign-in.** The spike ran on the plain `~/.claude` folder, a Claude Team organisation; every session printed "Remote Control is disabled by your organization's policy." Hatim's Personal folder is Claude Max and was not tested.
- **A new folder asks for trust first, and the default is "No, exit".** A session Ferry starts in a folder Claude Code has not seen must put that question on the phone.
- A session started from inside another Claude Code session inherits `CLAUDE_CODE_CHILD_SESSION` and turns transcript saving off. Ferry Host is not a Claude Code session, so its sessions save normally; the spike cleared those variables to match.

## Not covered here

Questions (`AskUserQuestion`) and plan approvals (`ExitPlanMode`) answered through `updatedInput`; replying to a background session through `claude attach` in a pseudo-terminal; typing into a session that lives in an iTerm window. Each is a spike in `docs/PRD-code.md` section 12.
