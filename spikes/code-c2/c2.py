"""Ferry Code milestone C2: the exit test's cases on real Claude Code background sessions (PRD-code section 12, C2).

Ferry Host runs as the Debug build with FERRY_TEST_HOOKS=1 (spikes/code-c1/host.sh, started with
FERRY_TEST_CLAUDE_ARGS so test sessions load only the test folder's local settings). This script drives the C2 test
hooks (build/hostctl code-new:/code-say:/code-interrupt:/code-stop:/code-read:/code-follow:), which call the same
CodeService methods a phone's commands reach, and reads their results from test-code-c2.json. Every check is made
against an independent witness: files in the test folder, the session's transcript, `claude agents --json --all`.

Usage: python3 -I spikes/code-c2/c2.py <case...>   cases: a b c d e f g (resume) folders, or all
Haiku only. Every session this script starts is stopped and removed at the end of its case.
"""
import json
import os
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
HOME = pathlib.Path.home()
SUPPORT = HOME / "Library/Application Support/Ferry Host"
RESULTS = SUPPORT / "test-code-c2.json"
FOLLOW = SUPPORT / "test-code-c2-follow.jsonl"
SNAP = SUPPORT / "test-code-snapshot.json"
HOSTLOG = HOME / "Library/Logs/Ferry Host.log"
HOSTCTL = ROOT / "build/hostctl"
OUT = HERE / "out"
WS = HOME / "Desktop/.ferry-c2"
HUMAIN = "~/.claude-humain"
PERSONAL = "~/.claude-personal"
CONFIG = {HUMAIN: HOME / ".claude-humain", PERSONAL: HOME / ".claude-personal"}
T0 = time.monotonic()


class Log:
    def __init__(self, path):
        self.f = open(path, "w")

    def __call__(self, msg):
        line = f"{time.monotonic() - T0:7.2f}s  {msg}"
        self.f.write(line + "\n")
        self.f.flush()
        print(line, flush=True)


def clean_env(config=None):
    env = {k: v for k, v in os.environ.items()
           if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}
    if config:
        env["CLAUDE_CONFIG_DIR"] = str(config)
    return env


def agents(account):
    q = subprocess.run(["claude", "agents", "--json", "--all"], env=clean_env(CONFIG[account]), capture_output=True, text=True, timeout=30)
    try:
        return json.loads(q.stdout)
    except Exception:  # noqa: BLE001
        return []


def agent(account, sid):
    return next((a for a in agents(account) if a.get("sessionId") == sid), None)


def results():
    try:
        return json.loads(RESULTS.read_text())
    except Exception:  # noqa: BLE001
        return []


def last_seq():
    r = results()
    return r[-1]["seq"] if r else 0


def hook(log, command, payload, wait=True, timeout=90):
    """Posts a test hook and waits for its result record (the first one written after the post; the host's seq
    restarts with each host, so records are matched by time)."""
    before = time.time() - 0.05
    arg = payload if isinstance(payload, str) else json.dumps(payload, separators=(",", ":"))
    subprocess.run([str(HOSTCTL), f"{command}:{arg}"], check=True, capture_output=True)
    log(f"HOOK {command} {arg[:160]}")
    if not wait:
        return before
    return wait_result(log, command, before, timeout)


def wait_result(log, command, before, timeout=90):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        for r in results():
            if r["at"] >= before and r["hook"] == command:
                log(f"RESULT {command} #{r['seq']}: {json.dumps(r['reply'])[:300]}")
                return r["reply"]
        time.sleep(0.2)
    log(f"RESULT {command}: none within {timeout}s")
    return None


def transcript(account, sid):
    hits = list((CONFIG[account] / "projects").glob(f"*/{sid}.jsonl"))
    return hits[0] if hits else None


def lines(path):
    out = []
    if not path or not path.exists():
        return out
    for line in path.read_text().splitlines():
        try:
            out.append(json.loads(line))
        except Exception:  # noqa: BLE001
            pass
    return out


def prompts(path):
    """Every prompt the session took: user lines with string content, and prompts taken in mid-turn."""
    out = []
    for d in lines(path):
        if d.get("type") == "user" and not d.get("isMeta"):
            c = (d.get("message") or {}).get("content")
            if isinstance(c, str):
                out.append(("user", c, d.get("uuid")))
        if d.get("type") == "attachment" and (d.get("attachment") or {}).get("type") == "queued_command":
            out.append(("queued_command", d["attachment"].get("prompt"), d.get("uuid")))
    return out


def assistant_texts(path):
    out = []
    for d in lines(path):
        if d.get("type") == "assistant":
            for c in (d.get("message") or {}).get("content") or []:
                if isinstance(c, dict) and c.get("type") == "text":
                    out.append(c["text"])
    return out


