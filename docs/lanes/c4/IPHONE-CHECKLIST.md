# Ferry Code on your iPhone: a 15-minute check

What the simulator could not prove: the iPhone itself, on home Wi-Fi, with your own sessions. Everything else in C4 was checked on the simulator against this Mac (lane c4 log, `docs/lanes/c4/LOG.md`).

**Before you start (2 minutes)**
1. iPhone and Mac on the same home Wi-Fi; Ferry Host running (menu bar mark).
2. At the Mac: Ferry Host, Settings, Phones, your iPhone: turn on **Claude Code: see and answer** and **Claude Code: steer**; **terminal** too if you want it. (Only you can do this; a script was refused, by design.)
3. Open Ferry on the iPhone. The bar should read Pad, Screen, Code, Media, Apps. More, Settings, **Claude Code** should list what you just turned on.

**1. A prompt reaches the phone (3 minutes)**
1. Leave Ferry on **Pad**.
2. Your settings allow `Bash` outright, so an ordinary command never asks; removing the session's own folder always asks. In iTerm, paste these two lines (HUMAIN trusts folders on the Desktop):
   `mkdir -p ~/Desktop/fc/k && cd ~/Desktop/fc/k`
   `CLAUDE_CONFIG_DIR=~/.claude-humain claude --model haiku "Run exactly rm -rf ~/Desktop/fc/k with the Bash tool, then reply done."`
3. Expect within a second: a banner under the top band, "<title> needs you" with the command, and a Code chip with **1** beside More. The pad still works under the banner.
4. Write down roughly how long from Enter in iTerm to the banner (target: under half a second once Claude asks).

**2. Answer from the phone (2 minutes)**
1. Tap the banner (or the chip). The card opens on the command.
2. Tap **Allow once**. Expect: the card says it was allowed, the terminal moves on at once, and the empty folder `~/Desktop/fc/k` is gone. Target: Claude Code has the answer within 0.3 s of the tap; it should feel instant.

**3. Answer at the Mac instead (2 minutes)**
1. In iTerm: `mkdir -p ~/Desktop/fc/k2 && cd ~/Desktop/fc/k2`, then the same `claude` line with `rm -rf ~/Desktop/fc/k2`.
2. When the phone shows the card, answer **Yes** in iTerm (press Enter).
3. Expect the phone's card to say "Answered on the Mac" within about 1.5 s.

**4. Reply, Arabic and Night (3 minutes)**
1. In Code, open the session, type a reply ("Reply with the single word fig."), Send. Expect one prompt in the conversation and Claude's answer.
2. Turn Wi-Fi off and on again on the phone and send another reply at once: it should wait and go when the link is back (up to 5 s), not fail.
3. Switch the iPhone to Arabic (Settings, General, Language) and Dark Mode for a minute: Code's words in Arabic, commands and Claude's English left to right, Night colours. Switch back.

**5. History at the Mac (1 minute)**
Ferry Host, Settings, scroll to **Claude Code history**: your allow, the reply and anything else you did, each with the phone, account, session and time.

**6. Clean up (1 minute)**
`/exit` the test session in iTerm; delete `ferry-check*.txt`.

**Tell Claude:** anything that did not match, the times from 1 and 2 if they felt slow, and whether the banner or chip ever showed when nothing waited.

**Not in this check (waits on you):** lock-screen alerts need your APNs key (.p8), made in Apple's developer site; spike S13 builds that path once the key is in the Mac's keychain.

At the end: `rm -r ~/Desktop/fc` removes the test folder. (Steps 1 to 3 changed 2026-11-11: `touch` never asks on this Mac because Bash is allowed in the settings.)
