# Spike S17: why New session fails (2026-11-21, lane new-session)

Hatim, 2026-11-21: "when i do new sessions in ferry code it always shows failuer". Claude Code 2.1.330 on the Mac.
Times are Riyadh (UTC+3) unless marked Z. Evidence: `spikes/code-new/` (scripts), `spikes/code-new/out/` (hand runs, terminal captures, simulator shots), the
lane host log `build/new/lane/host.log`, the Mac's Code history `~/Library/Application Support/Ferry Host/code-history.json`.

## 1. What his iPhone actually sent (the record)

The Mac's Code history keeps every start and resume a phone sends, refused or not. From Hatim's iPhone after the C2
lane tests: **three starts, all refused, all "That folder is not on the Mac."**

| When (Riyadh, UTC+3; the file stores Z) | Account | Folder sent | Result |
|---|---|---|---|
| 2026-11-12 23:24:29 (20:24:29Z) | Personal | `~/Desktop/.ferry-c1` | FAIL "That folder is not on the Mac." |
| 2026-11-12 23:25:11 (20:25:11Z) | HUMAIN | `~/Desktop/.ferry-real` | FAIL "That folder is not on the Mac." |
| 2026-11-12 23:25:14 (20:25:14Z) | HUMAIN | `~/Desktop/.ferry-real` | FAIL "That folder is not on the Mac." |

Same prompt all three times (digest 6839e0717477). Both folders were lane test folders, deleted after their lanes. The
refusal is `CodeRunner.start`'s folder check, which runs before `launch` writes its `code start` line, so the host log
has no `code start` from the phone. No start or resume from him after that (history to 2026-11-18 10:06 Riyadh, 07:06Z; Ferry Host was not
running 11-18 14:11 to 11-21 13:23).

## 2. Hand runs: the starts Ferry Host makes, on 2.1.330

`spikes/code-new/hand.py`: exactly as `CodeLaunch.run` (login-shell environment plus `CLAUDE_CONFIG_DIR`, stdin a closed
pipe, stdout and stderr pipes, no terminal), `--bg <care> --chrome --model haiku --settings '{"disableAllHooks": true}'`.
Folders: `plain` = `~/Desktop/.ferry-new/plain` (no git; HUMAIN trusts `~/Desktop`), `repo` = `~/Desktop/.ferry-new/repo`
(`git init`, trusted by nobody). Out: `out/hand-personal.json`, `out/hand-humain.json`.

| # | Account | Folder | Care | Exit, time | Claude Code's words (stderr unless said) |
|---|---|---|---|---|---|
| H1 | Personal | Home | Skip | 1, 0.95 s | `Workspace not trusted. The home directory is trusted one session at a time — start this from an interactive terminal there, or from a project directory.` |
| H2 | Personal | plain | Skip | 1, 0.62 s | `Workspace not trusted. Run \`claude\` in /Users/hatim/Desktop/.ferry-new/plain once and accept the trust prompt, then retry.` |
| H3 | Personal | repo | Skip | 1, 0.64 s | the same, for `repo` |
| H4 | Personal | plain | Auto | 1, 0.63 s | the same as H2 |
| H5 | HUMAIN | Home | Skip | 1, 0.93 s | the home sentence, as H1 |
| H6 | HUMAIN | repo | Skip | 1, 0.62 s | `Workspace not trusted. Run ...` |
| H7 | HUMAIN | plain | Skip | 0, 0.98 s | stdout `backgrounded · 2a1cea4a · <name>` (format unchanged), stderr `Starting background service…`; idle in `claude agents` after 6 s |
| H8 | HUMAIN | plain | Auto | 0, 0.67 s | `backgrounded · c3bb69a0 · …` |
| H9 | HUMAIN | plain | Ask first | 0, 0.72 s | `backgrounded · c597bd46 · …` |
| H10 | HUMAIN | plain | Plan first | 0, 0.71 s | `backgrounded · 817586f5 · …` |
| H11 | HUMAIN | plain | Skip + `--setting-sources local` | 1, 0.63 s | `--bg with bypassPermissions requires accepting the disclaimer first. Acceptance is kept in your user settings, which this launch does not read. Launch again with user settings on.` |
| H12 | Default (`~/.claude`) | plain | Skip | 0, 0.96 s | `backgrounded · 75a70587 · …` (Default is not offered on the phone: `canStart` false) |

