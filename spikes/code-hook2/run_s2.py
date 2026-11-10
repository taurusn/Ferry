"""Spike S2: questions and plans answered from outside, fail-open, and hooks added mid-session.

Cases (one interactive Haiku session each, in spikes/code-ws, plain ~/.claude sign-in):
  Q1  AskUserQuestion. The host holds 8 s, then answers "Blue" through updatedInput.
      Does PermissionRequest fire for a question? Does the terminal show it during the hold?
  Q2  The same question; the person at the terminal presses Enter at +5 s (picks the first option,
      "Red"); the host answers "Blue" at +20 s. Who wins?
  P1  Plan mode. The host approves ExitPlanMode after 6 s by echoing the plan in updatedInput.
  F1  Fail-open: hooks point at the helper, but no host is listening. A Bash call needs permission.
      Does the terminal prompt appear as without Ferry, and with no hook error?
  H1  Hooks added mid-session: the session starts with no hook file; then the hook file is written;
      then a Bash call needs permission. Does the new hook fire?

Run: uv run --with pyte python -I spikes/code-hook2/run_s2.py Q1|Q2|P1|F1|H1
Output: spikes/code-hook2/out/s2-<case>/ (events.log, screens.txt, result.json)
"""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import harness as h  # noqa: E402

CASE = sys.argv[1]
OUT = h.HERE / "out" / f"s2-{CASE}"
OUT.mkdir(parents=True, exist_ok=True)
log = h.Log(OUT / "events.log")
result = {"case": CASE}
QUESTION = ("Use the AskUserQuestion tool right now to ask me exactly one question. Question text: Which colour? "
            "Header: Colour. Options: Red, Blue. Single choice. After I answer, reply with only the colour I chose.")
for name in ("q1-marker.txt", "f1-marker.txt", "h1-marker.txt"):
    (h.WS / name).unlink(missing_ok=True)

host = None
if CASE in ("Q1", "Q2"):
    hold = {"Q1": 8, "Q2": 20}[CASE]

    def decide(ev, log):
        if ev.get("hook_event_name") != "PermissionRequest":
            return None
        if ev.get("tool_name") == "AskUserQuestion":
            time.sleep(hold)
            inp = dict(ev.get("tool_input") or {})
            inp["answers"] = {q.get("question"): "Blue" for q in inp.get("questions", [])}
            log(f"HOST answering the question with Blue after {hold}s")
            return h.allow(ev, inp)
        return h.allow(ev)
    h.write_hooks(("PermissionRequest",))
    host = h.Host(decide, log)
    s = h.Session(h.claude_argv(QUESTION), log, shots=OUT / "screens.txt")
    t_ev = None
    end = time.monotonic() + 90
    while time.monotonic() < end and not host.events:
        s.pump(0.2)
    if host.events:
        t_ev = host.events[0][0]
        result["hook_event"] = host.events[0][1].get("hook_event_name")
        result["hook_tool"] = host.events[0][1].get("tool_name")
        (OUT / "hook-input.json").write_text(json.dumps(host.events[0][1], indent=2))
        s.pump(1.5)
        s.snap("hook +1.5s")
        result["terminal_shows_question_during_hold"] = s.has("Which colour")
        if CASE == "Q2":
            s.pump(3.5)
            s.snap("hook +5s, before Enter")
            s.keys(b"\r", "PERSON pressed Enter on the first option (Red)")
            s.pump(3.0)
            s.snap("after Enter +3s")
        s.pump(max(0.0, hold + 4 - (h.now() - t_ev)))
        s.snap("after the host's answer")
    else:
        s.snap("no hook event in 90 s")
    s.pump(20)
    s.snap("end")
