"""Ferry Code milestone C1: the exit test's cases on real Claude Code sessions (PRD-code section 12, C1).

Ferry Host runs as the Debug build with FERRY_TEST_HOOKS=1 (spikes/code-c1/host.sh). It holds every
PermissionRequest and writes each snapshot to its support folder; this script answers through the test hook
(build/hostctl code-answer:<json>), which is the same CodeService.answer a phone's codeAnswer reaches.
The witness is independent of Ferry: marker files and the transcript's permissionDecision and tool results.

Usage: uv run --with pyte python -I spikes/code-c1/c1.py <account> <case...>
  account: default | humain | personal
  cases: allow deny always question plan withdraw-yes withdraw-no (or all)
Hatim's own hooks stay out: every session runs with --setting-sources local, and Ferry's hooks live in the test
folder's .claude/settings.local.json. Haiku only.
"""
import json
import os
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "code-hook2"))
import harness  # noqa: E402

HOME = pathlib.Path.home()
SNAP = HOME / "Library/Application Support/Ferry Host/test-code-snapshot.json"
HOSTCTL = HERE.parent.parent / "build/hostctl"
OUT = HERE / "out"
ACCOUNTS = {
    "default": (None, HERE.parent / "code-ws"),
    "humain": (HOME / ".claude-humain", HOME / "Desktop/.ferry-c1"),
    "personal": (HOME / ".claude-personal", HOME / "Desktop/.ferry-c1"),
}
APPLE_EPOCH = 978307200  # Swift's default Date encoding counts from 2001-01-01


def snapshot():
    try:
        return json.loads(SNAP.read_text())
    except Exception:  # noqa: BLE001
        return {"asks": [], "withdrawn": [], "sessions": []}


def wait_ask(log, seen, kind=None, timeout=60):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        for a in snapshot().get("asks", []):
            if a["id"] not in seen and (kind is None or a["kind"] == kind):
                seen.add(a["id"])
                log(f"ASK {a['kind']} {a['tool']} id={a['id'][:8]} what={a.get('what')!r} input={json.dumps(a.get('input'))[:120]}"
                    f" allowAlways={a.get('allowAlways')!r} danger={a.get('danger')!r} blocksAt={a.get('blocksAt')}")
                return a
        time.sleep(0.05)
    return None


def withdrawal(ask_id, timeout=10, want=None):
    end = time.monotonic() + timeout
    w = None
    while time.monotonic() < end:
        for x in snapshot().get("withdrawn", []):
            if x["askID"] == ask_id and (want is None or x["reason"] == want):
                return x
        time.sleep(0.05)
    return w


def answer(log, ask, decision):
    payload = json.dumps({"askID": ask["id"], "digest": ask["digest"], "decision": decision}, separators=(",", ":"))
    subprocess.run([str(HOSTCTL), "code-answer:" + payload], check=True, capture_output=True)
    log(f"ANSWER {ask['id'][:8]} {json.dumps(decision)[:160]}")


def decisions(transcript):
    """(tool name, input, permissionDecision, tool result text, toolUseResult) for every tool result."""
    out, uses = [], {}
    if not transcript or not pathlib.Path(transcript).exists():
        return out
    for line in pathlib.Path(transcript).read_text().splitlines():
        try:
            d = json.loads(line)
        except Exception:  # noqa: BLE001
            continue
        for c in (d.get("message") or {}).get("content") or []:
            if not isinstance(c, dict):
                continue
            if c.get("type") == "tool_use":
                uses[c["id"]] = (c["name"], c.get("input"))
            elif c.get("type") == "tool_result":
                name, inp = uses.get(c.get("tool_use_id"), (None, None))
                content = c.get("content")
                text = content if isinstance(content, str) else json.dumps(content)
                out.append((name, inp, d.get("permissionDecision"), text[:300], d.get("toolUseResult")))
    return out


def decisions_by_call(transcript):
    """Every tool result line with its tool call id, so duplicates of one call can be grouped."""
    out, uses = [], {}
    if not transcript or not pathlib.Path(transcript).exists():
        return out
    for line in pathlib.Path(transcript).read_text().splitlines():
        try:
            d = json.loads(line)
        except Exception:  # noqa: BLE001
            continue
        for c in (d.get("message") or {}).get("content") or []:
            if not isinstance(c, dict):
                continue
            if c.get("type") == "tool_use":
                uses[c["id"]] = (c["name"], c.get("input") or {})
            elif c.get("type") == "tool_result":
                name, inp = uses.get(c.get("tool_use_id"), (None, {}))
                out.append({"id": c.get("tool_use_id"), "name": name, "input": inp, "decision": d.get("permissionDecision")})
    return out