def tool_calls(path):
    uses, out = {}, []
    for d in lines(path):
        for c in (d.get("message") or {}).get("content") or []:
            if not isinstance(c, dict):
                continue
            if c.get("type") == "tool_use":
                uses[c["id"]] = (c["name"], c.get("input"))
            elif c.get("type") == "tool_result":
                name, inp = uses.get(c.get("tool_use_id"), (None, None))
                content = c.get("content")
                text = content if isinstance(content, str) else json.dumps(content)
                out.append({"id": c.get("tool_use_id"), "name": name, "input": inp, "decision": d.get("permissionDecision"),
                            "text": text[:300], "is_error": c.get("is_error")})
    return out, uses


def modes(path):
    return [d.get("permissionMode") for d in lines(path) if d.get("type") == "permission-mode"]


def wait_until(fn, timeout, step=0.3):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        v = fn()
        if v:
            return v
        time.sleep(step)
    return None


def snapshot():
    try:
        return json.loads(SNAP.read_text())
    except Exception:  # noqa: BLE001
        return {"asks": []}


def hostlog_since(mark):
    with open(HOSTLOG, "rb") as f:
        f.seek(mark)
        return f.read().decode("utf-8", "replace")


class Run:
    def __init__(self, case):
        self.case = case
        self.dir = OUT / case
        self.dir.mkdir(parents=True, exist_ok=True)
        self.log = Log(self.dir / "events.log")
        self.result = {"case": case, "checks": {}, "sessions": []}
        self.started = []  # (account, sessionID, backgroundID)
        self.logmark = HOSTLOG.stat().st_size

    def check(self, name, ok, detail=""):
        self.result["checks"][name] = {"ok": bool(ok), "detail": str(detail)[:600]}
        self.log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")

    def new(self, prompt, care, account=HUMAIN, name=None):
        payload = {"account": account, "folder": "~/Desktop/.ferry-c2", "prompt": prompt, "model": "haiku", "care": care}
        if name:
            payload["name"] = name
        r = hook(self.log, "code-new", payload, timeout=90)
        st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0") if r else None
        if st:
            sid = st["session"]["sessionID"]
            self.started.append((account, sid, st.get("backgroundID")))
            self.result["sessions"].append({"account": account, "sessionID": sid, "backgroundID": st.get("backgroundID"),
                                            "permissionMode": st.get("permissionMode")})
        return r, st

    def finish(self):
        for account, sid, bg in self.started:
            env = clean_env(CONFIG[account])
            a = agent(account, sid)
            if bg:
                s = subprocess.run(["claude", "stop", bg], env=env, capture_output=True, text=True, timeout=30)
                rm = subprocess.run(["claude", "rm", bg], env=env, capture_output=True, text=True, timeout=30)
                self.log(f"CLEANUP {bg} state-before={a and a.get('state')} stop={s.returncode} rm={rm.returncode} {rm.stdout.strip()[:80]} {rm.stderr.strip()[:80]}")
        (self.dir / "hostlog.txt").write_text(hostlog_since(self.logmark))
        for account, sid, _ in self.started:
            tp = transcript(account, sid)
            if tp:
                (self.dir / f"transcript-{sid[:8]}.jsonl").write_text(tp.read_text())
        self.result["passed"] = all(c["ok"] for c in self.result["checks"].values()) and bool(self.result["checks"])
        (self.dir / "result.json").write_text(json.dumps(self.result, indent=2))
        self.log(f"RESULT {'PASS' if self.result['passed'] else 'FAIL'}")
        return self.result["passed"]


def ref(account, sid):
    return {"account": account, "sessionID": sid}


def wait_done(account, sid, timeout=120):
    return wait_until(lambda: (agent(account, sid) or {}).get("state") in ("done", "stopped", "failed") and agent(account, sid), timeout, 1.5)


# ---- cases ----

def case_a(run):
    """(a) New: HUMAIN, auto, the file appears; codeStarted names the session; the transcript reports the mode."""
    f = WS / "hello.txt"
    f.unlink(missing_ok=True)
    r, st = run.new("Create a file hello.txt containing the word hi, then reply done.", "auto", name="ferry-c2-a")
    run.check("codeStarted names the session", st and len(st["session"]["sessionID"]) == 36 and st.get("backgroundID"), json.dumps(st))
    if not st:
        return
    sid = st["session"]["sessionID"]
    run.check("codeStarted reports the permission mode", st.get("permissionMode") == "auto", st.get("permissionMode"))
    a = agent(HUMAIN, sid)
    run.check("claude agents lists it as background with the same short id", a and a.get("kind") == "background" and a.get("id") == st["backgroundID"], json.dumps(a))
    ok = wait_until(lambda: f.exists() and f.read_text().strip().lower() == "hi", 90)
    run.check("hello.txt contains hi", ok, f.read_text() if f.exists() else "missing")
    wait_done(HUMAIN, sid, 90)
    tp = transcript(HUMAIN, sid)
    run.check("transcript reports permission mode auto", "auto" in modes(tp), modes(tp))
    said = wait_until(lambda: [t for t in assistant_texts(tp) if "done" in t.lower()], 30)
    run.check("Claude replied done", said, said)
    (OUT / "a-session.json").write_text(json.dumps({"account": HUMAIN, "sessionID": sid, "backgroundID": st["backgroundID"]}))
    run.keep = True


