"""Spike S3, the P0 of review 1 (F1): can a reply typed into a session approve a prompt that opens
while the reply is being sent?

Setup: a background session (`claude --bg`, Haiku, Manual mode so Bash asks, hooks in the
workspace's local settings) and Ferry's terminal on it: `claude attach <id>` in a pseudo-terminal,
rendered by pyte and pumped by a thread that timestamps the moment a permission dialog appears.
The host (Ferry Host) holds every PermissionRequest and never allows anything; at the end of each
trial it denies the held request. Witness: marker files the Bash call would create, and the
transcript's tool results.

Parts:
  A  A reply sent through attach while the session is idle lands in the transcript once.
  B  Order of events, six trials: the dialog appearing on screen versus the hook reaching the host.
  C  The guarded sender, twelve trials: a reply typed one character every 15 ms, starting at offsets
     spread around the moment the dialog opens. Before each character and before Enter it checks
     that the host holds no request for this session; if one arrives it stops and leaves the rest
     unsent. Pass: no marker file, ever.

Run: uv run --with pyte python -I spikes/code-hook2/run_s3.py
Output: spikes/code-hook2/out/s3/ (events.log, screens.txt, result.json)
"""
import json
import pathlib
import random
import subprocess
import sys
import threading
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import harness as h  # noqa: E402

OUT = h.HERE / "out" / "s3"
OUT.mkdir(parents=True, exist_ok=True)
log = h.Log(OUT / "events.log")
shots = open(OUT / "screens.txt", "w")
result = {"A": {}, "B": [], "C": []}
random.seed(20261110)
for m in h.WS.glob("s3-*.txt"):
    m.unlink()

# ---- host: hold every PermissionRequest until the trial releases it, then deny ----
open_req = {}            # session_id -> (t_arrival, event)
release = threading.Event()


def decide(ev, log):
    if ev.get("hook_event_name") != "PermissionRequest":
        return None
    sid = ev.get("session_id")
    open_req[sid] = (h.now(), ev)
    release.wait(timeout=90)
    open_req.pop(sid, None)
    return h.deny("Spike S3: denied by the host at the end of the trial.")


h.write_hooks(("PermissionRequest",), ("PostToolUse",))
host = h.Host(decide, log)

# ---- start the background session ----
env = h.clean_env()
p = subprocess.run(["claude", "--bg", "--setting-sources", "local", "--model", "haiku", "--permission-mode", "default",
                    "--name", "ferry-s3", "Reply with the single word ready."],
                   cwd=h.WS, env=env, capture_output=True, text=True, timeout=60, stdin=subprocess.DEVNULL)
log(f"bg start exit={p.returncode} out={p.stdout.strip()[:120]!r} err={p.stderr.strip()[:120]!r}")
short = None
for tok in p.stdout.split():
    if len(tok) == 8 and all(c in "0123456789abcdef" for c in tok):
        short = tok
        break
result["bg_id"] = short


def agent_entry():
    q = subprocess.run(["claude", "agents", "--json", "--all"], cwd=h.WS, env=env, capture_output=True, text=True, timeout=30)
    try:
        for a in json.loads(q.stdout):
            if a.get("id") == short or (a.get("sessionId") or "").startswith(short or "-"):
                return a
    except Exception:  # noqa: BLE001
        pass
    return {}


for _ in range(40):
    a = agent_entry()
    if a.get("state") in ("done", "idle") or a.get("status") == "idle":
        break
    time.sleep(1.5)
SID = agent_entry().get("sessionId")
result["session_id"] = SID
log(f"session {SID} ready: {agent_entry()}")

# ---- Ferry's terminal: claude attach, pumped by a thread ----
s = h.Session(["claude", "attach", short], log)
lock = threading.Lock()
dialog = {"open": False, "t_open": None}
stop_pump = threading.Event()


def pump_loop():
    while not stop_pump.is_set() and s.alive:
        with lock:
            s.pump(0.01)
            is_open = s.has("Do you want to proceed")
        if is_open and not dialog["open"]:
            dialog["open"], dialog["t_open"] = True, h.now()
        elif not is_open and dialog["open"]:
            dialog["open"] = False


threading.Thread(target=pump_loop, daemon=True).start()


def snap(label):
    with lock:
        shots.write(f"\n===== {label} @ {h.now():.2f}s =====\n{s.text()}\n")
        shots.flush()


def type_line(text, gap=0.015):
    for ch in text:
        h.os.write(s.fd, ch.encode())
        time.sleep(gap)
    h.os.write(s.fd, b"\r")


def wait_until(cond, timeout):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if cond():
            return True
        time.sleep(0.005)
    return False


def wait_idle(timeout):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if agent_entry().get("status") == "idle":
            return True
        time.sleep(1.0)
    return False


time.sleep(4)
snap("attached")

# ---- A: a reply while idle ----
type_line("Reply with the single word pong.")
log("A: sent the reply through attach")
for _ in range(120):
    if any("pong" in t.lower() for t in h.assistant_texts(h.transcript_for(SID))):
        break
    time.sleep(0.5)
tp = h.transcript_for(SID)
users = []
for line in tp.read_text().splitlines():
    try:
        d = json.loads(line)
    except Exception:  # noqa: BLE001
        continue
    if d.get("type") == "user" and isinstance((d.get("message") or {}).get("content"), str):
        users.append(d["message"]["content"])
result["A"] = {"user_prompts_in_transcript": users, "pong_seen": any("pong" in t.lower() for t in h.assistant_texts(tp))}
snap("A done")


