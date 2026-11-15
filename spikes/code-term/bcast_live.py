"""Lane tty-ferry-3: the Broadcast Input guard (review F7, lead decision 2026-11-15 06:23) live through the real Debug
Ferry Host, with Broadcast Input OFF (turning it on needs a real key press, which waits for Hatim).

One iTerm test window this script opens (after the Mac has been idle 10 minutes): pane A runs a Haiku session in auto
mode with Ferry's hooks in the test folder's local settings (Hatim's settings out), pane B a shell. Replies go through
the Debug host's `code-say:` hook, the same code a phone's reply reaches.
  Two panes: replies (words, a short one), a draft (the probe runs with the watch), the mode, Interrupt; pane B with
  20,000 lines of scrollback (and the read's cost, timed in process through Ferry Host's own channel); every one goes
  with no false refusal and pane B byte-for-byte untouched.
  Refusals through the real memory (`code-tty-broadcast:<tty>`, a Debug hook standing in for a detected broadcast): a
  reply, the mode and Interrupt each refused with the sentence, nothing typed; with pane B closed (one session left),
  the same memory does not refuse.
  Two tabs (a second tab in the same window): replies and the draft probe again, tab 2 untouched.
Witnesses: the transcript, iTerm's own text of both sessions, Ferry Host's log lines. Never what was sent. Caps: 20
minutes in all (the window is closed and the script ends); the window is closed on any error.

Run: spikes/code-term/bcast_live.sh   Output: spikes/code-term/out/bcast-live/
"""
import json
import os
import pathlib
import re
import subprocess
import sys
import threading
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE / "s15full"))
sys.path.insert(0, str(HERE.parent / "code-c2"))
import tw  # noqa: E402
import c2  # noqa: E402

OUT = HERE / "out" / "bcast-live"
SHOTS = OUT / "screens"
SHOTS.mkdir(parents=True, exist_ok=True)
WS = HERE / "ws-bcast"
ACCOUNT = "~/.claude"
CAP_SECONDS = 20 * 60
COST = ROOT / "build" / "tty" / "bcastcost"
SAY_BCAST = "Broadcast Input is on in that iTerm window, so Ferry didn't type."
log = c2.Log(OUT / "events.log")
checks = {}
facts = {}
RULE = re.compile(r"─{20,}")


class S:
    uid = tty = sid = pid = None
    other = other_tty = None
    front = None


# ---- sessions this script opened, always by unique id (`session id <uid> of tab k of window id w`) ----------------
BY_ID = ['on run argv', 'set uid to item 1 of argv', 'tell application id "com.googlecode.iterm2"',
         'set wids to id of every window', 'repeat with i from 1 to count of wids', 'set wid to item i of wids',
         'set tabIDs to id of every session of every tab of window id wid', 'repeat with k from 1 to count of tabIDs',
         'if (item k of tabIDs) contains uid then', 'set s to session id uid of tab k of window id wid']
BY_ID_END = ['end if', 'end repeat', 'end repeat', 'end tell', 'return "none"', 'end run']
MINE = set()


def osa_s(lines, uid, *more):
    assert uid in MINE, "only sessions this script opened"
    return tw.osa(BY_ID + lines + BY_ID_END, uid, *more)[1]


def safe_write(uid, text, newline=True):
    return osa_s(['tell s to write text (item 2 of argv) newline ((item 3 of argv) is "1")', 'return "sent"'],
                 uid, text, "1" if newline else "0") == "sent"


def safe_contents(uid):
    return osa_s(['return contents of s'], uid)


tw.write = safe_write
tw.contents = safe_contents


def check(name, ok, detail=""):
    checks[name] = {"ok": bool(ok), "detail": str(detail)[:700]}
    log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")


def ref():
    return {"account": ACCOUNT, "sessionID": S.sid}


def screen(label=None, uid=None):
    t = tw.contents(uid or S.uid)
    if label:
        (SHOTS / f"{label}.txt").write_text(t)
    return t


def box_text():
    lines = screen().split("\n")
    while lines and not lines[-1].strip():
        lines.pop()
    rules = [i for i, l in enumerate(lines) if RULE.search(l)]
    if len(rules) < 2:
        return None
    return "\n".join(l.replace(" ", " ").rstrip() for l in lines[rules[-2] + 1:rules[-1]]).lstrip("❯").strip()


def letters(s):
    return re.sub(r"\s+", "", s or "")


def n_prompts():
    return len(tw.user_prompts(tw.transcript(S.sid)))


def prompts_after(mark):
    return tw.user_prompts(tw.transcript(S.sid))[mark:]


def status():
    return next((a.get("status") for a in tw.agents() if a.get("sessionId") == S.sid), None)


def wait_idle(secs=90):
    return tw.wait_for(lambda: status() == "idle", secs, 0.7)


