"""Trust spikes/code-ws in one account by answering Claude Code's own trust dialog in a terminal,
the way Hatim would at the Mac (the harness plays the person; it never edits the trust record).
Hatim's hooks stay off; no prompt is sent, so no model call is made. Records what the dialog
wrote: the account's .claude.json "projects" entries before and after.

Run: uv run --with pyte python -I spikes/code-s8/trust_ws.py Personal|HUMAIN
"""
import json
import os
import pathlib
import pty
import select
import signal
import sys
import time

import pyte

HERE = pathlib.Path(__file__).resolve().parent
WS = HERE.parent / "code-ws"
ACCOUNT = sys.argv[1]
CONFIG = pathlib.Path.home() / {"Personal": ".claude-personal", "HUMAIN": ".claude-humain"}[ACCOUNT]
CJ = CONFIG / ".claude.json"
OUT = HERE / "out"
OUT.mkdir(exist_ok=True)


def trust_entries():
    d = json.loads(CJ.read_text())
    return {k: v.get("hasTrustDialogAccepted") for k, v in d.get("projects", {}).items() if "ferry" in k or k in ("/Users/hatim", "/Users/hatim/Desktop")}


before = trust_entries()
screen = pyte.Screen(110, 36)
stream = pyte.ByteStream(screen)
pid, fd = pty.fork()
if pid == 0:
    os.chdir(WS)
    for k in [k for k in os.environ if k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT")]:
        os.environ.pop(k, None)
    os.environ["CLAUDE_CONFIG_DIR"] = str(CONFIG)
    os.environ["TERM"] = "xterm-256color"
    os.execvp("claude", ["claude", "--model", "haiku", "--settings", json.dumps({"disableAllHooks": True})])
import fcntl, struct, termios  # noqa: E402
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 36, 110, 0, 0))


def pump(seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        r, _, _ = select.select([fd], [], [], 0.1)
        if r:
            try:
                data = os.read(fd, 65536)
            except OSError:
                return
            if not data:
                return
            stream.feed(data)


def text():
    return "\n".join(line.rstrip() for line in screen.display)


log = []
answered = False
start = time.monotonic()
while time.monotonic() - start < 40:
    pump(0.5)
    t = text().lower()
    if not answered and ("trust this folder" in t or "do you trust" in t):
        log.append(("trust dialog", text()))
        os.write(fd, b"\x1b[B")  # the default is "No, exit"; move to "Yes, I trust this folder"
        pump(0.4)
        log.append(("before Enter", text()))
        os.write(fd, b"\r")
        answered = True
        pump(3.0)
        log.append(("after Enter", text()))
        break
if not answered:
    log.append(("no trust dialog within 40 s", text()))
try:
    os.write(fd, b"/exit\r")
except OSError:
    pass
pump(3.0)
try:
    os.kill(pid, signal.SIGTERM)
except ProcessLookupError:
    pass
after = trust_entries()
with open(OUT / f"trust-{ACCOUNT}.txt", "w") as f:
    for label, shot in log:
        f.write(f"===== {label} =====\n{shot}\n")
    f.write(f"\nprojects before: {json.dumps(before)}\nprojects after:  {json.dumps(after)}\n")
print(json.dumps({"account": ACCOUNT, "answered": answered, "before": before, "after": after}))