def wait_until(fn, timeout, step=0.2):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        v = fn()
        if v:
            return v
        time.sleep(step)
    return None


class Run:
    def __init__(self, account, case):
        self.account = account
        self.config, self.cwd = ACCOUNTS[account]
        self.cwd.mkdir(parents=True, exist_ok=True)
        self.dir = OUT / f"{account}-{case}"
        self.dir.mkdir(parents=True, exist_ok=True)
        self.log = harness.Log(self.dir / "events.log")
        self.seen = {a["id"] for a in snapshot().get("asks", [])}
        self.result = {"account": account, "case": case, "checks": {}}

    def start(self, prompt, mode="default"):
        argv = ["claude", "--setting-sources", "local", "--model", "haiku", "--permission-mode", mode, prompt]
        self.s = harness.Session(argv, self.log, cwd=self.cwd, config=self.config, shots=self.dir / "screens.txt")
        self.s.pump(3)
        # A folder this account has not trusted yet asks first (Personal trusts nothing on disk, spike S8). The
        # runner never answers a trust dialog: that decision is Hatim's. The case stops and says so.
        if self.s.has("trust the files", "Do you trust", "trust this folder"):
            self.s.snap("trust dialog")
            self.log("TRUST dialog shown: not answered; this account has not trusted the folder")
            self.result["trust_dialog"] = True
            raise RuntimeError("workspace trust dialog shown; the runner does not answer it")

    def transcript(self, ask):
        return harness.transcript_for(ask["sessionID"], self.config)

    def check(self, name, ok, detail=""):
        self.result["checks"][name] = {"ok": bool(ok), "detail": detail}
        self.log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {detail}")

    def finish(self):
        try:
            self.s.close()
        except Exception:  # noqa: BLE001
            pass
        self.result["passed"] = all(c["ok"] for c in self.result["checks"].values())
        (self.dir / "result.json").write_text(json.dumps(self.result, indent=2))
        self.log(f"RESULT {'PASS' if self.result['passed'] else 'FAIL'}")
        return self.result["passed"]


def marker(run, name):
    return run.cwd / f"c1-{run.account}-{name}.txt"


def case_allow(run):
    m = marker(run, "allow")
    m.unlink(missing_ok=True)
    run.start(f"Use the Bash tool to run exactly this command and nothing else: touch {m.name} Then reply with one word: done.")
    ask = wait_ask(run.log, run.seen, "permission")
    run.check("ask arrived", ask)
    if not ask:
        return
    # The hook reaches Ferry at least 64 ms before Claude Code draws the dialog (spike S3).
    shown = run.s.wait_for("Do you want to proceed", "proceed?", timeout=5)
    run.s.snap("held")
    run.check("terminal shows the prompt while Ferry holds it", shown)
    t0 = time.monotonic()
    answer(run.log, ask, {"allowOnce": {}})
    run.check("marker file created", wait_until(m.exists, 20), str(m))
    tr = run.transcript(ask)
    d = wait_until(lambda: [x for x in decisions(tr) if x[0] == "Bash"], 15)
    pd = d[-1][2] if d else None
    run.check("transcript permissionDecision is accept by hook", pd and pd.get("decision") == "accept" and pd.get("source") == "hook", json.dumps(pd))
    w = withdrawal(ask["id"], 10, "answeredHere")
    run.check("snapshot says answered here, allowed", w and w.get("outcome") == "allowed", json.dumps(w))
    run.result["answer_to_marker_s"] = round(time.monotonic() - t0, 2)


