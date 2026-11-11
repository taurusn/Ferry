"""Lane rest spike: what Claude Code's /model picker looks like through `claude attach`, and whether `s` on a row
switches the session only. Haiku, HUMAIN, a background session in ~/Desktop/.ferry-rest; stopped and removed at the end.
Run: uv run --with pyte python -I spikes/code-rest/model/picker.py [press-s]
"""
import json, os, pathlib, pty, select, subprocess, sys, time
import pyte

HOME = pathlib.Path.home()
WS = HOME / "Desktop/.ferry-rest"
OUT = pathlib.Path(__file__).resolve().parent / "out"
OUT.mkdir(exist_ok=True)
WS.mkdir(exist_ok=True)
env = {k: v for k, v in os.environ.items() if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}
env["CLAUDE_CONFIG_DIR"] = str(HOME / ".claude-humain")
env["TERM"] = "xterm-256color"
log = open(OUT / "events.log", "w")
def say(m):
    line = f"{time.strftime('%H:%M:%S')} {m}"; print(line, flush=True); log.write(line + "\n"); log.flush()

r = subprocess.run(["claude", "--bg", "--setting-sources", "local", "--model", "haiku", "--permission-mode", "default",
                    "Reply with one word: hi"], cwd=WS, env=env, capture_output=True, text=True, timeout=60)
say(f"start exit={r.returncode} out={r.stdout.strip()[:120]} err={r.stderr.strip()[:120]}")
bg = None
for part in (r.stdout + r.stderr).replace("•", "·").split("·"):
    p = (part.split() or [""])[0]
    if len(p) == 8 and all(c in "0123456789abcdef" for c in p):
        bg = p
say(f"bg={bg}")
time.sleep(8)
class Screen(pyte.Screen):
    def report_device_status(self, *a, **k):
        return None
screen = Screen(110, 34); stream = pyte.ByteStream(screen)
pid, fd = pty.fork()
if pid == 0:
    os.execvpe("claude", ["claude", "attach", bg], env)
import fcntl, termios, struct
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 34, 110, 0, 0))
def pump(t):
    end = time.monotonic() + t
    while time.monotonic() < end:
        rr, _, _ = select.select([fd], [], [], 0.05)
        if rr:
            try:
                d = os.read(fd, 65536)
            except OSError:
                return
            if not d:
                return
            stream.feed(d)
            # Answer DA1 and XTVERSION so attach goes on.
            if b"\x1b[c" in d or b"\x1b[0c" in d: os.write(fd, b"\x1b[?62;22c")
            if b"\x1b[>0q" in d or b"\x1b[>q" in d: os.write(fd, b"\x1bP>|Ferry\x1b\\")
def shot(name):
    text = "\n".join(screen.display)
    (OUT / f"{name}.txt").write_text(text)
    say(f"SHOT {name}\n" + "\n".join(l.rstrip() for l in screen.display if l.strip()))
pump(4); shot("01-attached")
os.write(fd, b"\x1b[200~/model\x1b[201~"); pump(1.0); shot("02-typed")
os.write(fd, b"\r"); pump(2.5); shot("03-picker")
os.write(fd, b"\x1b[A" if "press-s" in sys.argv else b"\x1b[B"); pump(1.0); shot("04-move")
if len(sys.argv) > 1 and sys.argv[1] == "press-s":
    os.write(fd, b"s"); pump(2.5); shot("05-after-s")
    os.write(fd, b"\x1b[200~Reply with one word: model\x1b[201~"); pump(0.5); os.write(fd, b"\r"); pump(12); shot("06-next-turn")
else:
    os.write(fd, b"\x1b"); pump(1.0); shot("05-esc")
os.kill(pid, 1); pump(1.0)
try: os.waitpid(pid, 0)
except Exception: pass
s = subprocess.run(["claude", "stop", bg], env=env, capture_output=True, text=True, timeout=30)
rm = subprocess.run(["claude", "rm", bg], env=env, capture_output=True, text=True, timeout=30)
say(f"cleanup stop={s.returncode} rm={rm.returncode}")
