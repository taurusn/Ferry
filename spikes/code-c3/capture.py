"""Ferry Code C3: what `claude attach` really sends and which key forms it takes (feeds the phone's emulator).

Starts one Haiku background session under HUMAIN in ~/Desktop/.ferry-c3 (only the test folder's local settings),
attaches in a pseudo-terminal the way Ferry Host will, answers the terminal queries the way Ferry's emulator will,
records every byte attach writes (with times), tries each key form the phone's key row may send, resizes mid-way,
hangs up, checks the session is still alive, then stops and removes it.

Run: uv run --with pyte python -I spikes/code-c3/capture.py
Output: spikes/code-c3/out/capture/ (raw.bin, chunks.json, screens.txt, keys.json, events.log)
"""
import fcntl
import json
import os
import pathlib
import pty
import re
import select
import signal
import struct
import subprocess
import termios
import time

import pyte

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE / "out" / "capture"
OUT.mkdir(parents=True, exist_ok=True)
HOME = pathlib.Path.home()
WS = HOME / "Desktop/.ferry-c3"
CONFIG = HOME / ".claude-humain"
T0 = time.monotonic()
LOG = open(OUT / "events.log", "w")


def log(msg):
    line = f"{time.monotonic() - T0:7.2f}s  {msg}"
    LOG.write(line + "\n")
    LOG.flush()
    print(line, flush=True)


def clean_env():
    env = {k: v for k, v in os.environ.items()
           if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR",
                                                         "TERM_PROGRAM", "TERM_PROGRAM_VERSION", "ITERM_SESSION_ID",
                                                         "ITERM_PROFILE", "LC_TERMINAL", "LC_TERMINAL_VERSION", "TERM_SESSION_ID"))}
    env["CLAUDE_CONFIG_DIR"] = str(CONFIG)
    env["TERM"] = "xterm-256color"
    env["COLORTERM"] = "truecolor"
    return env


def agents():
    q = subprocess.run(["claude", "agents", "--json", "--all"], env=clean_env(), capture_output=True, text=True, timeout=30)
    try:
        return json.loads(q.stdout)
    except Exception:  # noqa: BLE001
        return []


class Screen(pyte.Screen):
    def report_device_status(self, *args, **kwargs):
        return None


class Attach:
    def __init__(self, short, cols, rows):
        self.cols, self.rows = cols, rows
        self.screen = Screen(cols, rows)
        self.stream = pyte.ByteStream(self.screen)
        self.raw = bytearray()
        self.chunks = []
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.chdir(WS)
            env = clean_env()
            os.environ.clear()
            os.environ.update(env)
            os.execvp("claude", ["claude", "attach", short])
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
        self.answers = {}

    def answer(self, data):
        # The answers Ferry's emulator gives (FerryKit TerminalEmulator), so attach behaves as it will on the phone.
        y, x = self.screen.cursor.y + 1, self.screen.cursor.x + 1
        table = [
            (rb"\x1b\[\?6n", lambda: f"\x1b[?{y};{x}R".encode()),
            (rb"\x1b\[6n", lambda: f"\x1b[{y};{x}R".encode()),
            (rb"\x1b\[5n", lambda: b"\x1b[0n"),
            (rb"\x1b\[0?c", lambda: b"\x1b[?62;22c"),
            (rb"\x1b\[>0?c", lambda: b"\x1b[>1;10;0c"),
            (rb"\x1b\[>0?q", lambda: b"\x1bP>|Ferry\x1b\\"),
            (rb"\x1b\[\?u", lambda: b"\x1b[?5u"),
            (rb"\x1b\]11;\?(\x07|\x1b\\)", lambda: b"\x1b]11;rgb:1f1f/3333/2828\x1b\\"),
            (rb"\x1b\]10;\?(\x07|\x1b\\)", lambda: b"\x1b]10;rgb:f6f6/f3f3/ebeb\x1b\\"),
        ]
        for pat, reply in table:
            for _ in re.finditer(pat, data):
                os.write(self.fd, reply())
                k = pat.decode(errors="replace")
                self.answers[k] = self.answers.get(k, 0) + 1

    def pump(self, sec):
        end = time.monotonic() + sec
        while time.monotonic() < end:
            r, _, _ = select.select([self.fd], [], [], 0.05)
            if not r:
                continue
            try:
                data = os.read(self.fd, 65536)
            except OSError:
                return False
            if not data:
                return False
            self.raw.extend(data)
            self.chunks.append({"t": round(time.monotonic() - T0, 3), "n": len(data), "cols": self.cols, "rows": self.rows})
            try:
                self.stream.feed(data)
            except Exception as e:  # noqa: BLE001
                log(f"pyte error ignored {e!r}")
            self.answer(data)
        return True

    def text(self):
        return "\n".join(line.rstrip() for line in self.screen.display)

    def resize(self, cols, rows):
        self.cols, self.rows = cols, rows
        self.screen.resize(rows, cols)
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))

    def send(self, b):
        os.write(self.fd, b)


