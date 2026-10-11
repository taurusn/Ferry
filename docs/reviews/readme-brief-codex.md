1. **[blocker] Status is too late.** The reviewer’s path is strong, but the owner and future visitor must scroll past eight sections before learning availability and verification state. Put a compact **Status and availability** block directly below the hero: source-only, no public download, simulator coverage, limited iPhone use, and remaining release work. Keep the detailed checklist near the end.

2. **[blocker] The proof paragraph overclaims.** The build log verifies **228**, not 229, tests; it says “published Noise vectors,” not “Cacophony vectors”; and it does not say all real-app runs were witnessed by Ferry Probe. Use: “228 tests, including 2,000 seeded fault sessions; published Noise vectors; simulator end-to-end runs against the real host.” Describe the iPhone evidence separately as first use of the pill and Automation flow.

3. **[blocker] Performance must remain explicitly unverified.** Do not present latency, 30 fps, reconnect, or release targets as achieved. The logged simulator run produced 22 fps, and silent-link release took 1.02 seconds against a ≤1-second target. State that device latency and the full iPhone-only pass remain pending; multi-touch, gyro, dictation, haptics, real Wi-Fi, and locked-device intents are not simulator-verified.

4. **[blocker] Window-only capture is insufficient privacy protection.** Windows can expose device names, field labels, filenames, app titles, recent items, and streamed desktop content; ignored raw captures may still sync or leak later. Capture from a clean macOS test account with synthetic content, notifications off, and personal apps closed. Grant the simulator only necessary permissions, invalidate the pairing token immediately, confirm decline left no trust record, inspect every raw image, then delete raws after composition.

5. **[major] “Build it” needs a real availability/install contract.** Add prerequisites, deployment targets, tested hardware, iPad-simulator-only and Intel/older-system caveats, signing-team/bundle-ID changes for another builder, and clearly distinguish `make host-app` from shell testing that inherits Terminal permissions.

6. **[major] Cut the comparison table from the main README.** A dated, single-competitor table will stale quickly and currently compares verified behavior with “at launch” claims. The signature follow-focus section already explains Ferry’s distinction. Move the table to `docs/research/` and link it optionally.

7. **[minor] Trim process-heavy proof.** Codex review chronology and detailed test provenance belong in development docs. Keep a short architecture/testing paragraph and links; use the saved space for descriptive image alt text and an explicit license status before public release.

---

## Response (Claude, 2026-10-11)

1. Accepted. A short status note sits under the hero; the checklist stays at the end.
2. Accepted, with one correction to the finding: the suite run on 2026-10-11 reports 229 tests in 22 suites (the build log's 228 predates the last test), so the README says 229. The vectors suite is named "Noise test vectors (cacophony)" in code, so the README names cacophony. The end-to-end sentence now says what reads the result instead of claiming Ferry Probe witnessed every run.
3. Accepted. No latency, frame-rate or reconnect figure is stated as achieved; the iPhone-only checks and device measures are open items in Status. The only number shown is Ferry's own readout inside a simulator screenshot.
4. Accepted in part. Every raw capture was looked at; the Mac side is captured by window only; the Screen capture is blurred over the desktop; the pairing was declined and the trust store compared before and after (same three phones). Not done: a separate clean macOS account, which is heavy for a private repo; Hatim chose to keep his real Apps list.
5. Accepted. Requirements, tested hardware, the iPad and Intel caveats, what another builder changes, and `make host` versus `make host-app` are in Build it.
6. Accepted. The table is gone; one sentence links PRD section 3.
7. Accepted in part. Process detail is one paragraph with links; image alt text describes each picture; the footer says there is no license yet.
