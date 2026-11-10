"""Ferry Code C3, the Mac half on its own: Ferry Host's terminal channel (PhoneTerminal through CodeService.openTerminal,
the path a phone's codeTermOpen reaches) on a real Haiku background session, driven by the C3 test hooks.

Needs the Debug Ferry Host running with FERRY_TEST_HOOKS=1 (spikes/code-c1/host.sh). Witnesses are independent of
Ferry: the session's transcript, `claude agents --json --all`, and pyte drawing the bytes Ferry Host streamed.

Run: uv run --with pyte python -I spikes/code-c3/mac_term.py
"""
import base64
import json
import os
import pathlib
import re
import subprocess
import time

import pyte

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
OUT = HERE / "out" / "mac"
OUT.mkdir(parents=True, exist_ok=True)
HOME = pathlib.Path.home()
WS = HOME / "Desktop/.ferry-c3"
CONFIG = HOME / ".claude-humain"
SUPPORT = HOME / "Library/Application Support/Ferry Host"
TERMFILE = SUPPORT / "test-code-term.bin"
HOSTLOG = HOME / "Library/Logs/Ferry Host.log"
HOSTCTL = ROOT / "build/hostctl"
T0 = time.monotonic()
LOG = open(OUT / "events.log", "w")
RESULT = {"checks": {}}


def log(msg):
    line = f"{time.monotonic() - T0:7.2f}s  {msg}"
    LOG.write(line + "\n")
    LOG.flush()
    print(line, flush=True)


def check(name, ok, detail=""):
    RESULT["checks"][name] = {"ok": bool(ok), "detail": str(detail)[:500]}
    log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:200]}")


def env():
    e = {k: v for k, v in os.environ.items()
         if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}
    e["CLAUDE_CONFIG_DIR"] = str(CONFIG)
    return e


def agents():
    q = subprocess.run(["claude", "agents", "--json", "--all"], env=env(), capture_output=True, text=True, timeout=30)
    try:
        return json.loads(q.stdout)
    except Exception:  # noqa: BLE001
        return []


def hook(cmd):
    subprocess.run([str(HOSTCTL), cmd], check=True, capture_output=True)
    log(f"HOOK {cmd[:120]}")


class Screen(pyte.Screen):
    def report_device_status(self, *a, **k):
        return None


def render(cols, rows, sizes):
    """Draws everything Ferry Host streamed, resizing where the test resized."""
    data = TERMFILE.read_bytes() if TERMFILE.exists() else b""
    s = Screen(cols, rows)
    st = pyte.ByteStream(s)
    off = 0
    for at, (c, r) in sizes:
        st.feed(data[off:at])
        off = at
        s.resize(r, c)
    st.feed(data[off:])
    return "\n".join(l.rstrip() for l in s.display), len(data)


def prompts(sid):
    hits = list((CONFIG / "projects").glob(f"*/{sid}.jsonl")) or list((HOME / ".claude/projects").glob(f"*/{sid}.jsonl"))
    out = []
    if not hits:
        return out
    for line in hits[0].read_text().splitlines():
        try:
            d = json.loads(line)
        except Exception:  # noqa: BLE001
            continue
        if d.get("type") == "user" and not d.get("isMeta") and isinstance((d.get("message") or {}).get("content"), str):
            out.append(d["message"]["content"])
        if d.get("type") == "attachment" and (d.get("attachment") or {}).get("type") == "queued_command":
            out.append(d["attachment"].get("prompt"))
    return out


def main():
    WS.mkdir(parents=True, exist_ok=True)
    mark = HOSTLOG.stat().st_size
    p = subprocess.run(["claude", "--bg", "--setting-sources", "local", "--permission-mode", "auto", "--model", "haiku",
                        "--name", "ferry-c3-mac", "Reply with the single word ready."],
                       cwd=WS, env=env(), capture_output=True, text=True, timeout=60, stdin=subprocess.DEVNULL)
    m = re.search(r"backgrounded\s*[·•]\s*([0-9a-f]{8})", p.stdout + p.stderr)
    short = m and m.group(1)
    sid = None
    for _ in range(60):
        a = next((x for x in agents() if x.get("id") == short), None)
        if a:
            sid = a.get("sessionId")
            if a.get("status") == "idle":
                break
        time.sleep(1)
    log(f"session {sid} bg {short}")
    RESULT["session"] = {"sessionID": sid, "backgroundID": short}
    try:
        ref = {"account": "~/.claude-humain", "sessionID": sid}
        hook("code-term-open:" + json.dumps({"session": ref, "size": {"cols": 60, "rows": 30}}, separators=(",", ":")))
        time.sleep(5)
        text, n = render(60, 30, [])
        (OUT / "screen-open.txt").write_text(text)
        check("attach streams the session at 60 columns", n > 1000 and "❯" in text and "ready" in text, f"{n} bytes")
        # Keys: the prompt as one bracketed paste, then Enter, as the phone's keyboard sends a long text.
        word = "mango"
        hook("code-term-input:" + base64.b64encode(f"\x1b[200~Reply with the single word {word}.\x1b[201~".encode()).decode())
        time.sleep(0.6)
        hook("code-term-input:" + base64.b64encode(b"\r").decode())
        ok = False
        for _ in range(40):
            time.sleep(0.5)
            if f"Reply with the single word {word}." in prompts(sid):
                ok = True
                break
        ps = prompts(sid)
        check("the typed prompt is in the transcript once", ok and ps.count(f"Reply with the single word {word}.") == 1, ps)
        time.sleep(6)
        size_before = TERMFILE.stat().st_size
        hook("code-term-resize:100x24")
        time.sleep(3)
        text, n = render(60, 30, [(size_before, (100, 24))])
        (OUT / "screen-resized.txt").write_text(text)
        wide = max((len(l) for l in text.splitlines()), default=0)
        check("a resize redraws at 100 columns", wide > 60 and word in text.lower(), f"widest line {wide}")
        hook("code-term-close")
        time.sleep(2.5)
        a = next((x for x in agents() if x.get("id") == short), None)
        check("closing detaches and the session stays alive", a and a.get("state") not in ("stopped", "failed") and a.get("pid"),
              a and {k: a.get(k) for k in ("state", "status", "pid")})
        logtext = HOSTLOG.read_bytes()[mark:].decode("utf-8", "replace")
        check("the host log shows open and detach", "code term 9000 open" in logtext and "code term 9000 detached" in logtext,
              [l for l in logtext.splitlines() if "code term" in l or "code-term" in l][-6:])
    finally:
        if short:
            s = subprocess.run(["claude", "stop", short], env=env(), capture_output=True, text=True, timeout=30)
            r = subprocess.run(["claude", "rm", short], env=env(), capture_output=True, text=True, timeout=30)
            log(f"CLEANUP stop={s.returncode} rm={r.returncode}")
        RESULT["passed"] = all(c["ok"] for c in RESULT["checks"].values()) and bool(RESULT["checks"])
        (OUT / "result.json").write_text(json.dumps(RESULT, indent=2))
        log(f"RESULT {'PASS' if RESULT['passed'] else 'FAIL'}")


if __name__ == "__main__":
    main()
