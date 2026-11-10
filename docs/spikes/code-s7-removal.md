# Spike S7: the removal that still asks, and its two-minute countdown

Run 2026-11-10 07:03 to 07:08 +03, Claude Code 2.1.322, Haiku 5.5, the plain `~/.claude` sign-in, **auto mode**: it has the same two-minute countdown as skip mode (`docs-permission-modes.md` lines 925 to 945) and needs no skip acceptance, so Hatim's settings stayed out. Script `spikes/code-hook2/run_s7.py`; output `spikes/code-hook2/out/s7-*`. The host never allowed anything.

## Results

| Case | What happened |
|---|---|
| **Run 1**, `rm -rf victim/*` in the workspace | **No prompt at all.** Auto mode's classifier approved it; PostToolUse reported it 5.6 s after start and the two dummy files in `victim/` were removed, which the setup allowed for. I had read the docs' "a target with a `*` gets a prompt" (line 919) as general; it sits in the mounted-drive section, for Manual mode with an `rm` allow rule. In auto mode most removals never reach Ferry. |
| **K1**, `rm -rf <working folder>` (a throwaway subfolder `code-ws/k`), host denies after 10 s | PermissionRequest fired 3.0 s after start with `permission_mode: auto`. The terminal showed "Dangerous rm operation on working directory or its ancestor: …" and "⚠ Claude Code will automatically block this request in 1:56, to avoid holding up an unattended session", with only Yes and No. The host's Deny closed it at once; the tool result was the phone's message; the folder stayed. |
| **K2**, the same, host never answers | The countdown ran out about 2 minutes after the prompt; the prompt left the screen; the tool result reads "Permission for this command was denied by a built-in Claude Code safety check, not by the user…". **Ferry's held request stayed open**: Claude Code did not cancel the hook, and the host was still holding it at 128 s. |
| **K3**, the same in a background auto session, no terminal attached | PermissionRequest fired 4.2 s after start; `claude agents --json` showed `status: waiting`, `state: blocked`, `waitingFor: permission prompt`. A background session waits for an answer Ferry can give. |

**What the hook carries**: `tool_name`, `tool_input` (command and Claude's description), `permission_mode`, `effort`, `prompt_id`, and an empty `permission_suggestions` (so no Allow always). It does not carry Claude Code's reason ("Dangerous rm operation on …") or the countdown's deadline.

## What this changes in the spec

- **CODE-ASK-1, the card.** The reason and the countdown are not in the hook. Ferry names the danger itself from the command ("Removes the working folder") and, when the mode is auto or skip, shows "The terminal blocks this at about 14:22", counted from the hook's arrival and labelled "about". Claude Code's own wording stays in the terminal.
- **CODE-ASK-3 is confirmed**: the countdown keeps running while Ferry holds; when it runs out, Claude Code blocks the call without closing Ferry's request, and the transcript's tool result ("denied by a built-in Claude Code safety check") is the signal to withdraw the card with "Blocked when the countdown ran out".
- **Section 6.3**: in auto mode, the classifier approves most removals without asking; only critical paths (the home folder, the working folder or an ancestor, a target it cannot rule out) still ask.

## Not covered

- **Skip mode itself.** Testing it needs the skip acceptance from Hatim's user settings, which brings his hooks in; the docs give skip the same countdown. C1 runs one case in each of his accounts with his go.
- **The background session's own countdown**: K3 was stopped after 10 s.
