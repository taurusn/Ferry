# Spike S9: what watching costs, attach's recap, and `--chrome` in the background

Run 2026-11-10 06:58 +03, Claude Code 2.1.322. Script `spikes/code-hook2/run_s9.py`; output `spikes/code-hook2/out/s9/P.json`, `C.json`.

## Results

| Question | Answer | Evidence |
|---|---|---|
| What does one `claude agents --json --all` cost? | 85 to 107 ms wall time (p50) and 100 to 111 ms of CPU per call, per account; no background service is started by it | 10 calls per account, children's resource usage |
| What would the spec's polling cost? | At 2 s for three accounts, about 1.5 calls a second, roughly 16% of one core for as long as Code is on screen; at 10 s, about 3% | arithmetic from the row above |
| Does attaching post a paid recap turn? | No: after `claude attach`, the transcript went straight from the last answer to the reply (session idle about 4 s) | spike S3, part A |
| Does `--chrome` reach a background session? | Yes: a HUMAIN `claude --bg --chrome` session's recorded request lists the Chrome tools (`mcp__claude-in-chrome__navigate`, `read_page`, `computer`, `tabs_context_mcp` and others; 49 mentions) | `C.json`, transcript in `~/.claude-humain/projects/-Users-hatim-Desktop--ferry-s8/` |

## What this changes in the spec

- **CODE-LIST-1's rhythm is too costly for a MacBook Air.** Hook events already report every change that matters in hooked sessions at once (a prompt, a question, a plan, a stop, a start). Polling only has to catch what fires no hook. New rhythm: while Code is on screen, every 4 s for accounts with live sessions and every 20 s for the rest; while a granted phone is connected but Code is not on screen, every 20 s; otherwise never. At about 105 ms of CPU a call, that is about 4% of one core with Code open and one account live, about 6% with two, and about 1.5% with only a phone connected (three accounts every 20 s). Section 4's freshness measure becomes: a hooked change within 1 s, any other within 4 s.
- **CODE-NEW-2 keeps `--chrome`** in background starts, as Hatim's launches have it.

## Not covered

- **Which Chrome profile each account drives.** Answering it means calling a Chrome tool, which acts in whichever of Hatim's Chrome profiles the extension connects to; his rule is to read which browser is which before any browser use, with him present. Left for C2 with his go.
- An attach recap after a long idle gap: S3's session had been idle for seconds. The docs (`docs-agent-view.md` line 238) mention a recap; C3 measures it on a real long session.
