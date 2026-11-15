"""Test-window helpers for S15-full and the live tty checks (lane tty, 2026-11-15).

Rules (docs/lanes/tty/BRIEF.md): only the window this module opened is ever written to, found by its unique id;
before opening one the Mac's keyboard and pointer must have been idle 60 s; every window opened is closed; the app
that was in front is put back in front right after the window opens and again after it closes.
"""
import glob
import json
import os
import pathlib
import subprocess
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[2]
TOOL = ROOT / "build" / "tty" / "s15tool"
OUT = HERE.parent / "out" / "full"
OUT.mkdir(parents=True, exist_ok=True)
T0 = time.monotonic()
OPENED = []

ENV = {k: v for k, v in os.environ.items()
       if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}


class Log:
    def __init__(self, path):
        self.f = open(path, "w")

    def __call__(self, m):
        line = f"{time.monotonic() - T0:7.2f}s  {m}"
        self.f.write(line + "\n")
        self.f.flush()
        print(line, flush=True)


def idle_seconds():
    o = subprocess.run(["ioreg", "-c", "IOHIDSystem"], capture_output=True, text=True).stdout
    for line in o.splitlines():
        if "HIDIdleTime" in line:
            return int(line.split()[-1]) / 1e9
    return 0.0


def wait_idle(secs=60, log=print, give_up=int(os.environ.get("TTY_IDLE_GIVEUP", "1800"))):
    end = time.monotonic() + give_up
    while time.monotonic() < end:
        i = idle_seconds()
        if i >= secs:
            return True
        log(f"waiting for the Mac to be idle {secs} s (idle {i:.0f} s)")
        time.sleep(max(5, secs - i))
    return False


def front_bundle():
    o = subprocess.run(["lsappinfo", "info", "-only", "bundleid", subprocess.run(["lsappinfo", "front"], capture_output=True, text=True).stdout.strip()],
                       capture_output=True, text=True).stdout
    # "CFBundleIdentifier"="com.googlecode.iterm2"
    return o.split("=", 1)[1].strip().strip('"') if "=" in o else None


def restore_front(bid):
    if bid and bid != front_bundle():
        subprocess.run(["open", "-b", bid], capture_output=True)


def osa(lines, *argv, timeout=20):
    args = ["osascript"]
    for l in lines:
        args += ["-e", l]
    p = subprocess.run(args + list(argv), capture_output=True, text=True, timeout=timeout)
    return p.returncode, p.stdout.strip(), p.stderr.strip()


FIND = ['on run argv', 'tell application id "com.googlecode.iterm2"',
        'repeat with w in windows', 'repeat with t in tabs of w', 'repeat with s in sessions of t',
        'if (id of s) is (item 1 of argv) then']
FIND_END = ['end if', 'end repeat', 'end repeat', 'end repeat', 'end tell', 'return "none"', 'end run']


def open_window(log=print, restore=True):
    """A new iTerm window with the default profile: (unique id, tty). Restores the front app at once. Waits first for
    the Mac to be idle TTY_IDLE_SECS (600 by the lead's rule of 03:37)."""
    if not wait_idle(int(os.environ.get("TTY_IDLE_SECS", "600")), log):
        raise RuntimeError("the Mac was not idle")
    front = front_bundle()
    code, out, err = osa(['tell application id "com.googlecode.iterm2"', 'set w to (create window with default profile)',
                          'tell current session of w to return (id) & " " & (tty)', 'end tell'])
    if code != 0 or " " not in out:
        raise RuntimeError(f"could not open a test window: {err}")
    uid, tty = out.split(" ", 1)
    OPENED.append(uid)
    if restore:
        time.sleep(0.3)
        restore_front(front)
    log(f"test window {uid} on {tty}; front before {front}, now {front_bundle()}")
    return uid, tty, front


def write(uid, text, newline=True):
    """Setup writes only (starting programs in the test window), by unique id."""
    code, out, err = osa(FIND + ['tell s to write text (item 2 of argv) newline ((item 3 of argv) is "1")', 'return "sent"'] + FIND_END,
                         uid, text, "1" if newline else "0")
    return out == "sent"


def contents(uid):
    _, out, _ = osa(FIND + ['return contents of s'] + FIND_END, uid)
    return out


def close(uid, front=None):
    osa(FIND + ['close w', 'return "closed"'] + FIND_END, uid)
    if uid in OPENED:
        OPENED.remove(uid)
    time.sleep(0.3)
    restore_front(front)


def close_all(front=None):
    for uid in list(OPENED):
        close(uid, front)


def agents(config=None):
    env = dict(ENV)
    if config:
        env["CLAUDE_CONFIG_DIR"] = str(config)
    p = subprocess.run(["claude", "agents", "--json", "--all"], env=env, capture_output=True, text=True, timeout=30)
    try:
        return json.loads(p.stdout)
    except Exception:  # noqa: BLE001
        return []


def tty_of(pid):
    return subprocess.run(["ps", "-o", "tty=", "-p", str(pid)], capture_output=True, text=True).stdout.strip()


def wait_for(cond, secs, step=0.3):
    end = time.monotonic() + secs
    while time.monotonic() < end:
        v = cond()
        if v:
            return v
        time.sleep(step)
    return None


def start_claude(uid, tty, cwd, log, extra="", config=None, model="haiku"):
    """Starts a Haiku `claude` in the test window, outside the owner's settings (--setting-sources local), with a
    plain editor (vi) so Ctrl+G never opens an app; returns its row from `claude agents`."""
    cfg = f"CLAUDE_CONFIG_DIR={config} " if config else "env -u CLAUDE_CONFIG_DIR "
    cmd = f"cd {cwd} && EDITOR=vi VISUAL=vi {cfg}claude --setting-sources local --model {model} {extra}".rstrip()
    write(uid, cmd, True)
    short = tty.replace("/dev/", "")
    row = wait_for(lambda: next((a for a in agents(config) if a.get("kind") == "interactive" and a.get("pid")
                                 and tty_of(a["pid"]) == short), None), 45, 1.0)
    if row:
        log(f"test claude pid {row['pid']} session {row['sessionId']}")
    return row


def transcript(sid, config=None):
    base = pathlib.Path(config) if config else pathlib.Path.home() / ".claude"
    hits = glob.glob(str(base / "projects" / "*" / f"{sid}.jsonl"))
    return pathlib.Path(hits[0]) if hits else None


def entries(path):
    out = []
    if not path or not path.exists():
        return out
    for line in path.read_text(errors="replace").splitlines():
        try:
            out.append(json.loads(line))
        except Exception:  # noqa: BLE001
            pass
    return out


def user_prompts(path):
    res = []
    for e in entries(path):
        if e.get("type") != "user" or e.get("isMeta"):
            continue
        c = e.get("message", {}).get("content")
        if isinstance(c, str):
            res.append((c, 0))
        elif isinstance(c, list):
            if any(b.get("type") == "tool_result" for b in c if isinstance(b, dict)):
                continue
            text = "\n".join(b.get("text", "") for b in c if isinstance(b, dict) and b.get("type") == "text")
            imgs = sum(1 for b in c if isinstance(b, dict) and b.get("type") == "image")
            res.append((text, imgs))
    return res


def assistant_texts(path):
    res = []
    for e in entries(path):
        if e.get("type") != "assistant":
            continue
        for b in e.get("message", {}).get("content", []) or []:
            if isinstance(b, dict) and b.get("type") == "text":
                res.append(b.get("text", ""))
    return res