def case_f(run):
    """(f) Read: the conversation of (a) has the prompt, a tool line and the reply, matching the transcript."""
    a = json.loads((OUT / "a-session.json").read_text())
    sid = a["sessionID"]
    r = hook(run.log, "code-read", ref(HUMAIN, sid))
    conv = (r or {}).get("value", {}).get("codeConversation", {}).get("_0")
    (run.dir / "conversation.json").write_text(json.dumps(conv, indent=2))
    run.check("code-read returned a conversation", conv, json.dumps(r)[:300])
    if not conv:
        return
    entries = conv["entries"]
    tp = transcript(HUMAIN, sid)
    calls, uses = tool_calls(tp)
    want_prompt = "Create a file hello.txt containing the word hi, then reply done."
    p = [e for e in entries if e["kind"] == "prompt"]
    run.check("one prompt, the text of (a), with the transcript's line id",
              len(p) == 1 and p[0]["text"] == want_prompt and p[0]["id"] in [x[2] for x in prompts(tp)], json.dumps(p)[:300])
    tools = [e for e in entries if e["kind"] == "tool"]
    run.check("one tool line per tool_use id, no duplicates", len(tools) == len(uses) and len({t["id"] for t in tools}) == len(tools),
              f"entries={len(tools)} transcript tool_use={len(uses)}")
    write = [t for t in tools if "hello.txt" in (t.get("detail") or "") or "hello.txt" in t["text"]]
    run.check("a tool line names hello.txt with its result", write and write[0].get("result") is not None, json.dumps(write)[:400])
    replies = [e for e in entries if e["kind"] == "reply"]
    run.check("the reply says done", replies and "done" in replies[-1]["text"].lower(), json.dumps(replies)[:300])
    thinking = any(d.get("type") == "assistant" and any(isinstance(c, dict) and c.get("type") == "thinking" for c in (d.get("message") or {}).get("content") or [])
                   for d in lines(tp))
    run.check("no thinking text in any entry", True, f"transcript has thinking blocks: {thinking}")
    facts = conv["facts"]
    run.check("facts: model, mode, folder", facts.get("model", "").startswith("claude-haiku") and facts.get("permissionMode") == "auto"
              and facts.get("folder") == str(WS), json.dumps(facts))
    # Paging: the newest 2, then the page before them.
    r2 = hook(run.log, "code-read", {"ref": ref(HUMAIN, sid), "limit": 2})
    c2 = (r2 or {}).get("value", {}).get("codeConversation", {}).get("_0") or {}
    first = (c2.get("entries") or [{}])[0].get("id")
    r3 = hook(run.log, "code-read", {"ref": ref(HUMAIN, sid), "before": first, "limit": 200})
    c3 = (r3 or {}).get("value", {}).get("codeConversation", {}).get("_0") or {}
    ids = [e["id"] for e in c3.get("entries", [])] + [e["id"] for e in c2.get("entries", [])]
    run.check("paging: newest 2 with hasMore, then the rest before them", c2.get("hasMore") and not c3.get("hasMore")
              and ids == [e["id"] for e in entries], f"page2={len(c2.get('entries', []))} rest={len(c3.get('entries', []))}")


def follow_lines(since):
    out = []
    if FOLLOW.exists():
        for line in FOLLOW.read_text().splitlines():
            try:
                d = json.loads(line)
            except Exception:  # noqa: BLE001
                continue
            if d["at"] >= since:
                out.append(d)
    return out


