"""Lane rest: Ferry's report_progress MCP tool end to end, and the watchdog starting by itself (CODE-PROG-6, CODE-WATCH-1).

A HUMAIN Haiku background session started through the Debug test host (code-new) with Ferry's MCP server given by
--mcp-config (the helper's `mcp` relay mode, the Debug build's own helper) and the standing line spike S12 used.
Witnesses: the snapshot file the test host writes (the session row's progress), the transcript (the tool calls and
Ferry's answers), `pmset -g assertions` while the watched session works. Stops and removes the session at the end.
Run: python3 -I spikes/code-rest/progress.py
"""
import json
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "spikes/code-c2"))
import c2  # noqa: E402

OUT = HERE / "out" / "progress"
OUT.mkdir(parents=True, exist_ok=True)
HELPER = ROOT / "build/DerivedData/Build/Products/Debug/Ferry Host.app/Contents/MacOS/ferry-hook"
SOCK = pathlib.Path.home() / "Library/Application Support/Ferry Host/hook.sock"
LINE = ("When work has more than one step, call the ferry report_progress tool each time a step finishes, with the step "
        "you are on next, done, total and next_visible.")


def row(sid):
    return next((s for s in c2.snapshot().get("sessions", []) if s.get("sessionID") == sid), None)


def main():
    log = c2.Log(OUT / "events.log")
    result = {"checks": {}}

    def check(name, ok, detail=""):
        result["checks"][name] = {"ok": bool(ok), "detail": str(detail)[:500]}
        log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:240]}")

    cfg = {"mcpServers": {"ferry": {"command": str(HELPER), "args": [str(SOCK), "mcp"]}}}
    c2.ARGS.write_text(json.dumps(["--setting-sources", "local", "--mcp-config", json.dumps(cfg), "--strict-mcp-config",
                                   "--allowedTools", "mcp__ferry__report_progress", "--append-system-prompt", LINE]))
    prompt = ("Do these three steps one at a time, each with its own Bash call: run `echo one`, then `echo two`, then "
              "`echo three`. After each step call the mcp__ferry__report_progress tool (step, done, total 3, next_visible). "
              "If you have no such tool, say NO-TOOL. Then reply with one word: done.")
    r = c2.hook(log, "code-new", {"account": c2.HUMAIN, "folder": "~/Desktop/.ferry-rest", "prompt": prompt, "model": "haiku",
                                  "care": "auto", "name": "ferry-rest-progress"}, timeout=90)
    st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0")
    check("started", st, json.dumps(r)[:200])
    if not st:
        return
    sid, bg = st["session"]["sessionID"], st.get("backgroundID")
    try:
        tp = c2.transcript(c2.HUMAIN, sid)
        assertions = []
        end = time.monotonic() + 120
        while time.monotonic() < end:
            a = subprocess.run(["pmset", "-g", "assertions"], capture_output=True, text=True).stdout
            if "watched Claude Code session" in a and not assertions:
                assertions.append(a)
            if (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle" and c2.assistant_texts(tp):
                break
            time.sleep(1)
        calls = [c for c in c2.tool_calls(tp)[0] if c["name"] == "mcp__ferry__report_progress"]
        result["calls"] = calls
        check("Claude called report_progress", len(calls) >= 2, f"{len(calls)} calls: {json.dumps([c.get('input') for c in calls])[:300]}")
        replies = [l for l in c2.lines(tp) if "Hatim's phone shows" in json.dumps(l)]
        check("Ferry Host answered each call", len(replies) >= len(calls) > 0, len(replies))
        time.sleep(1.5)
        rw = row(sid)
        p = (rw or {}).get("progress") or {}
        result["row"] = rw
        check("the session row carries Claude's count", p.get("total") and p.get("done") is not None, json.dumps(p)[:300])
        check("finished steps are listed with times", len(p.get("steps") or []) >= 1, p.get("steps"))
        check("the watchdog started by itself on Claude's report", p.get("watching") and "reported" in (p.get("watchReason") or ""), p.get("watchReason"))
        check("last activity and context size come from the transcript", p.get("lastActivity") and p.get("contextTokens"), f"{p.get('lastActivity')} {p.get('contextTokens')}")
        on_power = "AC Power" in subprocess.run(["pmset", "-g", "batt"], capture_output=True, text=True).stdout
        if on_power:
            check("the Mac was held awake while the watched session worked (on power)", assertions, "assertion seen" if assertions else "none")
        else:
            log("on battery: keep-awake not expected")
        log_text = c2.hostlog_since(0)[-20000:]
        check("host log: progress and watch lines", "code progress" in log_text and "code watch" in log_text,
              [l for l in log_text.splitlines() if "code progress" in l or "code watch" in l][-6:])
    finally:
        env = c2.clean_env(c2.CONFIG[c2.HUMAIN])
        if bg:
            subprocess.run(["claude", "stop", bg], env=env, capture_output=True, timeout=30)
            rm = subprocess.run(["claude", "rm", bg], env=env, capture_output=True, text=True, timeout=30)
            log(f"CLEANUP {bg} rm={rm.returncode}")
        c2.ARGS.unlink(missing_ok=True)
        tp = c2.transcript(c2.HUMAIN, sid)
        if tp:
            (OUT / f"transcript-{sid[:8]}.jsonl").write_text(tp.read_text())
        result["passed"] = bool(result["checks"]) and all(c["ok"] for c in result["checks"].values())
        (OUT / "result.json").write_text(json.dumps(result, indent=2))
        log(f"RESULT {'PASS' if result['passed'] else 'FAIL'}")


if __name__ == "__main__":
    main()
