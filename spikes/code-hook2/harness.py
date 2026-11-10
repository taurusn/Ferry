"""Shared harness for Ferry Code spikes S2, S3 and S7.

- Host: a Unix-socket server playing Ferry Host. The helper (build/ferry-hook) connects, sends the
  hook JSON, and in block mode waits for the reply. A scenario function decides each reply.
- Session: a real interactive `claude` in a pseudo-terminal, rendered by pyte so the screen can be
  read at any moment, the way the person at the Mac would see it.
- Hooks live in the spike workspace's own .claude/settings.local.json and every session runs with
  --setting-sources local, so Hatim's hooks stay out. Sessions run on the plain ~/.claude sign-in
  (no CLAUDE_CONFIG_DIR), which trusts the Ferry repository, as spike S1 did. Haiku only.
"""
import json
import os
import pathlib
import pty
import select
import signal
import socket
import struct
import threading
import time

import pyte

HERE = pathlib.Path(__file__).resolve().parent
WS = HERE.parent / "code-ws"
HELPER = HERE / "build" / "ferry-hook"
SOCK = HERE / "out" / "host.sock"
LOCAL_SETTINGS = WS / ".claude" / "settings.local.json"
T0 = time.monotonic()


def now():
    return time.monotonic() - T0


class Log:
    def __init__(self, path):
        self.f = open(path, "w")

    def __call__(self, msg):
        line = f"{now():7.2f}s  {msg}"
        self.f.write(line + "\n")
        self.f.flush()
        print(line, flush=True)


def clean_env(config=None):
    env = {k: v for k, v in os.environ.items()
           if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}
    if config:
        env["CLAUDE_CONFIG_DIR"] = str(config)
    env["TERM"] = "xterm-256color"
    return env


def write_hooks(events_block=("PermissionRequest",), events_async=(), helper=None, timeout=900, extra=None):
    """Write the workspace's local settings with Ferry-style exec-form command hooks."""
    helper = str(helper or HELPER)
    hooks = {}
    for ev in events_block:
        hooks[ev] = [{"hooks": [{"type": "command", "command": helper, "args": [str(SOCK), "block"], "timeout": timeout}]}]
    for ev in events_async:
        hooks[ev] = [{"hooks": [{"type": "command", "command": helper, "args": [str(SOCK), "async"], "async": True}]}]
    data = {"hooks": hooks}
    if extra:
        data.update(extra)
    LOCAL_SETTINGS.parent.mkdir(parents=True, exist_ok=True)
    LOCAL_SETTINGS.write_text(json.dumps(data, indent=2))
    return data


def clear_hooks():
    if LOCAL_SETTINGS.exists():
        LOCAL_SETTINGS.unlink()


class Host:
    """decide(event_dict, log) -> dict to send back, or None for no decision (empty reply)."""

    def __init__(self, decide, log):
        self.decide, self.log = decide, log
        self.events = []
        if SOCK.exists():
            SOCK.unlink()
        self.srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.srv.bind(str(SOCK))
        self.srv.listen(16)
        self.running = True
        threading.Thread(target=self.loop, daemon=True).start()

    def loop(self):
        while self.running:
            try:
                conn, _ = self.srv.accept()
            except OSError:
                return
            threading.Thread(target=self.handle, args=(conn,), daemon=True).start()

    def handle(self, conn):
        chunks = []
        while True:
            b = conn.recv(65536)
            if not b:
                break
            chunks.append(b)
        try:
            ev = json.loads(b"".join(chunks) or b"{}")
        except Exception:  # noqa: BLE001
            ev = {}
        t = now()
        self.events.append((t, ev))
        name, tool = ev.get("hook_event_name"), ev.get("tool_name")
        self.log(f"HOST got {name} tool={tool} input={json.dumps(ev.get('tool_input'))[:140]}")
        reply = None
        try:
            reply = self.decide(ev, self.log)
        except Exception as e:  # noqa: BLE001
            self.log(f"HOST decide failed: {e!r}")
        payload = json.dumps(reply).encode() if reply else b""
        try:
            conn.sendall(payload)
            self.log(f"HOST replied to {name}: {payload[:160].decode(errors='replace') or '(no decision)'}")
        except OSError as e:
            self.log(f"HOST reply to {name} failed (helper gone): {e!r}")
        conn.close()

    def stop(self):
        self.running = False
        self.srv.close()
        if SOCK.exists():
            SOCK.unlink()