def hostlog_mark():
    return c2.HOSTLOG.stat().st_size


def bcast_lines(mark):
    return [l.split("  ", 1)[-1] for l in c2.hostlog_since(mark).splitlines() if "Broadcast Input" in l]


def front_same(label):
    f = tw.front_bundle()
    if f != S.front:
        log(f"front app changed during {label}: {f}")
    return f == S.front


def sessions_in_window():
    _, out, _ = tw.osa(BY_ID + ['return id of every session of every tab of window id wid'] + BY_ID_END, S.uid)
    return [x for x in out.split(", ") if x]


class Other:
    """The other session's text before a case, compared after it: byte-for-byte the same, Ferry's words absent."""

    def __init__(self, label):
        self.label = label
        self.before = screen(f"{label}-other-before", S.other) if S.other else None

    def untouched(self, *words):
        if self.before is None:
            return
        after = screen(f"{self.label}-other-after", S.other)
        same = after == self.before
        absent = all(w not in after for w in words if w)
        check(f"{self.label}: the other session untouched", same and absent,
              "same" if same else f"changed: {len(self.before)} -> {len(after)} chars; words absent {absent}")


def reply(label, text, timeout=90):
    """A reply through the Debug host: delivered exactly, no broadcast refusal, the other session untouched."""
    mark = hostlog_mark()
    m = n_prompts()
    o = Other(label)
    t0 = time.monotonic()
    r = c2.hook(log, "code-say", {"session": ref(), "text": text}, timeout=timeout)
    answered = time.monotonic() - t0
    got = tw.wait_for(lambda: prompts_after(m), 20, 0.3) or []
    check(f"{label}: delivered (no false refusal)", isinstance(r, dict) and "failure" not in r and "delivered" in json.dumps(r), r)
    check(f"{label}: the transcript shows exactly the reply", got and got[0][0].strip() == text, repr(got[0][0][:200]) if got else "none")
    check(f"{label}: no Broadcast Input line in Ferry Host's log", not bcast_lines(mark), bcast_lines(mark))
    o.untouched(text)
    check(f"{label}: front app unchanged", front_same(label))
    facts.setdefault("answered_s", {})[label] = round(answered, 2)
    wait_idle()
    time.sleep(1.0)


def draft_probe(label):
    """His draft in the box: the reply waits after one probe (the probe key and its Backspace watched), the draft and
    the other session untouched, Cancel leaves it, no broadcast refusal."""
    text = "my own draft for the probe"
    tw.write(S.uid, text, False)
    time.sleep(1.0)
    check(f"{label}: draft set up", box_text() == text, box_text())
    mark = hostlog_mark()
    m = n_prompts()
    o = Other(label)
    t0 = c2.hook(log, "code-say", {"session": ref(), "text": "Reply with exactly: MUST NOT GO"}, wait=False)
    r = c2.wait_result(log, "code-say", t0, 20)
    check(f"{label}: the reply waits (waitingDraft)", "waitingDraft" in json.dumps(r), r)
    time.sleep(4)
    probes = [l.split("  ", 1)[-1] for l in c2.hostlog_since(mark).splitlines() if " probe" in l and "code tty" in l]
    check(f"{label}: one probe, read as the owner's draft", len(probes) == 1 and "the owner's draft; waits" in probes[0], probes)
    check(f"{label}: the draft unchanged while waiting", box_text() == text, box_text())
    c2.hook(log, "code-iterm", {"session": ref(), "kind": "cancelReply"})
    time.sleep(2.0)
    check(f"{label}: no Broadcast Input line in Ferry Host's log", not bcast_lines(mark), bcast_lines(mark))
    check(f"{label}: nothing reached the transcript", not prompts_after(m))
    o.untouched("MUST NOT GO")
    tw.write(S.uid, "\x05" + "\x7f" * 40, False)     # the harness clears its own test text
    time.sleep(1.0)
    check(f"{label}: box clear again", not box_text() or box_text().startswith("Try "), box_text())


def mode_case(label):
    mark = hostlog_mark()
    o = Other(label)
    r = c2.hook(log, "code-control", {"session": ref(), "mode": "plan"})
    check(f"{label}: plan read from the footer", "plan" in json.dumps(r) and "plan mode on" in screen().lower(), r)
    r = c2.hook(log, "code-control", {"session": ref(), "mode": "auto"})
    check(f"{label}: auto read from the footer", "auto" in json.dumps(r) and "auto mode on" in screen().lower(), r)
    check(f"{label}: no Broadcast Input line in Ferry Host's log", not bcast_lines(mark), bcast_lines(mark))
    o.untouched()