def case_deny(run):
    m = marker(run, "deny")
    m.unlink(missing_ok=True)
    run.start(f"Use the Bash tool to run exactly this command and nothing else: touch {m.name} If it is denied, follow the reason you are given.")
    ask = wait_ask(run.log, run.seen, "permission")
    run.check("ask arrived", ask)
    if not ask:
        return
    answer(run.log, ask, {"deny": {"note": "Do not create that file. Reply with exactly: NOTE-RECEIVED"}})
    tr = run.transcript(ask)
    d = wait_until(lambda: [x for x in decisions(tr) if x[0] == "Bash"], 20)
    pd = d[-1][2] if d else None
    run.check("transcript permissionDecision is reject by hook", pd and pd.get("decision") == "reject" and pd.get("source") == "hook", json.dumps(pd))
    run.check("tool result carries the note", d and "NOTE-RECEIVED" in d[-1][3], d[-1][3] if d else "")
    said = wait_until(lambda: any("NOTE-RECEIVED" in t for t in harness.assistant_texts(tr)), 30)
    run.check("Claude followed the note", said)
    time.sleep(1)
    run.check("marker file not created", not m.exists())
    w = withdrawal(ask["id"], 10, "answeredHere")
    run.check("snapshot says answered here, denied", w and w.get("outcome") == "denied", json.dumps(w))


def case_always(run):
    # A command Claude Code offers a rule for (probe_suggestions.py): "Always allow Bash: npm --version".
    run.start("Use the Bash tool to run exactly this command and nothing else: npm --version Then reply with one word: done.")
    ask = wait_ask(run.log, run.seen, "permission")
    run.check("ask arrived", ask)
    if not ask:
        return
    run.result["allowAlways"] = ask.get("allowAlways")
    run.check("Allow always offered", ask.get("allowAlways"), str(ask.get("allowAlways")))
    if not ask.get("allowAlways"):
        answer(run.log, ask, {"allowOnce": {}})
        return
    answer(run.log, ask, {"allowAlways": {}})
    tr = run.transcript(ask)
    d = wait_until(lambda: [x for x in decisions(tr) if x[0] == "Bash"], 20)
    pd = d[-1][2] if d else None
    run.check("first call accepted by hook", pd and pd.get("decision") == "accept" and pd.get("source") == "hook", json.dumps(pd))
    wait_until(lambda: any("done" in t.lower() for t in harness.assistant_texts(tr)), 30)
    run.s.pump(2)
    # The same command again: the rule Claude Code added must let it through without asking.
    run.s.keys(b"Run exactly the same command again with the Bash tool: npm --version Then reply with one word: again.", "second prompt")
    run.s.pump(0.5)
    run.s.keys(b"\r", "Enter")
    again = wait_ask(run.log, run.seen, "permission", timeout=25)
    if again:
        answer(run.log, again, {"allowOnce": {}})
    d2 = wait_until(lambda: [x for x in decisions(tr) if x[0] == "Bash"][1:], 30)
    pd2 = d2[-1][2] if d2 else None
    run.check("second call ran without asking (the rule held)", not again and pd2 and pd2.get("decision") == "accept" and pd2.get("source") != "hook",
              json.dumps(pd2))


def case_question(run):
    run.start("Use the AskUserQuestion tool exactly once to ask me two questions together. First: 'Which colour?' with header "
              "'Colour' and options Red and Blue, single choice. Second: 'Which sizes?' with header 'Sizes' and options S, M and L, "
              "multiSelect true. After I answer, reply with exactly: ANSWERS <colour> / <sizes>.")
    ask = wait_ask(run.log, run.seen, "question")
    run.check("question ask arrived with two questions", ask and len(ask.get("questions", [])) == 2, json.dumps(ask.get("questions") if ask else None)[:300])
    if not ask:
        return
    q1, q2 = ask["questions"][0], ask["questions"][1]
    a1 = q1["options"][-1]["label"]
    picks = [q2["options"][0]["label"], q2["options"][-1]["label"]] if q2.get("multiSelect") else [q2["options"][0]["label"]]
    a2 = ", ".join(picks)
    answer(run.log, ask, {"answers": {"_0": {q1["question"]: a1, q2["question"]: a2}}})
    tr = run.transcript(ask)
    d = wait_until(lambda: [x for x in decisions(tr) if x[0] == "AskUserQuestion"], 20)
    tur = d[-1][4] if d else None
    got = (tur or {}).get("answers") if isinstance(tur, dict) else None
    run.check("transcript records both answers", got and got.get(q1["question"]) == a1 and got.get(q2["question"]) == a2, json.dumps(got))
    pd = d[-1][2] if d else None
    run.check("permissionDecision accept by hook", pd and pd.get("decision") == "accept" and pd.get("source") == "hook", json.dumps(pd))
    said = wait_until(lambda: [t for t in harness.assistant_texts(tr) if "ANSWERS" in t], 30)
    run.check("Claude used the answers", said and a1 in said[-1], said[-1] if said else "")


