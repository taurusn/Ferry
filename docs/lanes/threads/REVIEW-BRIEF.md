# Fresh-eyes review of the threads-ferry work (2026-11-14 21:30)

You review work another agent just finished in `~/Desktop/ferry`. You did not write it. Do NOT create agents, subagents, or use the Agent tool for any reason. Do not edit any code or docs except your own review file.

## What was built (uncommitted, on top of commit 8d92d68)
`git -C ~/Desktop/ferry diff 8d92d68` and `git status` show it all.
- **T1 Photos in a Code session:** the phone takes or picks a photo, sends it to Ferry Host, which saves it and pastes its path into a running Claude Code session through `claude attach`, then pastes the words. Files: FerryKit `Wire/CodeSession.swift`, `Wire/Commands.swift`, tests; Ferry Host `Code/CodePhotos.swift`, `Code/CodeRunner.swift`, `Code/CodeConversation.swift`, `Code/CodeService.swift`; phone `Modes/Code/CodePhotoMaker.swift` and the composer.
- **T2 The session page reads well:** a new Markdown renderer `Ferry/Modes/Code/CodeMarkdown.swift` and changes in `CodeSessionView.swift`, `CodeParts.swift`.
- **T3 Apple's own controls:** system navigation bar and back button, segmented pickers, native menus, in `CodeView.swift`, `CodeSessionView.swift`, `CodeNewSheet.swift`, `CodePalette.swift`, `More.swift`.

Context: `docs/PRD-code.md` (the Code feature spec, its build log at the end), `docs/spikes/code-s14-photo.md`, the lane's log `docs/lanes/threads/LOG.md`, screenshots `build/threads/shots/` (`before-*` is the old app, `t2*` and `t3*` the new one). Standing rules from the owner: every iPhone control is Apple's own unless iOS has nothing equivalent; design tokens only from `Design/Tokens.swift`; phone strings in English and Arabic (`docs/loc/ar-translations.json`).

## What to look for
1. **Correctness and safety of the photo path:** path handling and injection into the terminal (what gets pasted, could a crafted name or content type do harm), file permissions and cleanup, size caps and the compression loop, ordering of photo pastes and the words, what happens if Claude asks a question or the session ends mid-send, Steer and lock rules, Macs without the feature, memory use on the phone.
2. **Regressions:** navigation (deep links from alerts, the chip, banners), state restoration, anything the old renderer handled that the new one drops (Arabic direction, links, very long output, streaming updates).
3. **The reading surface:** judge the screenshots as a reader on a phone. Is it a good place to read Claude's work? Hierarchy, spacing, how much of the screen is left for reading, anything cut off, Night and Arabic.
4. **The native-controls rule:** any hand-drawn control left without a written reason.
5. **Strings:** new English strings without Arabic, text composed in code that breaks in Arabic.

Do not run builds, the simulator or the apps (the Mac is shared and disk is tight). Reading code, diffs, tests and screenshots is enough. You may run `git` and `grep`.

## Output
Write `docs/reviews/threads-ferry-review.md`: each finding with a severity (P0 breaks or harms, P1 wrong in normal use, P2 rough edge, P3 nit), the file and line, what goes wrong in a concrete case, and the fix you suggest. Put the most severe first. Say plainly what you checked and found fine. Your final message: the count per severity and the top five findings in one line each.