H11 is the test lanes' flag only: Ferry's real start does not pass `--setting-sources`, and the shared `settings.json`
holds `skipDangerousModePermissionPrompt: true`, so the disclaimer never reaches Hatim's starts (H7 is his launch).

Trust on disk (read only, each account's `.claude.json`): **Personal has accepted no folder at all** (1 record, not
accepted). HUMAIN has accepted `~/Desktop`, `~/Desktop/paper`, `~/Downloads`, `~/diyar-bani-shehr`; inside a git
repository trust is keyed on the repository root, so every folder inside `~/Desktop/ferry` is untrusted for HUMAIN.

## 3. With a terminal: Claude Code asks instead of refusing

`spikes/code-new/pty_bg.py`: the same Personal start in a pseudo-terminal (100x32), watched for 8 s, **no key written**,
then the process ended by its pid (SIGTERM did not end it; SIGKILL at 3 s). Nothing was answered, nothing started, no
row left in `claude agents`. Out: `out/pty-personal-plain.txt`, `out/pty-personal-home.txt`.

- Personal, `plain`: Claude Code draws its own trust dialog: "Accessing workspace: /Users/hatim/Desktop/.ferry-new/plain
  … Quick safety check: Is this a project you created or one you trust? … ❯ No, exit / Yes, I trust this folder / Enter
  to confirm · Esc to cancel". The selection starts on **No, exit**.
- Personal, Home: the same dialog, plus "This is your home folder, so Yes lasts for this session only.", the 6 tool
  permissions and 4 directories the home folder's `.claude/settings.json` pre-approves, and its hooks.
- Claude Code's own docs (saved `docs/research/code/claude-code/docs-permissions.md` line 787, `docs-agent-view.md`
  line 516): "If you run `claude --bg` from a terminal in a directory you haven't trusted, the trust dialog appears first
  and the session starts once you accept it." Not measured here: what happens after Yes needs Hatim's own answer.

## 4. Through the real apps (lane host + simulator phone)

Debug Ferry Host in lane mode (`spikes/code-new/lane.sh`: `build/new/lane`, 127.0.0.1:47812, no Bonjour, no windows,
test sessions with `disableAllHooks`), Ferry on the iPhone 17 Pro simulator from this tree, paired to the lane host
through a loopback invite. Shots in `out/sim/`.

