"""Lane threads, T1 spike: how a photo from the phone reaches a running Claude Code background session.

Question: Ferry already replies by a bracketed paste through `claude attach` (CODE-SAY-1). Claude Code's permissions
doc says a pasted image path attaches the image. Does that hold for a background session reached through attach, for
a picture kept outside the working folder, and with the words in the same paste or in a second paste?

Each variant draws a fresh picture with a phrase only it holds, pastes, presses Enter, and reads the transcript:
the witness is (1) an image block in the user message Claude Code wrote, and (2) Claude's reply naming the phrase.
Claude is told not to use tools, so the only way to know the phrase is the attached image.

Haiku only, HUMAIN, ~/Desktop/.ferry-photo, `--setting-sources local` (Hatim's hooks stay out). The session is stopped
and removed at the end; the picture folder is removed too.
Run: python3 -I spikes/code-photo/spike.py [variant...]   variants: alone together clear inside
"""
import fcntl
import json
import os
import pathlib
import pty
import re
import select
import shutil
import signal
import struct
import subprocess
import sys
import termios
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
HOME = pathlib.Path.home()
OUT = HERE / "out"
OUT.mkdir(parents=True, exist_ok=True)
WS = HOME / "Desktop/.ferry-photo"
PICS = HOME / "Library/Application Support/Ferry Host/photo-spike"
CONFIG = HOME / ".claude-humain"
T0 = time.monotonic()
LOG = open(OUT / "spike.log", "a")


def log(msg):
    line = f"{time.strftime('%H:%M:%S')} {time.monotonic() - T0:7.2f}s  {msg}"
    LOG.write(line + "\n")
    LOG.flush()
    print(line, flush=True)


def env():
    e = {k: v for k, v in os.environ.items()
         if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}
    e["CLAUDE_CONFIG_DIR"] = str(CONFIG)
    e["TERM"] = "xterm-256color"
    return e


def agents():
    q = subprocess.run(["claude", "agents", "--json", "--all"], env=env(), capture_output=True, text=True, timeout=30)
    try:
        return json.loads(q.stdout)
    except Exception:  # noqa: BLE001
        return []


def transcript(sid):
    hits = list((CONFIG / "projects").glob(f"*/{sid}.jsonl"))
    return hits[0] if hits else None


def lines(path, start=0):
    out = []
    if not path or not path.exists():
        return out
    with open(path, "rb") as f:
        f.seek(start)
        for line in f.read().splitlines():
            try:
                out.append(json.loads(line))
            except Exception:  # noqa: BLE001
                pass
    return out


def render(phrase, path, w=1600, h=1200):
    r = subprocess.run(["swift", str(HERE / "render.swift"), phrase, str(path), str(w), str(h)], capture_output=True, text=True, timeout=180)
    log(f"render {r.stdout.strip()} {r.stderr.strip()[:200]}")
    return path.exists()


class Attach:
    """`claude attach <id>` in a pseudo-terminal, read continuously (a stalled reader stops attach reading keys, S3)."""

    def __init__(self, bg):
        pid, fd = pty.fork()
        if pid == 0:
            os.execvpe("claude", ["claude", "attach", bg], env())
        self.pid, self.fd = pid, fd
        fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 40, 120, 0, 0))
        self.buf = b""

    def pump(self, secs):
        end = time.monotonic() + secs
        while time.monotonic() < end:
            r, _, _ = select.select([self.fd], [], [], 0.05)
            if r:
                try:
                    d = os.read(self.fd, 65536)
                except OSError:
                    return
                if not d:
                    return
                self.buf += d

    def write(self, s):
        os.write(self.fd, s.encode())

    def screen_text(self, tail=4000):
        t = self.buf[-tail:].decode("utf-8", "replace")
        t = re.sub(r"\x1b\[[0-9;?]*[ -/]*[@-~]", " ", t)
        t = re.sub(r"\x1b[\]P].*?(\x07|\x1b\\)", " ", t)
        return re.sub(r"[ \t]+", " ", t)

    def close(self):
        try:
            os.kill(self.pid, signal.SIGHUP)
        except ProcessLookupError:
            pass
        self.pump(0.5)
        try:
            os.close(self.fd)
        except OSError:
            pass
        try:
            os.waitpid(self.pid, 0)
        except ChildProcessError:
            pass