def allow(ev, updated_input=None):
    d = {"behavior": "allow"}
    if updated_input is not None:
        d["updatedInput"] = updated_input
    return {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": d}}


def deny(message):
    return {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {"behavior": "deny", "message": message}}}


class SafeScreen(pyte.Screen):
    """pyte raises on private device-status queries (ESC [ ? … n), which `claude attach` sends.
    A crashed reader stops draining the pseudo-terminal, the program behind it blocks on output and
    stops reading keys (seen in spike S3's first run, 06:35). Ignore the query instead."""

    def report_device_status(self, *args, **kwargs):
        return None


class Session:
    def __init__(self, argv, log, cwd=WS, config=None, cols=110, rows=36, shots=None):
        self.log = log
        self.screen = SafeScreen(cols, rows)
        self.stream = pyte.ByteStream(self.screen)
        self.shots = open(shots, "w") if shots else None
        env = clean_env(config)
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.chdir(cwd)
            os.environ.clear()
            os.environ.update(env)
            os.environ["COLUMNS"], os.environ["LINES"] = str(cols), str(rows)
            os.execvp(argv[0], argv)
        import fcntl
        import termios
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
        self.alive = True

    def pump(self, seconds):
        end = time.monotonic() + seconds
        while time.monotonic() < end and self.alive:
            r, _, _ = select.select([self.fd], [], [], 0.05)
            if r:
                try:
                    data = os.read(self.fd, 65536)
                except OSError:
                    self.alive = False
                    return
                if not data:
                    self.alive = False
                    return
                try:
                    self.stream.feed(data)
                except Exception as e:  # noqa: BLE001  (never let a render error stop the drain)
                    self.log(f"RENDER error ignored: {e!r}")

    def text(self):
        return "\n".join(line.rstrip() for line in self.screen.display).rstrip()

    def has(self, *words):
        t = self.text().lower()
        return any(w.lower() in t for w in words)

    def wait_for(self, *words, timeout=60.0):
        end = time.monotonic() + timeout
        while time.monotonic() < end and self.alive:
            self.pump(0.2)
            if self.has(*words):
                return True
        return False

    def snap(self, label):
        if self.shots:
            self.shots.write(f"\n===== {label} @ {now():.2f}s =====\n{self.text()}\n")
            self.shots.flush()
        self.log(f"SNAP {label}")

    def keys(self, data, label=None):
        os.write(self.fd, data)
        if label:
            self.log(f"KEYS {label}")

    def close(self):
        try:
            os.write(self.fd, b"/exit\r")
        except OSError:
            pass
        self.pump(2.0)
        try:
            os.kill(self.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        self.pump(0.5)


def claude_argv(prompt, mode="default", model="haiku", extra=()):
    return ["claude", "--setting-sources", "local", "--model", model, "--permission-mode", mode, *extra, prompt]


def transcript_for(session_id, config=None):
    root = pathlib.Path(config) if config else pathlib.Path.home() / ".claude"
    hits = list((root / "projects").glob(f"*/{session_id}.jsonl"))
    return hits[0] if hits else None


def last_session_id(events):
    for _, ev in reversed(events):
        if ev.get("session_id"):
            return ev["session_id"]
    return None


def tool_results(transcript_path, tool_name=None):
    """Return (tool_use name, input, result text, is_error) tuples from a transcript."""
    if not transcript_path or not pathlib.Path(transcript_path).exists():
        return []
    uses, out = {}, []
    for line in pathlib.Path(transcript_path).read_text().splitlines():
        try:
            d = json.loads(line)
        except Exception:  # noqa: BLE001
            continue
        for c in (d.get("message") or {}).get("content") or []:
            if not isinstance(c, dict):
                continue
            if c.get("type") == "tool_use":
                uses[c.get("id")] = (c.get("name"), c.get("input"))
            elif c.get("type") == "tool_result":
                name, inp = uses.get(c.get("tool_use_id"), (None, None))
                content = c.get("content")
                text = content if isinstance(content, str) else json.dumps(content)
                if tool_name is None or name == tool_name:
                    out.append((name, inp, text[:300], c.get("is_error")))
    return out


def assistant_texts(transcript_path):
    if not transcript_path or not pathlib.Path(transcript_path).exists():
        return []
    texts = []
    for line in pathlib.Path(transcript_path).read_text().splitlines():
        try:
            d = json.loads(line)
        except Exception:  # noqa: BLE001
            continue
        if d.get("type") == "assistant":
            for c in (d.get("message") or {}).get("content") or []:
                if isinstance(c, dict) and c.get("type") == "text":
                    texts.append(c["text"][:200])
    return texts
