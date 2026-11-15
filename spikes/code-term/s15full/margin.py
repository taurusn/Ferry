"""S15-full: how long before Claude Code draws its permission dialog does Ferry's hook arrive, on today's Claude Code?
(Spike S3 part B measured 64.6 to 70 ms on 2.1.322 through `claude attach`; the iTerm race's poller read 19 to 72 ms on
2.1.325, an upper bound because each screen read takes 15 to 40 ms.) Here an interactive Haiku `claude` runs in a
pseudo-terminal this script owns (no iTerm, no window), its output stamped the moment "Do you want to proceed" appears,
and the hook (the prototype helper, this run's own socket) stamped as it arrives; same clock.
With "typeahead", each trial also pastes one short word at a random moment 0.4 to 2.4 s after the prompt, so the hold-back
Claude Code applies to a dialog while keys arrive (spike S3: up to 1.6 s) is measured against the time since that key.
Run: uv run --with pyte python -I spikes/code-term/s15full/margin.py [trials] [typeahead]"""
import json
import pathlib
import subprocess
import sys
import threading
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "code-hook2"))
import harness as h  # noqa: E402

WS = HERE.parent / "ws-margin"
OUT = HERE.parent / "out" / "full"
WS.mkdir(parents=True, exist_ok=True)
(WS / ".claude").mkdir(exist_ok=True)
SOCK = OUT / "margin.sock"
h.SOCK = SOCK
h.LOCAL_SETTINGS = WS / ".claude" / "settings.local.json"
trials = int(sys.argv[1]) if len(sys.argv) > 1 else 8
TYPEAHEAD = "typeahead" in sys.argv
import random  # noqa: E402
random.seed(20261115)
NAME = "typeahead" if TYPEAHEAD else "margin"
log = h.Log(OUT / f"{NAME}.log")
held, release = {}, threading.Event()


def decide(ev, log):
    if ev.get("hook_event_name") != "PermissionRequest":
        return None
    held["t"] = h.now()
    release.wait(timeout=60)
    return h.deny("S15-full margin: denied by the host.")


h.write_hooks(("PermissionRequest",), ())
host = h.Host(decide, log)
s = h.Session(["claude", "--setting-sources", "local", "--model", "haiku", "--permission-mode", "default"], log, cwd=WS)
s.pump(6)
rows = []
lock = threading.Lock()
seen = {"t": None}
stop = threading.Event()


def pump():
    while not stop.is_set() and s.alive:
        with lock:
            s.pump(0.002)
            if seen["t"] is None and s.has("Do you want to proceed"):
                seen["t"] = h.now()


threading.Thread(target=pump, daemon=True).start()
try:
    for k in range(trials):
        held.clear()
        release.clear()
        seen["t"] = None
        with lock:
            h.os.write(s.fd, f"\x1b[200~Use the Bash tool to run exactly this command and nothing else: touch m-{k}.txt\x1b[201~".encode())
        time.sleep(0.4)
        with lock:
            h.os.write(s.fd, b"\r")
        t_key = None
        if TYPEAHEAD:
            time.sleep(random.uniform(0.4, 2.4))
            with lock:
                h.os.write(s.fd, b"\x1b[200~ok\x1b[201~")
            t_key = h.now()
        end = time.monotonic() + 40
        while time.monotonic() < end and (seen["t"] is None or "t" not in held):
            time.sleep(0.002)
        r = {"k": k, "hook": held.get("t"), "dialog": seen["t"]}
        if r["hook"] and r["dialog"]:
            r["dialog_minus_hook_ms"] = round((r["dialog"] - r["hook"]) * 1000, 1)
        if t_key and r["hook"]:
            r["hook_minus_key_ms"] = round((r["hook"] - t_key) * 1000, 1)
        rows.append(r)
        log(f"TRIAL {r}")
        release.set()
        time.sleep(4)
        with lock:
            s.pump(0.5)
            if TYPEAHEAD:
                h.os.write(s.fd, b"\x05" + b"\x7f" * 8)
finally:
    stop.set()
    h.os.kill(s.pid, h.signal.SIGTERM)
    host.stop()
    h.clear_hooks()
m = [r["dialog_minus_hook_ms"] for r in rows if "dialog_minus_hook_ms" in r]
res = {"claude": subprocess.run(["claude", "--version"], capture_output=True, text=True).stdout.strip(), "trials": rows,
       "min_ms": min(m) if m else None, "max_ms": max(m) if m else None, "n": len(m)}
(OUT / f"{NAME}.json").write_text(json.dumps(res, indent=2))
print(json.dumps({k: v for k, v in res.items() if k != "trials"}))
