# Ferry

Hatim's own product: the iPhone app `Ferry` and the Mac menu bar app `Ferry Host`, with the shared `FerryKit` package.

Before any work here:
1. Read `docs/PRD.md` (v1.0; its Appendix A holds every review decision and the build log) and `docs/BUILD.md` (layout, conventions, commands).
2. Read where it stands in the vault: `~/vault/wiki/projects/Ferry.md`.
3. Work the way Ferry was built: `~/vault/wiki/concepts/Product build method.md`. In short: PRD changes get a review and a build-log entry, every milestone ends with a run on the real apps checked through Ferry Probe, Codex reviews the code and then verifies the fixes, and reports state what is verified and what is not.

Rules for this repo:
- No commits and no pushes without Hatim's explicit go; one go covers one commit. Remote: `git@github.com:taurusn/Ferry.git` (private), branch `main`. Commits as Hatim Alshehri <2220002490@iau.edu.sa>, Conventional Commits, no co-author line.
- Use the Makefile (`make gen test build host host-app probe sim device`); build output goes to `build/DerivedData`.
- Tests that send keys or clicks reach whatever app is in front on the Mac. Before each one, check `build/idle` (local input idle time) and that Ferry Probe is frontmost. Hatim uses this Mac.
- The iPhone is targeted by hardware ID (`DEVICE` in the Makefile); since 2026-10-17 the team is a paid membership, so iPhone installs last a year (the free account's 3-app, 7-day limits are gone).
- Design tokens live only in each app's `Design/Tokens.swift`, mirroring PRD section 8. Phone strings ship in English and Arabic (`docs/loc/ar-translations.json`).