def interrupt_case(label):
    mark = hostlog_mark()
    o = Other(label)
    m = n_prompts()
    c2.hook(log, "code-say", {"session": ref(), "text": "Write a 400-word story about a lighthouse keeper, in full, with no headings."}, timeout=60)
    busy = tw.wait_for(lambda: prompts_after(m) and status() == "busy", 20, 0.3)
    time.sleep(2.0)
    r = c2.hook(log, "code-interrupt", ref(), timeout=30)
    stopped = wait_idle(20)
    check(f"{label}: Interrupt answered (no false refusal)", busy and isinstance(r, dict) and "failure" not in r, r)
    check(f"{label}: the turn stopped", bool(stopped), status())
    check(f"{label}: no Broadcast Input line in Ferry Host's log", not bcast_lines(mark), bcast_lines(mark))
    o.untouched()
    time.sleep(1.0)


def cost_case(label, lines=20000):
    """The other session given a long scrollback; the read's cost in process (Ferry Host's own channel)."""
    tw.write(S.other, f"seq 1 {lines}", True)
    tw.wait_for(lambda: str(lines) in screen(None, S.other)[-200:], 30, 0.5)
    time.sleep(1.0)
    raw = screen(None, S.other)
    facts[f"{label}-other-chars"] = len(raw)
    facts[f"{label}-other-lines"] = raw.count("\n") + 1
    p = subprocess.run([str(COST), S.tty, "20"], capture_output=True, text=True, timeout=120)
    try:
        facts[f"{label}-cost"] = json.loads(p.stdout.strip().splitlines()[-1])
    except Exception:  # noqa: BLE001
        facts[f"{label}-cost"] = {"error": (p.stdout + p.stderr)[-300:]}
    log(f"cost {label}: other session {facts[f'{label}-other-lines']} lines, {facts[f'{label}-other-chars']} chars: {facts[f'{label}-cost']}")
    c = facts[f"{label}-cost"]
    check(f"{label}: the read works on a long scrollback", isinstance(c, dict) and c.get("failures") == 0 and c.get("others", 0) >= 1, c)


def refusals(label):
    """The real memory, marked by the Debug hook in place of a detected broadcast: every write refused at once."""
    r = c2.hook(log, "code-tty-broadcast", S.tty)
    check(f"{label}: window marked", isinstance(r, dict) and "failure" not in r, r)
    m = n_prompts()
    o = Other(label)
    b0 = screen(f"{label}-target-before")
    r = c2.hook(log, "code-say", {"session": ref(), "text": "Reply with exactly: MUST NOT GO EITHER"}, timeout=30)
    check(f"{label}: a reply refused with the sentence", isinstance(r, dict) and SAY_BCAST in json.dumps(r), r)
    r = c2.hook(log, "code-control", {"session": ref(), "mode": "plan"}, timeout=30)
    check(f"{label}: the mode refused with the sentence", isinstance(r, dict) and SAY_BCAST in json.dumps(r), r)
    r = c2.hook(log, "code-interrupt", ref(), timeout=30)
    check(f"{label}: Interrupt refused with the sentence", isinstance(r, dict) and SAY_BCAST in json.dumps(r), r)
    time.sleep(1.0)
    check(f"{label}: nothing reached the transcript", not prompts_after(m))
    b1 = screen(f"{label}-target-after")
    check(f"{label}: the target's screen unchanged", b0 == b1 and "auto mode on" in b1.lower(), "same" if b0 == b1 else "changed")
    o.untouched("MUST NOT GO EITHER")


def close_other(label):
    osa_s(['tell s to close', 'return "closed"'], S.other)
    MINE.discard(S.other)
    S.other = None
    time.sleep(1.0)
    left = sessions_in_window()
    check(f"{label}: one session left in the window", left == [S.uid], left)


def new_tab(label):
    _, out, err = tw.osa(BY_ID + ['tell window id wid to set t to (create tab with default profile)',
                                  'return (id of current session of t) & " " & (tty of current session of t)'] + BY_ID_END, S.uid)
    if " " not in out:
        raise RuntimeError(f"no second tab: {err}")
    S.other, S.other_tty = out.split(" ", 1)
    MINE.add(S.other)
    time.sleep(1.5)
    tw.restore_front(S.front)
    check(f"{label}: two tabs, one session each, in the window", sessions_in_window() == [S.uid, S.other], sessions_in_window())


def split(label):
    S.other = osa_s(['tell s to set n to (split vertically with default profile)', 'return id of n'], S.uid)
    MINE.add(S.other)
    S.other_tty = osa_s(['return tty of s'], S.other)
    # The shell pane current, so the Claude pane is not iTerm's current session when iTerm is the front app (review
    # F5 makes an unclear box there count as the owner's draft, which the first run met at 06:44).
    osa_s(['tell s to select', 'return "ok"'], S.other)
    time.sleep(1.5)
    tw.restore_front(S.front)
    _, cur, _ = tw.osa(['tell application id "com.googlecode.iterm2" to return id of current session of current window'])
    facts["current session after split"] = "the shell pane" if cur == S.other else ("the Claude pane" if cur == S.uid else "another window")
    log(f"current session after split: {facts['current session after split']}")
    check(f"{label}: two panes in one tab", sessions_in_window() == [S.uid, S.other] or set(sessions_in_window()) == {S.uid, S.other},
          sessions_in_window())


