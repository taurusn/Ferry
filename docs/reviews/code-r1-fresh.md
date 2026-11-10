# Ferry Code v0.2: fresh-eyes review, round 1

2026-11-10. Read-only; saved docs checked by grep; nothing run. Bare `:N` in sketch findings means code-screens.src.html.

Count: P0 1, P1 8, P2 7.

## P0

**F1. P0. A reply can answer a prompt the owner never saw.**
Replies, Bring here and terminal-only commands are keystrokes into a live TUI (the `claude attach` PTY, iTerm `/bg`). If a prompt opens between Ferry's check and the keystrokes, Enter lands on the dialog; in S1 case B a bare Enter ran the command. Agent view's own reply never answers a dialog; it queues (docs-agent-view.md:226).
Where: PRD-code.md:162, :165, :177, :179; code-approvals.md:18.
Fix: S3 looks first for a reply path with agent view's queue semantics. If keystrokes stay: send only while the session is not `waiting` and no hook request is open for it, abort if one arrives mid-send, and S3 races a prompt against a reply and proves nothing is approved.

## P1

**F2. P1. Answer is as strong as Steer.** Answer-only can send free text (Other, Deny and tell Claude, Keep planning with a note), switch the mode and write persistent Allow always rules. In a skip session "deny, run X instead" runs X. Answer works on a locked Mac by default, and Terminal (raw keys, Shift+Tab) can be on with Steer off.
Where: PRD-code.md:115, :116, :137, :141, :324; code-screens.src.html:844.
Fix: Notes, mode switches and Allow always need Steer; Terminal requires Steer. Answer while locked off by default. Allow sheet: "Answer lets this phone read every session and answer its prompts."

**F3. P1. Whoever takes the port gets the hooks.** The token proves the hook to the listener, not the listener to the hook. While Ferry Host is down, any process, even another user's or a sandboxed app's, can bind 127.0.0.1:47820, receive every prompt and the token, and answer allow with `updatedPermissions` that set bypass or write rules (docs-hooks.md:2178, :2209). Risk 4 covers only spoofing.
Where: PRD-code.md:117, :289; code-screens.src.html:820.
Fix: Hold the port with launchd socket activation, or use an exec-form `command` hook to a signed Ferry helper over a user-only Unix socket.

**F4. P1. Skip sessions Ferry starts under HUMAIN may be refused or run in Manual.** Background sessions honor bypass only when the acceptance is in user or managed settings (docs-permission-modes.md:691-697). Hatim's own HUMAIN launch does not skip (STUDY.md:13), so that folder may lack it. The org can also block bypass, agent view or HTTP hook URLs (docs-permission-modes.md:164, docs-agent-view.md:899, docs-hooks.md:270).
Where: PRD-code.md:17, :111, :132, :187; code-screens.src.html:588.
Fix: A short spike: read each folder's settings and HUMAIN's managed settings for these keys; start one skip `--bg` per account. After any start, show the mode the transcript reports. Ferry never writes the acceptance key (PRD-code.md:82).

**F5. P1. Trust has no supported interface.** `claude --bg` in an untrusted folder shows the dialog in a terminal or exits `Workspace not trusted` (docs-agent-view.md:516). No hook carries it, so CODE-ASK-7 means reading Ferry's PTY (against principle 2) or editing `hasTrustDialogAccepted` (docs-permissions.md:815). The real dialog lists the rules, directories and hooks the folder activates (docs-permissions.md:699, :777); sketch 12 lists none and uses its own button words while claiming "in its words".
Where: PRD-code.md:97, :143; code-screens.src.html:644-650.
Fix: Run `--bg` without a TTY, treat `Workspace not trusted` as the signal, and send the owner to Type at the Mac or Screen. Or name this exception in principle 2 and show what the folder activates.

**F6. P1. The command-list probe runs untrusted repo code.** `initialize` needs a stream-json Claude Code in that folder, which runs project hooks and connects `.mcp.json` servers even untrusted (docs-headless.md:41, docs-permissions.md:808-812). A fresh process also cannot give "the full list for that session".
Where: PRD-code.md:41, :174, :304 (S6).
Fix: Probe trusted folders only, never from the New sheet. Let any `/name` be sent as typed, so hidden commands stay reachable (docs-commands.md:181).

**F7. P1. Withdraw rests on an event that never fires.** PermissionDenied "doesn't run when you manually deny" (docs-hooks.md:2470); PostToolUse needs success (docs-hooks.md:2232). A No at the Mac is seen only by polling every 2 s, missing the 1.5 s target, and Ferry cannot tell allowed from denied, yet sketch 04 says "allowed".
Where: PRD-code.md:90, :123, :138; code-screens.src.html:454.
Fix: Watch the transcript for the held call's result, matched by tool and input digest (no `tool_use_id`, docs-hooks.md:2141). Name the outcome only once seen.

