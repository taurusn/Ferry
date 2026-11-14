# Spike S14: a photo into a running session (2026-11-14, 19:47 to 19:51)

Lane threads-ferry, T1. Script `spikes/code-photo/spike.py` (picture drawn by `render.swift`), log and screens in `spikes/code-photo/out/`. Claude Code 2.1.325, Haiku 5.5, HUMAIN, a background session in `~/Desktop/.ferry-photo` started with `--setting-sources local --permission-mode default`, told to use no tools. Each picture holds a phrase drawn large that nobody could guess; the session was stopped and removed after each run, the pictures deleted.

**Question.** Ferry replies through `claude attach` with one bracketed paste and Enter (CODE-SAY-1). Claude Code's permissions doc says a pasted image path attaches the image (`docs/research/code/claude-code/docs-permissions.md` lines 344 to 349). Does that hold through attach, for a background session, for a file outside the working folder, with words in the same paste or not, while Claude works, and after Ferry's Ctrl+U?

| Variant | What was pasted | Image block in the transcript | Claude's answer | Verdict |
|---|---|---|---|---|
| alone | the path (in `~/Library/Application Support/Ferry Host/…`, outside the working folder, a space in it), then the words in a second paste, Enter | 1 (`image/jpeg`, the same 76,821 bytes) | "AMBER KITE 418", no tools | attaches |
| together | words and path in one paste | 0; the path stayed text | "I can't read that image without opening the file" | does not attach |
| clear | path, then Ctrl+U, then words | 0 | "NO PICTURE" | Ctrl+U drops the picture with its placeholder |
| two | two paths, two pastes, then words | 2 | "OLIVE CRANE 55 / RUBY STAG 310" | attaches both |
| busy | while Claude wrote a 400-word story: path, words, Enter | 1, taken after the turn (`queue-operation` enqueue with "[Image #3] …", then a user line) | named "TEAL WREN 64" after the story | attaches, queued |

**What Claude Code writes.** The prompt's user line holds a list: a text block `"[Image #1] [Image #2] <words>"` and one `image` block per picture (base64, the bytes as sent); a meta user line `"[Image: source: <path>]"` follows. Placeholder numbers run across the whole session (#3 after #1 and #2). The terminal shows `[Image #n]` in the input as soon as the path is pasted.

**Findings for the build.**
1. Each picture goes as its own bracketed paste of its absolute path; the words go in a separate paste after them; then Enter. No new Claude Code interface is needed, and Steer, the lock and the ask guard of CODE-SAY-1 apply unchanged.
2. Ferry's clear-and-resend (an ask arriving between the paste and Enter) must paste the pictures again: Ctrl+U removes them.
3. The delivery check must read a list-shaped prompt: strip `[Image #n]` and compare the words, and count the image blocks.
4. The transcript keeps the picture's bytes, so Claude can still see it after Ferry deletes its copy; the meta line names the path, so Claude can copy the file elsewhere while it exists.
5. A `Read` deny rule or `blockReadsOutsideWorkingDirectories` on the account would stop the attach (doc lines 344 to 349, 484 to 490). Neither is set in Hatim's settings today; if one is, the words arrive with the path as text, and the delivery check reports the picture as not attached.