def main():
    WS.mkdir(parents=True, exist_ok=True)
    p = subprocess.run(["claude", "--bg", "--setting-sources", "local", "--permission-mode", "auto", "--model", "haiku",
                        "--name", "ferry-c3-capture", "Reply with the single word ready."],
                       cwd=WS, env=clean_env(), capture_output=True, text=True, timeout=60, stdin=subprocess.DEVNULL)
    out = p.stdout + p.stderr
    log(f"bg exit={p.returncode} {out.strip()[:200]}")
    m = re.search(r"backgrounded\s*[·•]\s*([0-9a-f]{8})", out)
    if not m:
        log("no background id; stopping")
        return
    short = m.group(1)
    sid = None
    for _ in range(60):
        a = next((x for x in agents() if x.get("id") == short), None)
        if a:
            sid = a.get("sessionId")
            if a.get("status") == "idle" or a.get("state") in ("done", "idle"):
                break
        time.sleep(1)
    log(f"session {sid} bg {short}")
    screens = []
    keys = {}
    t = Attach(short, 60, 30)
    try:
        t.pump(6)
        screens.append(("attached 60x30", t.text()))
        log(f"answers: {t.answers}")

        def footer():
            return "\n".join(t.text().splitlines()[-4:])

        def probe(name, before_keys, key, wait=1.2, check=None):
            if before_keys:
                t.send(before_keys)
                t.pump(1.0)
            before = t.text()
            t.send(key)
            t.pump(wait)
            after = t.text()
            ok = check(before, after) if check else before != after
            keys[name] = {"key": key.decode(errors="replace"), "changed": before != after, "ok": bool(ok)}
            screens.append((name, after))
            log(f"KEY {name}: ok={ok}")
            return ok

        # Esc closes the slash menu: legacy ESC and kitty CSI 27 u.
        probe("esc legacy", b"/he", b"\x1b", 1.5, lambda b, a: "/help" in b and "/help" not in a)
        t.send(b"\x15")
        t.pump(0.8)
        probe("esc kitty", b"/he", b"\x1b[27u", 1.5, lambda b, a: "/help" in b and "/help" not in a)
        t.send(b"\x15")
        t.pump(0.8)
        # Ctrl+C clears typed text: legacy ETX and kitty CSI 99;5 u.
        probe("ctrl-c legacy", b"abcdef", b"\x03", 1.2, lambda b, a: "abcdef" in b and "abcdef" not in a)
        t.send(b"\x15")
        t.pump(1.5)
        probe("ctrl-c kitty", b"ghijkl", b"\x1b[99;5u", 1.2, lambda b, a: "ghijkl" in b and "ghijkl" not in a)
        t.send(b"\x15")
        t.pump(1.5)
        # Shift+Tab cycles the mode: legacy CSI Z and kitty CSI 9;2 u.
        probe("shift-tab legacy", b"", b"\x1b[Z", 1.2, lambda b, a: b.splitlines()[-3:] != a.splitlines()[-3:])
        probe("shift-tab kitty", b"", b"\x1b[9;2u", 1.2, lambda b, a: b.splitlines()[-3:] != a.splitlines()[-3:])
        # Up recalls the last prompt: CSI A and SS3 A.
        probe("up csi", b"", b"\x1b[A", 1.2, lambda b, a: "single word ready" in a and "single word ready" not in footer())
        t.send(b"\x15")
        t.pump(0.8)
        probe("up ss3", b"", b"\x1bOA", 1.2, lambda b, a: "single word ready" in a.splitlines()[-8:].__str__())
        t.send(b"\x15")
        t.pump(0.8)
        # Ctrl+R opens history search.
        probe("ctrl-r legacy", b"", b"\x12", 1.2)
        t.send(b"\x1b[27u")
        t.pump(1.0)
        probe("ctrl-r kitty", b"", b"\x1b[114;5u", 1.2)
        t.send(b"\x1b[27u")
        t.pump(1.0)
        t.send(b"\x15")
        t.pump(0.6)
        # Resize to landscape.
        t.resize(100, 22)
        t.pump(2.5)
        screens.append(("resized 100x22", t.text()))
        # A prompt as one bracketed paste, then Enter.
        t.send(b"\x1b[200~Reply with the single word two.\x1b[201~")
        t.pump(0.6)
        t.send(b"\r")
        t.pump(12)
        screens.append(("after prompt", t.text()))
        # Mouse wheel (SGR) to scroll.
        t.send(b"\x1b[<64;10;5M")
        t.pump(1.0)
        screens.append(("wheel up", t.text()))
        t.send(b"\x1b[<65;10;5M")
        t.pump(1.0)
    finally:
        os.kill(t.pid, signal.SIGHUP)
        for _ in range(40):
            if os.waitpid(t.pid, os.WNOHANG)[0]:
                break
            time.sleep(0.05)
        (OUT / "raw.bin").write_bytes(bytes(t.raw))
        (OUT / "chunks.json").write_text(json.dumps(t.chunks))
        (OUT / "keys.json").write_text(json.dumps(keys, indent=2))
        (OUT / "screens.txt").write_text("\n\n".join(f"===== {n}\n{s}" for n, s in screens))
    time.sleep(2)
    a = next((x for x in agents() if x.get("id") == short), None)
    log(f"after hang-up: {a and {k: a.get(k) for k in ('state', 'status', 'pid')}}")
    s = subprocess.run(["claude", "stop", short], env=clean_env(), capture_output=True, text=True, timeout=30)
    r = subprocess.run(["claude", "rm", short], env=clean_env(), capture_output=True, text=True, timeout=30)
    log(f"cleanup stop={s.returncode} rm={r.returncode}")


if __name__ == "__main__":
    main()
