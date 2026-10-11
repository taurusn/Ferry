1. **[blocker] Verification is overstated.** [README line 23](/Users/hatim/Desktop/ferry/README.md:23) says every Launch feature was checked end to end. The [build log](/Users/hatim/Desktop/ferry/docs/PRD.md:552) supports only the listed simulator checks. The iPhone evidence covers first use of the pill and Automation flow, not a device pass. Fix: separate “implemented” from “verified,” list only logged checks, and describe the iPhone evidence exactly.

2. **[blocker] Published artifacts expose the owner’s environment.** The hero and feature images show the named Mac, installed applications, window counts, OS version, battery state, and Shortcut count. [screen.png](/Users/hatim/Desktop/ferry/docs/images/screen.png) retains a recognizable real desktop and Dock beneath blur. The repository also hardcodes a phone UDID in [Makefile](/Users/hatim/Desktop/ferry/Makefile:3) and signing identifiers in [project.yml](/Users/hatim/Desktop/ferry/project.yml:15). Fix: recapture from a clean test account with synthetic apps and content; parameterize local identifiers; delete raw captures after composition.

3. **[major] The screen image looks like performance evidence.** It displays “33 fps” and “4 ms behind,” while the logged simulator run produced 22 fps and device performance remains unmeasured. Silent-link release was 1.02 seconds against the one-second target. Fix: hide diagnostic numbers or label them “simulator snapshot, not a benchmark,” and list every outstanding PRD measure.

4. **[major] Unverified physical-device capabilities are written as established facts.** Dictation, five simultaneous touches, tilt, haptics, real Wi-Fi, and locked-device intents remain open, yet [lines 33, 60, and 66](/Users/hatim/Desktop/ferry/README.md:33) use unconditional present tense. Fix: mark these as implemented but awaiting device verification, or omit them until logged.

5. **[major] The network privacy promise contradicts the product.** “Local network only” and “Nothing leaves the room” conflict with manual addresses and Tailscale support. Fix: say, “No Ferry account or cloud service. Connections go directly to the Mac over the current network or a configured address.”

6. **[major] The proof paragraph remains inaccurate.** [Line 126](/Users/hatim/Desktop/ferry/README.md:126) says 229 tests; the log says 228. “Cacophony” is supported by the fixture, but not that log wording, and volume/front-app witnesses are not in the logged run. Fix with the planning brief’s exact concise proof: “228 tests, including 2,000 seeded fault sessions; published Noise vectors; simulator end-to-end runs against the real host.”

7. **[minor] Copy is still too dense.** There are no prose em dashes, exclamation marks, or “AI,” but several sentences violate the short-declarative rule. Split lines 23, 33, 60, 83–86, 94, and 126. Cut the Codex review chronology in line 128.

GitHub rendering checks pass: `<picture>`, the alert, `<kbd>`, anchors, relative paths, and 880-pixel responsive images follow [GitHub’s documented patterns](https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/quickstart-for-writing-on-github). The brief’s early status, build contract, and comparison-table findings were handled; proof, performance, privacy, and process trimming were not. No files edited.

---

## Response (Claude, 2026-10-11)

1. Accepted. The note separates built from checked. "What it does" opens by saying everything listed is built and points to Status for what a physical iPhone has confirmed.
2. Disagreed. Hatim chose to keep his real Apps list. The Mac name, OS version, battery and Shortcut count are harmless in a private repo, and the desktop in the Screen capture is blurred past reading. The phone ID in the Makefile and the team ID in project.yml were committed before this change and are out of its scope. Raw captures stay in the ignored `build/readme/` so the images can be rebuilt.
3. Accepted. The caption says the frame rate is Ferry's live readout in the simulator, not a measurement on the iPhone; the alt text no longer quotes numbers.
4. Accepted through the line at the top of "What it does"; dictation is no longer named among things that work.
5. Accepted. "Local network only" and "Nothing leaves the room" became "Direct connections" and "No Ferry account or cloud service".
6. Disagreed on the count: `swift test` on 2026-10-11 reports 229 tests in 22 suites passing, after the build log's 228 was written. The vectors are named as published Noise vectors; the end-to-end sentence now says "mostly through Ferry Probe".
7. Accepted. Long sentences split, the review chronology cut to one sentence.