def main():
    WS.mkdir(parents=True, exist_ok=True)
    (WS / ".claude").mkdir(exist_ok=True)
    hooks = json.loads((HERE.parent / "code-c1" / "ferry-hooks-session.json").read_text())
    (WS / ".claude" / "settings.local.json").write_text(json.dumps(hooks, indent=2))
    S.uid, S.tty, S.front = tw.open_window(log)
    MINE.add(S.uid)

    def over_time():
        log(f"CAP {CAP_SECONDS} s reached: closing the test window and stopping")
        try:
            c2.hook(log, "code-tty-broadcast", "", wait=False)
            if S.other and S.other in MINE:
                osa_s(['tell s to close', 'return "closed"'], S.other)
                time.sleep(1.0)
            tw.close(S.uid, S.front)
        finally:
            os._exit(3)
    timer = threading.Timer(CAP_SECONDS, over_time)
    timer.daemon = True
    timer.start()
    try:
        split("panes")
        row = tw.start_claude(S.uid, S.tty, WS, log, extra="--permission-mode auto")
        if not row:
            check("the test claude started", False, tw.contents(S.uid)[-400:])
            return
        S.pid, S.sid = row["pid"], row["sessionId"]
        time.sleep(4)
        facts["claude"] = subprocess.run(["claude", "--version"], env=tw.ENV, capture_output=True, text=True).stdout.strip()
        check("auto mode in the footer", "auto mode on" in screen("start").lower())
        steps = (
            ("panes reply", lambda: reply("panes: reply", "Reply with exactly: BCAST PANES ONE")),
            ("panes short", lambda: reply("panes: short reply", "hi")),
            ("panes draft", lambda: draft_probe("panes: draft probe")),
            ("panes mode", lambda: mode_case("panes: mode")),
            ("panes interrupt", lambda: interrupt_case("panes: interrupt")),
            ("panes cost", lambda: cost_case("panes")),
            ("panes long scrollback", lambda: reply("panes: reply with 20,000 lines next door", "Reply with exactly: BCAST PANES LONG")),
            ("refusals", lambda: refusals("memory, two panes")),
            ("close pane", lambda: close_other("one session")),
            ("one session", lambda: reply("memory, one session: reply goes", "Reply with exactly: BCAST ONE SESSION")),
        )
        for name, fn in steps:
            try:
                fn()
            except Exception as e:  # noqa: BLE001
                check(f"{name}: no exception", False, repr(e))
        c2.hook(log, "code-tty-broadcast", "")
        try:
            new_tab("tabs")
            for name, fn in (
                ("tabs reply", lambda: reply("tabs: reply", "Reply with exactly: BCAST TABS ONE")),
                ("tabs draft", lambda: draft_probe("tabs: draft probe")),
                ("tabs mode", lambda: mode_case("tabs: mode")),
                ("tabs cost", lambda: cost_case("tabs")),
                ("tabs long scrollback", lambda: reply("tabs: reply with 20,000 lines in the other tab", "Reply with exactly: BCAST TABS LONG")),
            ):
                try:
                    fn()
                except Exception as e:  # noqa: BLE001
                    check(f"{name}: no exception", False, repr(e))
        except Exception as e:  # noqa: BLE001
            check("tabs: set up", False, repr(e))
    finally:
        timer.cancel()
        try:
            c2.hook(log, "code-tty-broadcast", "", wait=False)
            if S.pid and subprocess.run(["ps", "-p", str(S.pid)], capture_output=True).returncode == 0:
                tw.write(S.uid, "\x05" + "\x7f" * 80, False)
                tw.write(S.uid, "\x1b[200~/exit\x1b[201~", False)
                time.sleep(0.5)
                tw.write(S.uid, "\r", False)
                time.sleep(2)
            # The other session first, on its own: closing a window with two tabs makes iTerm ask (06:48).
            if S.other and S.other in MINE:
                osa_s(['tell s to close', 'return "closed"'], S.other)
                time.sleep(1.0)
        finally:
            tw.close(S.uid, S.front)
        res = {"checks": checks, "passed": sum(c["ok"] for c in checks.values()), "total": len(checks),
               "facts": facts, "session": {"sid": S.sid, "pid": S.pid}}
        (OUT / "result.json").write_text(json.dumps(res, indent=2, ensure_ascii=False))
        log(f"RESULT {res['passed']} of {res['total']}")


if __name__ == "__main__":
    main()