**F8. P1. Lock-screen Allow on a command the owner may not see whole.** Principle 3 says commands are never cut short; notifications truncate (`.c-noti .code` is `nowrap`, code-screens.src.html:222), and Notification Center keeps commands on the phone, against PRD-code.md:278.
Where: PRD-code.md:98, :205; code-screens.src.html:688-692.
Fix: Lock-screen Allow only when the full command fits; else Deny and Open in Ferry.

**F9. P1. S1 proved the race in the wrong mode.** It ran default mode, `--setting-sources local`, plain `~/.claude` (code-approvals.md:11). The flagship card, a countdown removal in a Background skip session, is unproven: the docs give the countdown only "in the terminal" (docs-permission-modes.md:932, :940-954). S7 covers background only; S2 checks `updatedInput`, not whether the terminal still shows questions and plans while held.
Where: code-screens.src.html:381, :407, :689; PRD-code.md:304.
Fix: S7 adds an interactive iTerm skip session per account (hook fires, countdown during hold, first answer wins); S2 adds the race. Until then, countdowns only on terminal rows.

## P2

**F10. Claims to correct.** Hooks cannot approve `requiresUserInteraction` MCP tools (docs-hooks.md:2070), yet CODE-ASK-1 offers Allow (PRD-code.md:137). Switch to auto mode appears only from Manual and acceptEdits (docs-permission-modes.md:186-188). In skip sessions plan approval offers bypass and plan blocks are not enforced (docs-permission-modes.md:313, :666), unlike sketch 06 (:508). `agent_needs_input` and `agent_completed` need agent view open (docs-hooks.md:2532-2533; PRD-code.md:37). Sandbox network prompts fire no PermissionRequest (docs-hooks.md:2135). The pin has no shell command (docs-agent-view.md:793-808; PRD-code.md:128). Interactive sessions have no `state`, so Done and Failed are undefined for iTerm rows (docs-agent-view.md:820-824). PRD-code.md:111 drops the `--resume` that :190 relies on.

**F11. Sketch contradictions.** Menu shows HUMAIN connected (:794), Settings Not connected (:814). Night list opens Failed (:730); the day list and CODE-LIST-4 fold it (:388). Key row (:564) lacks ← →, ⌃R from CODE-TERM-2 (PRD-code.md:197); ← on an empty prompt detaches (docs-agent-view.md:248). New session lacks name and worktree (CODE-NEW-1). Sketch 13 ties a countdown denial to CODE-ASK-6, which is auto mode (:665, :670). The hook preview (:822) lacks PermissionDenied and SessionStart, which CODE-ASK-6 and CODE-SET-4 need. Arabic translates a title (:766) its caption keeps as given (:773).

**F12. Wrong taps on the main card.** With no Allow always (every critical-path card), Deny and Allow once sit side by side (:409, :751), against CODE-ASK-10. Stack them, Allow on top.

**F13. Design contract.** Black scrim `rgba(0,0,0,.35)` (:740) and shadow (:857) are off-token; use ink-2 alpha. "1 of 2" means queue position (:401) and question index (:474). The filled tag means the account (:605) and Running (:625). "Something else" (:480) against "Other". The launch line (:582) ignores How careful, and Skip is preselected on a phone start (:587). Copy is clean: no em-dashes or exclamation marks; "AI" only in Claude Code's own `/model` text (:427).

**F14. Unshown states.** Answer this one at the Mac; Mac locked with Steer off; Ferry Host down; a revoked grant; a refused late answer; reply pending or failed; a start that failed or came up in Manual; Still waiting at the Mac; the Allow always confirmation; the Edit diff card.

**F15. Commands with side effects.** `/model` saves the account default (docs-commands.md:114); the picker should switch the session only. `/stop`, `/logout`, `/cd` and `/remote-control` belong in CODE-CMD-5.

**F16. Small safety items.** Show bidi and invisible characters in commands; Arabic layout can reorder them. The 10-minute hold equals the hook's 600 s default (docs-hooks.md:423); set `timeout` above it.

## Riskiest unknowns the spikes miss

1. HUMAIN policy and bypass acceptance (F4).
2. Attach keystrokes when a dialog opens (F1); whether each attach posts a paid recap turn (docs-agent-view.md:238).
3. Polling `claude agents --json --all` for three folders every 2 s: CPU, battery, whether it starts a supervisor.
4. `--chrome` in background sessions: absent from the carry-over list (docs-agent-view.md:488-496); which Chrome profile each account drives.
5. The port when Ferry Host quits (F3).

## Good, keep

- First answer wins, measured; no decision as the fallback; fail open; late answers refused by ID and digest.
- Every switch off by default; the locked-Mac switch.
- The account as the first control, named on Start.
- The witness: transcript and files, never Ferry's logs.
- Rust for failures only, Deny plain, diffs without red and green.
