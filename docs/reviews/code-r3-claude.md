# Ferry Code v0.7: review round 3, Claude alone

2026-11-10 06:17 +03. Inline, on the lines round 2 changed, plus a sweep of `docs/PRD-code.md` and `docs/design/code-screens.src.html` for wording round 2 made stale (grep for Local Push, relay phase, home Wi-Fi, 127.0.0.1, listener, `type: "http"`, at home). Count: P2 3, P3 3. No P0 or P1.

## P2

**R3-1. Ferry's cost to every session has no measure.** Round 2 made the watching hooks async (CODE-SET-9) and the helper silent without Ferry Host, but section 4 sets no target, so nothing would fail if they still slowed sessions. Fix: a measure row, under 20 ms p95 per tool call with Ferry Host up and under 10 ms with it stopped or deleted, no hook error; spike S2 measures and may revise.

**R3-2. The island's buttons away from home.** CODE-NOTE-2 now says what happens when the Mac is out of reach; CODE-ISL-3 did not. Fix: away from home the buttons answer nothing and the island says "Your Mac is out of reach"; sketch 19's caption says the same.

**R3-3. The privacy line overstated round 2's own rule.** Section 10 said no surface outside Ferry holds a command, but the Home Screen's medium widget (sketch 18) shows the waiting command. That is fine, because the Home Screen is seen only unlocked. Fix: section 10 names the Lock Screen surfaces as the ones without commands and says why the Home Screen widget may show one.

## P3

**R3-4. Two-minute read left behind.** "Connects Claude Code's own hooks to a local listener" and "with no cloud in between" predate rounds 1 and 2. Rewritten: a signed helper over a private socket; no one in between who can read it.

**R3-5. Section 2 names the HTTP hook.** The row describes Claude Code's interface; it now says Ferry uses the command form and spike S1 used `http`.

**R3-6. Leftover words.** Screen list "Lock screen at home", C1 "listener", sketch 19 "home link". Rewritten.

## Sign-off

With these applied, the spec has no open P0 or P1 from three rounds. What it cannot settle on paper is in the spikes: S2 (hooks and their cost), S3 (the reply race, the only P0 ever raised), S4, S6 to S13. The spec stays a draft until they report, and C1 waits for Hatim's go.