def start():
    WS.mkdir(exist_ok=True)
    args = ["claude", "--bg", "--model", "haiku", "--setting-sources", "local", "--permission-mode", "default",
            "--name", "ferry-photo-spike", "Reply with the single word ready. Use no tools in this session."]
    p = subprocess.run(args, env=env(), cwd=WS, capture_output=True, text=True, timeout=60)
    out = p.stdout + "\n" + p.stderr
    log(f"start exit={p.returncode} out={out.strip()[:300]!r}")
    bg = None
    for line in out.splitlines():
        if "backgrounded" in line:
            parts = [x.strip() for x in re.split("[·•]", line)]
            for i, x in enumerate(parts):
                if x.endswith("backgrounded") and i + 1 < len(parts):
                    bg = parts[i + 1].split(" ")[0]
    if not bg:
        return None, None
    sid = None
    for _ in range(40):
        for a in agents():
            if a.get("id") == bg:
                sid = a.get("sessionId")
                if a.get("status") in ("idle", None) and transcript(sid) and any(d.get("type") == "assistant" for d in lines(transcript(sid))):
                    return bg, sid
        time.sleep(1)
    return bg, sid


def assistant_after(path, start):
    out = []
    for d in lines(path, start):
        if d.get("type") == "assistant":
            for c in (d.get("message") or {}).get("content") or []:
                if c.get("type") == "text":
                    out.append(c["text"])
    return out


def user_after(path, start):
    out = []
    for d in lines(path, start):
        if d.get("type") == "user" and not d.get("isMeta"):
            c = (d.get("message") or {}).get("content")
            if isinstance(c, str):
                out.append({"text": c, "images": 0})
            elif isinstance(c, list):
                out.append({"text": " | ".join(x.get("text", "") for x in c if x.get("type") == "text"),
                            "images": sum(1 for x in c if x.get("type") == "image"),
                            "media": [((x.get("source") or {}).get("media_type"), len((x.get("source") or {}).get("data") or ""))
                                      for x in c if x.get("type") == "image"]})
    return out


def tools_after(path, start):
    out = []
    for d in lines(path, start):
        if d.get("type") == "assistant":
            for c in (d.get("message") or {}).get("content") or []:
                if c.get("type") == "tool_use":
                    out.append(c.get("name"))
    return out


def wait_idle(bg, path, start, timeout=90):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        a = next((x for x in agents() if x.get("id") == bg), None)
        said = assistant_after(path, start)
        if said and a and a.get("status") in ("idle", None):
            return said
        time.sleep(1.5)
    return assistant_after(path, start)


