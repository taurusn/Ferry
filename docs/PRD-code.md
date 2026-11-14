# Ferry Code: product requirements

| | |
|---|---|
| Product | **Code**, a new mode in Ferry: see, answer, steer and start the Claude Code sessions running on your Mac, from the iPhone. Ferry Host gains a Claude Code service. |
| Owner | Hatim Alshehri |
| Status | **v1.0-rest, 2026-11-10 20:25: C1 to C4 reviewed and fixed (two P1s); Bring here, the slash command palette, quick controls, where the work is and the watchdog built without push** (Appendix C, lane rest). Earlier: v1.0-c4 17:40, C4 closed on the simulator. Pushes through Apple wait on the owner's APNs key |
| Parent | `docs/PRD.md` v1.0. Everything there holds (pairing, Noise, per-phone permissions, the Mac decides, Loom's contract). This file adds to it. |
| Evidence | Spike S1 `docs/spikes/code-approvals.md`; Claude Code 2.1.321 docs saved in `docs/research/code/claude-code/`; competitors in `docs/research/code/competitors.md`; the study `docs/research/code/STUDY.md` |
| Sketch | `docs/design/code-screens.html` (built from `code-screens.src.html` by `build_code_mock.py`) |

## 0. Two-minute read

| Question | Answer |
|---|---|
| What is it | A Code mode in Ferry. Every Claude Code session on the Mac in one list, the ones that need you on top. Answer a question, approve a plan or a risky command, read where a session is, reply, run any slash command, stop it, resume an old one, or start a new one in any folder under either account, all from the phone. |
| Why now | Hatim runs many sessions at once, in iTerm and in the background, across two Claude Code accounts (Personal on Claude Max, HUMAIN on a Claude Team plan), both started with permissions skipped and Chrome on. Anthropic's own Remote Control is switched off by organisation policy on the Team account (seen in every spike session, 2026-11-10), and where it works it routes through Anthropic and sees only sessions put into it. |
| Why it wins | It works on every session on the Mac, including ones started by hand in iTerm, under either account, with no one in between who can read it: answers ride Ferry's own link, and the Mac's alerts reach the phone through Apple encrypted. Every slash command a session has is reachable from the phone. It answers in the same places the terminal does, so the person at the Mac is never cut out: first answer wins (spike S1). It is part of the app that already holds the Mac's trackpad, keyboard and screen, so "look at the actual terminal" is one tap away. |
| How it works | Ferry Host connects Claude Code's own hooks to a small signed helper that talks to it over a private socket, reads session state with `claude agents --json`, reads transcripts, and starts or joins sessions with `claude --bg` and `claude attach`. Only supported interfaces; nothing is patched or scraped. |
| Safety | A separate per-phone permission, off by default, with three switches (Answer, Steer, Terminal). Every approval shows the exact command or diff first. Every action lands in the Mac's history. |
| How it is proven | Real Claude Code sessions on the Mac, answered from the iPhone. The witness is independent of Ferry: files the test sessions create, and the `permissionDecision` Claude Code itself records in each transcript. |

## 1. Who it is for and the jobs

1. **Away from the desk, a session asks.** A long task wants to run `git push` or edit a file. Read exactly what it will do and answer in seconds, from the couch or another room.
2. **A question or a plan.** Claude asks which way to go, or presents a plan before it starts. Read it properly, pick, or send it back with a note.
3. **Check in.** What is each session doing right now? Read the last steps of one, send it a follow-up, stop one that is going wrong.
4. **Start from the phone.** An idea away from the desk: pick the project and the account, dictate the task, choose how careful it should be. It runs on the Mac.
5. **Hands on.** The full terminal when the conversation view is not enough: menus, slash commands, anything Claude Code shows.

## 2. What Claude Code gives us (read 2026-11-10, Claude Code 2.1.321)

| Interface | What it gives Ferry | Source |
|---|---|---|
| `PermissionRequest` hook (Ferry uses the `command` form, CODE-SET-7; spike S1 used `http`) | Every permission prompt, as JSON, before it is answered; Ferry's reply can allow (optionally changing permissions or the mode), deny with a message, or say nothing. Default timeout 600 s. | `docs-hooks.md` lines 2128 to 2230, 499 to 539, 415 to 431 |
| `AskUserQuestion` and `ExitPlanMode` through the same hooks | Questions (1 to 4, options, multi-select) and plans (the Markdown) can be answered with `updatedInput` | `docs-hooks.md` lines 1954 to 1975, 2036 to 2072 |
| `Notification` hook | `permission_prompt` after ~6 s, `idle_prompt` after ~60 s, `agent_needs_input`, `agent_completed` | `docs-hooks.md` lines 2516 to 2610 |
| `claude agents --json [--all]` | Every live session (interactive and background): `cwd`, `kind`, `startedAt`, `pid`, `status` (busy, waiting, idle), `waitingFor` (permission prompt, input needed, sandbox request, worker request, dialog open), `state` for background sessions, `sessionId`, `name`. Documented as the supported way to read state from outside. | `docs-agent-view.md` lines 789 to 843; read live on this Mac |
| `claude --bg`, `attach`, `logs`, `stop`, `respawn`, `rm` | Start a session in the background with a prompt, open it in a terminal, read its recent output, stop it | `claude --help`, `docs-agent-view.md` lines 506 to 566 |
| Transcripts `~/.claude/projects/<folder>/<session>.jsonl` | The conversation: prompts, replies, tool calls and results, `ai-title`, `last-prompt`, `permission-mode`, git branch, and the `permissionDecision` on each tool result | read on this Mac, 2026-11-10 |
| stream-json `initialize` control response | The session's `commands` (name, description, argumentHint, aliases, builtin) and `models` | `docs-sdk-typescript.md` lines 836 to 850, 5130 to 5145 |
| `CLAUDE_CONFIG_DIR` | Each account is its own directory with its own supervisor and sessions (on this Mac `~/.claude-personal`, `~/.claude-humain`, and the plain `~/.claude`) | `docs-agent-view.md` lines 878 to 890 |

What spike S1 proved (details in `docs/spikes/code-approvals.md`): while Ferry holds a prompt, the terminal shows the same prompt; whichever side answers first wins; an answer at the Mac does not cancel Ferry's copy, so Ferry must notice it; and returning no decision leaves the terminal prompt as it was.

## 3. Competition

From `docs/research/code/competitors.md` (read 2026-11-10, 31 sources saved in `docs/research/code/sources/`, every quote checked against the saved text). Omnara's iOS app is gone from the App Store (lookup returns 0 results).

| | Remote Control (Anthropic) | Happy | Moshi (SSH terminal) | CloudCLI | T3 Code, Paseo | **Ferry Code at launch** |
|---|---|---|---|---|---|---|
| Path from phone to Mac | Anthropic's API; the transcript is stored on Anthropic's servers | Happy's relay, end-to-end encrypted | Direct SSH or Mosh; Moshi's servers for push | Direct to a web port | Vendor tunnel or LAN; Paseo's relay off by default | Ferry's own Noise link, nothing in between |
| Sessions it sees | Ones started with Remote Control or switched to it | Ones started through Happy | Ones inside tmux | Ones in `~/.claude`, run in its own process | Their own | Every session on the Mac, any terminal, any account |
| Logins | claude.ai plan only; no API keys, no Bedrock; **off on Hatim's Team account by org policy** (Personal is Claude Max, not tested) | Happy account | Tailscale | Local login | Vendor account for the tunnel | None beyond Ferry's pairing |
| Approve, answer | Yes | Yes | Moshi's hook; the Mac cannot answer until the phone times out | Yes; a prompt cancels after 55 s | Yes | Yes; first answer on either side wins |
| Push with the app closed | Yes, but shows only the tool name and offers only Deny (issues #106486, #107999, Nov 2026) | Yes, through its server | Yes, through its server | Web push | T3: no background polling | Yes, anywhere: the Mac sends it through Apple itself, the content encrypted to the phone (CODE-NOTE-2); answering from away waits for the relay |
| New session, any folder | One folder per server | Yes | Any folder | Yes | Yes | Yes, any folder, either account |
| Real terminal | No | No | Yes | Yes | Yes | Yes, plus the Mac's real screen |

What this says:
- **Remote Control does both jobs, but only partly for Hatim**: his Team organisation turned it off; on Personal it may work, but it routes everything through Anthropic, stores the transcript there, and sees only sessions put into Remote Control.
- **Nobody else sees plain sessions.** Third-party apps see the sessions they launch. Ferry sees every session because it reads Claude Code's own state and hooks.
- **The approval race is a known pain.** Moshi users cannot approve at the Mac until the phone times out; CloudCLI cancels after 55 s. Ferry's first-answer-wins is proven (spike S1).
- **Users ask for decidable notifications**: the actual command and a one-tap Allow (Remote Control issues #106486, #107999). Ferry's notification carries the command and both answers.
- **Wrong taps are a real complaint** (Remote Control issue #81250: "very easy to accidentally tap the wrong option"). CODE-ASK-10 answers it.
- **Every app that pushes with the app closed runs a server.** Ferry needs none for the alert: the Mac is the server. Ferry Host sends each alert to Apple's push service with Hatim's own push key, encrypted to the phone, so Apple carries only ciphertext (review r2 R2-4). Answering from away still needs a path back to the Mac, which comes with the relay.

## 4. Goals, non-goals and measures

**Goals**
1. Every prompt, question and plan from every Claude Code session on the Mac can be answered from the phone, without taking it away from the terminal.
2. Every session on the Mac is visible in one list, across accounts, with its true state.
3. A session can be started, followed, replied to, interrupted and stopped from the phone.
4. Safe by default: nothing about Claude Code reaches a phone without the owner's grant at the Mac; the phone always shows what will run before it can be allowed.
5. Loom-grade design, Night and Arabic included.

**Non-goals for this build**
- A plain shell on the phone (Code is Claude Code only).
- Editing files on the phone.
- Other coding agents (Codex, Cursor). The design leaves room; the build does not.
- Answering or steering from outside the local network; that comes with the shared relay (`docs/research/backend/`). Being told from anywhere does not need it (CODE-NOTE-2, CODE-PROG-12).
- Changing Claude Code's settings beyond three things, each shown first, added on the owner's click and removable: Ferry's hook entries (CODE-SET-9), Ferry's MCP server entry and one line in the account's CLAUDE.md (CODE-PROG-6) (review r2 R2-14).

**Measures** (iPhone 15 Pro and the MacBook Air on home Wi-Fi)

| Measure | Target | Method |
|---|---|---|
| Prompt to phone: Claude asks, the card is on screen | p95 ≤ 500 ms with Ferry open | Hook arrival time on the host; card shown time on the phone, on the synchronised clock |
| Tap to answer: Allow on the phone, Claude Code has the decision | p95 ≤ 300 ms | Phone tap time to the hook's HTTP response written |
| Withdraw: answered at the Mac, the phone's card shows it | ≤ 1.5 s | Terminal keypress time (pty script) to the phone's withdraw event |
| List freshness | While Code is open, a change that fires a hook shows within 1 s, any other within 4 s (spike S9 set the polling rhythm) | Scripted sessions change state; phone timestamps |
| Cost of watching | About 4% of one core with Code open and one account live, about 6% with two; about 1.5% with only a phone connected; 0 with nobody watching | `claude agents --json` CPU per call (S9: about 105 ms) times the calls made |
| Double answers | 0 in 200 scripted races (phone and terminal answering within 50 ms of each other) | The transcript's `permissionDecision` and the witness files |
| Cost to every session | Ferry's async hooks add under 20 ms p95 to a tool call; with Ferry Host stopped or deleted, under 10 ms and no hook error (targets set in review round 3; spike S2 measures and may revise them) | A scripted session running 200 tool calls with Ferry's hooks off, on with Ferry Host up, and on with it stopped |

## 5. Principles

1. **The terminal stays in charge.** Ferry adds a second place to answer and never removes the first. First answer wins, and both places show the outcome.
2. **Claude Code's own interfaces only.** Hooks, `claude agents --json`, `claude --bg`, `claude attach`, transcripts read-only. Ferry never edits Claude Code's state files or reads its screen to guess state.
3. **Show what will run.** The exact command, diff, URL or tool arguments, the folder and the session sit above the buttons. Long commands are never cut short; they scroll.
4. **Steering a coding agent is shell-level power.** It gets its own permission, off by default, separate from Input and from Allow from away.
5. **Only what needs you interrupts you.** Needs input reaches you; done and failed arrive quietly; working never does.
6. **Nothing leaves the room unread.** No Anthropic relay, no Ferry cloud at Launch. Answers, replies, transcripts and the terminal ride only Ferry's Noise link. What the Mac sends through Apple's push is encrypted to the phone, except the Live Activity's content, which Apple can read and which carries counts unless the owner chooses words (CODE-PROG-12).

## 6. Features

Tiers as in the parent PRD: **L** is Launch, **1.x** follows, **Later** beyond.

### 6.1 Setup and trust

| ID | Requirement | Tier |
|---|---|---|
| CODE-SET-1 | **Find Claude Code and the accounts.** Ferry Host finds the `claude` binary through the owner's login shell `PATH` and reads its version. An **account** is a name, a config folder and the exact launch the owner uses, so Ferry starts and resumes sessions the way he does. This Mac (Hatim, 2026-11-10): **Personal** = `CLAUDE_CONFIG_DIR=~/.claude-personal claude --dangerously-skip-permissions --chrome` (Claude Max); **HUMAIN** = `CLAUDE_CONFIG_DIR=~/.claude-humain claude --dangerously-skip-permissions --chrome` (Claude Team; skip and Chrome at Hatim's request for Ferry's profile). Ferry also finds the plain `~/.claude` folder (what `claude` uses with no variable set; a Claude Team sign-in here) and lists its live sessions under the name **Default**; it must be run with **no** `CLAUDE_CONFIG_DIR`, because setting the variable to `~/.claude` makes Claude Code look for `~/.claude/.claude.json` and report the config missing (seen 2026-11-10). Default's sessions can be read and answered; starting or resuming there is offered only once the owner adds it as an account (review r2 R2-16). Hatim switches accounts often, so switching is a first-class control, never buried in settings. | L |
| CODE-SET-2 | **Connect hooks, with the owner's click.** Ferry Host shows the exact entries it will add to each account's `settings.json`, backs the file up, adds its entries next to the existing ones (ذيب and the iTerm status hook stay), and writes atomically. On this Mac all three accounts' `settings.json` are symlinks to one file (spike S8): Ferry resolves the link and writes a temp file beside the real file, then renames it over that file, so the links stay links; the preview says which accounts share the file ("Personal, HUMAIN and Default share this file; connecting one connects all three"), and Settings shows one hook state per file. Remove takes out only Ferry's entries. A Claude Code version older than Ferry's minimum is refused with the reason. | L |
| CODE-SET-3 | **Fail open.** When Ferry Host is not running, not answering, moved or deleted, sessions behave exactly as without Ferry: the helper finds no socket, prints nothing and exits 0, which Claude Code treats as a hook with nothing to say. The helper never exits with code 2 (a blocking error) and never sets `onFailure` to `block`. Checked in spike S2, including how long the helper delays the prompt and each tool call. | L |
| CODE-SET-4 | **Hook health.** Ferry Host notes the last event from each account and checks that the helper at its stable path exists and runs, because a missing helper fails silently (spike S2). Hook changes reach sessions already running (spike S2, H1), so a session started before Connect is answerable once it next acts. A session that is live in `claude agents --json` and has acted since Connect without sending Ferry anything is blocked by a policy on user hooks; its row says "Answer this one at the Mac". | L |
| CODE-SET-5 | **Per-phone permission "Claude Code"**, off by default, on the Allow sheet and in Settings, with three switches. **Answer**: see every session and its transcript, and answer what it asks with the choices Claude Code offers (Allow once, Deny, pick an option, approve a plan as is). **Steer**: anything that puts the phone's own words or settings into a session: replies, notes on a Deny, Other answers, Keep planning with a note, Allow always, mode switches, slash commands, interrupt, stop, resume, new sessions. **Terminal**: the raw terminal; requires Steer. Revoking stops anything using it within 1 s and withdraws open cards. (Review r1 F2: with permissions skipped, any free text is a command.) | L |
| CODE-SET-6 | **While the Mac is locked**, nothing about Claude Code works unless the phone has "Also while the Mac is locked" turned on, off by default. With it on, Answer works; Steer and Terminal still need the Mac unlocked. (Review r1 F2 changed the v0.2 default.) | L |
| CODE-SET-7 | **The hook path cannot be taken over.** Ferry's hook entries are exec-form `command` hooks (`args` present, so no shell is involved, `docs-hooks.md` lines 451 to 462) that run `ferry-hook`, a small helper signed with Ferry Host's identity. Connect copies it to a stable path, `~/Library/Application Support/Ferry Host/bin/ferry-hook`, written into the entry as an absolute path because exec form has no shell to expand `~`, so moving or deleting Ferry Host.app never leaves hooks that fail to start, which Claude Code would report as a hook error on every event (review r2 R2-3). The helper talks to Ferry Host over a Unix socket in Ferry Host's own folder (mode 0700, owner only). Both ends check the other's code signature before sending anything: the helper checks Ferry Host, and Ferry Host checks the helper from the connection's audit token, so no other process can collect prompts or post fake ones (review r1 F3, r2 R2-9). When Ferry Host is not running, the helper finds no socket and exits with no output, so the session carries on as without Ferry. No TCP port is opened. Inputs are size-capped and decoded tolerantly. | L |
| CODE-SET-8 | **Show what each account will really do.** Ferry Host reads each account's settings for what decides a start: whether skipping permissions is accepted there, `disableBypassPermissionsMode`, `allowManagedHooksOnly`, `disableAgentView`. After any start or resume, the phone shows the permission mode the transcript reports, so a session that came up in Manual says so instead of pretending to skip (review r1 F4, spike S8). | L |
| CODE-SET-9 | **The hooks Ferry adds, all of them** (review r2 R2-8, R2-2). Hooks block Claude by default (`docs-hooks.md` line 4122), so only the one that must answer blocks; the rest run with `"async": true` and the helper gives up on them after 200 ms. The Connect preview shows exactly this table. | L |

| Event | Matcher | Blocks | Feeds |
|---|---|---|---|
| PermissionRequest | all tools, `AskUserQuestion`, `ExitPlanMode` | yes, `timeout` 900 s | cards (CODE-ASK-1 to 5) |
| PermissionDenied | all | async | quiet lines (CODE-ASK-6) |
| PostToolUse | all | async | withdraw (CODE-ASK-2), the Linen loop (CODE-LIN-1), since you looked (CODE-PROG-3) |
| Notification | all | async | needs-you timing, usage-limit pauses (CODE-WATCH-5) |
| SessionStart | all | async | hook health (CODE-SET-4) |
| TaskCreated, TaskCompleted | all | async | steps (CODE-PROG-1) |
| Stop, StopFailure | all | async | turn finished, API errors (CODE-LIST-3, CODE-WATCH-5) |

### 6.2 Sessions

| ID | Requirement | Tier |
|---|---|---|
| CODE-LIST-1 | **One list of every session** on the current Mac, from `claude agents --json --all` for each account, refreshed at once on any hook event. Each call costs about 100 ms of CPU (spike S9), so polling only catches what fires no hook: every 4 s while Code is on screen for accounts with live sessions and every 20 s for the rest; every 20 s while a phone with the Claude Code grant is connected or a watchdog runs; never otherwise (review r2 R2-10). | L |
| CODE-LIST-2 | **A row** shows the session's title (the transcript's `ai-title`, else its name, else its first prompt), the folder and git branch, where it runs (the terminal app for interactive sessions, found from the process tree; Background), its state, and how long it has been there ("waiting 2 m"). The account shows only when more than one account has sessions. | L |
| CODE-LIST-3 | **State by shape and word**, like the connection dot: Needs you (solid ink square, with what: approval, question, plan, trust), Working (the small mark drawing, with the latest step: "Editing PRD.md"), Done (tick: "Finished" for a background session; "Turn finished · at its prompt" for a session in a terminal app, which has no `state` of its own, review r2 R2-11), Failed (rust diamond, the only rust), Stopped (pale ring). | L |
| CODE-LIST-4 | **Grouped**: Needs you, Working, Done; Failed and Stopped folded at the end. Newest activity first inside each group. | L |
| CODE-LIST-5 | **The count follows you.** While any session needs you, the top band on every mode shows a small Code chip with the count; a tap opens the oldest waiting item. One place per signal: the count lives only there and in the list's group header. | L |
| CODE-LIST-6 | **Swipe actions** on background sessions: Stop (the conversation is kept) and Remove (with confirmation; a worktree with unpushed commits is refused, as Claude Code does). Keeping a process running (the supervisor's pin) has no shell command, so it is 1.x through the attached terminal. Interactive sessions in a terminal app have no `state`, so their rows show only Working, Needs you or Idle (review r1 F10). | L |

### 6.3 Answering

Both of Hatim's accounts start with permissions skipped, so most tools never ask. What still asks in every mode (saved permission-modes reference, lines 34 to 46, 922 to 945): questions (`AskUserQuestion`), plan approvals when he plans first, tools matched by an explicit ask rule, MCP tools that require interaction, and `rm` or `rmdir` on a critical path (the home folder, the working folder, a glob under a shell variable) or one Claude Code cannot rule out. In skip mode that last prompt runs a **two-minute countdown** in the terminal and is denied when it runs out; after three run out, further ones are denied at once. So answering is rare and matters when it happens.


| ID | Requirement | Tier |
|---|---|---|
| CODE-ASK-1 | **Permission card.** Session title, folder, tool, Claude's one-line description, then Ferry's own line on why it asks, because the hook carries neither Claude Code's reason nor the countdown's deadline (spike S7): the danger named from the command ("Removes the working folder") and, in auto or skip mode, "The terminal blocks this at about 14:22", counted from the hook's arrival and labelled "about". Then the exact input: the command in full (monospace, wraps, scrolls; invisible and direction-changing characters shown as visible marks, review r1 F16), the diff for Edit and Write, the URL for WebFetch, the server, tool and arguments for an MCP tool. Buttons: **Allow once** and **Deny** (Answer), stacked with Allow on top when there is nothing between them (review r1 F12); **Allow always** only when Claude Code offers one (Steer); under them **Deny and tell Claude** (Steer) and **Switch to auto mode** only in sessions in Manual or Accept edits mode (review r1 F10). An MCP tool marked as needing interaction cannot be approved by a hook, so its card says "Answer this one at the Mac". | L |
| CODE-ASK-2 | **First answer wins** (spike S1). The card says where else it is waiting ("Also waiting in iTerm"). An answer at the Mac does not close Ferry's held request and fires no event of its own when it is a No (PermissionDenied runs only for auto mode; PostToolUse only on success). So Ferry Host watches the session's transcript for the held call's result, matched by tool name and an input digest, and the session's status leaving `waiting`. The card first says "Answered on the Mac", and names the outcome (allowed, denied) only once the transcript shows it (review r1 F7). Ferry then returns no decision to its held request. | L |
| CODE-ASK-3 | **Holding.** Ferry Host holds a prompt up to 10 minutes and writes its hook entries with a `timeout` of 15 minutes, so its own limit always comes first (review r1 F16); then it returns no decision and the card reads "Still waiting at the Mac". A prompt with a terminal countdown (a critical-path removal in a terminal session in skip or auto mode) shows the countdown only where Claude Code documents one, and the card is withdrawn with "Blocked when the countdown ran out" when the transcript shows it: Claude Code does not close Ferry's request when it blocks, and the tool result reads "denied by a built-in Claude Code safety check" (spike S7). An answer that arrives after the session moved on is refused with that reason, never applied late. | L |
| CODE-ASK-4 | **Questions** (AskUserQuestion): one to four questions, each with its header, options and their descriptions, multi-select where asked. Picking options needs Answer; **Other** with free text needs Steer. Answered with `updatedInput`. "Question 1 of 2" counts questions inside one ask; the queue of waiting items is counted separately ("2 waiting"). | L |
| CODE-ASK-5 | **Plans** (ExitPlanMode): the plan rendered from Markdown at reading size, with **Approve** and how to continue. The choices are the ones Claude Code offers for that session: in a session that skips permissions they include Skip, and planning there does not block edits (review r1 F10). **Keep planning** with a note needs Steer. | L |
| CODE-ASK-6 | **Blocks and run-out prompts** show in the session as quiet lines: an auto-mode block (PermissionDenied, auto mode only) or a prompt denied when its countdown ran out, with Reply (Steer) so you can tell Claude what to do instead. | L |
| CODE-ASK-7 | **A folder Claude Code has not trusted.** Ferry starts sessions with `claude --bg` and no terminal; in an untrusted folder that exits with "Workspace not trusted" (agent view reference). The phone says so and offers **Trust in the terminal**: the Terminal tab opens a plain `claude` in that folder, so Claude Code draws its own trust dialog, with the rules, folders and hooks the project would turn on, and Hatim answers it with the keys. Ferry never edits the trust record and never reads the screen to answer for him (principle 2; review r1 F5). Needs Terminal. | L |
| CODE-ASK-8 | **One at a time, all of them reachable.** Several waiting items queue oldest first; the card shows "1 of 3" and a swipe moves between them. | L |
| CODE-ASK-9 | MCP elicitation forms and URL requests answered on the phone. | 1.x |
| CODE-ASK-10 | **No wrong taps.** A card closes the keyboard when it opens; its buttons sit in a fixed band at the bottom, never where the composer's send button was; Allow and Deny are separated by Allow always; Allow always and Switch to auto mode ask once more in a small confirmation that names exactly what will be allowed. Buttons ignore taps for 0.4 s after a card appears, so a tap meant for the screen underneath never answers it. | L |

### 6.4 Following a session

| ID | Requirement | Tier |
|---|---|---|
| CODE-READ-1 | **Conversation view** from the transcript: your prompts, Claude's replies (Markdown), and each tool call as one line ("Edited docs/PRD.md +12 −3", "Ran make test", "Read 4 files"), which opens to its input and result. Thinking is hidden. Subagents fold under their task line. | L |
| CODE-READ-2 | **Live.** Ferry Host watches the transcript file and sends only new entries; the working line shows the latest step with the mark drawing (the only working motion). | L |
| CODE-READ-3 | Long sessions open on the last 200 entries; older ones load on scroll, over the bulk channel. | L |
| CODE-READ-4 | **Facts** behind the title: model, effort, permission mode, account, folder, branch, started, session ID (copy). | L |
| CODE-READ-5 | Open a file a session touched in a read-only viewer (size-capped). | 1.x |

### 6.5 Steering

| ID | Requirement | Tier |
|---|---|---|
| CODE-SAY-1 | **Reply** (Steer), proven by spike S3 (review r1 F1, the only P0, closed). A composer with dictation sends the next prompt through Ferry's own `claude attach` terminal. Ferry's hook reaches Ferry Host at least 64 ms before Claude Code draws a dialog, so the guard is: the reply is sent **whole**, as one bracketed paste and then Enter; only while Ferry Host holds no request for that session and `claude agents --json` last said the session was not `waiting`; checked again right before Enter; if a request arrives between the paste and Enter, Enter is not sent, and once the dialog has closed Ferry clears its own line (Ctrl+U) and sends the reply again whole. Meanwhile the composer says "Waiting: Claude is asking you something". In S3 the guard stopped 12 of 12 replies before any key reached a dialog, while unguarded typing answered two dialogs by itself. The other paths were checked and set aside: a cross-session message reaches Claude as another session's words and its socket format is unpublished; a channel needs a development flag and is blocked on Team plans (`docs/research/code/claude-code/docs-cross-session-messaging.md`, `docs-channels.md`). A reply counts as sent only when it shows in the transcript. | L |
| CODE-SAY-2 | **Interrupt** (Esc, the turn stops, the session stays) and **Stop** (a background session ends; its conversation is kept). Both confirm on the phone. | L |
| CODE-SAY-3 | **Quick controls** in the composer: permission mode, model and effort, sent as Claude Code's own commands. | L |
| CODE-SAY-4 | **Sessions living in a terminal app.** Reading and answering work as for any session. To type, the row offers **Type at the Mac** (brings that terminal window forward and opens Ferry's keyboard) and **Bring here** (sends `/bg` into that session so it becomes a background session Ferry can reply to), under the same rule as CODE-SAY-1: only while nothing waits. Proven in spike S4: the iTerm session is found by its tty and `/bg` is written to it by its unique id, never to the window in front. The conversation continues under a new session id, which the old transcript names in a `continued-in` entry; Ferry follows it so the row and the open conversation keep their place. The first Bring here asks macOS for permission to control iTerm, at the Mac; until it is given, the row offers only Type at the Mac. | L |
| CODE-SAY-5 | Sent replies carry a request ID (CONN-9): never sent twice after a reconnect. | L |

### 6.5a Slash commands

Hatim (2026-11-10): every command after the `/` must be reachable from Ferry, and work well.

| ID | Requirement | Tier |
|---|---|---|
| CODE-CMD-1 | **The list for that folder and account.** The composer's `/` opens a palette with Claude Code's built-ins, the account's skills and custom commands, the project's, plugins' and MCP prompts, each with its name, aliases, argument hint and description. Ferry Host reads it from the stream-json `initialize` response (with `models`), only in folders Claude Code already trusts, because starting Claude Code in a folder runs its project hooks and MCP servers (review r1 F6), and caches it per account and folder. Fallback: the built-in list from the saved reference for that version plus the skill and command folders. Spike S6 measured the read at 0.21 to 0.26 s per account with no prompt and no transcript, 139 to 140 commands with names, aliases, hints and descriptions; terminal-only commands such as `/resume` are absent from it, so the palette always merges it with the reference's built-ins, marked "terminal". Any `/name` can also be sent exactly as typed, so hidden commands stay reachable. | L |
| CODE-CMD-2 | **Matching like the terminal.** Typing filters by the start of the name or of a word in it, ignoring `:`, `_` and `-`, and by aliases (`/new` finds `/clear`), as Claude Code's own menu does. Recent and pinned commands come first; then groups: Session, Model and effort, Your skills, Project, Plugins and MCP, Everything else. | L |
| CODE-CMD-3 | **Arguments.** A command with an argument hint opens a field with that hint (`/compact [instructions]`); dictation works there. | L |
| CODE-CMD-4 | **Commands that open a menu in the terminal** get a native picker on the phone for the common ones: `/model` (from the `models` list; the picker switches this session only, because `/model` otherwise saves the account default, review r1 F15), `/effort` (the levels), the permission mode, `/resume` (CODE-NEW-6). The rest (`/config`, `/mcp`, `/permissions`, `/hooks`, `/agents` and the like) open the Terminal tab with the command typed and not sent. | L |
| CODE-CMD-5 | **Commands that end, reset or move a session** (`/clear`, `/exit`, `/stop`, `/logout`, `/rewind`, `/cd`, `/remote-control`) ask once more and say what will change. | L |
| CODE-CMD-6 | For sessions living in a terminal app, commands go through Type at the Mac or after Bring here (CODE-SAY-4). | L |

### 6.6 Starting a session

| ID | Requirement | Tier |
|---|---|---|
| CODE-NEW-1 | **New session**: the account as a two-way switch at the top (Personal, HUMAIN) with that account's launch under it, updated live by the choices below; then folder, first prompt, optional name, model, effort, how careful (Skip, which is the account's own launch on this Mac at Hatim's request, 2026-11-10; Auto; Ask first; Plan first) and where it runs (this folder, or its own git worktree). When Skip is chosen the sheet says plainly that the session will run commands without asking. Needs Steer. | L |
| CODE-NEW-5 | **The account follows the folder.** Picking a folder selects the account that last ran a session there (read from which account's transcript folder holds it), with the reason under the switch ("HUMAIN ran here last"); changing it is one tap and is remembered for that folder. Folders with no history keep the last account used. The Start button names the account ("Start in HUMAIN"), so a session never starts under the wrong plan by accident. Trust is per account and keyed on the git root (spike S8): Hatim's Personal sessions have all started in the home folder, where trust is never written, but Claude Code never keeps trust for the home folder (C2 build log), so the folder field defaults to the account's most recent project folder, Home is offered with that reason and never as a start folder, and a project folder the account has not trusted shows "<Account> has not trusted this folder yet" before Start, leading to CODE-ASK-7. | L |
| CODE-NEW-2 | Runs as `claude --bg` under the account's `CLAUDE_CONFIG_DIR`, with the owner's login-shell environment and **no terminal** (input and output are pipes): `--bg` hands the session to Claude Code's supervisor, so it appears in agent view on the Mac like any background session. With no terminal, an untrusted folder exits with `Workspace not trusted` instead of drawing the trust dialog where Ferry would have to read it (`docs-agent-view.md` line 516; review r2 R2-1; CODE-ASK-7). Spike S8 checks both. | L |
| CODE-NEW-3 | The new session opens on the phone at once, in its conversation view. | L |
| CODE-NEW-4 | Saved starts (folder, account, prompt, mode) and a Siri intent "Ask Claude on my Mac". | 1.x |
| CODE-NEW-6 | **Resume**, because both of Hatim's launches open with `--resume`. The sheet has two tabs, New and Resume. Resume lists the chosen account's past sessions (title, folder, last prompt, when), newest first, with search; one tap resumes it in the background with the account's launch (`claude --bg --resume <id>` plus its flags). A session that is still running opens instead of starting a copy. | L |

### 6.7 Terminal

| ID | Requirement | Tier |
|---|---|---|
| CODE-TERM-1 | **The real terminal** of a background session: Ferry Host runs `claude attach` in a pseudo-terminal and streams it; the phone draws it with a terminal emulator in SF Mono on the Night ground. Attach turns on the kitty keyboard protocol, bracketed paste, focus and mouse reporting and synchronised output, and sends private device-status queries (spike S3); both Ferry Host's reader and the phone's emulator handle all of them and never stop draining, because a stalled reader makes attach stop reading keys. Ending Ferry's terminal leaves the session running, and attaching posts no turn of its own (S3). | L |
| CODE-TERM-2 | Key row for the terminal: esc, tab, ⇧⇥ (cycle mode), ↑ ↓ ← →, ⌃C, ⌃R, Enter, and the iOS keyboard for text. | L |
| CODE-TERM-3 | Size follows the phone (rotation, keyboard up or down). Leaving the terminal detaches; it never stops the session. | L |

### 6.8 Notifications

| ID | Requirement | Tier |
|---|---|---|
| CODE-NOTE-1 | **Inside Ferry**, on any mode: a banner under the top band when a session starts needing you; the Code chip appears (CODE-LIST-5). | L |
| CODE-NOTE-2 | **On the lock screen, anywhere.** Ferry Host sends each alert itself to Apple's push service (APNs) with the owner's own push key, kept in the Mac's keychain. The content is encrypted to that phone with a key agreed over the Noise link and decrypted on the phone by Ferry's notification service extension, so Apple carries only ciphertext and the time it was sent (review r2 R2-4). Actions on an approval, in this order: **Deny** first, so an Apple Watch double tap, which runs the first non-destructive action, can only deny (review r2 R2-6); **Allow once** only when the whole command fits (review r1 F8); **Open in Ferry**. Every action except Deny needs the phone unlocked (review r2 R2-5). An action runs in Ferry without opening it and answers over the local link; when the Mac is out of reach (away from home, until the relay), the item stays waiting and one line says "Not sent: your Mac is out of reach". Delivered notifications are removed once the item is answered anywhere. Nothing is sent through Apple until the owner adds a push key; an account set to Off in CODE-PROG-12 sends no alerts through Apple at all. Spike S13 proves the path. | L |
| CODE-NOTE-3 | Done and Failed as quiet notifications, each off by default. | 1.x |
| CODE-NOTE-4 | **Answering from away**: the phone's answer reaches the Mac through the shared relay. | Later (relay phase) |
| CODE-NOTE-6 | **Local Push at home** through Apple's Local Push Connectivity, for a home line with no internet; needs Apple's `app-push-provider` entitlement, which Apple may refuse. Replaced as the main path by CODE-NOTE-2 (review r2 R2-4). | Later |

### 6.9 Ferry Host

| ID | Requirement | Tier |
|---|---|---|
| CODE-HOST-1 | **Menu**: a Claude Code line (how many sessions, how many need you), and Settings, Claude Code. | L |
| CODE-HOST-2 | **Settings, Claude Code**: the `claude` path and version; each account with its name, folder, hook state (Connected, Not connected, Blocked by policy, Claude Code too old) and Connect or Remove; the hold time; the last event per account. | L |
| CODE-HOST-3 | **The pill tells the Mac.** When a phone answers or steers, the control pill shows it for 3 s ("Eight allowed git push"), so the person at the Mac sees what the phone did. | L |
| CODE-HOST-4 | **History** (PAIR-7) records every answer, reply, start, stop and terminal attach: phone, account, session, tool and input digest, decision, time. | L |

### 6.10 On the iPhone, outside Ferry

Read from Apple's documentation on 2026-11-10 (saved in `docs/research/code/claude-code/apple/`, summary in `docs/research/code/surfaces.md`): a Live Activity lasts up to eight hours, then up to four more on the Lock Screen; its data is capped at 4 KB; it starts while the app is in front, or from a `LiveActivityIntent` (which the system runs in the app's process without opening the app, also from a Control); it updates from the app in the background or through ActivityKit push (APNs). Widgets reload on a daily budget and run App Intents for their buttons. Notifications can carry actions and a text reply; Time Sensitive ones break through Focus. Controls live in Control Center, on the Lock Screen and on the Action button.

So every surface below is only as fresh as Ferry's way of hearing from the Mac: while Ferry runs, when an intent wakes it, and through the pushes Ferry Host sends to Apple itself (CODE-NOTE-2, CODE-PROG-12), at home or away. Each one says how old its news is.

| ID | Requirement | Tier |
|---|---|---|
| CODE-ISL-1 | **Live Activity "Claude Code on Hatim's MacBook Air"**: starts when Ferry leaves the screen while any session is working or waiting, or from the Watch sessions control without opening Ferry. Shows up to three sessions, the waiting one first, with marks, latest step and account. Ends 10 minutes after the last session goes quiet, or when the system ends it. | L |
| CODE-ISL-2 | **Dynamic Island, compact**: leading, the state mark (a square when something waits, the small mark drawing while working, a tick for a moment when one finishes); trailing, the count waiting, or the countdown when one is counting down ("1:42"), drawn with the system's own timer text so it keeps counting on the phone between updates (review r2 R2-17; spike S10). **Minimal** (when another app shares the island): the square with the count. | L |
| CODE-ISL-3 | **Dynamic Island, expanded** (press and hold): the oldest waiting item with session, account and the command in SF Mono (whole, or "Open to read the whole command"); **Allow once** and **Deny** as `LiveActivityIntent` buttons that run in Ferry's process without opening it and answer over the local link (spike S10); away from home they answer nothing and the island says "Your Mac is out of reach" (review r3); for a question, up to three options as buttons and Other opening Ferry; for a plan, Open. | L |
| CODE-ISL-4 | **Honest freshness.** Every update carries a 60-second stale date; once stale the activity reads "Last heard 14:20" and drops its buttons, because it can no longer vouch for the state. | L |
| CODE-ISL-5 | **One alert per moment.** A session starting to wait, or finishing, lights the screen once through the activity's alert; never repeated for the same item. | L |
| CODE-ISL-6 | **What the Lock Screen shows** (review r2 R2-7). Commands and diffs never appear on Lock Screen widgets or in the Live Activity; they open in Ferry, or in the island's expanded view once the phone is unlocked. Session titles and step names follow a per-account switch, **Titles on the Lock Screen**: on for Personal, off for HUMAIN, whose client work then reads "HUMAIN · 1 needs you · step 4 of 8". StandBy follows the same switch. Controls redact their text while the phone is locked. Notifications follow iOS's own Show Previews setting. | L |
| CODE-NOTE-5 | **Notification kinds**, grouped by session; every action except Deny needs the phone unlocked: **Approval** (Deny first; Allow once only when the command fits; Deny and tell Claude as a text reply, Steer), **Question** (up to three options as actions, Other as a text reply), **Plan** (Open on the plan; Keep planning as a text reply), **Done** (Reply as a text reply that continues the session, Steer; Open), **Failed**, **Shown** (CODE-LIN-2). Countdown approvals are Time Sensitive; questions and plans active; Done and Shown passive. | L, delivery per CODE-NOTE-2 |
| CODE-WID-1 | **Home Screen widgets**: small (the count and the next waiting item), medium (three sessions with marks and latest step), large (sessions plus New session buttons for Personal and HUMAIN). Buttons are App Intents that open the right sheet. Each widget shows "as of 14:20" and is refreshed by Ferry whenever it hears from the Mac, within WidgetKit's daily budget. | L |
| CODE-WID-2 | **Lock Screen widgets**: circular (the count waiting), rectangular (the next waiting item, else the last one finished), inline above the clock ("2 need you"). The large widget doubles as the StandBy view at the desk. | L |
| CODE-CTL-1 | **Controls** for Control Center, the Lock Screen and the Action button: New Personal session, New HUMAIN session (Ferry opens on the New sheet with that account set), Answer next (opens the oldest waiting card), Watch sessions (starts the Live Activity without opening Ferry). | L |
| CODE-SIRI-1 | Siri and Shortcuts: "What are my Claude sessions doing?" answers aloud; "Start a HUMAIN session in client-portal" asks for the prompt and needs the phone unlocked. Siri never approves anything. | 1.x |

### 6.11 Claude shows you things: the Linen loop

Linen and Ferry share no code (Hatim, 2026-10-14) and Linen on the iPhone is its own app (2026-10-31). They meet through two links and through Claude, never through each other's internals: Ferry knows Linen's tool names and its `linen://` link; Linen knows Ferry's `ferry://` link. Each half works alone.

| ID | Requirement | Tier |
|---|---|---|
| CODE-LIN-1 | **Ferry sees Claude showing you something.** A session's call to Linen's tools (`open_in_linen`, `write_board`, `edit_board`) arrives through the PostToolUse hook; the conversation gets a line "Showed you Ferry Code sketch in Linen" with **Open in Linen**, which opens Linen on the iPhone at that file through `linen://open?path=…` (spike S11). | L |
| CODE-LIN-2 | **A Shown notification** ("Claude made Ferry Code sketch for you", the session and account under it) when the phone is not in Ferry; a tap opens Linen at the file. Passive, so it waits in the summary. | L |
| CODE-LIN-3 | **Shown strip.** The session view keeps everything the session showed you, newest first, each with Open in Linen and when. | L |
| CODE-LIN-4 | **Back to the session.** Linen's iPhone **Send to session** (Linen's side) hands Linen's reference (`path:lines` and the quoted lines, or a board box id and its text) to `ferry://code/reply?path=…&ref=…`; Ferry finds the session that showed that path (asks when several did) and opens its composer with the reference filled in. Hatim adds his words, by voice if he likes, and sends (Steer). | L |
| CODE-LIN-5 | **The revision comes back marked.** When Claude rewrites the file, Linen on the phone keeps his place and marks exactly what changed (Linen's own feature); Ferry's line updates to "Revised Ferry Code sketch · 3 changes". | L |

Asks for Linen's PRD (not built in Ferry), written into `~/Developer/Satr/docs/PRD-2.md` section 16 on 2026-11-10 as asks that still go through Linen's own review: `open_in_linen` gains a device choice (Mac, iPhone, both) that also keeps the file on the iPhone; Linen registers `linen://open?path=…&node=…&line=…`; Linen's iPhone **Send to session** on a selection; when Ferry is not installed or not paired, Send falls back to Copy Reference.

Any app can open a `ferry://` link, so `ferry://code/reply` only opens a composer with the reference filled in. Nothing reaches a session until Hatim taps Send, which needs Steer; a link naming a path no session showed opens the composer with a session picker and no session chosen.

### 6.12 Where the work is

Hatim asks "status" during long work again and again: 72 distinct asks in the transcripts from 2026-10-22 to 11-07, up to 14 in a day, three "status now" within four minutes on 11-07 (`docs/research/code/STUDY.md`, section "Status asks"). The answers he got carry the same five things: where it is now, what changed since he last asked, what comes next and when he will first see something, whether anything is stuck, and how much working memory is used; a third were tables and a third had a percentage. Ferry answers that without being asked and without spending a turn of Claude's, from what Claude Code already records, and puts it where a glance finds it: the island, the Lock Screen and the session's header. A notification is the wrong place; one alert fires only for a moment Hatim chose.

| ID | Requirement | Tier |
|---|---|---|
| CODE-PROG-1 | **Steps, from where they really exist** (spike S12). Hatim's sessions never keep a task list: the task tools are off by default on current models, and 198 of his transcripts hold no task-list call. So the count comes first from Claude's own reports through `report_progress` (CODE-PROG-6), shown as "Claude's count" with the dotted ring; then from the task tools where a session has them (the `TaskCreated` and `TaskCompleted` hooks and the transcript; Ferry offers `CLAUDE_CODE_ENABLE_TODO_TOOLS=1` per account and leaves it off); running subagents and background tasks count as lanes. With none of these, no number: the latest step and the elapsed time. The percentage is steps done over steps, labelled "of steps"; Ferry never makes a percentage up from time. Claude adds steps as it learns, so "4 of 8" can become "4 of 10": the bar grows, a "+2 steps" note shows once, and the ring never moves backwards without that note (review r2 R2-12). Workflow phases ("phase 2 of 3: Verify") and running subagents count the same way when present. | L |
| CODE-PROG-2 | **Now, in plain words**: the step in progress, else the latest tool line ("Rewriting stage/warp.js"), with how long it has been going. | L |
| CODE-PROG-3 | **Since you looked.** Ferry remembers when this phone last looked at the session and lists what happened since: files written, commands run, steps finished ("Since 23:05: rewrote stage/warp.js; checked the key frames"). Nothing new reads "No change since 23:05". | L |
| CODE-PROG-4 | **Is it stuck?** "Active 20 s ago" from the transcript's last write. While a long command runs, the line names it and its time ("npm run build · 4 min"), so a quiet build never reads as stuck. A session busy with no transcript change for 10 minutes reads "Quiet for 10 min" with the last thing it did. | L |
| CODE-PROG-5 | **Working memory**: the share of the context window the last request used, computed from the transcript's token counts, the same figure the status line shows; marked when it passes 80 percent, Hatim's handoff line. The window comes from the session's model as the transcript names it (a `[1m]` model has a million tokens); for a model Ferry does not know, it shows tokens used and no percentage (review r2 R2-13). | L |
| CODE-PROG-6 | **Claude's own words, when it gives them.** A small Ferry tool, `report_progress`, takes a percentage, the step, the next thing he will be able to see and an estimate. Claude uses it when the account's CLAUDE.md asks (one line, added on the owner's click). Shown as "Claude's estimate", apart from counted steps. | L |
| CODE-PROG-7 | **The status table** (in Ferry): a sheet from the session header with Since you looked, Steps (step, state, time each took), Lanes (subagents or teammates and their state), Health (working memory, last activity, Claude's notes age when reported), and where each number comes from. **Ask Claude** (Steer) queues Hatim's own words, "status in a table", for when counted data is not enough. | L |
| CODE-PROG-8 | **On the island**: the watched session (the one he opened last, or chosen with Watch on the island). Compact: a ring of steps with "4/8", or the mark drawing with elapsed time when there are no steps. Expanded: title, step and segmented bar, Since you looked, next visible result, working memory and last activity, and Status table. Minimal: the ring. | L |
| CODE-PROG-9 | **On the Lock Screen**: the Live Activity shows the watched session as a short status table: up to five steps with done, now and next marks, the count, elapsed time, last activity. | L |
| CODE-PROG-10 | **In the list and widgets**: a working row carries a thin segmented bar and "4/8"; the medium widget the same. | L |
| CODE-PROG-11 | **Tell me when**, the only alerts: a step finishes, the first visible result lands (from Claude's report), it needs me, it is done, it goes quiet for 10 minutes. Each is one alert through the Live Activity, chosen per session. | L |
| CODE-PROG-12 | **Live away from home without a Ferry server.** Ferry Host can send ActivityKit pushes straight to Apple from the Mac with Hatim's own push key, so the island and Lock Screen stay current anywhere. What passes through Apple is the owner's choice per account: Off, Counts only ("step 4 of 8 · 41 min"), or Words (titles and step names). Nothing is pushed until the owner adds a push key at the Mac; once a key is added, every account starts at **Counts only**, and Words is chosen per account (section 14). The Live Activity draws what it receives, so its content cannot be end-to-end encrypted; alerts are, through the notification service extension (CODE-NOTE-2). Spike S13 proves the path. Moved from 1.x to Launch in review round 2 (R2-4), because the watchdog's delivery (CODE-WATCH-4, Launch) depends on it. | L |

### 6.13 The watchdog for long work

Hatim (2026-11-10): "it should setup a watch dog when we do long work, so it update". His own long sessions already ran one by hand (the lead's 15-minute watchdog in the Expo rounds, the share link's watchdog that restarted cloudflared). In Ferry it is automatic: Ferry Host, which is always on at the Mac, watches each long session and keeps every surface current, so nobody has to ask and the phone never shows a stale picture as if it were live.

| ID | Requirement | Tier |
|---|---|---|
| CODE-WATCH-1 | **Starts by itself** when work turns long: a turn running past 3 minutes, a task list of 3 or more steps, a plan approved, a background session given work, subagents or a workflow started, or Claude's first `report_progress`. Also by hand: Watch this session. The row and the header then carry a small Watching mark. | L |
| CODE-WATCH-2 | **Lives on the Mac**, in Ferry Host, keyed by account and session, with its state on disk in Ferry Host's own folder, so it survives Ferry Host restarting and needs no phone to keep running. | L |
| CODE-WATCH-3 | **Checks** on every hook event and every 30 seconds: steps, now, since you looked, last activity, working memory, whether the process is alive, and the session's status. It sends an update only when something changed, and at most one routine update a minute. | L |
| CODE-WATCH-4 | **Delivers** each update by the best path open: the Noise link while Ferry is awake; otherwise ActivityKit push from the Mac when the owner allowed it (CODE-PROG-12), with routine updates at priority 5, which "doesn't count toward the budget" (Apple, `apple/activitykit_starting-and-updating-live-activities-with-activitykit-push-notifications.txt`), and alerts at priority 10. Widgets reload with the same updates. | L |
| CODE-WATCH-5 | **Notices trouble and says it once**: quiet for 10 minutes with no long command running; the process gone ("Stopped unexpectedly", rust); an API error (StopFailure, rust); a usage-limit pause and when it resumes (the `quota_auto_resume` notifications); working memory past 80 percent, Hatim's handoff line; the Mac about to sleep. Each becomes one line on the island and in the status table, and an alert only if Tell me when asks for it. | L |
| CODE-WATCH-6 | **Keeps the Mac awake** while a watched session works, on power only, with a power assertion released when the work ends (parent PRD SYS-4). On battery with the lid closed the Mac sleeps anyway; the watchdog then says "The Mac went to sleep at 23:40; work paused". | L |
| CODE-WATCH-7 | **A reminder to Claude**, off by default and Steer: when a watched session has kept a task list or reported progress but has said nothing new for 20 minutes (Hatim's checkpoint rule), the watchdog queues one line asking it to update its progress and notes, under the reply rules of CODE-SAY-1. | L |
| CODE-WATCH-8 | **Ends cleanly**: 10 minutes after the work finishes, the watchdog sends the last update ("Done in 1 h 12 min · 8 of 8 steps"), ends the Live Activity and writes a one-line summary to History. | L |
| CODE-WATCH-9 | **Settings** (Ferry Host and the phone): when to start, how often to check, what counts as quiet, keep awake, the reminder, how updates travel, per account. | L |

## 7. Screens

Sketched in `docs/design/code-screens.html`.

**iPhone**
1. Code: the sessions list, grouped.
2. Permission card: a risky removal (what still asks with permissions skipped).
3. Slash commands.
4. Answered on the Mac.
5. Question.
6. Plan.
7. Session: conversation, working, with the composer.
8. Session: terminal.
9. Session living in iTerm.
10. New session, with the account switch.
11. Folder picker.
12. Resume a past session.
13. Trust this folder.
14. Lock screen, with Deny first.
15. A session needs you while you are on the Pad.
16. Night: the list and a permission card. Arabic: the list.
17. States the main screens do not show: Answer at the Mac, Mac locked, Ferry Host not running, grant revoked, late answer refused, reply not delivered, started in Manual, still waiting at the Mac, Allow always confirmation.
18. Outside Ferry: Dynamic Island compact and minimal; expanded with an approval and with a question; the Lock Screen with the Live Activity and Lock Screen widgets; a question notification with its actions; a Done notification answered with a text reply; Home Screen widgets; Control Center controls; StandBy.
19. Where the work is: progress on the island (compact, expanded), on the Lock Screen, in the session header, the status table, Tell me when.
20. The watchdog: starting by itself, quiet on the island, its settings, the Mac's Watching list.
21. The Linen loop: the Shown line and notification, Linen on the iPhone with Send to session, the composer with the reference, the revision marked.
22. The bottom bar settings: five modes, Layouts in More (section 14, call 2).

**Bottom bar.** Code joins as a mode. Six modes plus Keys do not fit 390 points calmly, so the bar becomes five slots the owner arranges in Settings; with Claude Code connected the default is Pad, Screen, Code, Media, Apps, and Layouts moves to More until pinned back (decided, section 14).

**Mac**
1. Menu with the Claude Code line.
2. Settings, Claude Code: accounts and hooks, with the preview of the change.
3. The Allow sheet with the Claude Code switches.
4. The pill telling the Mac what the phone did.

## 8. Design

Loom's contract as in the parent PRD section 8, nothing new in the palette. Additions:
- **Session state marks** follow the connection dot's rule: shape first (square, the mark drawing, tick, rust diamond, pale ring), a word next to it, colour never alone.
- **Code and diffs** in SF Mono. A diff marks lines with − and + in a gutter; removed lines sit on ink at 6 percent with the text at 70 percent, added lines on `tint-1`. No red and green.
- **The terminal** uses the Night ground (`ink-2`, text `paper`) in both appearances, so it reads as the Mac's terminal.
- **Rust** stays for failures only: a failed session, a refused answer. Deny is a plain button.
- **The mode icon**: a prompt chevron and cursor in the same 24-point line style as the other modes.

## 9. Architecture

```
iPhone                                   Mac
┌──────────────────────────┐             ┌──────────────────────────────────────────────┐
│ Ferry: Code mode         │  control    │ Ferry Host: Claude Code service              │
│  list, cards, reader,    │ ◀─────────▶ │  Hook helper, Unix socket ◀── command hooks ─┼── claude sessions
│  composer, terminal view │  bulk       │  Watcher: claude agents --json, transcripts  │   (iTerm, Terminal,
│  (terminal emulator)     │ ◀────────── │  Runner: claude --bg / attach in PTYs        │    background)
│ FerryKit: code messages  │             │  Policy (one place, PAIR-6 + CODE-SET-5/6)   │
└──────────────────────────┘             └──────────────────────────────────────────────┘
```

- **Wire.** New JSON messages on the control channel, each with a request ID: `code.list` and `code.update`, `code.ask` and `code.withdraw`, `code.answer`, `code.read` (transcript deltas; history pages over bulk), `code.say`, `code.stop`, `code.new`, `code.term.open` and `code.term.close`; terminal bytes as a compact binary frame type, capped, on the control channel.
- **Held prompts.** Each held hook request has an ID bound to the session ID, the tool name and a digest of the tool input. An answer must name that ID and digest; one that no longer matches is refused.
- **Accounts.** Every command runs with the account's `CLAUDE_CONFIG_DIR`; sessions are keyed by account and session ID.
- **Processes.** `claude` runs with an argument array (never a shell string), from the owner's login-shell environment, in pseudo-terminals Ferry Host owns and reaps.

## 10. Quality bar

- The measures in section 4.
- **Privacy.** Transcripts, commands, diffs and answers travel only over Ferry's Noise link; alerts sent through Apple are encrypted to the phone (CODE-NOTE-2). What stays on the phone, said plainly (review r2 R2-7): inside Ferry, nothing beyond the open screen unless the owner pins a session; delivered notifications until the item is answered anywhere (then removed); the Live Activity's last update until it ends (12 hours at most); widget snapshots until the next reload. No Lock Screen surface (Lock Screen widgets, the Live Activity, StandBy) shows a command or a diff (CODE-ISL-6); the Home Screen's medium widget may show a waiting command, because the Home Screen is seen only with the phone unlocked.
- **Accessibility.** VoiceOver reads a card in order: session, what Claude wants to do, the input, then the buttons. Dynamic Type everywhere outside the terminal.
- **Languages.** English and Arabic for Ferry's own words. Claude's words, commands and code are shown as they are, in their own direction.

## 11. Constraints and risks

| # | Risk | Effect | Plan |
|---|---|---|---|
| 1 | Claude Code changes its hook or JSON shapes | Cards or the list break | Tolerant decoding; a minimum version; spike scripts kept as regression checks per release |
| 2 | An organisation policy allows managed hooks only (`allowManagedHooksOnly`) | Ferry's hooks never fire for that account | CODE-SET-4 detects it and says "Blocked by policy"; the list still works |
| 3 | A policy blocks user hooks for an account | That account's sessions cannot be answered from the phone | Say so on their rows (CODE-SET-4). (Hooks added after a session started do reach it: spike S2, H1.) |
| 4 | A local process impersonates either side of the hook path | Spoofed prompts, or prompts and answers collected while Ferry Host is down | Command hooks to a signed helper over an owner-only Unix socket with code-signature checks both ways; no TCP port (CODE-SET-7); every card's session must be live in `claude agents --json` |
| 5 | Replying to background sessions through `claude attach` is brittle | Replies lost or typed into the wrong place | Spike S3; a reply is confirmed only when it shows in the transcript |
| 6 | Bringing an iTerm session here needs iTerm's scripting | Works in iTerm only | Spike S4; Terminal.app and others get Type at the Mac |
| 7 | Approving while the Mac is locked | Someone with the phone can let a session run commands | Answer needs the phone's grant; the phone must be unlocked to answer from a notification; history on the Mac |
| 8 | Starting sessions uses the account's plan limits | Surprise usage | The account name is on the New session sheet and on every row when two accounts are in use |
| 9 | Remote Control and Ferry both answering | Confusion | First answer wins in Claude Code itself; Ferry shows "Answered elsewhere" |
| 10 | Testing drives real Claude sessions | Cost, and test sessions mixing with Hatim's | Tests use Haiku, a test folder under `spikes/`, `--setting-sources` to keep his hooks out, and remove their sessions at the end |
| 11 | The push key lives on the Mac | Anyone with the key can push to Ferry on any of the team's phones | The key stays in the Mac's keychain, this device only; never on the phone, in the repository or in a log; a fake push cannot be decrypted, so the extension replaces it with one plain line and no actions (an extension cannot drop a notification without Apple's filtering entitlement); any action names a held item's ID and digest, which the Mac refuses unless it holds that item (section 9); the key is revocable in Apple's developer site |
| 12 | Both accounts run with permissions skipped | Steering from the phone starts sessions that run any command without asking | Steer is off by default; the New session sheet says "Runs commands without asking" when Skip is chosen; every start lands in history |
| 13 | The slash command list differs per folder and per account | A palette built from a fixed list misses skills and plugins | Read it per session from `initialize` (spike S6); fall back to the saved reference plus the skill folders |
| 14 | Live Activities and widgets go stale without push | The island shows a state that is no longer true | Pushes from the Mac (CODE-PROG-12); a 60 s stale date on every update and "Last heard" wording when they stop (CODE-ISL-4) |
| 15 | Linen's link and handoff are Linen features | The loop is half built | Linen's side is written as asks in Linen's PRD-2 section 16; Ferry only knows Linen's URL and the Linen tool names |
| 16 | Ferry's hooks run in every session | A slow or missing helper delays or clutters all of Hatim's work | Only PermissionRequest blocks; the rest are async with a 200 ms cap; the helper lives at a stable path and is silent when Ferry Host is gone (CODE-SET-3, 7, 9); spike S2 measures the cost per tool call |
| 17 | Work names on the Lock Screen and in StandBy | Client work readable by anyone near the phone | CODE-ISL-6: no commands outside Ferry; HUMAIN titles off on the Lock Screen by default |

## 12. Milestones

| # | Scope | Exit test |
|---|---|---|
| S | **Spikes.** S1 holding a prompt while the terminal shows it (**done**, 2026-11-10). S2 (**done**, Appendix B): questions and plans answered through `updatedInput`; fail-open timing with Ferry Host stopped; whether hooks added to settings reach sessions already running; the cost per tool call of an async hook and of a missing helper (review r2 R2-2, R2-3). S3 (**done**, Appendix B): a reply to a background session through `claude attach` in a pseudo-terminal, confirmed in the transcript, raced against prompts. S4 (**done**, Appendix B): `/bg` into an iTerm session found by its tty. S5: dropped in review round 2 (Local Push is Later, CODE-NOTE-6). S6 (**done**, Appendix B): read a session's `commands` and `models` through the stream-json `initialize` request without sending a prompt, for each account and a project with its own skills. S7 (**done in auto mode**, Appendix B): a critical-path removal in skip mode, both in an interactive iTerm session per account (the hook fires, the countdown runs during the hold, first answer wins) and in a background session (review r1 F9). S8 (**done**, 2026-11-10, Appendix B): each account's policy and settings for skipping permissions, agent view and user hooks, and one skip `--bg` start per account from a process with no terminal, plus one in an untrusted folder that must exit with `Workspace not trusted` (review r1 F4, r2 R2-1). S9 (**done** except the Chrome profile, Appendix B): whether `claude attach` posts a paid recap turn; the cost of polling `claude agents --json --all` for three folders; whether `--chrome` carries into background sessions and which Chrome profile each account drives. S10: a Live Activity button (LiveActivityIntent) that wakes Ferry in the background, answers over the local link within the intent budget, and updates the island; the system timer text counting down in the compact and minimal island; Lock Screen redaction (CODE-ISL-6). S11: Linen's `linen://` link from Ferry, and Linen's MCP opening a file on the iPhone. S12 (**done**, Appendix B): task tools and hooks across real long sessions (how often Claude keeps a task list unprompted; whether the transcript shows each task's state), and `report_progress` as a Ferry Host MCP tool. S13: pushes sent from the Mac with the owner's APNs key: an alert encrypted on the Mac and decrypted by a notification service extension, at home and on cellular; its actions in order (Deny first) with every action but Deny needing unlock; an action reaching the Mac within its time, and the "out of reach" line when it cannot; ActivityKit updates, whether any part can be encrypted, and priority 5 updates every minute for two hours without throttling (review r2 R2-4 to R2-6). | Each answered with evidence in `docs/spikes/`; this PRD changed where an answer is no |
| C1 | Host service (find, connect hooks, the helper and its socket, watcher, policy); phone list and cards (permission, question, plan, trust), withdraw | From the iPhone: allow, allow always, deny with a note, answer a two-question form, approve a plan, all on real Haiku sessions in both accounts; 200 scripted races with 0 double answers; the transcript's `permissionDecision` matches each answer |
| C2 | Conversation view, reply, interrupt, stop, new session | A session started from the phone in a fresh folder (trust answered on the phone) writes the expected files; a reply mid-task shows in the transcript once |
| C3 | Terminal | The phone shows the attached session, types into it, rotates, leaves without stopping it |
| C4 | Notifications, top-band chip, pill, history, Night, Arabic, Settings | Screenshots of every screen in Paper and Night, English and Arabic; the section 4 measures recorded on the iPhone |

Every milestone ends with a run on the real apps, a Codex review of the code, and Codex checking the fixes.

## 13. Test plan

- **Witness.** Test sessions run a tiny script that appends its argument and time to a log in the test folder; the transcript's `permissionDecision` and `toolUseResult` are read independently of Ferry. Ferry's own logs never count as proof.
- **Races.** A pseudo-terminal script answers in the terminal while the phone (simulator, driven by idb) answers, at offsets from −200 ms to +200 ms.
- **Accounts.** Every C1 case runs in both config folders.
- **Policy cases.** No grant, Answer only, Steer without the locked-Mac switch while locked, a revoked grant with a card open (withdrawn within 1 s), a peer that fails the signature check at the socket in either direction, the helper with Ferry Host stopped, moved and deleted (no hook error in the transcript), a card answered after its session moved on, a notification action for an item the Mac no longer holds (review r2 R2-15).
- **Version check.** The spike scripts run against each new Claude Code release before Ferry claims support.

## 14. Decisions on the open calls

Hatim was away from the laptop from 06:00 on 2026-11-10 and asked for no questions. Claude decided the six open calls at 06:02 on the reasons below; each stays his to override, and an override is one line here plus the sketch.

| # | Call | Decided | Why |
|---|---|---|---|
| 1 | The mode's name | **Code** | One short word beside Pad, Screen, Media, Apps and Keys; matches the prompt-chevron icon. "Claude" would put Anthropic's product name on a tab of an app meant for the App Store; "Agents" promises other agents, a non-goal (section 4); "Sessions" is vague inside an app whose link also has sessions. Arabic: الكود. |
| 2 | The bottom bar | **Code takes Layouts' slot**: five slots the owner arranges in Settings; with Claude Code connected the default is Pad, Screen, Code, Media, Apps, plus Keys; Layouts moves to More until pinned back | Six modes plus Keys do not fit 390 points calmly. A layout linked to a Mac app opens by itself when that app comes to the front (parent PRD LAY-18), so Layouts needs a bar slot less than the other modes. |
| 3 | Answering while the Mac is locked | **Off by default**, one switch per phone ("Also while the Mac is locked"); when on, Answer works and Steer and Terminal still need the Mac unlocked (CODE-SET-6) | Review r1 F2: someone holding an unlocked phone could let a skip-permissions session run commands while nobody is at the Mac. |
| 4 | Lock-screen Allow | **Only when the whole command fits**, and only after Face ID (CODE-NOTE-2, ISL-3) | Principle 3: the command is never cut short. When it fits, deciding from the lock screen is the job users ask for (Remote Control issues #106486, #107999). |
| 5 | Live progress away from home through Apple's push | **Counts only**, once the owner adds a push key; Words per account by choice; nothing before a key (CODE-PROG-12) | Counts tell "how far" without any of Claude's words, file names or client names crossing Apple. Adding the key is itself the opt-in, so principle 6 holds until he acts. |
| 6 | The Linen asks | **Added to Linen's PRD-2 as section 16**, asks only, to go through Linen's own review before anything is built; no Linen code | The loop needs Linen's half; writing it as asks keeps the no-shared-code rule and Linen's review process. The Linen repository is public, so the asks carry no work names. |

## Appendix A. Review log

### Round 1 (2026-11-10): a fresh-eyes reviewer (`docs/reviews/code-r1-fresh.md`); Codex could not run (workspace out of credits, `code-r1-codex.log`)

| Finding | Severity | Decision | Change |
|---|---|---|---|
| F1 a reply typed into a live session can answer a prompt that opens mid-send | P0 | Accepted | CODE-SAY-1, SAY-4: queue path first; else type only while nothing waits, abort on a new prompt, no bare Enter; S3 races it |
| F2 Answer is as strong as Steer | P1 | Accepted | CODE-SET-5 splits them; free text, Allow always, modes need Steer; Terminal needs Steer; locked Mac off by default (SET-6) |
| F3 whoever takes the port gets the hooks | P1 | Accepted | CODE-SET-7: command hooks to a signed helper over an owner-only Unix socket; no TCP port |
| F4 HUMAIN may refuse skip, agent view or user hooks | P1 | Accepted | CODE-SET-8 and spike S8; the phone shows the mode the transcript reports |
| F5 trust has no supported interface | P1 | Accepted | CODE-ASK-7: "Workspace not trusted" leads to Claude Code's own dialog in the Terminal tab |
| F6 the command probe runs untrusted project code | P1 | Accepted | CODE-CMD-1: trusted folders only, cached; any `/name` sendable as typed |
| F7 withdraw relies on events that do not fire for a No | P1 | Accepted | CODE-ASK-2 watches the transcript; the outcome is named only once seen |
| F8 lock-screen Allow on a truncated command | P1 | Accepted | CODE-NOTE-2, ISL-3: Allow only when the whole command fits |
| F9 S1 ran in default mode; the countdown card is unproven | P1 | Accepted | S7 widened; countdown shown only where documented; the sketch's countdown example moved to an iTerm session |
| F10 several claims to correct | P2 | Accepted | ASK-1 (MCP interaction, auto-mode switch), ASK-5 (plans in skip), LIST-6 (no pin command, no state for iTerm rows), SET-1 keeps `--resume` |
| F11 sketch contradictions | P2 | Accepted | Sketches fixed: menu and Settings agree, Failed folded, key row complete, New has name and worktree, hook preview lists every event |
| F12 Deny and Allow side by side | P2 | Accepted | Stacked, Allow on top, on cards with only two answers |
| F13 off-token scrim, overloaded labels | P2 | Accepted, one part disagreed | Scrim and labels fixed. **Disagreed**: Skip stays preselected on New, because Hatim asked for skip on both accounts (2026-11-10); the sheet names it in words |
| F14 states not shown | P2 | Accepted | Screen 17, a states sheet |
| F15 `/model` saves the account default | P2 | Accepted | CODE-CMD-4 switches the session only; CMD-5 widened |
| F16 bidi characters, hold equals timeout | P2 | Accepted | ASK-1 shows hidden characters; ASK-3 sets the hook timeout to 15 minutes |

### Round 2 (2026-11-10 06:11 to 06:14): Claude alone (`docs/reviews/code-r2-claude.md`)

Hatim, 06:01: no review agents and no Codex for these rounds. Every claim checked against the saved references by grep; file and line in the review.

| Finding | Severity | Decision | Change |
|---|---|---|---|
| R2-1 `--bg` in Ferry's own terminal would draw the trust dialog there | P1 | Accepted | CODE-NEW-2 starts with no terminal; S8 checks a trusted start and an untrusted refusal |
| R2-2 watching hooks block every tool call | P1 | Accepted | CODE-SET-9: only PermissionRequest blocks, the rest async with a 200 ms cap; S2 measures; risk 16 |
| R2-3 a moved or deleted Ferry Host leaves hook errors everywhere | P1 | Accepted | CODE-SET-7: the helper is copied to a stable path and is silent without Ferry Host; SET-3 reworded |
| R2-4 lock-screen prompts rest on a refusable entitlement | P1 | Accepted | CODE-NOTE-2: alerts sent by the Mac through APNs, encrypted to the phone; NOTE-4 is answering from away; NOTE-6 Local Push Later; S5 dropped; PROG-12 to Launch; principle 6, section 3, non-goals, 6.10, risks 11 and 14 rewritten |
| R2-5 typed replies and options on the lock screen need no unlock | P1 | Accepted | Every action but Deny needs unlock (NOTE-2, NOTE-5); island and widget buttons are already inactive while locked (Apple) |
| R2-6 a Watch double tap runs the first action | P1 | Accepted | Deny is the first action on approvals |
| R2-7 the privacy line ignores what surfaces keep; work names on the Lock Screen | P1 | Accepted | Section 10 lists what each surface keeps; CODE-ISL-6: no commands outside Ferry, HUMAIN titles off on the Lock Screen by default; risk 17 |
| R2-8 no single list of Ferry's hooks | P2 | Accepted | CODE-SET-9 table, shown in the Connect preview |
| R2-9 the socket checks one way | P2 | Accepted | CODE-SET-7: Ferry Host checks the helper's signature too |
| R2-10 polling with nobody looking | P2 | Accepted | CODE-LIST-1 polls only with a granted phone connected or a watchdog running |
| R2-11 interactive sessions have no Done | P2 | Accepted | CODE-LIST-3: "Turn finished · at its prompt" |
| R2-12 the step count can go backwards | P2 | Accepted | CODE-PROG-1: the bar grows with a "+2 steps" note |
| R2-13 working memory needs the window size | P2 | Accepted | CODE-PROG-5: from the model; tokens only when unknown |
| R2-14 the non-goals forbid PROG-6 | P2 | Accepted | Non-goal names the hooks, the MCP entry and the CLAUDE.md line |
| R2-15 the test plan tests the HTTP design | P2 | Accepted | Section 13 policy cases rewritten |
| R2-16 the plain `~/.claude` has no name | P2 | Accepted | CODE-SET-1: "Default", read and answer only until added |
| R2-17 a countdown would freeze on the island | P2 | Accepted | CODE-ISL-2: the system's timer text; S10 checks |
| R2-18 numbering | P3 | Accepted | Sections 7 and 11 renumbered |
| Kept: Counts only as the push default; the Terminal tab; Allow on top inside Ferry's card while Deny leads in notifications | | Disagreed with changing | Reasons in the review file, "Considered and kept" |

### Round 3 (2026-11-10 06:17): Claude alone, inline on round 2's changes (`docs/reviews/code-r3-claude.md`)

| Finding | Severity | Decision | Change |
|---|---|---|---|
| R3-1 no measure for Ferry's cost to every session | P2 | Accepted | Section 4: under 20 ms p95 per tool call, under 10 ms with Ferry Host stopped, no hook error; S2 measures |
| R3-2 the island's buttons away from home | P2 | Accepted | CODE-ISL-3 and sketch 19: "Your Mac is out of reach" |
| R3-3 the privacy line overstated | P2 | Accepted | Section 10 names the Lock Screen surfaces; the Home Screen widget may show a command |
| R3-4 two-minute read left behind | P3 | Accepted | Section 0 rewritten |
| R3-5 section 2 names the HTTP hook | P3 | Accepted | The row says Ferry uses the command form |
| R3-6 leftover words | P3 | Accepted | Section 7 item 14, C1, sketch 19 |

**After three rounds:** no open P0 or P1 on paper. The spec stays a draft until the spikes report; C1 waits for Hatim's go.

## Appendix B. Spike log

Each spike's evidence is in `docs/spikes/`; this log says what it changed here.

### S8, accounts and background starts (2026-11-10 06:19 to 06:24, `docs/spikes/code-s8-accounts.md`)
- The three accounts share one `settings.json` through symlinks: CODE-SET-2 now writes through the link and shows one hook state per file.
- HUMAIN's organisation blocks Remote Control only; skipping, user hooks and agent view are allowed today, and the skip acceptance in the shared user settings reaches background sessions (a HUMAIN `--bg` start came up in `bypassPermissions`). CODE-SET-8 keeps checking at every start.
- With no terminal, an untrusted folder exits in under 1.1 s with `Workspace not trusted` (R2-1 confirmed). Trust is per account and keyed on the git root; Personal trusts nothing on disk, so CODE-NEW-5 defaults Personal to the home folder and warns before a project folder.
- A Personal start that succeeds was not run: it needs Hatim to trust a folder in Personal, which the harness may not do for him.

### S2, questions, plans, fail-open and cost (2026-11-10 06:27 to 06:32, `docs/spikes/code-s2-hooks.md`)
- Questions and plans reach PermissionRequest, show in the terminal during the hold, are answered by `updatedInput`, and the first answer wins (Q1, Q2, P1). CODE-ASK-4 and ASK-5 stand as written.
- Fail-open holds with no host and with a missing helper; neither leaves a hook error (F1, F2, M1). Review 2's R2-3 overstated the harm; the stable helper path stays, and CODE-SET-4 now checks the helper exists, because a missing one is silent.
- Hook changes reach running sessions (H1): risk 3 and CODE-SET-4 rewritten.
- The helper costs under 2 ms per call at p95 (B), well inside section 4's targets.
- Headless runs had no task tools, so TaskCreated never fired: S12 decides how CODE-PROG-1 counts steps.

### S3, a reply racing a prompt (2026-11-10 06:33 to 06:55, `docs/spikes/code-s3-reply-race.md`)
- The P0 is real and closed. Unguarded typing answered two open dialogs by itself (as No, by luck of the letters). The guard (nothing sent while Ferry Host holds a request; checked before the paste and before Enter) stopped 12 of 12 replies before any key reached a dialog; 0 markers in 24 guarded trials.
- The hook arrives at least 64 ms before the dialog is drawn; while keys are arriving, Claude Code holds a new dialog back by up to 1.6 s. CODE-SAY-1 rewritten: a reply is one bracketed paste plus Enter, guarded, retried whole.
- Replies through `claude attach` land once in the transcript; attaching posts no turn (part of S9); ending Ferry's terminal leaves the session running. CODE-TERM-1 lists attach's terminal modes, because a reader that stalls makes attach stop reading keys (the harness's own first run).
- Cross-session messages and channels were read and set aside for replies (CODE-SAY-1).

### S6, commands without a prompt (2026-11-10 06:57, `docs/spikes/code-s6-commands.md`)
- `initialize` answers in about 0.25 s with every command and model, no prompt, no transcript. CODE-CMD-1 stands, plus a standing merge with the reference list because terminal-only commands (`/resume`) are missing from it.

### S9, the cost of watching and `--chrome` (2026-11-10 06:58, `docs/spikes/code-s9-cost-chrome.md`)
- One `claude agents --json --all` costs about 100 ms of CPU; the 2 s rhythm would hold about 16% of a core. CODE-LIST-1 now leans on hook events and polls at 4 s and 20 s; section 4 gains a cost measure.
- `--chrome` reaches background sessions (the Chrome tools are in the recorded request). Which Chrome profile each account drives needs Chrome driven, with Hatim present.
- Attaching posts no recap turn after a short idle gap (from S3).

### S12, where steps come from (2026-11-10 06:59 to 07:01, `docs/spikes/code-s12-progress.md`)
- No task list in 198 of Hatim's transcripts: the task tools are off by default on current models. CODE-PROG-1 now counts Claude's own reports first.
- A `report_progress` tool served by Ferry reached Ferry with every field, and one standing instruction made Claude report after each of three steps unasked. CODE-PROG-6 is the main path.

### S7, the removal that still asks (2026-11-10 07:03 to 07:08, `docs/spikes/code-s7-removal.md`)
- In auto mode the classifier approved `rm -rf victim/*` without asking (dummy files, as designed); only critical paths ask. My reading of the docs' `*` rule was wrong: it belongs to the mounted-drive section.
- A working-folder removal asked, reached the hook in interactive and background sessions, and showed a two-minute countdown; the phone's Deny ended it. When the countdown ran out, Claude Code blocked the call and left Ferry's request open. CODE-ASK-1 and ASK-3 updated: the hook carries no reason or deadline, so the card derives both and withdraws on the transcript.
- Skip mode itself was not run (it needs his settings and hooks); C1 covers it with his go.

### S5, S10, S11, S13 (2026-11-10 07:11, `docs/spikes/code-blocked.md`)
- S5 dropped (round 2). S10 and S13 need the iPhone, an iOS build with about 10 GB free, and Hatim's own APNs key; S11 needs Linen's review of PRD-2 section 16 and Linen 2.1 on the iPhone. `ferry://` and the Mac's `linen` scheme already exist.

### S4, Bring here (2026-11-10 07:09, `docs/spikes/code-s4-bring-here.md`)
- Found by tty in 4 s; `/bg` written to that iTerm session made it a background session in 1.6 s, under a new session id linked by the old transcript's `continued-in` entry. CODE-SAY-4 updated (follow `continued-in`; macOS asks once for iTerm control). A cross-session message fits Ferry's own words, such as the watchdog's reminder (CODE-WATCH-7), once its socket format is published.

## Appendix C. Build log

Where the build met reality and the code or this spec changed, with the reason. Times are +03.

### C1 (2026-11-10, from 12:37; Hatim away, "work all by yourself", full control of the laptop)
- **Built.** FerryKit `Wire/Code.swift` (snapshot event, `codeWatch`, `codeAnswer`, four Claude Code permission bits, `Welcome.features`); the helper `FerryHook/main.c` (C, Security framework peer check, fail-open, in Ferry Host's `Contents/MacOS`); Ferry Host `FerryHost/Code/` (environment and accounts, ordered JSON, hook installer, socket server, transcript reader and watch, ask builder, the service); Mac menu line, Settings section with the Connect preview, Allow sheet and per-phone switches; the phone's Code mode (`Ferry/Modes/Code/`, a forked lane).
- **One snapshot, not deltas.** The Mac sends the whole Code state (sessions, open asks, the last minute's withdrawals) whenever it changes, coalesced to 50 ms. A reconnecting phone is current after one event and never merges.
- **Older Macs.** A phone sends no `code` command unless the welcome lists `code`, because an older Ferry Host closes the channel on a command it cannot decode.
- **Holding needs a granted phone.** With no paired phone holding the Claude Code grant, Ferry Host answers every PermissionRequest at once with no decision, so connecting the hooks changes nothing until a phone is allowed.
- **No list reads without a phone.** A hook event marks the account for a read, but `claude agents --json` runs only while a phone with the grant is connected (CODE-LIST-1). The first build read after every hook event, which with the real settings connected would have cost about 100 ms of CPU per tool call in every session (found in review, 13:12).
- **Claude Code writes each tool result twice**, first without `permissionDecision`, then with it (the races, 13:11). The transcript watch now waits for the copy that carries the decision and accepts a bare one only after 1.5 s; before the fix it could have said "Answered on the Mac" when the phone had won.
- **Allow always has two shapes** (CODE-ASK-1). For file commands (`touch`, `mkdir`, `cp`) Claude Code suggests folder access for the session, the terminal's "Yes, and always allow access to this folder"; for others an allow rule (`npm --version`, `git init *`, `python3 -c ...`). Ferry offers whichever Claude Code suggests and applies exactly that. A rule saved from Ferry let the next call through (`source: config, ruleSource: localSettings`), also for another account in the same folder (`user_permanent`).
- **A second phone.** "Answered here" carries the answering phone's name; any other phone shows "Answered on <name>", and a late answer from it is refused with that name.
- **Personal trusts no folder** (spike S8), and the C1 runner does not answer trust dialogs (the safety check refused a version that did, 12:59). Personal's cases ran headless (`claude -p`), where PermissionRequest hooks still reach Ferry (docs-hooks.md line 2130); questions and plans need an interactive session there and wait for one trusted folder.
- **Personal's sign-in** prints "this sign-in ends between 2026-11-12 and 2026-11-15" on every run; Hatim renews it with `claude auth login` under Personal.
- **Small honest states.** A detached checkout's "HEAD" is no branch; the Mac's home folder reads "Home".
- **The exit test (13:33).** Answers through `CodeService.answer`, the path a phone's `codeAnswer` reaches (the test hook in Debug builds), and by hand on the simulator phone paired with the test host. Default 7/7 and HUMAIN 7/7 interactive (allow, deny with a note, allow always with the rule holding, a two-question form, a plan, withdraw on Yes in 0.25 s and on No in 0.50 s, a late answer refused); Personal 3/3 headless. From the phone by tap: a HUMAIN approval (transcript `accept, source: hook`) and the two-question form (Claude: "ANSWERS Blue / S, L"). Evidence `spikes/code-c1/out/`, shots `build/code-c1/live/`.
- **200 races, 0 double answers (13:12 to 13:28).** Terminal Enter and Ferry's answer within -50 to +50 ms; the terminal won 108, Ferry 92; every call has exactly one result; Ferry's own account (answered here or on the Mac) matched the transcript 200 of 200 (`spikes/code-c1/race.py`, `out/default-race/result.json`). The phone's leg (link and tap) is not in these numbers.
- **On Hatim's real settings (13:28 to 13:31).** His settings and every hook of his loaded, Ferry's hooks added for the session (`--settings`): in skip mode the working-folder removal still asked, reached Ferry with the danger and the countdown, the terminal showed both, and the phone's deny with a note held (folder kept, `reject, source: hook`); the debug log shows both PermissionRequest hooks ran (his iTerm status helper and Ferry's). With Ferry Host stopped: the terminal asked as before (4.0 s), no hook error. Connecting Ferry to his shared `settings.json` itself was refused by the safety check when run from a script: it is the owner's click (CODE-SET-2), as is turning on Claude Code for a phone (refused the same way, CODE-SET-5).
- **Signature check.** An unsigned process posting a fake PermissionRequest to the socket is refused and shows no card (`spikes/code-c1/fake_peer.py`).
- **Small.** The socket file stays after Ferry Host is killed; harmless (a connect is refused at once; the next start replaces it). The sketch's watchdog figure now starts watching from Claude's first progress report, not a task list (S12).
- **Installed for Hatim (13:32).** Ferry Host in /Applications (Debug build, no test hooks), Ferry on Eight. Nothing committed.

### C2 (2026-11-10, 13:52 to 15:01; two fresh lanes, the lead coordinating)
- **Built.** FerryKit `Wire/CodeSession.swift` and nine commands (read, follow, say, interrupt, stop, new, folders, history, resume); Ferry Host `Code/CodeConversation.swift`, `Code/CodeRunner.swift` (lane c2-mac, `docs/lanes/c2-mac/`); the phone's session view, composer, Type at the Mac, New and Resume sheet (lane c2-phone, `docs/lanes/c2-phone/`).
- **Exit test, Mac side** (`spikes/code-c2/out/`, real Haiku sessions): new session in auto started in 1.3 to 1.9 s and wrote its file; a reply mid-task delivered in 6.5 s and shown once; while Ferry held an ask a reply came back queued in 0.3 s, wrote 0 bytes into the dialog and went once after the answer; interrupt cut the turn; stop ended it; Personal in an untrusted folder refused cleanly with no session; read and follow returned the conversation.
- **Exit test from the phone** (15:00, the simulator phone and the /Applications Ferry Host, by tap): New, HUMAIN, Auto, Haiku started `claude --bg --permission-mode auto --chrome --model haiku` in 1.2 s, hello-live.txt "hi"; the session view followed live; a reply from the composer landed once (one prompt entry) and reply-live.txt "yes"; Stop ended the process. Shots `build/code-c2/live-*.png`.
- **A reply typed while Claude works** is written first as Claude Code's own queue entry, then as an `attachment` `queued_command`, not a `user` line; the reader shows both as the prompt, and "delivered" counts Claude Code's queue (lane c2-mac, 14:05).
- **HUMAIN's `projects` folder is a symlink** to `~/.claude/projects` (HUMAIN and Default are one sign-in); C1's transcript finder listed nothing through it, so HUMAIN rows had no titles unless a hook gave the path. Fixed with a link-resolving finder (14:35).
- **After an interrupt** a background session reads `state: working, status: idle`; `status` now wins when present, or the phone would show it working forever (14:44).
- **Known:** a send during a reconnect fails at once with "Not connected to the Mac" (text kept); it should wait a few seconds for the session to come back (seen 14:59:38). Bring here, slash commands, quick controls, effort and worktree on New are not built. Follow focus opened the Mac keyboard on the simulator phone while iTerm was in front, and one test tap may have pressed its Paste into iTerm (14:57).
- **The home folder can never be trusted** (lane c2-mac, after 15:00): Claude Code says "The home directory is trusted one session at a time — start this from an interactive terminal there, or from a project directory." So a session started from the phone can never run in Home, on any account, and CODE-NEW-5's "defaults to Home for Personal" is wrong. Changed: Ferry Host refuses it with its own sentence ("…Claude Code trusts the home folder one session at a time, so a session started from the phone needs a project folder"); the folder list never marks Home trusted; the New sheet defaults to the account's most recent project folder (sent to lane c3 to apply). Consequence for Hatim: Personal trusts no folder on disk (spike S8), so Personal cannot start a session from the phone until he trusts one project folder in Personal once, at the Mac.

### C3 (2026-11-10, 15:02 to 15:42; one fresh lane, `docs/lanes/c3/`)
- **Built.** FerryKit `Wire/CodeTerminal.swift` (frame type `terminal` 0x70 carrying `TerminalMessage` output, input and ended, 32 KB a frame; `codeTermOpen`, `codeTermResize`, `codeTermClose`, reply `codeTermOpened`; feature `codeTerm` in the welcome) and `Terminal/` (the emulator, the key encoder, `TermTone`); Ferry Host `Code/CodeTerminal.swift` (`PhoneTerminal`) and the channel in `ControlSession`; the phone's Terminal tab (`Modes/Code/CodeTerminal.swift`) beside Conversation in the session view, for background sessions only.
- **Older peers.** A phone sends no terminal command or frame unless the welcome lists `codeTerm`, and the Mac sends terminal frames only to a phone that opened a terminal, because a peer closes the channel on a frame type it does not know.
- **What attach really sends** (spike `spikes/code-c3/capture.py`): the alternate screen, mouse reporting (1000, 1002, 1003, 1006), focus, bracketed paste, 2031, and the DA1 and XTVERSION queries, in true colour only. Answered with XTVERSION "Ferry" it pushes no kitty keyboard flags and uses no synchronised output (S3, unanswered, got both); the emulator handles both. Every key form works (legacy and kitty for Esc, Ctrl+C, Shift+Tab, Ctrl+R); the phone sends the kitty form when attach turns that protocol on.
- **The emulator lives in FerryKit**, Ferry's own code, so `swift test` covers it without a simulator. The captured bytes replayed through it and through pyte at 27 checkpoints, a resize included: 706 of 706 lines equal.
- **Colours** (section 8): the Night ground in both appearances; greys and Claude's own orange run along the paper, sage and tint ladder (the orange as sage, as figure 09 draws it); rust only for red hues, which Claude Code uses for errors. Characters with an emoji form are drawn in their text form; box drawing and block elements are drawn as shapes, so borders join and Claude's mark has no seams.
- **Two Mac bugs found on the real attach.** The reader stopped before attach had exited, so attach hung in exit with output queued; the reader now drains until attach has gone and reaps it. forkpty ran on a dispatch worker whose thread blocks signals, and exec keeps that mask, so attach never saw SIGWINCH (no redraw on resize) or SIGHUP; the child now unblocks signals before exec. C2's `AttachTerminal` spawns the same way, so its hang-up ends by SIGKILL after 2.5 s; it works and was left as tested.
- **Output before the reply.** Attach may write before the reply that names the terminal's id; the Mac sends it for the pending id and the phone holds it until the reply arrives.
- **Exit test** (`spikes/code-c3/exit_drive.py`, `out/final/`, both apps on their final builds, the simulator phone with Terminal against the test host, a HUMAIN Haiku background session): the Terminal tab showed the session at 53x34; a prompt typed with the iOS keyboard and Return from the key row is in the transcript once and Claude answered; landscape 97x20, keyboard up 53x40, back to 53x34, each redrawn by attach; leaving the tab detached and `claude agents` showed the session alive with the same pid. The phone's screen against an independent `claude attach` drawn by pyte at the same sizes: equal but for Claude Code's "← for agents" hint, which it shows until something is typed (the phone showed it before typing). The Mac half alone (`spikes/code-c3/mac_term.py`): streams, a pasted prompt lands once, resize redraws, close detaches in 0.3 s.
- **Follow focus** opened Ferry's Mac keyboard on the simulator phone at launch while iTerm was in front, twice; the driver closes it before any key and types only while the terminal holds the keyboard.
- **Not run:** closing on lock and on a revoked grant (built, not exercised); the iPhone itself (installed on Eight, not opened: the phone was locked); scrolling Claude Code's full-screen view by finger (sent as wheel steps, not checked). Arabic for the new strings comes with C4.
- **No Home default (15:45, from the lead).** The New sheet opens each account on its newest folder other than Home, and the folder picker shows Home disabled with "Claude Code trusts the home folder one session at a time; pick a project folder." Checked on the simulator with the fixture (`spikes/code-c3/out/home/`); in the build installed on Eight.
- **Installed (15:41).** Ferry Host in /Applications (Debug, no test hooks), Ferry on Eight. Terminal for Hatim's iPhone is his switch at the Mac (Settings, Phones, Claude Code: terminal). Nothing committed.

### C4 (2026-11-10, 16:17 to 17:40; one fresh lane, `docs/lanes/c4/`)
- **Built.** The phone: the Code chip in the top band (sessions that need you, the same count as the list's Needs you header; a tap opens the oldest waiting card) and the banner under it (once per ask, on any screen where the Code list or a card is not already showing; a tap or Review opens the card; it leaves after 8 s or when the ask goes) (CODE-LIST-5, CODE-NOTE-1); Settings gains a read-only Claude Code section (what this phone may do, and where to change it at the Mac) and Bottom bar (figure 05); Claude Code commands wait up to 5 s for a reconnect; Arabic and Night for every Code screen. The Mac: Code history (CODE-HOST-4).
- **The bar is an order of all six modes**, kept in the phone's settings: the first five the Mac serves sit on the bar, the rest in More. The default order puts Code in Layouts' place (section 14, call 2). Reordering keeps a mode the Mac does not serve (Code, before Ferry Host has it) in its own place; Pin to bar swaps with the mode the owner picks.
- **History** is its own file beside the connection history (`code-history.json`, 30 days, newest 2,000): every answer, reply, start, resume, stop, interrupt and terminal open, including ones refused at the policy gate, with the phone, account, session and its title as the list has it, the tool, a 12-hex digest of the input (the ask's own digest for answers; the text's for replies and starts), the decision in the pill's words, and the time. Settings lists the newest 60. A new session's title is its first prompt until Claude names it, so History can show that much of a start.
- **"The Mac's words" on the phone.** Ferry Host composes part of what Code shows (refusals, an ask's eyebrow and danger, step and tool lines, state and place words, the terminal's end) and has no localization (parent PRD, M6). The phone translates every Code sentence the Mac sends, exact or with a `%@` part, through its own String Catalog (`Ferry/Modes/Code/CodeMacWords.swift`), and shows any it does not know as it came. Ferry Host's own new strings stay English like the rest of it.
- **Directions in Arabic.** Commands, paths and file names sit in a left-to-right isolate inside Arabic lines (a trailing `/*` had jumped to the front); Claude's prose (plans, replies, prompts, questions and their options) takes the direction of its own first strong letter, so English reads left to right inside Arabic Ferry and Arabic would read right to left inside English Ferry; counts and the countdown use the locale's digits; direction-aware chevrons. Sentences with an account name say "حساب %@". "Done" as a group header has its own key (انتهت), apart from the buttons' تم.
- **Translation path.** `xcodebuild -exportLocalizations` lists every string the code uses (it cannot take `-derivedDataPath`, so it built into Xcode's default folder, removed afterwards); the Arabic went into `docs/loc/ar-translations.json` (312 to 680 strings) and from there into the catalog by script, not by `-importLocalizations`, whose export also carries Ferry Host's strings. Two older phone strings were never localized and now are ("Pointer speed", "Scroll speed", and the Appearance names).
- **Measures on the simulator against the real Mac** (`docs/lanes/c4/measure.py`, real HUMAIN Haiku sessions with Ferry's hooks in a test folder; both clocks are the Mac's): prompt to card 53 to 72 ms over 8 asks (hook arrival in the host log to the phone applying the ask); tap to answer 3 to 14 ms (Allow once tapped to Ferry Host writing the hook's reply); withdraw 96 to 242 ms (Enter in the terminal to the phone learning it was answered on the Mac). Every answer is `accept, source: hook` in the transcript. The phone's leg here is loopback; the iPhone on Wi-Fi is Hatim's checklist (`docs/lanes/c4/IPHONE-CHECKLIST.md`).
- **Found by the live runs.** A reply that waited through a reconnect was delivered but its composer stayed in "sending": the reconnect's re-read bumped the generation the reply checked; replies, interrupts and stops now check one that changes only with the open session. The banner covered the session view's back button: a tap anywhere on it now reviews, and a swipe up puts it away. The `code-grant` test hook dropped an empty list (`code-grant:<phone>:`), so turning a phone's grant off from a script did nothing; fixed.
- **Follow focus** opened Ferry's Mac keyboard on the simulator twice (iTerm, then Chrome in front); it was closed with its own Done before any tap, nothing typed, and the test phone now has Follow focus off.
- **Not done.** Lock-screen alerts (CODE-NOTE-2) wait on Hatim's APNs key; no push path built (S13). The iPhone half of the exit test is his. No Codex review (Claude alone, his 06:01 rule). FerryKit unchanged (267 tests from C3 not rerun).
- **Installed (17:35).** The simulator phone's Claude Code grant is off; Ferry Host (Debug, no test hooks active) in /Applications and open; Ferry built for the iPhone, but Eight was unreachable (devicectl: unavailable, 17:35), so it is not installed yet; it stayed unavailable to 17:38 (`build/code-c4/install-eight.txt`), and the command is in `docs/CHECKPOINT-code.md`. Nothing committed.


### Lane rest (2026-11-10, 18:08 to 20:25; one fresh lane, `docs/lanes/rest/`; the home line was down 18:40 to 19:19 and again about 19:25 to 19:40)
- **Review of C1 to C4** (`docs/reviews/code-c4-review.md`, Claude alone). No P0. **R1 (P1)**: a held ask's transcript watch took an earlier, already answered call with the same tool and input for the held one, so asking the same command again (denied, then asked again) withdrew the new ask at once as "Answered on the Mac"; a call whose result is written before the hold now never counts (`spikes/code-rest/watch/run.sh` failed before, passes after; `c1.py humain repeat` on a real session). **R2 (P1)**: a reply queued behind Claude's question was typed after Steer was turned off or the Mac locked (CODE-SET-5, 6); the grant and the lock are now read again every second and before the paste and Enter (`c2.py revoke`: let go 0.63 s after the revoke, while a control reply with no check went through). **R6 (P2)**: a No at the terminal writes only the bare result copy, so since the C1 race fix its withdraw took about 2.2 s; while Ferry still holds the ask the first copy counts (0.47 s; 31 races, 0 doubles, before the line dropped). **R3, R4, R5**: the reply terminal spawns like the phone's (SIGHUP reaches attach) and closes its descriptor once under the write lock; deny notes, Other answers, prompts and commands are out of the host log, the phone's journal and History's words (`CodeDecision.logWord`); session ids from the phone are checked before they name a file. R7 to R13 (P3) open. A seeded fuzz of the terminal emulator (240,000 chunks with resizes) found nothing.
- **Built: Bring here** (CODE-SAY-4). `codeBringHere`: the session's tty from the kernel, `/bg` written by `osascript` to the iTerm session with that tty only, the new id from the old transcript's `continued-in`, the background id from `claude agents`. A real iTerm session moved in 1.16 s and took a reply (`spikes/code-rest/bring.py`). The first Bring here from the installed Ferry Host makes macOS ask Hatim, at the Mac, whether Ferry Host may control iTerm.
- **Built: the palette** (CODE-CMD-1 to 6). `codeCommands` reads `initialize` (spike S6) per account and folder, only where the account trusts the folder, cached 10 minutes, merged with Claude Code's reference list (`FerryHost/Code/CodeCommandReference.swift`, generated by `spikes/code-rest/gen_reference.py`) so terminal-only commands stay reachable: 203 commands in 0.32 s on a real session. The phone: `/` typed first or the Commands chip opens it; matching by the start of a name or a word, aliases, groups (Recent, Session, Model and effort, Your skills, Project, Plugins and MCP, Everything else); an argument field for commands with a hint; a confirmation for `/clear`, `/exit`, `/stop`, `/logout`, `/rewind`, `/cd`, `/remote-control`; menus only the terminal draws open the Terminal tab with the command typed and not sent; `/resume` opens Resume; any `/name` can be sent as typed.
- **Built: quick controls** (CODE-SAY-3, CODE-CMD-4). Claude Code's `/model` picker saves the account default on Enter and offers `s`, "use this session only" (spike `spikes/code-rest/model/picker.py`). `codeControl` drives that picker through `claude attach`, reading the screen with Ferry's own emulator: arrows to the row, ←/→ for effort, `s`, and Enter only on its "Switch model?" Yes; the mode by Shift+Tab until the footer names it. On a real session: "Set model to Sonnet 5.5 for this session only with xhigh effort", the next reply from claude-sonnet-5-5, plan mode on the next prompt, and the owner's settings.json unchanged (hash). Chips in the composer: Commands, how careful, the model (with Effort), Interrupt or stop.
- **Built: where the work is and the watchdog** (CODE-PROG-1 to 7, 10; CODE-WATCH-1 to 3, 5, 6, 8, 9 without push). Ferry's `report_progress` is an MCP server whose stdio command is the signed helper in a relay mode (`ferry-hook <socket> mcp`): Ferry Host speaks the protocol over its own socket, both signatures checked, no port. The session is found by the Claude Code process that runs the server. `CodeProgress` rides on each session row: Claude's count, finished steps with times, the task tools' counts, last activity and context size from the transcript (a percentage only when the window is known), the watchdog's state. The watchdog (`FerryHost/Code/CodeWatchdog.swift`, state in `code-watch.json`) starts on a turn past 3 minutes, Claude's first report, 3 or more tasks, or by hand; says once: quiet 10 minutes, stopped unexpectedly, an API error, a usage-limit pause, working memory past 80 percent; holds a power assertion while watched work runs on power; ends 10 minutes after the work with a History line; keeps the list read every 20 s while it watches. The phone: a thin bar with "4/6" in working rows, the header block (count, now, next, Active, Working memory, Watching), the status table (since you looked, steps with the time each took, health, where each number comes from, Watch this session, Ask Claude). On a real Haiku session: three reports reached Ferry Host, the row carried 3 of 3 with steps, the watchdog started on the report, the assertion showed in `pmset` (`spikes/code-rest/progress.py`).
- **Found:** in Claude Code 2.1.322 MCP tools sit behind ToolSearch; S12's line ("the ferry report_progress tool") was not acted on, a line naming `mcp__ferry__report_progress` was. The CLAUDE.md line Ferry offers names the tool. The tool gained `finished` (the step just finished), because Claude put the finished step in `step`.
- **His clicks.** Settings, Claude Code, **Progress tool, Add…**: shows `claude mcp add --scope user ferry -- <helper> <socket> mcp` per account and the CLAUDE.md line, backs up, then adds them; never pressed by the lane. Bring here's first use asks for iTerm control at the Mac.
- **A launch crash, caught before the phone (20:27):** the watchdog sentences repeated "Stopped with an error" in the phone's Mac-sentence table (`CodeMacWords`); a Swift dictionary literal with a duplicate key traps at launch. The repeat was removed; the iPhone build made at 20:23 carried it and was never installed.
- **Not done or not run:** pushes through Apple (CODE-WATCH-4, CODE-PROG-8, 9, 11, 12, the island and Lock Screen) wait on the APNs key; the watchdog's reminder to Claude (CODE-WATCH-7) not built; the 10-minute quiet notice and the end of a watch, a session dying while watched and the usage-limit notice not exercised (time); the phone screens of items 2 and 3 checked on the fixture only, not tapped against the live Mac; Ferry not installed on Eight (unreachable at 20:24). Arabic for 100 new strings (`docs/lanes/rest/ar-rest.json`). FerryKit 272 tests pass. Nothing committed.
- **Lane phonefix, Hatim's two iPhone bugs (2026-11-10 20:27 to 20:58).** (1) "I can't see the text I'm writing" on the Code page: with the software keyboard really shown on the simulator (a hardware keyboard attaches at every boot; `docs/lanes/phonefix/softkb.sh`), the reply field and the New sheet already sat above the keys, also at text size XXXL; what typed blind was **Keys on the bar**, which opened Ferry's Mac keyboard and sent the text to the Mac's front app with nothing shown on the phone. Fixed: Keys inside a session goes where that session takes typing (the reply field, the terminal's keyboard, Type at the Mac for a terminal-app session, the card while one waits); any Code field or sheet closes the Mac keyboard, whose hidden text view would otherwise take the typing back; the Mac key row shows what was typed since the last Return (only for a field the Mac reported, so never a password field; a terminal's own password prompt is not a secure field and would show). (2) The Conversation/Terminal switcher shows for every session (lane rest's code, 20:31, checked here); a terminal-app session's Terminal side says where it runs, with Bring here for iTerm (lands on the live terminal once brought) and Type at the Mac. Shots `build/phonefix/shots/` 31, 33, 39, 41, 45, 47 (keyboard up, text visible, Paper and Night), 35, 37, 49, 53 (switcher, Bring here, Arabic). Arabic for the five new sentences.

### Lane push (2026-11-11, 10:42 to 11:47; one fresh lane, `docs/lanes/push/`; spike S13 in `docs/spikes/code-s13-push.md`)
- **Built: alerts sealed to the phone** (CODE-NOTE-2, CODE-NOTE-5 approvals). FerryKit `Wire/CodePush.swift`: `codePushFeature` in the welcome when Ferry Host holds a key; `codePushRegister` (token, the phone's X25519 push key for that Mac, sandbox, topic); `PushSeal`: a fresh X25519 key per alert, HKDF-SHA256 over the fresh agreement and the Mac's static key with the phone's push key, ChaChaPoly. Ferry Host `Code/CodePush.swift`: the .p8 read at run time from `Ferry Host/apns/` (never logged), ES256 provider token by CryptoKit reused 40 minutes, `URLSession` HTTP/2, `mutable-content`, collapse ID per ask, 10-minute expiry, nothing in the clear but one fixed line; Off accounts send nothing; a 410 or bad token drops the registration. Phone: `aps-environment` and a shared keychain group (`2U8YZJV343.com.hatim.ferry.shared`) by automatic signing, no portal step by hand; extension `FerryNotify` (`com.hatim.ferry.notify`); `App/PushAgent.swift` registers on each welcome, asks iOS once, handles the actions.
- **Actions**: Deny first and not destructive (a Watch double tap can only deny, R2-6), Allow once only when the whole command is on the alert (400 characters, 8 lines; F8) and with `authenticationRequired` (R2-5), Open in Ferry. Deny and Allow once answer through a one-shot connection to the Mac that sent the alert (`allowedForOneShot` now lets through `codeAnswer` with Allow once or a plain Deny only), 8 s; a refusal comes back as "Not sent: <why>" without actions, no route as "Not sent: your Mac is out of reach" with the actions kept.
- **Removal**: a background push after every answer or withdrawal; each alert carries the open IDs so the extension clears stale ones; the app clears them on each snapshot. In the foreground the alert stays silent (CODE-NOTE-1's banner covers it).
- **Built: the Live Activity** (CODE-ISL-1, 2, 4, 6, CODE-PROG-12, CODE-WATCH-4 without the watchdog's own alerts). `CodeActivityState` from a snapshot: up to three rows, the waiting first, counts only unless the account chose Words, never a command; `codeActivityRegister`. Ferry starts it while open with anything working or waiting (so its token rides the live link; a later token goes by one-shot), updates it from each snapshot; Ferry Host sends `liveactivity` pushes at priority 5 on change (2 s apart at most) and every 45 s inside a 60 s stale date, and ends it after 10 quiet minutes. Widget extension `FerryWidgets` (`com.hatim.ferry.widgets`): Lock Screen ("Claude Code on <Mac>", rows by shape, "as of 14:20" or "Last heard 14:20"), compact (square or ring, count, or the system timer for a countdown), minimal, expanded (what waits in Ferry's words, its account, "Open Ferry to read the whole command."); tapping opens Code (`ferry://code`).
- **Mac Settings**: Claude Code, "Lock screen through Apple": the key's ID and Off / Counts only / Words per account (`push.json`, Counts only by default).
- **Proven** (S13): on the simulator through Apple's real sandbox (the simulator gets a real token): decryption, the three actions in order, Deny and Allow once confirmed in transcripts, a forged push as one plain line without actions, out of reach, removal, the Live Activity drawn and updated. **On Eight** with Ferry closed: four alerts delivered and decrypted (11:01 to 11:31); Deny from the notification at 11:10:50 through a one-shot (transcript denied); the activity's token registered (11:30:07, a later one by one-shot at 11:31:12) and updated. **Allow once from the notification's menu on Eight** (Wi-Fi, Ferry closed; phone unlocked; no Face ID prompt, as iOS does for an unlocked device; the locked-phone path with Face ID is not yet seen on the device) at 18:42:09: one-shot, transcript `accept, source hook`.
- **Crash found and fixed** (Hatim saw it on the simulator, 10:54:49): the `async` forms of the notification delegate had UIKit's completion called off the main thread, and UIKit asserted (SIGABRT) after each action, once the answer had already gone. The completion-handler forms now call it on the main thread; Deny from a notification on the simulator completes with the app still running (12:00:05); the fix is on Eight.
- **Found**: `xcrun simctl push` does not run a notification service extension. CODE-ISL-3 asks for the command in the expanded island, but a Live Activity's content crosses Apple readable (CODE-PROG-12), so island Allow once (S10) needs the phone's own local update or drops to Deny and Open: a decision for the next review. Not built: island buttons (S10), Time Sensitive countdown approvals (needs the entitlement), question and plan options as actions (they offer Open only), Done, Failed and Shown kinds, the two-hour priority 5 run, cellular. FerryKit 277 tests pass. No Codex review (Claude alone). Nothing committed.

### Fixes from Hatim's iPhone (2026-11-11, 18:53 to 20:20; the new lead, after `docs/HANDOFF-code.md`)
- **Tap opens the ask** (CODE-NOTE-2): a tap on an alert, or Open in Ferry, opens that ask's session with its card on top, waiting up to 20 s for the Mac's list after a launch or reconnect. Simulator (ask on hand; ask arriving 17 s after the tap) and Eight (19:30:47, opened 96 ms after the tap, then answered from the card).
- **One Live Activity per Mac** (CODE-ISL-1, CODE-PROG-12): Hatim's Lock Screen showed 19:00 data at 19:29. The phone had started a second activity when the first went stale; the Mac, which keeps one per phone, updated the one that then ended. Now the phone counts a stale activity as current and ends extras; the Mac ends a replaced activity at once and retries any end until Apple answers (an end lost to a dropped network at 19:55 had been forgotten).
- **Titles on the Lock Screen, sealed** (changes CODE-ISL-6 and the section 14 call "Counts only through Apple"): Hatim, 20:13: rows naming only the account ("HUMAIN needs you") say nothing. Each row now shows the session's title, sealed to the phone's push key like alerts and opened by the widget, so Apple still sees only ciphertext. Default per account is Titles; Counts only stays a choice at the Mac (for someone who does not want work titles on a Lock Screen others can see). Row lines say "working 9 min", no longer a bare "9 min".
- **Remove from list** (new, Hatim 19:29: "how can i delete a session"): a background session can leave Claude Code's list from its session view or by press and hold on its row (`codeRemove`, `claude rm`, measured first: a busy session's process ends, the transcript stays for Resume). Terminal sessions are refused with where they live.
