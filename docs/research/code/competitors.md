# Claude Code from the phone: competitor study

Read 2026-11-10 from files in `sources/` unless dated otherwise. Review and issue dates are when users wrote them. Brackets point to sources.

## Two-minute read

Cells are sourced in the sections below.

| Question | Remote Control | Claude app cloud | Happy | Omnara | VibeTunnel | CloudCLI | DIY SSH | T3 Code | Paseo |
|---|---|---|---|---|---|---|---|---|---|
| What it is | Window into a local session | Code tab; runs on Anthropic VMs | Agent harness plus phone app | Now a managed agent API | Browser terminal for the Mac | Self-hosted web UI | SSH/Mosh app, tmux, Tailscale | Agent GUI plus phone app | Agent daemon plus phone app |
| Platform, price | Claude app, web; Pro to Enterprise plans | Same app and plans | iOS, Android, desktop; free, voice paid | App Store listing gone | macOS, browser; free | Browser; free, cloud €7/month | Termius, Blink, Moshi; paid Pro tiers | iOS; free | iOS; free |
| Phone reaches Mac | Anthropic API relay, TLS, transcript stored | No Mac | Happy relay, E2E | n/a | Direct: LAN, Tailscale, ngrok | Direct `[ip]:port` | Direct SSH/Mosh | T3 Connect tunnel or LAN | Optional E2E relay or direct |
| Approve prompts | Yes, app and push | No Manual mode | Yes | n/a | Type in terminal | Yes, 55 s timeout | Type; Moshi Inbox | Yes | Yes in app source |
| Answer questions | Yes, held open | Yes | Yes | n/a | Type in terminal | Yes | Type; Moshi Chat View | Yes | Yes in app source |
| New sessions, folder | Server folder or worktree | Pick repo and branch | Machine, directory, worktree | n/a | Yes, folder scan | Yes, pick project | Any folder | Yes, pick project | Yes, worktrees |
| Terminal or chat | Chat plus diff | Chat plus diff | Chat | n/a | Live terminal | Both | Terminal; Moshi adds chat | Both | Both |
| Push when needed | Yes | Not confirmed | Yes | n/a | Web push on bell | Web push since March 2026 | Moshi; Blink bell only | Yes | On finish only confirmed |
| Many sessions / Macs | 32 per server / yes | Yes / n/a | Yes / yes | n/a | Yes / not confirmed | Yes / not confirmed | Yes / yes | Yes / 3 free | Yes / yes |
| Plain terminal sessions | Yes, `/remote-control` | No | No, launcher only | n/a | No, `vt` only | Resumes history in own process | Only inside tmux | Not confirmed | Not confirmed |
| Account | claude.ai plan, no API key | claude.ai plus GitHub | Happy account, no email | n/a | None; macOS login | Local login | Tailscale | T3 Connect for tunnel | Not confirmed |
| Top complaint | Push lacks Approve and detail | Not confirmed | Relay outage | n/a | Mobile keyboard | Lost messages | Approval race | No background polling | Loses state |

## 1. Claude Code Remote Control

