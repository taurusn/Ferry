# Spike S4: Bring here, `/bg` into a session living in an iTerm window

Run 2026-11-10 07:09 +03, Claude Code 2.1.322, iTerm 3.7.7, Haiku 5.5, the plain `~/.claude` sign-in. Script `spikes/code-hook2/run_s4.py`; output `spikes/code-hook2/out/s4/`.

## Method

Open a new iTerm window by AppleScript and start `claude` (Haiku, Hatim's settings out) in it. Find the session in `claude agents --json`, read its process's terminal device with `ps -o tty=`, and find the iTerm session with the same `tty`. Send `/bg` to that iTerm session by its unique id with `write text`, never to whatever is in front. Then stop and remove the result and close the window.

## Results

| Step | Result |
|---|---|
| Find the iTerm session from the Claude session | Matched by tty in 4 s: `claude agents --json` gave pid 73185, `ps` gave `ttys001`, iTerm's test session reported `/dev/ttys001` |
| `/bg` into that session | iTerm printed "Backgrounding…" then "backgrounded · 6cb90cb2"; 1.6 s later `claude agents --json` listed a background session in the same folder (`status: idle`) and the iTerm window was back at the shell prompt |
| The same conversation? | **Yes, under a new session id.** The interactive transcript (`2d17a1cb…`) ends with `{"type":"continued-in", "continuedInSessionId":"6cb90cb2-…"}`; the background session's own transcript starts with only its title. |
| A permission prompt for scripting iTerm | None here, because the script ran from a process inside iTerm, and iTerm needs no permission to script itself. Ferry Host is a separate app, so macOS will ask the owner once, at the Mac, whether Ferry Host may control iTerm. |

## What this changes in the spec (CODE-SAY-4)

- Bring here works as designed: iTerm session found by tty, `/bg` written to that session by id.
- **Ferry follows `continued-in`**: the row keeps its place and its history when the session id changes, and the phone's open conversation switches to the new id without a jump.
- `write text` sends the text and Enter in one call, so the S3 guard applies before it, unchanged.
- The first Bring here asks for macOS Automation permission for iTerm at the Mac; until it is given, the row offers only Type at the Mac.

## Not covered

Terminal.app and other terminals (they get Type at the Mac only, as the spec says); a session in a split pane (the tty match is per session, so it should hold).