def variant(name, bg, sid, phrase, folder):
    """alone: path in one paste, words in a second. together: words and path in one paste.
    clear: path pasted, then Ctrl+U (Ferry's clear on a held reply), then words only: does the image survive?
    inside: like alone, with the picture inside the working folder."""
    folder.mkdir(parents=True, exist_ok=True)
    os.chmod(folder, 0o700)
    pic = folder / f"{name}-{int(time.time())}.jpg"
    if not render(phrase, pic):
        return {"ok": False, "why": "no picture"}
    os.chmod(pic, 0o600)
    path = transcript(sid)
    mark = path.stat().st_size
    words = "What words are written large in this picture? Answer with just those words. Use no tools."
    t = Attach(bg)
    t.pump(3.0)
    log(f"[{name}] attached; screen tail: {t.screen_text(600)[-200:]!r}")
    if name in ("alone", "inside"):
        t.write("\x1b[200~" + str(pic) + "\x1b[201~")
        t.pump(1.2)
        shot1 = t.screen_text(3000)
        t.write("\x1b[200~" + " " + words + "\x1b[201~")
    elif name == "together":
        t.write("\x1b[200~" + words + " " + str(pic) + "\x1b[201~")
        t.pump(1.2)
        shot1 = t.screen_text(3000)
    elif name == "two":
        pic2 = folder / f"{name}-b-{int(time.time())}.jpg"
        render(PHRASES["two2"], pic2)
        os.chmod(pic2, 0o600)
        t.write("\x1b[200~" + str(pic) + "\x1b[201~")
        t.pump(0.8)
        t.write("\x1b[200~" + str(pic2) + "\x1b[201~")
        t.pump(1.0)
        shot1 = t.screen_text(3000)
        t.write("\x1b[200~" + " What words are written large in each picture? One line per picture. Use no tools." + "\x1b[201~")
    elif name == "busy":
        # Claude is mid-turn: a long answer first, then the picture and the words while it writes.
        t.write("\x1b[200~" + "Write a 400 word story about a lighthouse keeper. Use no tools." + "\x1b[201~")
        t.pump(0.3)
        t.write("\r")
        t.pump(2.5)
        mark = path.stat().st_size
        t.write("\x1b[200~" + str(pic) + "\x1b[201~")
        t.pump(1.0)
        shot1 = t.screen_text(3000)
        t.write("\x1b[200~" + " After the story: what words are written large in this picture? Use no tools." + "\x1b[201~")
    elif name == "clear":
        t.write("\x1b[200~" + str(pic) + "\x1b[201~")
        t.pump(1.2)
        shot1 = t.screen_text(3000)
        t.write("\x15")
        t.pump(0.6)
        t.write("\x1b[200~" + "What words are written large in the picture I sent, if any? If you see no picture, say NO PICTURE. Use no tools." + "\x1b[201~")
    t.pump(1.0)
    shot2 = t.screen_text(3000)
    (OUT / f"{name}-screen.txt").write_text(shot1 + "\n\n=====\n\n" + shot2)
    imgs = len(re.findall(r"\[Image #\d+\]", shot1))
    log(f"[{name}] '[Image #n]' marks on screen after the first paste: {imgs}")
    t.write("\r")
    said = wait_idle(bg, path, mark, timeout=150)
    t.pump(0.5)
    t.close()
    users = user_after(path, mark)
    tools = tools_after(path, mark)
    named = any(phrase.lower() in s.lower() for s in said) and (name != "two" or any(PHRASES["two2"].lower() in s.lower() for s in said))
    raw = [d for d in lines(path, mark) if d.get("type") in ("queue-operation",) or (d.get("type") == "attachment" and (d.get("attachment") or {}).get("type") == "queued_command")]
    (OUT / f"{name}-queued.json").write_text(json.dumps(raw, indent=1)[:20000])
    res = {"picture": str(pic), "bytes": pic.stat().st_size, "image_marks_on_screen": imgs, "user": users, "said": said,
           "tools": tools, "named_the_phrase": named,
           "ok": named and not tools and any(u.get("images") for u in users)}
    log(f"[{name}] RESULT {json.dumps(res)[:900]}")
    return res


PHRASES = {"two": "OLIVE CRANE 55", "two2": "RUBY STAG 310", "busy": "TEAL WREN 64", "alone": "AMBER KITE 418", "together": "COPPER OWL 77", "clear": "SILVER FERN 903", "inside": "INDIGO MOTH 26"}


def main():
    names = sys.argv[1:] or ["alone", "together", "clear", "inside"]
    bg, sid = start()
    result = {"bg": bg, "session": sid, "variants": {}}
    log(f"session bg={bg} sid={sid}")
    try:
        if not sid:
            return
        for n in names:
            folder = WS / "pics" if n == "inside" else PICS
            result["variants"][n] = variant(n, bg, sid, PHRASES[n], folder)
            time.sleep(1)
    finally:
        if bg:
            subprocess.run(["claude", "stop", bg], env=env(), capture_output=True, timeout=30)
            rm = subprocess.run(["claude", "rm", bg], env=env(), capture_output=True, text=True, timeout=30)
            log(f"CLEANUP stop+rm {bg} rm={rm.returncode} {rm.stdout.strip()[:120]} {rm.stderr.strip()[:120]}")
        if PICS.exists():
            shutil.rmtree(PICS)
            log(f"CLEANUP removed {PICS}")
        (OUT / "result.json").write_text(json.dumps(result, indent=2))
        log("DONE " + json.dumps({k: v.get("ok") for k, v in result["variants"].items()}))


if __name__ == "__main__":
    main()