- Start with `claude remote-control` (server mode), `claude --remote-control`, or `/remote-control` in a running session, which "carries over your current conversation history." [1]
- "All traffic travels through the Anthropic API over TLS." The transcript "is stored on Anthropic servers" while connected [1].
- Needs a Pro to Enterprise plan. "API keys are not supported." Bedrock and custom gateways are excluded [1].
- "Claude Code keeps permission prompts and `AskUserQuestion` questions open until you answer them." Push has a "Push when actions required" toggle [1].
- Server mode runs up to 32 sessions in its folder or in worktrees. Picking another folder from the phone is not confirmed [1].
- Complaints: iOS push shows "only **Deny** and **Deny with comment**" (#106486, 2026-11-01) [6]; "a permission notification only repeats the tool name" (#107999, 2026-11-06) [7]; "very easy to accidentally tap the wrong option" (#81250, 2026-07-25) [9].

## 2. Claude iOS app: Code tab and cloud sessions

- Free; 4.7 from 300K ratings. The listing never mentions Claude Code [5].
- "Claude Code doesn't have a separate mobile app." The Code tab holds cloud sessions and Remote Control [2].
- Cloud sessions run on Anthropic VMs from GitHub: "From the Code tab, select a repository and branch, describe the task, and submit it." They cannot reach the Mac [2][3].
- Modes are Accept edits, Plan and Auto, so no per-action approvals. Push is not confirmed [2].

## 3. Happy

- Free; 4.9 from 1.1K ratings. Voice costs $19.99 a month after a free allowance; the App Store and docs disagree on its size [11][12].
- "happy wraps the real claude or codex"; the newer Happy Desktop runs its own harness [12].
- "Happy's servers only relay and store encrypted session data and can't read your prompts, responses or code." Push runs through a Cloudflare Worker [11][13].
- Phone: "Answer permission requests and questions." "Start a session in a directory." No source says plain `claude` sessions appear [12].
- "You don't need an email address or a password." [11]
- Complaints: "The mobile app can't reach any session, and the CLI daemon can't reconnect." (#1866, 2026-10-05) [14]; "opening an old chat takes minutes to catch up" (App Store, May 13) [11].

## 4. Omnara

- The App Store page for id6748426727 returns 404; the lookup API returns `"resultCount":0` [16].
- The site now offers "One API to deploy and run agents for your users and team." No phone app is mentioned [15].

## 5. VibeTunnel

- Free, MIT. A Mac menu bar app plus a Node server gives any browser a live terminal [17][18].
- Reach is LAN, Tailscale, ngrok or other tunnels. Only commands run through `vt` are shared [18].
- Approvals mean typing. Alerts fire on terminal bell [18].
- "The iOS app is still work in progress and not recommended for production use yet." Last release 2026-07-11 [18].
- Complaints: "the keyboard is unusable on mobile" (#530, 2025-08); "the input prompt is hidden and not visible" (#544, 2025-08) [19].

## 6. CloudCLI (Claude Code UI)

- Read from the local clone (964d8e3, 2026-03-03) and the upstream README [20].
- Free GPL-3 web UI; hosted cloud "Starts at €7/month". Access is "Browser via `[yourip]:port`" [20].
- "CloudCLI UI auto-discovers every session from your `~/.claude` folder." It runs them in its own SDK process [20].
- In the clone, an unanswered permission prompt cancels after 55 s; questions wait [20].
- Web push: "this has been merged!" (#287, 2026-03-13) [21].
- Complaints: "It would be a killer feature to be able to accept/deny through this UI on my phone." (#15, 2025-07); "This causes messages to be silently lost." (#582, 2026-03) [21].

## 7. DIY: SSH app, tmux and Tailscale

- Termius (4.7 from 20K), Blink Shell (3.1 from 427), Moshi (4.7 from 613) [22-24].
- Tailscale "creates an encrypted WireGuard tunnel between your devices" [18]. Anthropic says to run `claude` "inside `tmux` or `screen` to keep the session running" [1].
- You answer by typing in the real terminal. Blink lists only "Bell notifications." [23]
- Moshi is the notable 2026 agent terminal. Its `moshi-hook` lets you "Allow or Deny waiting prompts from the Inbox list". With encryption on, "Moshi's servers can't approve anything for you." [24][25]
- Complaints: "you can’t approve locally until it times out from your device" (Moshi, May 1) [24]; "The business model disgusts me." (Blink, 2025-12-26) [23].

## 8. Two more App Store apps

Chosen by rating count from App Store searches [26].

**T3 Code** (4.9 from 202; free) [27][28]
- Companion for T3 Code machines. "Approve or reject requests in the conversation to let the agent continue."
- Reach is a T3 Connect tunnel with sign-in, or LAN pairing. "Each T3 Connect account can link up to 3 machines." End-to-end encryption is not confirmed.
- Complaint: "I do wish there was background polling + a better organization system for threads" (Sep 29).

**Paseo** (4.9 from 113; free) [29-31]
- A Mac daemon runs the agents; phone, desktop and web are clients.
- "Relay is off on new installations." When on, "All traffic between your phone and daemon is end-to-end encrypted."
- Source has permission tests and an AskUserQuestion card. Push is documented for finished tasks.
- Complaint: "it automatically goes back to the home screen instead of restoring my active session" (Aug 17).

## Gaps Ferry can own

1. **No third party in the path.** Remote Control stores transcripts at Anthropic [1]; Happy, Moshi and T3 use vendor servers [11][25][28]. Happy's outage cut every session [14].
2. **Any login.** Remote Control refuses API keys and Bedrock [1]. Ferry drives the local CLI as it is.
3. **Plain `claude` sessions, no launcher.** Happy and VibeTunnel need their own [12][18]; T3 and Paseo do not claim plain sessions. Moshi shows a hook can carry approvals [25].
4. **A push you can decide from.** Users want the command and one-tap Allow or Deny in the notification [6][7][8].
5. **One owner per prompt.** Moshi blocks the Mac until the phone times out [24]; CloudCLI cancels after 55 s [20]. First answer on either side should win.
6. **Safe tap targets.** Remote Control's prompt sits over the keyboard [9].
7. **The real screen as fallback.** Chat views have dropped prompts [10]; browser terminals fight the iPhone keyboard [19]. Ferry already streams the screen.
8. **New sessions in any folder, in Terminal.** Remote Control's server is tied to one folder [1]; cloud needs GitHub [3].

Constraint: every product that pushes with the app closed uses a server [1][13][25]. Ferry has no relay, so push needs a decision.

## Sources

All read 2026-11-10; files in `sources/`.

1. https://code.claude.com/docs/en/remote-control.md · `rc-docs.md`
2. https://code.claude.com/docs/en/mobile.md · `mobile-docs.md`
3. https://code.claude.com/docs/en/claude-code-on-the-web.md · `cloud-sessions-docs.md`
4. https://code.claude.com/docs/en/desktop.md · `desktop-docs.md`
5. https://apps.apple.com/us/app/claude-by-anthropic/id6473753684 · `appstore-claude.*`
6. https://github.com/anthropics/claude-code/issues/106486 · `cc-issue-106486.json`
7. https://github.com/anthropics/claude-code/issues/107999 · `cc-issue-107999.json`
8. https://github.com/anthropics/claude-code/issues/37235 · `cc-issue-37235.json`
9. https://github.com/anthropics/claude-code/issues/81250 · `cc-issue-81250.json`
10. https://github.com/anthropics/claude-code/issues/28427 · `cc-issue-28427.json`
11. https://apps.apple.com/us/app/happy-codex-claude-code-app/id6748571505 · `appstore-happy.*`
12. https://happy.engineering/ docs · `happy-site.*`, `happy-docs-*`
13. https://github.com/slopus/happy · `happy-readme.md`
14. https://github.com/slopus/happy/issues/1866 · `happy-issue-*.json`
15. https://www.omnara.com/ · `omnara-site.*`, `omnara-readme.md`
16. https://itunes.apple.com/lookup?id=6748426727 · `appstore-omnara-lookup.txt`
17. https://vibetunnel.sh/ · `vibetunnel-site.*`
18. https://github.com/amantus-ai/vibetunnel · `vibetunnel-readme.md`, `vibetunnel-push-notification.md`, `vibetunnel-releases.json`
19. https://github.com/amantus-ai/vibetunnel/issues/530 · `vibetunnel-issue-*.json`
20. https://github.com/siteboon/claudecodeui · `claudecodeui-readme-*.md`, `claudecodeui-local-964d8e3-claude-sdk.js`
21. https://github.com/siteboon/claudecodeui/issues/287 · `claudecodeui-issue-*.json`
22. https://apps.apple.com/us/app/termius-modern-ssh-client/id549039908 · `appstore-termius.*`
23. https://apps.apple.com/us/app/blink-shell-build-code/id1594898306 · `appstore-blink.*`
24. https://apps.apple.com/us/app/moshi-herdr-tmux-on-ssh-mosh/id6757859949 · `appstore-moshi.*`
25. https://getmoshi.app/docs · `moshi-docs.*`
26. https://itunes.apple.com/search · `itunes-search-*.json`
27. https://apps.apple.com/us/app/t3-code-remote-claude-more/id6787819824 · `appstore-t3code.*`
28. https://github.com/pingdotgg/t3code · `t3code-docs-*.md`
29. https://apps.apple.com/us/app/paseo-remote-coding-agents/id6758887924 · `appstore-paseo.*`
30. https://paseo.sh/docs/security · `paseo-docs-*.txt`
31. https://github.com/getpaseo/paseo · `paseo-readme.md`, `paseo-code-search-*.json`, `paseo-permission-steer.real.spec.ts`