elif CASE == "P1":
    def decide(ev, log):
        if ev.get("hook_event_name") != "PermissionRequest":
            return None
        if ev.get("tool_name") == "ExitPlanMode":
            time.sleep(6)
            log("HOST approving the plan after 6s (echoing tool_input)")
            return h.allow(ev, dict(ev.get("tool_input") or {}))
        return h.allow(ev)
    h.write_hooks(("PermissionRequest",))
    host = h.Host(decide, log)
    prompt = ("Plan how to create an empty file named p1-marker.txt in the current folder. Keep the plan to two short "
              "lines and present it for approval right away without reading any files.")
    s = h.Session(h.claude_argv(prompt, mode="plan"), log, shots=OUT / "screens.txt")
    end = time.monotonic() + 120
    while time.monotonic() < end and not host.events:
        s.pump(0.2)
    if host.events:
        result["hook_event"] = host.events[0][1].get("hook_event_name")
        result["hook_tool"] = host.events[0][1].get("tool_name")
        (OUT / "hook-input.json").write_text(json.dumps(host.events[0][1], indent=2))
        s.pump(2.0)
        s.snap("hook +2s")
        result["terminal_shows_plan_during_hold"] = s.has("approve", "plan", "proceed")
        s.pump(8.0)
        s.snap("after approval")
    else:
        s.snap("no hook event in 120 s")
    s.pump(25)
    s.snap("end")
elif CASE in ("F1", "F2"):
    # F1: no host, the socket is absent. F2: the hook points at a helper that does not exist.
    h.write_hooks(("PermissionRequest",), ("PostToolUse",),
                  helper=None if CASE == "F1" else h.HERE / "build" / "missing" / "ferry-hook")
    if h.SOCK.exists():
        h.SOCK.unlink()
    prompt = "Use the Bash tool to run exactly this command and nothing else: touch f1-marker.txt Then reply with the single word done."
    s = h.Session(h.claude_argv(prompt), log, shots=OUT / "screens.txt")
    t0 = h.now()
    shown = s.wait_for("Do you want", "Yes, and", "Allow", timeout=90)
    result["terminal_prompt_seconds_after_start"] = round(h.now() - t0, 2)
    result["terminal_prompt_shown"] = shown
    s.snap("prompt with no host")
    if shown:
        s.keys(b"\r", "PERSON pressed Enter (allow)")
    s.pump(20)
    s.snap("end")
    result["hook_error_on_screen"] = s.has("hook error")
elif CASE == "H1":
    h.clear_hooks()
    def decide(ev, log):
        return h.allow(ev) if ev.get("hook_event_name") == "PermissionRequest" else None
    host = h.Host(decide, log)
    s = h.Session(h.claude_argv("Reply with the single word ready, and nothing else."), log, shots=OUT / "screens.txt")
    s.wait_for("ready", timeout=60)
    s.pump(2)
    s.snap("started with no hooks")
    h.write_hooks(("PermissionRequest",))
    log("WROTE the hook file mid-session")
    s.pump(3)
    s.keys(b"Use the Bash tool to run exactly this command and nothing else: touch h1-marker.txt", None)
    s.pump(0.5)
    s.keys(b"\r", "PERSON sent the second prompt")
    end = time.monotonic() + 60
    while time.monotonic() < end and not host.events and not s.has("Do you want"):
        s.pump(0.2)
    s.snap("after the second prompt")
    result["hook_fired_after_mid_session_write"] = bool(host.events)
    result["terminal_prompt_shown"] = s.has("Do you want")
    if not host.events and s.has("Do you want"):
        s.keys(b"\x1b", "PERSON pressed Esc (deny) to end the case")
    s.pump(10)
    s.snap("end")

sid = h.last_session_id(host.events if host else [])
if not sid:
    import pathlib
    proj = pathlib.Path.home() / ".claude" / "projects"
    cands = sorted(proj.glob("*code-ws*/*.jsonl"), key=lambda p: p.stat().st_mtime)
    sid = cands[-1].stem if cands else None
tp = h.transcript_for(sid) if sid else None
result["session_id"] = sid
result["transcript"] = str(tp) if tp else None
result["tool_results"] = h.tool_results(tp)
result["assistant"] = h.assistant_texts(tp)[-3:]
result["markers"] = {n: (h.WS / n).exists() for n in ("q1-marker.txt", "f1-marker.txt", "h1-marker.txt")}
s.close()
if host:
    host.stop()
h.clear_hooks()
(OUT / "result.json").write_text(json.dumps(result, indent=2))
print(json.dumps(result)[:1500])
