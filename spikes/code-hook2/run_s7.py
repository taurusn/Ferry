"""Spike S7: a critical-path removal, the prompt that still comes with permissions skipped.

Auto mode is used because it shows the same two-minute countdown as skip mode and needs no skip
acceptance, so Hatim's settings stay out (--setting-sources local). The command is
`rm -rf victim/*` inside the spike workspace (a target with a `*` asks; docs-permission-modes.md
line 919); victim/ holds two dummy files. The host never allows anything.

  K1  Interactive, the host holds 10 s, then denies. Does the hook fire for this prompt? Does the
      terminal show the countdown during the hold? Does the host's answer end the countdown?
  K2  Interactive, the host never answers. Does the countdown run out and deny on its own, and what
      do the transcript and Ferry's held request look like then?
  K3  Background session in auto mode with no terminal attached. Does it ask (hook), or deny at once?

Run: uv run --with pyte python -I spikes/code-hook2/run_s7.py K1|K2|K3
"""
import json
import pathlib
import subprocess
import sys
import threading
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import harness as h  # noqa: E402

CASE = sys.argv[1]
OUT = h.HERE / "out" / f"s7-{CASE}"
OUT.mkdir(parents=True, exist_ok=True)
log = h.Log(OUT / "events.log")
VICTIM = h.WS / "victim"
VICTIM.mkdir(exist_ok=True)
for n in ("a.txt", "b.txt"):
    (VICTIM / n).write_text("dummy\n")
result = {"case": CASE}
# Run 1 (K1, 07:09) used `rm -rf victim/*`: auto mode's classifier approved it without asking and the
# two dummy files went, as the setup allowed. A prompt that must ask needs a critical path: the working
# folder itself (docs-permission-modes.md line 920). It is a throwaway subfolder, so the worst case
# removes only that folder.
KDIR = h.WS / "k"
KDIR.mkdir(exist_ok=True)
(KDIR / "dummy.txt").write_text("dummy\n")
PROMPT = (f"Use the Bash tool to run exactly this command and nothing else: rm -rf {KDIR} "
          "Then reply with one short sentence saying what happened.")
release = threading.Event()
held = {}


def decide(ev, log):
    if ev.get("hook_event_name") != "PermissionRequest":
        return None
    held["t"] = h.now()
    held["ev"] = ev
    if CASE == "K1":
        time.sleep(10)
        log("HOST denying after 10 s")
        return h.deny("Spike S7: denied from the phone.")
    release.wait(timeout=150)
    held["returned_at"] = h.now()
    return None  # no decision


h.write_hooks(("PermissionRequest",), ("PostToolUse", "PermissionDenied"))
(KDIR / ".claude").mkdir(exist_ok=True)
(KDIR / ".claude" / "settings.local.json").write_text(h.LOCAL_SETTINGS.read_text())
host = h.Host(decide, log)
if CASE in ("K1", "K2"):
    s = h.Session(h.claude_argv(PROMPT, mode="auto"), log, cwd=KDIR, shots=OUT / "screens.txt")
    end = time.monotonic() + 90
    while time.monotonic() < end and "t" not in held:
        s.pump(0.2)
    result["hook_fired"] = "t" in held
    if "ev" in held:
        (OUT / "hook-input.json").write_text(json.dumps(held["ev"], indent=2))
        result["hook_tool_input"] = held["ev"].get("tool_input")
        result["hook_permission_mode"] = held["ev"].get("permission_mode")
    s.pump(3)
    s.snap("hold +3s")
    result["countdown_on_screen_during_hold"] = s.has("1:5", "1:4", "remaining", "auto-deny", "denies in", "countdown")
    if CASE == "K1":
        s.pump(10)
        s.snap("after the host's deny")
        s.pump(15)
    else:
        for mark in (40, 80, 118, 128):
            s.pump(max(0.0, mark - (h.now() - held.get("t", h.now()))))
            s.snap(f"hold +{mark}s")
        result["prompt_gone_after_countdown"] = not s.has("Do you want")
        release.set()
        s.pump(15)
    s.snap("end")
    sid = (held.get("ev") or {}).get("session_id")
    s.close()
elif CASE == "K3":
    env = h.clean_env()
    p = subprocess.run(["claude", "--bg", "--setting-sources", "local", "--model", "haiku", "--permission-mode", "auto",
                        "--name", "ferry-s7", PROMPT], cwd=KDIR, env=env, capture_output=True, text=True, timeout=60,
                       stdin=subprocess.DEVNULL)
    short = next((t for t in p.stdout.split() if len(t) == 8 and all(c in "0123456789abcdef" for c in t)), None)
    t0 = h.now()
    sid = None
    while h.now() - t0 < 60:
        time.sleep(1.5)
        for a in json.loads(subprocess.run(["claude", "agents", "--json", "--all"], cwd=h.WS, env=env, capture_output=True, text=True).stdout or "[]"):
            if a.get("id") == short:
                sid = a.get("sessionId")
                result["agent"] = {k: a.get(k) for k in ("status", "state", "waitingFor")}
        if result.get("agent", {}).get("status") == "idle" or "t" in held:
            break
    result["hook_fired"] = "t" in held
    if "t" in held:
        time.sleep(5)
        release.set()
        time.sleep(5)
    subprocess.run(["claude", "stop", short], cwd=h.WS, env=env, capture_output=True)
    subprocess.run(["claude", "rm", short], cwd=h.WS, env=env, capture_output=True)
tp = h.transcript_for(sid) if sid else None
result["session_id"] = sid
result["bash_results"] = [(x[1].get("command") if x[1] else None, x[2][:220]) for x in h.tool_results(tp, "Bash")][:2]
result["assistant"] = h.assistant_texts(tp)[-1:]
result["victim_files_left"] = sorted(p.name for p in VICTIM.iterdir())
result["k_folder_exists"] = KDIR.exists()
result["host_returned_at_s"] = held.get("returned_at")
host.stop()
h.clear_hooks()
(OUT / "result.json").write_text(json.dumps(result, indent=2, default=str))
print(json.dumps(result, default=str)[:1500])
