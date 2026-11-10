"""Why do keystrokes not reach a session through `claude attach` in our pseudo-terminal?
Starts a background session, attaches in a pty, records the raw bytes attach writes (looking for
terminal queries such as cursor position, device attributes or the keyboard-protocol query), answers
the common ones the way a real terminal would, types a line with different submit keys, and checks
the transcript. Stops and removes the session at the end.

Run: uv run --with pyte python -I spikes/code-hook2/debug_attach.py
"""
import json
import os
import pathlib
import re
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import harness as h  # noqa: E402

OUT = h.HERE / "out" / "s3-debug"
OUT.mkdir(parents=True, exist_ok=True)
log = h.Log(OUT / "events.log")
env = h.clean_env()
p = subprocess.run(["claude", "--bg", "--setting-sources", "local", "--model", "haiku", "--name", "ferry-s3d",
                    "Reply with the single word ready."], cwd=h.WS, env=env, capture_output=True, text=True,
                   timeout=60, stdin=subprocess.DEVNULL)
short = next(t for t in p.stdout.split() if len(t) == 8 and all(c in "0123456789abcdef" for c in t))
log(f"bg {short}")
time.sleep(6)
s = h.Session(["claude", "attach", short], log)
raw = bytearray()
QUERIES = {rb"\x1b\[6n": b"\x1b[36;1R", rb"\x1b\[c": b"\x1b[?62;22c", rb"\x1b\[>0?c": b"\x1b[>41;380;0c",
           rb"\x1b\[\?u": b"\x1b[?0u", rb"\x1b\]11;\?\x1b\\\\|\x1b\]11;\?\x07": b"\x1b]11;rgb:ffff/ffff/ffff\x1b\\",
           rb"\x1b\]10;\?\x1b\\\\|\x1b\]10;\?\x07": b"\x1b]10;rgb:0000/0000/0000\x1b\\", rb"\x1b\[\?2026\$p": b"\x1b[?2026;2$y"}
answered = {}


def pump(sec, answer=True):
    end = time.monotonic() + sec
    while time.monotonic() < end:
        r, _, _ = h.select.select([s.fd], [], [], 0.05)
        if r:
            try:
                data = os.read(s.fd, 65536)
            except OSError:
                return
            raw.extend(data)
            s.stream.feed(data)
            if answer:
                for pat, reply in QUERIES.items():
                    for _ in re.finditer(pat, data):
                        os.write(s.fd, reply)
                        answered[pat.decode(errors="replace")] = answered.get(pat.decode(errors="replace"), 0) + 1


pump(5)
found = sorted({m.group(0) for m in re.finditer(rb"\x1b(\[[\?>=]?[0-9;]*[a-zA-Z$]+|\][0-9]+;[^\x07\x1b]*)", bytes(raw))
                if m.group(0)[-1:] in b"nucpq" or m.group(0).startswith(b"\x1b]")}, key=len)[:40]
log(f"queries/modes seen in first 5 s: {[f.decode(errors='replace') for f in found]}")
log(f"answered: {answered}")
modes = sorted({m.group(0).decode() for m in re.finditer(rb"\x1b\[\?[0-9;]+[hl]", bytes(raw))})
log(f"private modes set: {modes}")
kitty = re.findall(rb"\x1b\[[>=<][0-9;]*u", bytes(raw))
log(f"keyboard protocol sequences: {[k.decode() for k in kitty]}")
for label, keys in (("plain chars + CR", b"Reply with the single word one.\r"),
                    ("bracketed paste + CR", b"\x1b[200~Reply with the single word two.\x1b[201~\r")):
    os.write(s.fd, keys)
    log(f"typed: {label}")
    pump(1.5)
    (OUT / f"screen-{label.split()[0]}.txt").write_text(s.text())
    log(f"input line after typing: {[l for l in s.text().splitlines() if l.startswith('❯')][-1:]}")
    pump(12)
tp = None
for a in json.loads(subprocess.run(["claude", "agents", "--json", "--all"], cwd=h.WS, env=env, capture_output=True, text=True).stdout):
    if a.get("id") == short:
        tp = h.transcript_for(a["sessionId"])
users = []
if tp:
    for line in tp.read_text().splitlines():
        d = json.loads(line)
        if d.get("type") == "user" and isinstance((d.get("message") or {}).get("content"), str):
            users.append(d["message"]["content"])
log(f"user prompts in transcript: {users}")
log(f"assistant: {h.assistant_texts(tp)[-3:]}")
(OUT / "raw.bin").write_bytes(bytes(raw))
os.kill(s.pid, h.signal.SIGTERM)
subprocess.run(["claude", "stop", short], cwd=h.WS, env=env, capture_output=True)
subprocess.run(["claude", "rm", short], cwd=h.WS, env=env, capture_output=True)
log("cleaned up")
