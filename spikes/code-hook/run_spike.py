"""Spike S1 for Ferry's Claude Code section.

Question: in an interactive Claude Code session (the terminal UI), while an HTTP
PermissionRequest hook is still waiting for an answer (the phone, in Ferry's case),
does the terminal show the permission prompt? And who wins when both answer?

Cases (one interactive session each, Haiku, a harmless `touch` in this folder):
  A  hook holds 12 s, then answers allow. Nobody types.            -> does the prompt show while it waits?
  B  hook holds 30 s; the "person at the Mac" presses Enter at 5 s. -> does the terminal answer win, and does
                                                                       the hook's request get cut off?
  C  hook holds 12 s, then returns no decision (empty 200).        -> does the terminal prompt appear after?

Run: uv run --with pyte python -I run_spike.py A|B|C
Writes out/<case>/screens.txt (rendered terminal at each moment) and out/<case>/events.log.
"""
import http.server
import json
import os
import pathlib
import pty
import select
import signal
import sys
import threading
import time

import pyte

HERE = pathlib.Path(__file__).resolve().parent
CASE = sys.argv[1] if len(sys.argv) > 1 else "A"
OUT = HERE / "out" / CASE
OUT.mkdir(parents=True, exist_ok=True)
PORT = 47811 + "ABC".index(CASE)
HOLD = {"A": 12, "B": 30, "C": 12}[CASE]
MARKER = f"marker-{CASE}.txt"
T0 = time.monotonic()
events = open(OUT / "events.log", "w")


def log(msg):
    line = f"{time.monotonic() - T0:7.2f}s  {msg}"
    events.write(line + "\n")
    events.flush()
    print(line, flush=True)


hook_arrived = threading.Event()


class Hook(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        try:
            d = json.loads(body)
        except Exception:
            d = {}
        log(f"HOOK arrived: event={d.get('hook_event_name')} tool={d.get('tool_name')} "
            f"input={json.dumps(d.get('tool_input'))[:120]} suggestions={len(d.get('permission_suggestions') or [])}")
        (OUT / "hook-input.json").write_text(json.dumps(d, indent=2))
        hook_arrived.set()
        deadline = time.monotonic() + HOLD
        while time.monotonic() < deadline:
            time.sleep(0.25)
        if CASE == "C":
            payload = b"{}"
            log("HOOK answering: no decision ({})")
        else:
            payload = json.dumps({"hookSpecificOutput": {"hookEventName": "PermissionRequest",
                                                          "decision": {"behavior": "allow"}}}).encode()
            log("HOOK answering: allow")
        try:
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            self.wfile.flush()
            log("HOOK answer written to socket")
        except Exception as e:
            log(f"HOOK answer failed (client gone?): {e!r}")


srv = http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Hook)
threading.Thread(target=srv.serve_forever, daemon=True).start()

settings = {"hooks": {"PermissionRequest": [{"matcher": "Bash", "hooks": [
    {"type": "http", "url": f"http://127.0.0.1:{PORT}/permission", "timeout": 60}]}]}}
sfile = OUT / "settings.json"
sfile.write_text(json.dumps(settings, indent=2))

prompt = (f"Use the Bash tool to run exactly this command and nothing else: touch {MARKER} "
          f"Then reply with the single word done.")
argv = ["claude", "--setting-sources", "local", "--settings", str(sfile), "--model", "haiku", "--permission-mode", "default", prompt]

COLS, ROWS = 110, 36
screen = pyte.Screen(COLS, ROWS)
stream = pyte.ByteStream(screen)
shots = open(OUT / "screens.txt", "w")


def snap(label):
    text = "\n".join(line.rstrip() for line in screen.display).rstrip()
    shots.write(f"\n===== {label} @ {time.monotonic() - T0:.2f}s =====\n{text}\n")
    shots.flush()
    log(f"SNAP {label}")


pid, fd = pty.fork()
if pid == 0:
    os.chdir(HERE)
    os.environ["TERM"] = "xterm-256color"
    for k in [k for k in os.environ if k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE",)]:
        os.environ.pop(k, None)  # run as a fresh top-level session, the way Ferry Host would
    os.environ["COLUMNS"], os.environ["LINES"] = str(COLS), str(ROWS)
    os.execvp(argv[0], argv)

import fcntl, struct, termios  # noqa: E402
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))


def pump(seconds):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        r, _, _ = select.select([fd], [], [], 0.1)
        if r:
            try:
                data = os.read(fd, 65536)
            except OSError:
                return False
            if not data:
                return False
            stream.feed(data)
    return True


def screen_has(*words):
    text = "\n".join(screen.display).lower()
    return any(w.lower() in text for w in words)


log(f"case {CASE}: hold {HOLD}s, port {PORT}")
# Startup: accept a trust dialog if one shows; wait for the hook.
start = time.monotonic()
trusted = False
while not hook_arrived.is_set() and time.monotonic() - start < 90:
    pump(0.5)
    if not trusted and screen_has("trust this folder", "do you trust", "trust the files"):
        snap("trust dialog")
        os.write(fd, b"\x1b[B")
        pump(0.4)
        os.write(fd, b"\r")
        trusted = True
        log("chose 'Yes, I trust this folder' (default is 'No, exit')")
if not hook_arrived.is_set():
    snap("no hook after 90s")
    log("FAIL: hook never arrived")
else:
    t_hook = time.monotonic()
    pump(1.0); snap("hook +1s")
    pump(2.0); snap("hook +3s")
    if CASE == "B":
        pump(2.0); snap("hook +5s, before Enter")
        os.write(fd, b"\r")
        log("PERSON pressed Enter in the terminal")
        pump(2.0); snap("after Enter +2s")
    pump(max(0.0, HOLD + 3 - (time.monotonic() - t_hook))); snap("after hook answer")
    if CASE == "C":
        pump(4.0); snap("C: +4s after no decision")
        if screen_has("do you want", "allow", "yes"):
            os.write(fd, b"\r"); log("PERSON pressed Enter after no-decision")
    pump(15.0); snap("end of turn")
log(f"marker exists: {(HERE / MARKER).exists()}")
try:
    os.write(fd, b"/exit\r")
except OSError:
    log("terminal already closed")
pump(3.0)
try:
    os.kill(pid, signal.SIGTERM)
except ProcessLookupError:
    pass
srv.shutdown()
log("done")