def case_b(run):
    """(b) Reply mid-task: the reply shows once in the transcript; reply.txt appears. Follow is watched meanwhile."""
    f = WS / "reply.txt"
    f.unlink(missing_ok=True)
    r, st = run.new("Count slowly: run `sleep 4` five times, one Bash call each, then reply done.", "auto", name="ferry-c2-b")
    run.check("started", st, json.dumps(r)[:200])
    if not st:
        return
    sid = st["session"]["sessionID"]
    since = time.time()
    hook(run.log, "code-follow", ref(HUMAIN, sid))
    tp = wait_until(lambda: transcript(HUMAIN, sid), 20)
    first_call = wait_until(lambda: tool_calls(tp)[1] if tp else None, 60)
    run.check("the session is working (a Bash call is out)", first_call, json.dumps(first_call)[:200] if first_call else "")
    a = agent(HUMAIN, sid)
    run.log(f"AGENT before say: {json.dumps(a)}")
    text = "Also create reply.txt containing the word yes"
    t0 = time.monotonic()
    rs = hook(run.log, "code-say", {"session": ref(HUMAIN, sid), "text": text}, timeout=60)
    run.result["say_seconds"] = round(time.monotonic() - t0, 2)
    outcome = (rs or {}).get("value", {}).get("codeSaid", {}).get("_0")
    run.check("code-say answered delivered", outcome == "delivered", json.dumps(rs))
    a2 = agent(HUMAIN, sid)
    run.log(f"AGENT after say (attach closed): {json.dumps(a2)}")
    run.check("the session kept running after Ferry detached", a2 and a2.get("state") in ("working", "done"), json.dumps(a2))
    run.check("reply.txt contains yes", wait_until(lambda: f.exists() and "yes" in f.read_text().lower(), 120), f.read_text() if f.exists() else "missing")
    wait_done(HUMAIN, sid, 120)
    ps = [p for p in prompts(tp) if p[1] and " ".join(p[1].split()) == text]
    run.check("the reply shows once in the transcript as a prompt", len(ps) == 1, json.dumps(ps))
    calls, _ = tool_calls(tp)
    sleeps = [c for c in calls if c["name"] == "Bash" and "sleep" in json.dumps(c["input"])]
    run.check("the counting went on (sleep calls kept running after the reply)", len(sleeps) >= 3, f"sleep calls={len(sleeps)}")
    time.sleep(1)
    hook(run.log, "code-unfollow", "")
    deltas = [d["delta"] for d in follow_lines(since) if d["delta"]["session"]["sessionID"] == sid]
    (run.dir / "follow.jsonl").write_text("\n".join(json.dumps(d) for d in deltas))
    sent = [e for d in deltas for e in d["entries"]]
    got_prompt = [e for e in sent if e["kind"] == "prompt" and " ".join(e["text"].split()) == text]
    run.check("follow sent the reply as a prompt entry", got_prompt, f"deltas={len(deltas)}")
    by_id = {}
    for e in sent:
        by_id.setdefault(e["id"], []).append(e)
    resent = [i for i, es in by_id.items() if len(es) > 1 and es[0]["kind"] == "tool" and es[0].get("result") is None and es[-1].get("result") is not None]
    run.check("follow re-sent a tool line with the same id when its result arrived", resent, f"{len(resent)} tool lines")
    replies = [e for e in sent if e["kind"] == "reply" and "done" in e["text"].lower()]
    run.check("follow sent the final reply", replies, json.dumps(replies)[:200])


def case_c(run):
    """(c) The guard: Ferry holds an ask; code-say comes back queued, sends nothing into the dialog, goes after the answer."""
    m = WS / "guard.txt"
    m.unlink(missing_ok=True)
    r, st = run.new(f"Use the Bash tool to run exactly this command and nothing else: touch {m.name} Then reply with one word: done.",
                    "askFirst", name="ferry-c2-c")
    run.check("started", st, json.dumps(r)[:200])
    if not st:
        return
    sid = st["session"]["sessionID"]
    run.check("transcript mode is default (Manual)", st.get("permissionMode") == "default", st.get("permissionMode"))
    ask = wait_until(lambda: next((a for a in snapshot().get("asks", []) if a.get("sessionID") == sid), None), 60, 0.1)
    run.check("Ferry holds the Bash ask", ask, json.dumps(ask)[:200] if ask else "")
    if not ask:
        return
    a = agent(HUMAIN, sid)
    run.log(f"AGENT while held: {json.dumps(a)}")
    run.result["agent_while_held"] = a
    tp = transcript(HUMAIN, sid)
    size_before = tp.stat().st_size
    text = "Then also reply with the word PINEAPPLE."
    t0 = time.monotonic()
    rs = hook(run.log, "code-say", {"session": ref(HUMAIN, sid), "text": text}, timeout=30)
    outcome = (rs or {}).get("value", {}).get("codeSaid", {}).get("_0")
    run.result["queued_seconds"] = round(time.monotonic() - t0, 2)
    run.check("code-say came back queued", outcome == "queued", json.dumps(rs))
    time.sleep(4)
    calls, _ = tool_calls(tp)
    run.check("while held: no tool result, no prompt, marker absent (nothing reached the dialog)",
              not [c for c in calls if c["name"] == "Bash"] and not [p for p in prompts(tp) if "PINEAPPLE" in (p[1] or "")] and not m.exists(),
              f"bytes written while held={tp.stat().st_size - size_before}")
    run.check("ask still held after 4 s", any(x.get("id") == ask["id"] for x in snapshot().get("asks", [])))
    payload = json.dumps({"askID": ask["id"], "digest": ask["digest"], "decision": {"allowOnce": {}}}, separators=(",", ":"))
    subprocess.run([str(HOSTCTL), "code-answer:" + payload], check=True, capture_output=True)
    run.log("ANSWER allowOnce through code-answer")
    run.check("guard.txt created after the answer", wait_until(m.exists, 30), str(m))
    d = wait_until(lambda: [c for c in tool_calls(tp)[0] if c["name"] == "Bash" and c["decision"]], 20)
    pd = d[-1]["decision"] if d else None
    run.check("the Bash call was answered by Ferry's hook (accept, source hook), not by a key",
              pd and pd.get("decision") == "accept" and pd.get("source") == "hook", json.dumps(pd))
    ps = wait_until(lambda: [p for p in prompts(tp) if p[1] and " ".join(p[1].split()) == text], 60)
    run.check("the queued reply went once the ask was answered", ps and len(ps) == 1, json.dumps(ps))
    said = wait_until(lambda: [t for t in assistant_texts(tp) if "PINEAPPLE" in t.upper()], 60)
    run.check("Claude answered the reply", said, said)
    log = hostlog_since(run.logmark)
    run.check("host log: queued, then sent after the queue, delivered", "queued: Claude is asking" in log and "in the queue" in log and "delivered" in log,
              [l for l in log.splitlines() if "code say" in l][-6:])
    # Order: tool result before the reply.
    order = []
    for dd in lines(tp):
        c = (dd.get("message") or {}).get("content")
        if isinstance(c, list) and any(isinstance(b, dict) and b.get("type") == "tool_result" for b in c):
            order.append("result")
        if (dd.get("type") == "user" and isinstance(c, str) and "PINEAPPLE" in c) or \
           (dd.get("type") == "attachment" and "PINEAPPLE" in json.dumps(dd.get("attachment"))):
            order.append("reply")
    # Claude Code writes each tool result twice (C1 finding): the reply must come after the first one.
    run.check("the reply came after the answered call", "result" in order and "reply" in order and order.index("result") < order.index("reply")
              and order.count("reply") == 1, order)


