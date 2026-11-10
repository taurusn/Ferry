"""Spike S8, part 2: start a background session the way Ferry Host would (no terminal: pipes only,
a clean environment, the account's CLAUDE_CONFIG_DIR, permissions skipped), per account, in a
folder under ~/Desktop and in an untrusted folder outside the home folder.

Hatim's hooks stay off (--settings '{"disableAllHooks": true}') while his user settings, which
hold the skip acceptance, still load. Haiku, a one-word prompt. Every session started here is
stopped and removed at the end.

Run: python3 -I spikes/code-s8/run_bg.py <untrusted-dir>                 (all four cases)
     python3 -I spikes/code-s8/run_bg.py --one <Account> <folder> <tag>   (one case)
Writes spikes/code-s8/out/bg.json (or bg-<tag>.json) and prints a row per case.
"""
import json
import os
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
WORK = HERE / "work"
WORK.mkdir(exist_ok=True)
HOME = pathlib.Path.home()
ACCOUNTS = {"Personal": HOME / ".claude-personal", "HUMAIN": HOME / ".claude-humain"}
if sys.argv[1] == "--one":
    CASES = [(sys.argv[2], pathlib.Path(sys.argv[3]))]
    TAG = "-" + sys.argv[4]
else:
    UNTRUSTED = pathlib.Path(sys.argv[1])
    UNTRUSTED.mkdir(parents=True, exist_ok=True)
    CASES = [(a, f) for a in ACCOUNTS for f in (WORK, UNTRUSTED)]
    TAG = ""
CLAUDE = "/Users/hatim/.local/bin/claude"


def env_for(config):
    env = {k: v for k, v in os.environ.items()
           if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}
    env["CLAUDE_CONFIG_DIR"] = str(config)
    return env


def run(argv, env, cwd, timeout=60):
    t = time.monotonic()
    p = subprocess.run(argv, env=env, cwd=cwd, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=timeout)
    return p.returncode, p.stdout.strip(), p.stderr.strip(), round(time.monotonic() - t, 2)


def agents(env, cwd):
    code, out, err, _ = run([CLAUDE, "agents", "--json", "--all"], env, cwd)
    try:
        return json.loads(out)
    except Exception:  # noqa: BLE001
        return {"unparsed": out[:400], "err": err[:400]}


def transcript_mode(config, session_id):
    hits = list((config / "projects").glob(f"*/{session_id}.jsonl"))
    if not hits:
        return None, None
    modes, last_text = [], None
    for line in hits[0].read_text().splitlines():
        try:
            d = json.loads(line)
        except Exception:  # noqa: BLE001
            continue
        if isinstance(d.get("permissionMode"), str):
            modes.append(d["permissionMode"])
        if d.get("type") == "assistant":
            for c in (d.get("message") or {}).get("content") or []:
                if isinstance(c, dict) and c.get("type") == "text":
                    last_text = c["text"][:80]
    return sorted(set(modes)), last_text


results = []
for account, cwd in CASES:
    config = ACCOUNTS[account]
    label = str(cwd)
    if True:
        env = env_for(config)
        argv = [CLAUDE, "--bg", "--model", "haiku", "--dangerously-skip-permissions",
                "--settings", json.dumps({"disableAllHooks": True}),
                "--name", f"ferry-s8-{account.lower()}", "Reply with the single word ready."]
        code, out, err, secs = run(argv, env, cwd)
        row = {"account": account, "folder": label, "exit": code, "seconds": secs, "stdout": out[:300], "stderr": err[:300]}
        sid = None
        listed = agents(env, cwd)
        if isinstance(listed, list):
            mine = [a for a in listed if (a.get("name") or "").startswith(f"ferry-s8-{account.lower()}") and a.get("cwd") == str(cwd)]
            if mine:
                a = mine[-1]
                sid = a.get("sessionId")
                row["agent"] = {k: a.get(k) for k in ("id", "sessionId", "kind", "status", "state", "waitingFor", "name", "cwd")}
                for _ in range(40):
                    time.sleep(1.5)
                    listed = agents(env, cwd)
                    cur = [x for x in listed if isinstance(listed, list) and x.get("sessionId") == sid] if isinstance(listed, list) else []
                    if cur and (cur[0].get("status") in ("idle", "waiting") or cur[0].get("state") in ("completed", "done", "idle", "failed")):
                        row["agent_after"] = {k: cur[0].get(k) for k in ("status", "state", "waitingFor")}
                        break
                row["transcript_modes"], row["reply"] = transcript_mode(config, sid)
                short = a.get("id") or sid
                row["stop"] = run([CLAUDE, "stop", short], env, cwd)[:3]
                row["rm"] = run([CLAUDE, "rm", short], env, cwd)[:3]
        results.append(row)
        print(json.dumps(row)[:900], flush=True)

(HERE / "out").mkdir(exist_ok=True)
(HERE / "out" / f"bg{TAG}.json").write_text(json.dumps(results, indent=2))
