# Spike S6: a session's slash commands and models, without a prompt

Run 2026-11-10 06:57 +03, Claude Code 2.1.322. Script `spikes/code-hook2/run_s6.py`; raw responses in `spikes/code-hook2/out/s6/<account>.json`.

## Method

For each account, `claude -p --input-format stream-json --output-format stream-json --verbose --model haiku --settings '{"disableAllHooks": true}'` in the spike workspace. Only one line was written to its input, `{"type":"control_request","request_id":"ferry-s6-1","request":{"subtype":"initialize"}}`, then input was closed. No user message, so no model call.

## Results

| | Personal | HUMAIN | Default |
|---|---|---|---|
| Time to the control response | 0.21 s | 0.26 s | 0.26 s |
| Commands | 140 (55 built-in, 85 skills and custom) | 139 (54 + 85) | 139 (54 + 85) |
| New transcript written | none | none | none |

- **Each command** carries `name`, `description`, `argumentHint` and, where it has them, `aliases` and `builtin`. Examples: `clear` with aliases `reset`, `new` and hint `[name]`; `compact` with `<optional custom summarization instructions>`; `config` with alias `settings` and `key=value`; `model` with `<model>`. Hatim's skills are in the list (for example `obsidian-world`, `loom-deck`).
- **Models**: aliases (`default`, `opus`, `fable`, `sonnet`, `haiku`) and full IDs, the list CODE-CMD-4's `/model` picker needs.
- **The response also carries** `current_permission_mode`, `account`, `session_state`, `remote_control_available`, `claude_code_version` and `hook_on_failure_supported`, which CODE-SET-8 and CODE-HOST-2 can read instead of parsing settings.
- **`/resume` is missing** from the headless list, as are other commands that only make sense in the terminal UI. The palette therefore merges this list with the saved reference's built-ins for the version (CODE-CMD-1's fallback becomes a standing second source, marked "terminal").

## What this changes in the spec

CODE-CMD-1 is proven as designed: one cheap, prompt-free read per account and trusted folder, cached. It adds the merge with the reference list for terminal-only commands, and CODE-SET-8 can read the permission mode and account from the same response.

## Not covered

A project with its own `.claude/commands` and skills: the spike workspace has none. The response is built from the folder the process starts in, so the per-folder cache in CODE-CMD-1 stands.