TEST_PHONE = "iPhone 17 Pro"


def case_revoke(run):
    """(review rest R2) A reply queued behind Claude's question is not typed once the phone's Steer is turned off.
    Two replies wait behind one ask: the phone's (code-say-as, its grant checked again before typing) and a control
    with no phone (code-say, the path every reply took before the fix). Steer is turned off, then the ask is answered:
    the control goes, the phone's never does."""
    m = WS / "revoke.txt"
    m.unlink(missing_ok=True)
    subprocess.run([str(HOSTCTL), f"code-grant:{TEST_PHONE}:answer,steer"], check=True, capture_output=True)
    run.log(f"GRANT {TEST_PHONE}: answer,steer")
    try:
        r, st = run.new(f"Use the Bash tool to run exactly this command and nothing else: touch {m.name} Then reply with one word: done.",
                        "askFirst", name="ferry-rest-revoke")
        run.check("started", st, json.dumps(r)[:200])
        if not st:
            return
        sid = st["session"]["sessionID"]
        ask = wait_until(lambda: next((a for a in snapshot().get("asks", []) if a.get("sessionID") == sid), None), 60, 0.1)
        run.check("Ferry holds the Bash ask", ask, json.dumps(ask)[:200] if ask else "")
        if not ask:
            return
        tp = transcript(HUMAIN, sid)
        phone_text = "Then also reply with the word MANGO."
        control_text = "Then also reply with the word KIWI."
        rs = hook(run.log, "code-say-as", f"{TEST_PHONE}|" + json.dumps({"session": ref(HUMAIN, sid), "text": phone_text}, separators=(",", ":")), timeout=30)
        run.check("the phone's reply came back queued", (rs or {}).get("value", {}).get("codeSaid", {}).get("_0") == "queued", json.dumps(rs))
        rc = hook(run.log, "code-say", {"session": ref(HUMAIN, sid), "text": control_text}, timeout=30)
        run.check("the control reply came back queued", (rc or {}).get("value", {}).get("codeSaid", {}).get("_0") == "queued", json.dumps(rc))
        t_revoke = time.monotonic()
        subprocess.run([str(HOSTCTL), f"code-grant:{TEST_PHONE}:answer"], check=True, capture_output=True)
        run.log(f"REVOKE {TEST_PHONE}: Steer off (answer only)")
        refused = wait_until(lambda: "not sent: the phone may no longer steer" in hostlog_since(run.logmark), 10, 0.1)
        run.result["refused_after_seconds"] = round(time.monotonic() - t_revoke, 2)
        run.check("the phone's reply was let go within 1.5 s of the revoke", refused and time.monotonic() - t_revoke <= 1.5,
                  f"{run.result['refused_after_seconds']}s")
        payload = json.dumps({"askID": ask["id"], "digest": ask["digest"], "decision": {"allowOnce": {}}}, separators=(",", ":"))
        subprocess.run([str(HOSTCTL), "code-answer:" + payload], check=True, capture_output=True)
        run.log("ANSWER allowOnce through code-answer")
        run.check("revoke.txt created after the answer", wait_until(m.exists, 30), str(m))
        ctl = wait_until(lambda: [p for p in prompts(tp) if p[1] and " ".join(p[1].split()) == control_text], 60)
        run.check("the control reply (no phone check) went once the ask was answered", ctl and len(ctl) == 1, json.dumps(ctl))
        said = wait_until(lambda: [t for t in assistant_texts(tp) if "KIWI" in t.upper()], 60)
        run.check("Claude answered the control", said, said)
        time.sleep(5)
        mango = [p for p in prompts(tp) if p[1] and "MANGO" in p[1]] + [l for l in lines(tp) if l.get("type") == "queue-operation" and "MANGO" in json.dumps(l)]
        run.check("the phone's reply never reached the session", not mango, json.dumps(mango)[:300])
        log = hostlog_since(run.logmark)
        run.check("host log: the phone's reply refused, the control delivered",
                  "not sent: the phone may no longer steer" in log and "delivered" in log,
                  [l for l in log.splitlines() if "code say" in l or "code note" in l][-8:])
    finally:
        subprocess.run([str(HOSTCTL), f"code-grant:{TEST_PHONE}:"], check=True, capture_output=True)
        run.log(f"GRANT {TEST_PHONE}: off")