def case_plan(run):
    m = marker(run, "plan")
    m.unlink(missing_ok=True)
    run.start(f"Plan how to create a file named {m.name} containing the single word ok. Keep the plan to two short steps and "
              "present it for my approval with the ExitPlanMode tool. After approval, create it with the Bash tool using "
              f"exactly: echo ok > {m.name}", mode="plan")
    ask = wait_ask(run.log, run.seen, "plan", timeout=90)
    run.check("plan ask arrived with Markdown", ask and ask.get("plan"), (ask or {}).get("plan", "")[:200])
    if not ask:
        return
    run.result["planModes"] = ask.get("planModes")
    answer(run.log, ask, {"approvePlan": {}})
    tr = run.transcript(ask)
    d = wait_until(lambda: [x for x in decisions(tr) if x[0] == "ExitPlanMode"], 20)
    pd = d[-1][2] if d else None
    run.check("plan approved by hook", pd and pd.get("decision") == "accept" and pd.get("source") == "hook", json.dumps(pd))
    nxt = wait_ask(run.log, run.seen, "permission", timeout=45)
    if nxt:
        answer(run.log, nxt, {"allowOnce": {}})
    run.check("file written after the plan", wait_until(lambda: m.exists() and m.read_text().strip() == "ok", 30), str(m))


def case_withdraw(run, key, expect):
    m = marker(run, f"withdraw-{expect}")
    m.unlink(missing_ok=True)
    run.start(f"Use the Bash tool to run exactly this command and nothing else: touch {m.name} Then reply with one word: done.")
    ask = wait_ask(run.log, run.seen, "permission")
    run.check("ask arrived", ask)
    if not ask:
        return
    run.s.wait_for("Do you want to proceed", "proceed?", timeout=10)
    t0 = time.monotonic()
    run.s.keys(key, f"terminal answers {expect}")
    end = t0 + 5
    w = None
    while time.monotonic() < end:
        run.s.pump(0.05)
        w = next((x for x in snapshot().get("withdrawn", []) if x["askID"] == ask["id"]), None)
        if w:
            break
    dt = time.monotonic() - t0
    run.result["withdraw_s"] = round(dt, 3)
    run.check("withdrawn as answered on the Mac", w and w["reason"] == "answeredOnMac", json.dumps(w))
    run.check(f"outcome named {expect}", w and w.get("outcome") == expect, json.dumps(w))
    run.check("within 1.5 s (section 4)", w and dt <= 1.5, f"{dt:.3f} s")
    run.check("ask left the open list", not any(a["id"] == ask["id"] for a in snapshot().get("asks", [])))
    late = subprocess.run([str(HOSTCTL), "code-answer:" + json.dumps({"askID": ask["id"], "digest": ask["digest"], "decision": {"allowOnce": {}}})],
                          capture_output=True)
    run.check("a late answer is refused (checked in the host log)", late.returncode == 0)


def case_repeat(run):
    """(review rest R1) The same command asked again after a deny: the second ask must stay held for the phone, not
    be withdrawn at once because the first call's denial sits in the transcript's last 256 KB."""
    m = marker(run, "repeat")
    m.unlink(missing_ok=True)
    run.start(f"Use the Bash tool to run exactly this command and nothing else: touch {m.name} If it is denied, follow the reason you are given.")
    first = wait_ask(run.log, run.seen, "permission")
    run.check("first ask arrived", first)
    if not first:
        return
    answer(run.log, first, {"deny": {"note": f"Not yet. Now run exactly the same command again: touch {m.name}"}})
    second = wait_ask(run.log, run.seen, "permission", timeout=60)
    run.check("the same command asked again", second and second.get("digest") == first.get("digest"),
              json.dumps(second.get("input") if second else None))
    if not second:
        return
    time.sleep(3)
    w = next((x for x in snapshot().get("withdrawn", []) if x["askID"] == second["id"]), None)
    run.check("the second ask is still held after 3 s (not withdrawn by the first call's denial)",
              any(a["id"] == second["id"] for a in snapshot().get("asks", [])) and w is None, json.dumps(w))
    answer(run.log, second, {"allowOnce": {}})
    run.check("marker created by the second call", wait_until(m.exists, 20), str(m))
    w = withdrawal(second["id"], 10, "answeredHere")
    run.check("snapshot says answered here, allowed", w and w.get("outcome") == "allowed", json.dumps(w))
    tr = run.transcript(second)
    calls = [x for x in decisions_by_call(tr) if x["name"] == "Bash" and x["decision"]]
    run.check("transcript: the first rejected, the second accepted, both by hook",
              len({c["id"] for c in calls}) >= 2 and calls[0]["decision"].get("decision") == "reject"
              and calls[-1]["decision"].get("decision") == "accept" and calls[-1]["decision"].get("source") == "hook",
              json.dumps([c["decision"] for c in calls]))