| # | What the sheet showed / what was pressed | Phone's words | Lane host log |
|---|---|---|---|
| P0 | Sheet opens on HUMAIN; Personal's default folder is `spike-brain` (`06-new-personal.png`) | Notice before Start: "Personal has not trusted this folder yet, so Claude Code would not start there. Trust it once at the Mac, or pick a folder it trusts." | — |
| P1 | Folder picker (`07-folders.png`) | Home greyed: "Claude Code trusts the home folder one session at a time; pick a project folder." Then 34 rows (33 before this lane's `plain`): **13 are folders that are gone** (`.ferry-c1` to `c4`, `.ferry-real` and its `k`, `k2`, `.ferry-ask`, `.ferry-rm`, `.ferry-push`, `.ferry-check`, `.ferry-s8`, a `/private/var/folders` temp folder), **15 exist but no account trusts them** (11 Ferry lane workspaces inside the repository, 2 in `~/Desktop/voice`, `~/.claude/projects/-Users-hatim`, the Aramco `poc`), **5 are trusted, all by HUMAIN only** (`~/Desktop`, `onto/agent-test`, `onto/film/story-helpdesk/run`, `.ferry-photo`, `.ferry-rest`). No row says whether it will start | — |
| P2 | HUMAIN, `ws-probe` (a lane workspace in the repo), Skip, Haiku, Start (`08-humain-untrusted-git.png`) | Trust card: "HUMAIN has not trusted this folder yet. Run claude there once at the Mac and accept its trust prompt. / Nothing was started…" and one button, **Done** | `code start HUMAIN in ~/Desktop/ferry/spikes/code-term/ws-probe: exit=1 0.8s … err=Workspace not trusted. Run \`claude\` in … once and accept the trust prompt, then retry.` |
| P3 | Personal, `spike-brain`, Skip, Start (`10-personal-untrusted.png`) | Same trust card for Personal; Done only | `code start Personal in ~/Desktop/voice/var/spike-brain: exit=1 0.8s … Workspace not trusted …` |
| P4 | Personal, `.ferry-c1` (gone), Skip, Start: **the 11-12 case** (`11-personal-gone-folder.png`) | Red line "That folder is not on the Mac." under the form | no `code start` line, only `code history start iPhone 17 Pro Personal - ok=false started a session in .ferry-c1` |
| P5 | HUMAIN, `~/Desktop/.ferry-new/plain`, Skip, Haiku, Start (`12-…`, `13-humain-session.png`) | Session opens at once; Claude's "fig" 5 s later | `code start HUMAIN … exit=0 1.2s out=backgrounded · 2bf08d67 …`, `code started HUMAIN session=2bf08d67 bg=2bf08d67 mode=bypassPermissions` |
| P6 | Home, either account | cannot be chosen (P1) | — |

Sessions started and stopped: HUMAIN 2a1cea4a, c3bb69a0, c597bd46, 817586f5, 2bf08d67 and Default 75a70587, each
`claude stop` (exit 0) and then `claude rm` so they leave Hatim's list.

## 5. Causes

1. **Personal can never start from the phone (deterministic, P0).** Hatim starts Personal in his home folder. Claude
   Code refuses `--bg` there without a terminal (H1), Ferry greys Home out (P1), and Personal has trusted no other folder
   on disk (section 2), so every folder ends in Claude Code's refusal (H2 to H4, P3). Ferry's answer is a card with Done
   and "Run claude there once at the Mac": nothing he can do from the phone, and wrong for Home, which Claude Code never
   keeps trusted. CODE-ASK-7 specified **Trust in the terminal** (Claude Code's own dialog, answered by him with the
   keys); it was never built. Section 3 shows the way through: given a terminal, the same start asks instead of refusing.
2. **The folder list offers folders that no longer exist, and defaults to one (P0, both accounts).** `CodeRunner.folders`
   lists every folder a transcript names; the sheet picks the account's newest non-home row. Every refusal on record from
   his iPhone is this (section 1, reproduced as P4). Today 13 of the 33 rows are gone.
3. **Most of the remaining rows will be refused, and nothing says so (P1).** 15 of the 20 rows that exist are trusted by
   no account (mostly Ferry's own lane workspaces inside the repository, P2), and the other 5 only by HUMAIN; the picker
   shows no trust state per row, so he finds out only after Start.
4. **The failure words (P2).** The refusals are Ferry's sentences, not Claude Code's reason or a next step he can take
   from the phone; an unknown refusal shows Claude Code's raw first line (English only) or "Claude Code could not start the
   session."; the phone gives up after 45 s while the host's waits end at 50 s (its comment says the phone waits 60 s), so
   a slow start can read "The Mac did not answer." while the session is starting.

Not causes: Claude Code 2.1.330's `--bg` output (unchanged, H7 to H10, P5); the disclaimer (test flag only, H11);
HUMAIN in a trusted folder starts in about 1 s with `bypassPermissions` through the phone (P5).

## 6. Not yet known

- What `claude --bg` does after Hatim answers Yes in a terminal (documented: the session starts). Only his answer can
  show it; the plan proves everything up to the dialog on the phone and leaves that one tap to him.
- A background session in Home that stops later: Claude Code checks trust again when it restarts one, and Home's trust
  is never kept, so "a reply starts it again" (`claude attach`) will meet the dialog too. Same path as the fix, to be
  measured with his first real home session.

## 7. One more measure for the plan

`pty_bg.py humain plain` (13:44:50): in a folder the account trusts, `claude --bg` in a pseudo-terminal behaves as with
pipes: `Starting background service…`, `backgrounded · 1f70d035 · …`, exit 0 after **1.01 s**, no dialog. So a start can
always run in a terminal: a trusted folder returns in about a second as today, and only an untrusted folder or Home
stops at Claude Code's question. (1f70d035 stopped and removed 13:45.)

## 8. Fix plan (Gate 1, waits for the go)

Pure rules go into FerryKit so each bug gets a failing test first (there is no host test target).

**A. The folder list (causes 2 and 3).**
1. Ferry Host lists only folders that exist (FerryKit rule plus `CodeRunner.folders`). Test: a gone folder is dropped, Home
   kept, newest first.
2. The picker says, for the chosen account, which rows start at once and which make Claude Code ask first ("HUMAIN trusts
   this folder" / "Personal will ask you first"); the phone already receives `trusted` per account, the merged list drops it.
3. Defaults: Personal starts on **Home** again (his launch; CODE-NEW-5 as first written), HUMAIN on its newest trusted
   folder. Home is no longer greyed out; its line says Claude Code asks about it at every start.

**B. Claude Code's question, answered by him on the phone (cause 1; CODE-ASK-7 built).**
1. Every start and resume from the phone runs `claude --bg …` in a pseudo-terminal Ferry Host owns, in the folder
   (`PhoneTerminal` generalised: any arguments, any working folder). A trusted folder ends as today in about 1 s.
2. When Claude Code draws its trust dialog instead (recognised from its own words, the captures in section 3 as test
   fixtures; Ferry only recognises it and never types into it), the start replies "needs your answer" with a terminal id,
   and the phone shows Claude Code's own screen in Ferry's terminal (the Terminal tab's emulator and key row), under one
   line: "Claude Code asks whether Personal trusts your home folder. Choose with the arrows, then Return. Ferry never
   answers for you." His Yes: Claude Code starts the session; Ferry Host finds it from `backgrounded · <id>` and the
   session opens on the phone (CODE-NEW-3). His No, or closing the sheet: nothing starts; closing hangs the terminal up.
3. Gated twice, so nothing older breaks: a new feature name in `Welcome.features` (an older Mac never gets the new
   command), and the phone's Terminal grant (his iPhone has it: `codeTerminal` in `phones.json`). Without the grant the
   card says exactly where to turn it on, or to answer at the Mac.
4. The Mac side, one click: when a phone's start waits on Claude Code's question, Ferry Host's menu offers "Answer at the
   Mac", which opens iTerm with that exact launch in that folder, so the same dialog appears there for him. Built and
   unit-tested; the live click opens a window on his screen, so it is left to him (or to an idle-Mac run with the master's go).
5. Resume uses the same path. A stopped Home session restarted by a reply meets the dialog inside `claude attach`;
   Ferry says so and points to the Terminal tab instead of "Could not open the session on the Mac." Measured after his
   first real Home session.

**C. The words (cause 4).** A FerryKit classifier for Claude Code's refusals, from the exact lines in section 2:
untrusted folder, Home, the bypass disclaimer, plus unknown lines. Each becomes a sentence that names Claude Code's reason
and the next step he can take from where he is, in English and Arabic (`docs/loc` pipeline, `merge_ar.py` pattern);
an unknown one shows Claude Code's own line as "Claude Code said: …". "That folder is not on the Mac." names the folder
and says to pick another. No "could not start" without a reason anywhere on this path. The phone waits 60 s for a start,
as the host's own comment says (it waits 45 s today, while the host's waits end at 50 s).

**D. Proof.** `make test`, `make build`; lane host and simulator: HUMAIN in a trusted throwaway folder (start, list,
follow, reply); Personal and HUMAIN in an untrusted throwaway folder and in Home: Claude Code's dialog on the phone
(screenshots, terminal bytes), and closing the sheet starts nothing. The Yes itself is his tap: proven only when he
answers once (on the simulator or after the install).

**E. Spec.** This reverses review r2 R2-1 (start with no terminal so the dialog never appears where Ferry would have to
read it): the dialog now appears on purpose, to him, and Ferry only recognises it. PRD-code CODE-NEW-2, NEW-5, ASK-7 and
the build log change with it, with a fresh-eyes review.