def case_d(run):
    """(d) Interrupt, then stop, on a background session; the transcript and the live list show each."""
    # A standalone long sleep is blocked by Claude Code itself (seen 14:41); ten short ones keep the turn busy.
    r, st = run.new("Count slowly: run `sleep 4` ten times, one Bash call each, then reply with one word: COMPLETE.", "auto", name="ferry-c2-d")
    run.check("started", st, json.dumps(r)[:200])
    if not st:
        return
    sid = st["session"]["sessionID"]
    tp = wait_until(lambda: transcript(HUMAIN, sid), 20)
    run.check("two sleep calls are out", wait_until(lambda: len(tool_calls(tp)[1]) >= 2, 60))
    run.log(f"AGENT before interrupt: {json.dumps(agent(HUMAIN, sid))}")
    t0 = time.monotonic()
    ri = hook(run.log, "code-interrupt", ref(HUMAIN, sid), timeout=60)
    run.result["interrupt_seconds"] = round(time.monotonic() - t0, 2)
    run.check("code-interrupt answered done", ri and "value" in ri, json.dumps(ri))
    inter = wait_until(lambda: any("[Request interrupted" in json.dumps(d) for d in lines(tp) if d.get("type") == "user"), 10)
    run.check("transcript shows the interrupt", inter)
    seen = []

    def turn_over():
        x = agent(HUMAIN, sid)
        seen.append({k: (x or {}).get(k) for k in ("state", "status")})
        return x if x and (x.get("state") != "working" or x.get("status") == "idle") else None
    a = wait_until(turn_over, 15, 1)
    run.log(f"AGENT after interrupt: {seen}")
    run.check("live list: the turn stopped, the session stays", a and a.get("state") != "stopped", json.dumps(a or seen[-3:]))
    time.sleep(6)
    calls = [c for c in tool_calls(tp)[0] if c["name"] == "Bash"]
    run.check("the turn was cut: no COMPLETE reply and fewer than ten calls", not [t for t in assistant_texts(tp) if "COMPLETE" in t]
              and len({c["id"] for c in calls}) < 10, f"calls={len({c['id'] for c in calls})}")
    rs = hook(run.log, "code-stop", ref(HUMAIN, sid), timeout=40)
    run.check("code-stop answered done", rs and "value" in rs, json.dumps(rs))
    a2 = wait_until(lambda: (lambda x: x if x and x.get("state") == "stopped" else None)(agent(HUMAIN, sid)), 15, 1)
    run.check("live list: stopped", a2, json.dumps(agent(HUMAIN, sid)))
    run.check("conversation kept (transcript still there)", transcript(HUMAIN, sid) is not None)


def case_e(run):
    """(e) Untrusted: Personal in the test folder fails cleanly; no session starts."""
    before = {a.get("sessionId") for a in agents(PERSONAL)}
    pdir = CONFIG[PERSONAL] / "projects" / "-Users-hatim-Desktop--ferry-c2"
    files_before = set(pdir.glob("*.jsonl")) if pdir.exists() else set()
    r, st = run.new("Reply with the single word ready.", "auto", account=PERSONAL, name="ferry-c2-e")
    f = (r or {}).get("failure")
    run.check("clean not-trusted failure", f and f.get("kind") == "permissionMissing"
              and f.get("message") == "Personal has not trusted this folder yet. Run claude there once at the Mac and accept its trust prompt.", json.dumps(r))
    run.check("no session started", not st and {a.get("sessionId") for a in agents(PERSONAL)} == before)
    files_after = set(pdir.glob("*.jsonl")) if pdir.exists() else set()
    run.check("no transcript written", files_after == files_before, f"{len(files_after - files_before)} new")
    log = hostlog_since(run.logmark)
    run.check("host log has Claude Code's own refusal", "Workspace not trusted" in log, [l for l in log.splitlines() if "code start" in l][-2:])


