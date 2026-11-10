"""Spike S9: what Ferry Host's watching costs, and whether --chrome reaches background sessions.

  P  Polling cost: `claude agents --json --all` ten times per account; wall time and CPU per call
     (from the children's resource usage), and whether a call starts a background service.
  C  --chrome in the background: one HUMAIN `claude --bg --chrome` in the hidden Desktop folder
     HUMAIN already trusts, Hatim's hooks off, a one-word prompt. Read the session's recorded request
     shape for Chrome tool names. Chrome itself is not driven. Stopped and removed at the end.
(Attach posting a recap turn was answered in S3: it posts none.)

Run: python3 -I spikes/code-hook2/run_s9.py P|C
"""
import json
import pathlib
import resource
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import harness as h  # noqa: E402

OUT = h.HERE / "out" / "s9"
OUT.mkdir(parents=True, exist_ok=True)
HOME = pathlib.Path.home()
ACCOUNTS = {"Personal": HOME / ".claude-personal", "HUMAIN": HOME / ".claude-humain", "Default": None}
CASE = sys.argv[1]
result = {}
if CASE == "P":
    for account, config in ACCOUNTS.items():
        env = h.clean_env(config)
        walls, out0 = [], None
        r0 = resource.getrusage(resource.RUSAGE_CHILDREN)
        for i in range(10):
            t = time.perf_counter()
            p = subprocess.run(["claude", "agents", "--json", "--all"], cwd=HOME, env=env, capture_output=True, text=True, timeout=60)
            walls.append((time.perf_counter() - t) * 1000)
            if i == 0:
                out0 = (p.stdout[:200], p.stderr[:200])
        r1 = resource.getrusage(resource.RUSAGE_CHILDREN)
        cpu = ((r1.ru_utime - r0.ru_utime) + (r1.ru_stime - r0.ru_stime)) * 1000 / 10
        walls.sort()
        result[account] = {"wall_ms_p50": round(walls[4], 1), "wall_ms_max": round(walls[-1], 1),
                           "cpu_ms_per_call": round(cpu, 1), "first_call_stderr": out0[1],
                           "sessions_listed": len(json.loads(subprocess.run(["claude", "agents", "--json", "--all"], cwd=HOME, env=env, capture_output=True, text=True).stdout or "[]"))}
        print(account, result[account], flush=True)
elif CASE == "C":
    folder = HOME / "Desktop" / ".ferry-s8"
    env = h.clean_env(HOME / ".claude-humain")
    p = subprocess.run(["claude", "--bg", "--chrome", "--model", "haiku", "--dangerously-skip-permissions",
                        "--settings", json.dumps({"disableAllHooks": True}), "--name", "ferry-s9-chrome",
                        "Reply with the single word ready."], cwd=folder, env=env, capture_output=True, text=True,
                       timeout=60, stdin=subprocess.DEVNULL)
    short = next((t for t in p.stdout.split() if len(t) == 8 and all(c in "0123456789abcdef" for c in t)), None)
    result["start"] = {"exit": p.returncode, "short": short, "stderr": p.stderr[:200]}
    sid = None
    for _ in range(40):
        time.sleep(1.5)
        for a in json.loads(subprocess.run(["claude", "agents", "--json", "--all"], cwd=folder, env=env, capture_output=True, text=True).stdout or "[]"):
            if a.get("id") == short:
                sid = a.get("sessionId")
                result["agent"] = {k: a.get(k) for k in ("status", "state")}
        if result.get("agent", {}).get("status") == "idle":
            break
    tp = h.transcript_for(sid, HOME / ".claude-humain") if sid else None
    text = tp.read_text() if tp else ""
    result["transcript"] = str(tp)
    result["chrome_tool_mentions"] = text.count("claude-in-chrome")
    result["chrome_tool_names"] = sorted(set(__import__("re").findall(r"mcp__claude-in-chrome__[a-z_]+", text)))[:8]
    result["reply"] = h.assistant_texts(tp)[-1:] if tp else None
    if short:
        subprocess.run(["claude", "stop", short], cwd=folder, env=env, capture_output=True)
        subprocess.run(["claude", "rm", short], cwd=folder, env=env, capture_output=True)
    print(json.dumps(result)[:1500])
(OUT / f"{CASE}.json").write_text(json.dumps(result, indent=2))