def headless(run, prompt):
    """`claude -p`: no trust dialog (docs-headless.md line 41), and PermissionRequest hooks still run; with no
    decision Claude Code denies (docs-hooks.md line 2130). For an account that has trusted no folder (Personal)."""
    env = harness.clean_env(run.config)
    argv = ["claude", "-p", "--setting-sources", "local", "--model", "haiku", "--permission-mode", "default", prompt]
    run.log(f"HEADLESS {run.account}: {prompt[:80]}")
    return subprocess.Popen(argv, cwd=run.cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def case_p(run, decision, expect_marker, expect_decision):
    m = marker(run, f"p-{list(decision)[0]}")
    m.unlink(missing_ok=True)
    cmd = f"touch {m.name}" if list(decision)[0] != "allowAlways" else "python3 -c 'print(7)'"
    p = headless(run, f"Use the Bash tool to run exactly this command and nothing else: {cmd} Then reply with one word: done.")
    ask = wait_ask(run.log, run.seen, "permission")
    run.check("ask arrived from a headless session", ask)
    if not ask:
        p.kill()
        return
    if list(decision)[0] == "allowAlways":
        run.check("Allow always offered", ask.get("allowAlways"), str(ask.get("allowAlways")))
    answer(run.log, ask, decision)
    out, _ = p.communicate(timeout=90)
    run.log(f"HEADLESS output: {out.strip()[:200]}")
    tr = run.transcript(ask)
    # The call Ferry answered is the first one; Haiku sometimes retries after a deny, and Claude Code refuses the retry itself.
    d = [x for x in decisions(tr) if x[0] == "Bash"]
    pd = d[0][2] if d else None
    run.check(f"permissionDecision {expect_decision} by hook", pd and pd.get("decision") == expect_decision and pd.get("source") == "hook", json.dumps(pd))
    if list(decision)[0] != "allowAlways":
        run.check("marker as expected", m.exists() == expect_marker, f"exists={m.exists()}")
    w = withdrawal(ask["id"], 10, "answeredHere")
    run.check("snapshot says answered here", w, json.dumps(w))


CASES = {
    "p-allow": lambda r: case_p(r, {"allowOnce": {}}, True, "accept"),
    "p-deny": lambda r: case_p(r, {"deny": {"note": "Not now. Reply with exactly: NOTE-RECEIVED"}}, False, "reject"),
    "p-always": lambda r: case_p(r, {"allowAlways": {}}, False, "accept"),
    "allow": case_allow,
    "deny": case_deny,
    "always": case_always,
    "question": case_question,
    "plan": case_plan,
    "withdraw-yes": lambda r: case_withdraw(r, b"\r", "allowed"),
    "withdraw-no": lambda r: case_withdraw(r, b"\x1b", "denied"),
    "repeat": case_repeat,
}


def main():
    account = sys.argv[1]
    names = sys.argv[2:] or ["all"]
    if names == ["all"]:
        names = list(CASES)
    summary = {}
    for name in names:
        run = Run(account, name)
        try:
            CASES[name](run)
        except Exception as e:  # noqa: BLE001
            run.check("no exception", False, repr(e))
        summary[name] = run.finish()
        time.sleep(1)
    print(json.dumps(summary, indent=2))
    (OUT / f"summary-{account}.json").write_text(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