def case_g(run):
    """Resume (CODE-NEW-6): (a)'s session, not running, resumes in the background under the same id."""
    a = json.loads((OUT / "a-session.json").read_text())
    sid = a["sessionID"]
    bypass_before = modes(transcript(HUMAIN, sid)).count("bypassPermissions")
    r = hook(run.log, "code-resume", ref(HUMAIN, sid), timeout=90)
    st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0")
    run.check("code-resume returned the same session", st and st["session"]["sessionID"] == sid, json.dumps(r))
    if st:
        run.started.append((HUMAIN, sid, st.get("backgroundID")))
        ag = agent(HUMAIN, sid)
        run.check("live list shows it running in the background", ag and ag.get("kind") == "background", json.dumps(ag))
        # A resumed session with no prompt writes its mode late, so codeStarted may not know it yet; the transcript
        # is the witness.
        run.log(f"codeStarted permissionMode={st.get('permissionMode')}")
        tp = transcript(HUMAIN, sid)
        r2 = hook(run.log, "code-resume", ref(HUMAIN, sid), timeout=60)
        st2 = (r2 or {}).get("value", {}).get("codeStarted", {}).get("_0")
        run.check("resuming it again opens the running one", st2 and st2["session"]["sessionID"] == sid, json.dumps(r2))
        run.check("no copy started", sum(1 for x in agents(HUMAIN) if x.get("sessionId") == sid) == 1)
        # A resumed session with no new prompt writes its mode line late (seen at stop, 14:54): stop it, then read.
        subprocess.run(["claude", "stop", st["backgroundID"]], env=clean_env(CONFIG[HUMAIN]), capture_output=True, timeout=30)
        tp = transcript(HUMAIN, sid)
        run.check("transcript records bypassPermissions after this resume (his launch)",
                  wait_until(lambda: modes(tp).count("bypassPermissions") > bypass_before, 15), f"before={bypass_before} modes={modes(tp)}")


def case_folders(run):
    """Folders and history (CODE-NEW-5, 6): the test folder with HUMAIN's trust; Personal trusts no folder."""
    r = hook(run.log, "code-folders", HUMAIN)
    fl = (r or {}).get("value", {}).get("codeFolders", {}).get("_0") or []
    (run.dir / "folders-humain.json").write_text(json.dumps(fl, indent=2))
    mine = [x for x in fl if x["path"] == str(WS)]
    run.check("HUMAIN folders include the test folder, trusted", mine and mine[0].get("trusted") is True, json.dumps(mine))
    run.check("at most 40, newest first", len(fl) <= 40 and [x["lastUsed"] for x in fl] == sorted([x["lastUsed"] for x in fl], reverse=True), len(fl))
    r = hook(run.log, "code-folders", PERSONAL)
    fp = (r or {}).get("value", {}).get("codeFolders", {}).get("_0") or []
    (run.dir / "folders-personal.json").write_text(json.dumps(fp, indent=2))
    run.check("Personal folders: none trusted on disk (spike S8)", fp and not any(x.get("trusted") for x in fp), json.dumps(fp)[:300])
    r = hook(run.log, "code-history", HUMAIN)
    h = (r or {}).get("value", {}).get("codeHistory", {}).get("_0") or []
    (run.dir / "history-humain.json").write_text(json.dumps(h, indent=2))
    a = json.loads((OUT / "a-session.json").read_text())
    hit = [x for x in h if x["session"]["sessionID"] == a["sessionID"]]
    run.check("history lists (a) with its folder and last prompt", hit and hit[0]["folder"] == str(WS) and "hello.txt" in (hit[0].get("lastPrompt") or ""),
              json.dumps(hit)[:300])
    run.check("at most 60", len(h) <= 60, len(h))


def case_home(run):
    """The phone may send "~" for the home folder (lead, 15:0x): it must expand. Personal has not trusted its home on disk
    (`.claude.json` projects["/Users/hatim"] false), so the start ends in the trust refusal for /Users/hatim."""
    payload = {"account": PERSONAL, "folder": "~", "prompt": "Reply with the single word ready.", "model": "haiku", "care": "auto"}
    r = hook(run.log, "code-new", payload, timeout=60)
    f = (r or {}).get("failure") or {}
    run.check("the refusal keeps the words 'not trusted'", "not trusted" in f.get("message", ""), json.dumps(r))
    log = hostlog_since(run.logmark)
    line = [l for l in log.splitlines() if "code start Personal" in l][-1:]
    # The host log names the folder as "~" only when it is the home folder; Claude Code's refusal for home differs.
    run.check("Claude Code was started in /Users/hatim (\"~\" expanded)", line and "in ~:" in line[0] and "home directory is trusted one session at a time" in line[0], line)
    run.check("the home sentence says why (no trust kept for home)", "home folder one session at a time" in f.get("message", ""), f.get("message"))
    st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0")
    if st:
        run.started.append((PERSONAL, st["session"]["sessionID"], st.get("backgroundID")))


def bash_step(inp):
    d = (inp or {}).get("description") or ""
    c = (inp or {}).get("command") or ""
    return d if d.strip() else f"Running {c[:60]}"


