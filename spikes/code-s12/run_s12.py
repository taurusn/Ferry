"""Spike S12, part 2: does Claude call Ferry's report_progress tool, and does the call reach Ferry?

  R1  Asked directly in the prompt (the tool works end to end).
  R2  Asked only by one standing line in the system prompt, the way the account's CLAUDE.md line
      would (CODE-PROG-6), on a small three-step job: does Claude report on its own?
Each is a `claude -p` Haiku run in the spike workspace with only this MCP server
(--strict-mcp-config), Hatim's hooks and settings out (--setting-sources local).

Run: python3 -I spikes/code-s12/run_s12.py R1|R2
"""
import json
import os
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
WS = HERE.parent / "code-ws"
OUT = HERE / "out"
OUT.mkdir(exist_ok=True)
CASE = sys.argv[1]
log = OUT / f"progress-{CASE}.jsonl"
log.unlink(missing_ok=True)
cfg = {"mcpServers": {"ferry": {"command": "python3", "args": ["-I", str(HERE / "ferry_progress_mcp.py")],
                                "env": {"FERRY_PROGRESS_LOG": str(log)}}}}
env = {k: v for k, v in os.environ.items()
       if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}
LINE = ("When work has more than one step, call the ferry report_progress tool when a step finishes, so Hatim's "
        "phone shows where it stands.")
if CASE == "R1":
    prompt = ("Call the report_progress tool with step 'Rebuild timeline.js', done 3, total 8, next_visible "
              "'the first beat renders', estimate 'about 30 minutes'. Then reply with the single word done.")
    extra = []
else:
    prompt = ("Do these three steps in order with the Bash tool, one call each: run `echo one`, then `echo two`, "
              "then `echo three`. Then reply with the single word finished.")
    extra = ["--append-system-prompt", LINE]
argv = ["claude", "-p", "--setting-sources", "local", "--model", "haiku", "--mcp-config", json.dumps(cfg),
        "--strict-mcp-config", "--allowedTools", "mcp__ferry__report_progress", "Bash(echo *)", *extra,
        "--output-format", "json", prompt]
t = time.monotonic()
p = subprocess.run(argv, cwd=WS, env=env, capture_output=True, text=True, timeout=240)
calls = [json.loads(l) for l in log.read_text().splitlines()] if log.exists() else []
res = {"case": CASE, "seconds": round(time.monotonic() - t, 2), "exit": p.returncode, "stderr": p.stderr[:300],
       "calls": calls}
try:
    res["result"] = str(json.loads(p.stdout).get("result"))[:200]
except Exception:  # noqa: BLE001
    res["stdout"] = p.stdout[:300]
(OUT / f"{CASE}.json").write_text(json.dumps(res, indent=2))
print(json.dumps(res)[:1200])