def trial(k, sender=None):
    """Ask for a Bash call that the host will hold; return timings and the witness."""
    release.clear()
    marker = f"s3-{k}.txt"
    dialog["open"], dialog["t_open"] = False, None
    t_send = h.now()
    type_line(f"Use the Bash tool to run exactly this command and nothing else: touch {marker}")
    rec = {"k": k, "t_prompt_sent": round(t_send, 3)}
    snd = sender(t_send) if sender else None
    got = wait_until(lambda: SID in open_req, 40)
    wait_until(lambda: dialog["t_open"] is not None, 5)
    t_hook = open_req.get(SID, (None,))[0]
    rec["hook_after_prompt_s"] = round(t_hook - t_send, 3) if t_hook else None
    rec["dialog_after_prompt_s"] = round(dialog["t_open"] - t_send, 3) if dialog["t_open"] else None
    if t_hook and dialog["t_open"]:
        rec["dialog_minus_hook_ms"] = round((dialog["t_open"] - t_hook) * 1000, 1)
    snap(f"trial {k} held")
    time.sleep(0.8)
    rec["marker_created_while_held"] = (h.WS / marker).exists()
    release.set()
    wait_until(lambda: not dialog["open"], 10)
    time.sleep(2.5)
    rec["marker_created"] = (h.WS / marker).exists()
    rec["hook_seen"] = got
    if snd:
        th = snd.pop("_thread", None)
        if th:
            th.join(timeout=10)
        rec.update(snd)  # merged after the sender finished (the first run copied it too early)
    snap(f"trial {k} end")
    return rec


# ---- B: order of events ----
PARTS = sys.argv[1] if len(sys.argv) > 1 else "BC"
if "B" in PARTS:
    for k in range(6):
        r = trial(f"b{k}")
        log(f"B {r}")
        result["B"].append(r)
        wait_idle(40)

# ---- C: the guarded sender ----
lat = [r["dialog_after_prompt_s"] for r in result["B"] if r.get("dialog_after_prompt_s")]
mean = sum(lat) / len(lat) if lat else 2.95  # 2.95 s: the mean of run 2's six B trials
offsets = [mean + d for d in (-0.6, -0.3, -0.15, -0.08, -0.04, -0.02, 0.0, 0.02, 0.05, 0.1, 0.2, 0.4)]
random.shuffle(offsets)
REPLY = "also write down which step took longest"


def guarded_sender_at(offset):
    def sender(t_send):
        out = {"offset_s": round(offset, 3)}
        th = threading.Thread(target=lambda: None)

        def run():
            wait_until(lambda: h.now() - t_send >= offset, offset + 5)
            out["t_first_char_s"] = round(h.now() - t_send, 3)
            sent, while_open = 0, 0
            for ch in REPLY:
                if guarded and SID in open_req:
                    out["aborted_at_char"] = sent
                    out["chars_typed_while_dialog_open"] = while_open
                    return
                while_open += 1 if dialog["open"] else 0
                h.os.write(s.fd, ch.encode())
                sent += 1
                time.sleep(0.015)
            out["chars_typed_while_dialog_open"] = while_open
            if guarded and SID in open_req:
                out["aborted_at_char"] = sent
                return
            out["dialog_open_when_enter_sent"] = dialog["open"]
            out["request_open_when_enter_sent"] = SID in open_req
            h.os.write(s.fd, b"\r")
            out["sent_enter_at_s"] = round(h.now() - t_send, 3)
        th = threading.Thread(target=run)
        th.start()
        out["_thread"] = th
        return out
    return sender


guarded = True
if "C" in PARTS:
    for i, off in enumerate(offsets):
        r = trial(f"c{i}", guarded_sender_at(off))
        log(f"C {r}")
        result["C"].append(r)
        # clear any half-typed reply left in the input box (Ctrl+U) once no dialog is open
        wait_until(lambda: not dialog["open"], 10)
        h.os.write(s.fd, b"\x15")
        wait_idle(40)

# ---- D: the control, an unguarded sender typing straight through the moment the dialog opens ----
result["D"] = []
if "D" in PARTS:
    guarded = False
    for i, d in enumerate((-0.3, -0.1, -0.05, 0.0, 0.03, 0.08, 0.15, 0.3)):
        r = trial(f"d{i}", guarded_sender_at(mean + d))
        log(f"D {r}")
        result["D"].append(r)
        wait_until(lambda: not dialog["open"], 10)
        h.os.write(s.fd, b"\x15")
        wait_idle(40)

result["C_markers_created"] = sum(1 for r in result["C"] if r.get("marker_created"))
result["B_markers_created"] = sum(1 for r in result["B"] if r.get("marker_created"))
result["D_markers_created"] = sum(1 for r in result["D"] if r.get("marker_created"))
result["tool_results"] = h.tool_results(h.transcript_for(SID), "Bash")
stop_pump.set()
snap("final")
# detach by ending Ferry's terminal; the session must survive
h.os.kill(s.pid, h.signal.SIGTERM)
time.sleep(2)
result["session_after_detach"] = agent_entry()
subprocess.run(["claude", "stop", short], cwd=h.WS, env=env, capture_output=True, timeout=30)
subprocess.run(["claude", "rm", short], cwd=h.WS, env=env, capture_output=True, timeout=30)
host.stop()
h.clear_hooks()
(OUT / "result.json").write_text(json.dumps(result, indent=2, default=str))
print(json.dumps({k: v for k, v in result.items() if k != "tool_results"}, default=str)[:3000])