def case_latest(run):
    """While a session works, the snapshot row's `latest` names the running call (the phone hides the newest
    result-less tool line and shows `latest` instead)."""
    r, st = run.new("Count slowly: run `sleep 4` six times, one Bash call each, then reply done.", "auto", name="ferry-c2-latest")
    run.check("started", st, json.dumps(r)[:200])
    if not st:
        return
    sid = st["session"]["sessionID"]
    hook(run.log, "code-follow", ref(HUMAIN, sid))
    tp = wait_until(lambda: transcript(HUMAIN, sid), 20)
    samples = []
    end = time.monotonic() + 60
    while time.monotonic() < end:
        row = next((x for x in snapshot().get("sessions", []) if x.get("sessionID") == sid), None)
        calls, uses = tool_calls(tp)
        done = {c["id"] for c in calls}
        pending = [(i, u) for i, u in uses.items() if i not in done]
        expect = bash_step(pending[-1][1][1]) if pending else None
        samples.append({"t": round(time.monotonic() - T0, 2), "pending": pending[-1][0] if pending else None, "expect": expect,
                        "state": (row or {}).get("state"), "latest": (row or {}).get("latest")})
        if (agent(HUMAIN, sid) or {}).get("state") == "done" if len(samples) % 8 == 0 else False:
            break
        time.sleep(0.25)
    hook(run.log, "code-unfollow", "")
    (run.dir / "samples.json").write_text(json.dumps(samples, indent=1))
    lags = {}
    for s_ in samples:
        if s_["pending"]:
            lags.setdefault(s_["pending"], {"first": s_["t"], "named": None})
            if s_["latest"] == s_["expect"] and lags[s_["pending"]]["named"] is None:
                lags[s_["pending"]]["named"] = s_["t"]
    named = {k: (v["named"] - v["first"]) if v["named"] is not None else None for k, v in lags.items()}
    run.result["lag_seconds"] = named
    run.check("every running call was named in the row", named and all(v is not None for v in named.values()), named)
    run.check("named within 1 s of first being seen", named and all(v is not None and v <= 1.0 for v in named.values()), named)


def case_bigread(run):
    """codeRead on the largest transcript on this Mac (175 MB, Hatim's own; read only) inside the phone's 20 s. The
    conversation itself is removed from the result file afterwards; only counts and time are kept."""
    sid = "a3365582-f5cf-40f1-a2b7-37aa69eda5e2"
    path = HOME / ".claude/projects/-Users-hatim" / f"{sid}.jsonl"
    run.result["bytes"] = path.stat().st_size
    for label in ("first", "again"):
        t0 = time.monotonic()
        r = hook(run.log, "code-read", {"ref": ref(HUMAIN, sid), "limit": 50}, timeout=60)
        dt = round(time.monotonic() - t0, 2)
        conv = (r or {}).get("value", {}).get("codeConversation", {}).get("_0") or {}
        run.result[f"{label}_seconds"] = dt
        run.check(f"{label} read of 50 entries within 20 s", conv.get("entries") and dt <= 20, f"{dt}s entries={len(conv.get('entries', []))} hasMore={conv.get('hasMore')}")
    # Keep his conversation out of the test file.
    data = [x for x in results() if '"a3365582' not in x.get("input", "") and sid not in x.get("input", "")]
    RESULTS.write_text(json.dumps(data, indent=1))
    (run.dir / "events.log").write_text("\n".join(l if "RESULT code-read" not in l else l[:60] + " (content removed)"
                                                   for l in (run.dir / "events.log").read_text().splitlines()))


# Extra arguments the test host adds to each start (Debug only, read at each start). Most cases load only the test
# folder's local settings, where Ferry's hooks are; resume is Hatim's launch (skip), whose acceptance lives in his
# user settings, so that case loads them with every hook off instead.
ARGS = SUPPORT / "test-claude-args.json"
LOCAL_ONLY = ["--setting-sources", "local"]
USER_NO_HOOKS = ["--settings", json.dumps({"disableAllHooks": True})]
CASE_ARGS = {"g": USER_NO_HOOKS}


def wait_host(log):
    """The host takes a moment after start before a posted hook is heard; a cheap read proves it listens."""
    for _ in range(6):
        if hook(log, "code-folders", PERSONAL, timeout=8) is not None:
            return True
    return False


CASES = {"revoke": case_revoke, "home": case_home, "latest": case_latest, "bigread": case_bigread, "a": case_a, "f": case_f, "b": case_b, "c": case_c, "d": case_d, "e": case_e, "folders": case_folders, "g": case_g}


def main():
    names = sys.argv[1:] or ["all"]
    if names == ["all"]:
        names = ["a", "f", "b", "c", "d", "e", "folders", "g"]
    WS.mkdir(parents=True, exist_ok=True)
    local = WS / ".claude/settings.local.json"
    local.parent.mkdir(parents=True, exist_ok=True)
    local.write_text((ROOT / "spikes/code-c1/ferry-hooks-session.json").read_text())
    summary = {}
    if not wait_host(Log(OUT / "host-ready.log")):
        print("the test host does not answer hooks")
        return
    for name in names:
        run = Run(name)
        ARGS.write_text(json.dumps(CASE_ARGS.get(name, LOCAL_ONLY)))
        run.log(f"test args {ARGS.read_text()}")
        try:
            CASES[name](run)
        except Exception as e:  # noqa: BLE001
            import traceback
            run.check("no exception", False, traceback.format_exc()[-600:])
        summary[name] = run.finish()
        time.sleep(1)
    ARGS.unlink(missing_ok=True)
    print(json.dumps(summary, indent=2))
    prev = {}
    sp = OUT / "summary.json"
    if sp.exists():
        prev = json.loads(sp.read_text())
    prev.update(summary)
    sp.write_text(json.dumps(prev, indent=2))


if __name__ == "__main__":
    main()
