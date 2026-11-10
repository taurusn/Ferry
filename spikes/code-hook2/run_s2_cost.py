"""Spike S2, cost part: what Ferry's hooks cost a session (review r2 R2-2, R2-3; r3 R3-1).

  B   Microbenchmark: run the helper 200 times with a 2 KB hook payload, (a) host listening, async
      mode; (b) host listening, block mode with an empty reply; (c) no socket. Baseline: /usr/bin/true.
  A1  A real `claude -p` Haiku run making Bash calls, with async PostToolUse, TaskCreated,
      TaskCompleted, Stop and SessionStart hooks to the helper and the host listening. Do the async
      events arrive, and does the run show any hook error?
  M1  The same run with the hook command pointing at a helper that does not exist (a moved or deleted
      Ferry Host without the stable copy). What does the session record?

Run: uv run --with pyte python -I spikes/code-hook2/run_s2_cost.py B|A1|M1
"""
import json
import pathlib
import statistics
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import harness as h  # noqa: E402

CASE = sys.argv[1]
OUT = h.HERE / "out" / f"s2-{CASE}"
OUT.mkdir(parents=True, exist_ok=True)
log = h.Log(OUT / "events.log")
result = {"case": CASE}


def bench(argv, payload, n=200):
    times = []
    for _ in range(n):
        t = time.perf_counter()
        subprocess.run(argv, input=payload, capture_output=True)
        times.append((time.perf_counter() - t) * 1000)
    times.sort()
    return {"p50_ms": round(statistics.median(times), 2), "p95_ms": round(times[int(n * 0.95) - 1], 2), "max_ms": round(times[-1], 2)}


if CASE == "B":
    payload = json.dumps({"hook_event_name": "PostToolUse", "tool_name": "Bash", "tool_input": {"command": "x" * 1800}}).encode()
    result["baseline_true"] = bench(["/usr/bin/true"], payload)
    host = h.Host(lambda ev, log: None, lambda m: None)
    result["helper_async_host_up"] = bench([str(h.HELPER), str(h.SOCK), "async"], payload)
    result["helper_block_host_up_no_decision"] = bench([str(h.HELPER), str(h.SOCK), "block"], payload)
    host.stop()
    result["helper_no_socket"] = bench([str(h.HELPER), str(h.SOCK), "async"], payload)
    result["helper_no_socket_exit_codes"] = sorted({subprocess.run([str(h.HELPER), str(h.SOCK), "block"], input=payload, capture_output=True).returncode for _ in range(5)})
elif CASE in ("A1", "M1"):
    events = ("PostToolUse", "TaskCreated", "TaskCompleted", "Stop", "SessionStart")
    helper = h.HELPER if CASE == "A1" else h.HERE / "build" / "missing" / "ferry-hook"
    h.write_hooks((), events, helper=helper)
    host = h.Host(lambda ev, log: None, log) if CASE == "A1" else None
    prompt = ("Make a task list with two tasks named one and two using your task tools if you have them. Then run "
              "these three commands with the Bash tool, one call each: true, true, true. Mark both tasks done. "
              "Reply with the single word finished.")
    argv = ["claude", "-p", "--setting-sources", "local", "--model", "haiku", "--allowedTools", "Bash(true)",
            "--output-format", "json", prompt]
    t = time.monotonic()
    p = subprocess.run(argv, cwd=h.WS, env=h.clean_env(), capture_output=True, text=True, timeout=240)
    result["seconds"] = round(time.monotonic() - t, 2)
    result["exit"] = p.returncode
    try:
        out = json.loads(p.stdout)
        result["result_text"] = str(out.get("result"))[:120]
        sid = out.get("session_id")
    except Exception:  # noqa: BLE001
        result["stdout"] = p.stdout[:400]
        sid = None
    result["stderr"] = p.stderr[:400]
    time.sleep(1.5)
    if host:
        counts = {}
        for _, ev in host.events:
            counts[ev.get("hook_event_name")] = counts.get(ev.get("hook_event_name"), 0) + 1
        result["host_events"] = counts
        host.stop()
    tp = h.transcript_for(sid) if sid else None
    result["transcript"] = str(tp) if tp else None
    if tp:
        text = tp.read_text()
        result["transcript_mentions_hook_error"] = text.count("hook error") + text.count("hook_error") + text.count("Failed with non-blocking")
        notices = [l[:300] for l in text.splitlines() if "hook" in l.lower() and ("error" in l.lower() or "fail" in l.lower())]
        result["hook_notice_lines"] = notices[:4]
        result["bash_calls"] = len(h.tool_results(tp, "Bash"))
    h.clear_hooks()
(OUT / "result.json").write_text(json.dumps(result, indent=2))
print(json.dumps(result)[:1500])
