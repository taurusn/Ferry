"""Lane tty-ferry-2: gate 3 as a probe (lead decision 2026-11-15 05:21), live through the real Debug Ferry Host.

A real iTerm test window this script opens (after the Mac has been idle 10 minutes), a Haiku session in auto mode with
Ferry's hooks in the test folder's local settings, Hatim's settings out (--setting-sources local). Replies go through
the Debug host's `code-say:` test hook, the same code a phone's reply reaches. Cases:
  - a one-line suggestion in the box (auto mode, no empty-input hint): the reply goes, exactly
  - a two-line suggestion (the window narrowed so it wraps): the reply goes, exactly
  - auto, plan and default mode with an empty box: the reply goes
  - the owner's draft with the cursor at the end, and mid-line: the reply waits, the draft byte-for-byte unchanged,
    one probe only, Cancel leaves it, and the cursor is where it was
Witnesses: the transcript, iTerm's own text of the test window, Ferry Host's log lines ("probe: ..."). Never what was
sent. Caps: 20 minutes in all (the window is closed and the script ends), at most 5 turns to get each suggestion.

Run with the Debug host up: spikes/code-term/probe.sh   Output: spikes/code-term/out/probe/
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
sys.path.insert(0, str(HERE / "s15full"))
sys.path.insert(0, str(HERE.parent / "code-c2"))
import tw  # noqa: E402
import c2  # noqa: E402

RUN3 = sys.argv[1:] == ["run3"]
# "final": run 1's cases again on the final writer (after a suggestion, every gate is read once more before the paste).
FINAL = sys.argv[1:] == ["final"]
RUN2 = len(sys.argv) > 1 and not RUN3 and not FINAL
OUT = HERE / "out" / (__import__("os").environ.get("TTY_PROBE_OUT") or ("probe3" if RUN3 else "probe-final" if FINAL else "probe2" if RUN2 else "probe"))
SHOTS = OUT / "screens"
SHOTS.mkdir(parents=True, exist_ok=True)
WS = HERE / "ws-probe"
ACCOUNT = "~/.claude"
CAP_SECONDS = 20 * 60
log = c2.Log(OUT / "events.log")
checks = {}
facts = {}
RULE = re.compile(r"─{20,}")
HINTS = ("? for shortcuts", "← for agents")


class S:
    uid = tty = sid = pid = None
    front = None


# ---- the test window, always by its unique id ------------------------------------------------------------------
# tw.write and tw.contents loop over windows and act on the loop's item, which AppleScript re-resolves by index; these
# fetch the session as `session id <uid> of tab k of window id w` first, so a reordered window can never be reached.
BY_ID = ['on run argv', 'set uid to item 1 of argv', 'tell application id "com.googlecode.iterm2"',
         'set wids to id of every window', 'repeat with i from 1 to count of wids', 'set wid to item i of wids',
         'set tabIDs to id of every session of every tab of window id wid', 'repeat with k from 1 to count of tabIDs',
         'if (item k of tabIDs) contains uid then', 'set s to session id uid of tab k of window id wid']
BY_ID_END = ['end if', 'end repeat', 'end repeat', 'end tell', 'return "none"', 'end run']


def safe_write(uid, text, newline=True):
    _, out, _ = tw.osa(BY_ID + ['tell s to write text (item 2 of argv) newline ((item 3 of argv) is "1")', 'return "sent"'] + BY_ID_END,
                       uid, text, "1" if newline else "0")
    return out == "sent"


def safe_contents(uid):
    _, out, _ = tw.osa(BY_ID + ['return contents of s'] + BY_ID_END, uid)
    return out


def set_columns(n):
    _, out, err = tw.osa(BY_ID + ['tell s to set columns to (item 2 of argv as integer)', 'return "ok"'] + BY_ID_END, S.uid, str(n))
    log(f"columns {n}: {out or err}")
    time.sleep(1.0)


tw.write = safe_write
tw.contents = safe_contents


def check(name, ok, detail=""):
    checks[name] = {"ok": bool(ok), "detail": str(detail)[:700]}
    log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")


def ref():
    return {"account": ACCOUNT, "sessionID": S.sid}


def screen(label=None):
    t = tw.contents(S.uid)
    if label:
        (SHOTS / f"{label}.txt").write_text(t)
    return t


def box(text=None):
    """The prompt box as iTerm shows it: (inside lines raw, footer lines), from the last two rules; None if absent."""
    lines = (text if text is not None else screen()).split("\n")
    while lines and not lines[-1].strip():
        lines.pop()
    rules = [i for i, l in enumerate(lines) if RULE.search(l)]
    if len(rules) < 2:
        return None
    top, bottom = rules[-2], rules[-1]
    return lines[top + 1:bottom], lines[bottom + 1:]


def box_text(b):
    return "\n".join(l.replace(" ", " ").rstrip() for l in b[0]).lstrip("❯").strip() if b else None


def hinted(b):
    return bool(b) and any(h in f for f in b[1] for h in HINTS)


def n_prompts():
    return len(tw.user_prompts(tw.transcript(S.sid)))


def prompts_after(mark):
    return tw.user_prompts(tw.transcript(S.sid))[mark:]


def status():
    return next((a.get("status") for a in tw.agents() if a.get("sessionId") == S.sid), None)


def wait_idle(secs=90):
    return tw.wait_for(lambda: status() == "idle", secs, 0.7)


def keys(text, nl=False):
    """Setup keys into the test window only."""
    tw.write(S.uid, text, nl)


def hostlog_mark():
    return c2.HOSTLOG.stat().st_size


def probe_lines(mark):
    return [l.split("  ", 1)[-1] for l in c2.hostlog_since(mark).splitlines() if " probe" in l and "code tty" in l]


def front_same(label):
    f = tw.front_bundle()
    if f != S.front:
        log(f"front app changed during {label}: {f}")
    return f == S.front


def reply(label, text, timeout=90):
    """A reply through the Debug host; checks it went, exactly, and returns the host's probe lines for it."""
    mark = hostlog_mark()
    m = n_prompts()
    r = c2.hook(log, "code-say", {"session": ref(), "text": text}, timeout=timeout)
    got = tw.wait_for(lambda: prompts_after(m), 20, 0.3) or []
    check(f"{label}: delivered", isinstance(r, dict) and "failure" not in r and "delivered" in json.dumps(r), r)
    check(f"{label}: the transcript shows exactly the reply", got and got[0][0].strip() == text, repr(got[0][0][:200]) if got else "none")
    check(f"{label}: front app unchanged", front_same(label))
    wait_idle()
    time.sleep(1.0)
    return probe_lines(mark)


def wait_box(cond, secs=8):
    return tw.wait_for(lambda: (lambda b: b if b and cond(b) else None)(box()), secs, 0.4)


ELICIT = [
    "In one short sentence, offer to write a detailed README for a project named Lighthouse Keeper Logbook, and end by asking whether you should write it.",
    "In one short sentence, offer to add unit tests for the tide table parser in the Lighthouse Keeper Logbook project, and ask whether you should.",
    "In one short sentence, offer to draft a release checklist for version two of the Lighthouse Keeper Logbook app, and ask whether you should.",
    "In one short sentence, offer to rename the storm warning module of the Lighthouse Keeper Logbook to something clearer, and ask whether you should.",
    "In one short sentence, offer to write a migration guide for the Lighthouse Keeper Logbook database, and ask whether you should.",
]

# Run 2: Claude names a long next message, so Claude Code's suggestion of it wraps at 80 columns.
ELICIT_LONG = [
    "Answer in one sentence telling me to send exactly this as my next message: please write the complete migration guide for the logbook database with rollback steps and worked examples",
    "Answer in one sentence telling me to send exactly this as my next message: please add unit tests for every function in the tide table parser and run the whole suite afterwards",
    "Answer in one sentence telling me to send exactly this as my next message: please draft the release checklist for version two of the logbook app including the store screenshots",
    "Answer in one sentence telling me to send exactly this as my next message: please rename the storm warning module to weather alerts and update every import that mentions it",
    "Answer in one sentence telling me to send exactly this as my next message: please write a detailed README for the lighthouse keeper logbook with setup steps and a short tour",
]


def suggestion_case(lines_wanted, columns):
    """Turns that invite a follow-up until Claude Code draws a suggestion of `lines_wanted` lines with no hint."""
    set_columns(columns)
    seen = []
    for attempt, prompt in enumerate(ELICIT_LONG if lines_wanted > 1 else ELICIT):
        m = n_prompts()
        c2.hook(log, "code-say", {"session": ref(), "text": prompt}, timeout=60)
        tw.wait_for(lambda: prompts_after(m), 20, 0.3)
        wait_idle()
        b = wait_box(lambda b: box_text(b), secs=8)
        t = box_text(b)
        n = len(b[0]) if b and t else 0
        seen.append({"attempt": attempt + 1, "lines": n, "hint": hinted(b), "chars": len(t or "")})
        log(f"suggestion attempt {attempt + 1}: {n} line(s), hint {hinted(b)}, {len(t or '')} chars")
        if t and n == lines_wanted and not hinted(b):
            break
    else:
        facts[f"suggestion-{lines_wanted}"] = seen
        check(f"{lines_wanted}-line suggestion appeared within {len(ELICIT)} turns", False, seen)
        return
    facts[f"suggestion-{lines_wanted}"] = seen
    before = screen(f"suggestion-{lines_wanted}-line")
    b0 = box(before)
    check(f"{lines_wanted}-line suggestion: drawn with no empty-input hint", b0 and not hinted(b0) and len(b0[0]) == lines_wanted,
          b0 and b0[1])
    pl = reply(f"{lines_wanted}-line suggestion", f"Reply with exactly: PROBE SUGGESTION {lines_wanted}")
    check(f"{lines_wanted}-line suggestion: one probe, read as a suggestion", len(pl) == 1 and "a suggestion; goes on" in pl[0], pl)
    set_columns(150)


def empty_case(mode):
    b = box()
    state = "blank" if b and not box_text(b) else ("suggestion with the hint" if hinted(b) else f"text, {len(b[0]) if b else 0} line(s), no hint")
    facts[f"empty-{mode}"] = state
    screen(f"empty-{mode}")
    log(f"{mode}: the box before the reply: {state}")
    pl = reply(f"{mode} mode, box {state}", f"Reply with exactly: PROBE {mode.upper()}")
    if state == "blank" or state == "suggestion with the hint":
        check(f"{mode} mode: no probe for a clearly empty box", not pl, pl)
    else:
        check(f"{mode} mode: one probe, read as a suggestion", len(pl) == 1 and "a suggestion; goes on" in pl[0], pl)


def undo_observation():
    """What Claude Code draws when a key replaces its suggestion and is taken back (harness keys, the test window only):
    the probe's undo rule accepts the box read empty or the same suggestion drawn again."""
    for attempt, prompt in enumerate(ELICIT[:3]):
        m = n_prompts()
        c2.hook(log, "code-say", {"session": ref(), "text": prompt}, timeout=60)
        tw.wait_for(lambda: prompts_after(m), 20, 0.3)
        wait_idle()
        b = wait_box(lambda b: box_text(b) and not hinted(b), secs=8)
        if b:
            break
    else:
        check("undo observation: a suggestion to observe", False)
        return
    before = box_text(b)
    keys("x")
    time.sleep(0.6)
    with_x = box_text(box())
    keys("\x7f")
    time.sleep(0.8)
    after = box(screen("undo-after-backspace"))
    facts["undo"] = {"suggestion_chars": len(before), "after_x": with_x, "after_backspace": "blank" if not box_text(after) else
                     ("the same suggestion" if box_text(after) == before else "other"), "hint_after": hinted(after)}
    log(f"undo observation: {facts['undo']}")
    check("undo observation: the key replaced the suggestion", with_x == "x", with_x)
    check("undo observation: after Backspace the box reads empty or the same suggestion",
          not box_text(after) or box_text(after) == before, box_text(after))


def auto_blank_case():
    """Auto mode, nothing drawn in the box: the reply goes with no probe."""
    b = wait_box(lambda b: not box_text(b), secs=6)
    if not b:
        keys("x")
        time.sleep(0.4)
        keys("\x7f")
        time.sleep(0.8)
        b = box()
    facts["auto-blank-box"] = "blank" if b and not box_text(b) else box_text(b)
    if b and not box_text(b):
        empty_case("auto")
    else:
        check("auto mode: a blank box to reply into", False, box_text(b))


# Run 3: suggestions showed early in a session only (1 of 13 inviting turns, the session's second prompt), so each try
# is a fresh session at 40 columns with one question offering two long options; Claude Code's suggestion of either wraps.
ELICIT_FRESH = [
    "Ask me, in one short sentence, which I want: 'write the detailed README with setup steps' or 'add the tide table parser tests first'.",
    "Ask me, in one short sentence, which I want: 'draft the release checklist for version two' or 'rename the storm warning module'.",
    "Ask me, in one short sentence, which I want: 'write the database migration guide with rollback steps' or 'add the logbook export feature'.",
    "Ask me, in one short sentence, which I want: 'fix the failing tide table parser tests' or 'write the detailed README with setup steps'.",
]


def exit_claude():
    if S.pid and subprocess.run(["ps", "-p", str(S.pid)], capture_output=True).returncode == 0:
        keys("\x05" + "\x7f" * 80)
        keys("\x1b[200~/exit\x1b[201~")
        time.sleep(0.5)
        keys("\r")
        tw.wait_for(lambda: subprocess.run(["ps", "-p", str(S.pid)], capture_output=True).returncode != 0, 10, 0.5)
        time.sleep(1.0)


def fresh_tries():
    done_two = done_undo = False
    for k, prompt in enumerate(ELICIT_FRESH):
        set_columns(40)
        row = tw.start_claude(S.uid, S.tty, WS, log, extra="--permission-mode auto")
        if not row:
            check(f"fresh try {k + 1}: claude started", False)
            return
        S.pid, S.sid = row["pid"], row["sessionId"]
        time.sleep(4)
        m = n_prompts()
        c2.hook(log, "code-say", {"session": ref(), "text": prompt}, timeout=60)
        tw.wait_for(lambda: prompts_after(m), 20, 0.3)
        wait_idle()
        b = wait_box(lambda b: box_text(b) and not hinted(b), secs=10)
        n = len(b[0]) if b else 0
        log(f"fresh try {k + 1}: suggestion {'none' if not b else f'{n} line(s), {len(box_text(b))} chars'}")
        facts.setdefault("fresh", []).append({"try": k + 1, "lines": n, "chars": len(box_text(b) or "") if b else 0})
        if b and n >= 2 and not done_two:
            screen(f"fresh-{k + 1}-two-line")
            check("two-line suggestion: drawn with no empty-input hint", not hinted(b) and n >= 2, b[1])
            pl = reply("two-line suggestion", "Reply with exactly: PROBE SUGGESTION 2")
            check("two-line suggestion: one probe, read as a suggestion", len(pl) == 1 and "a suggestion; goes on" in pl[0], pl)
            done_two = True
        elif b and not done_undo:
            before = box_text(b)
            keys("x")
            time.sleep(0.6)
            with_x = box_text(box())
            keys("\x7f")
            time.sleep(0.8)
            after = box(screen(f"fresh-{k + 1}-undo"))
            facts["undo"] = {"suggestion_lines": n, "after_x": with_x, "after_backspace": "blank" if not box_text(after) else
                             ("the same suggestion" if box_text(after) == before else "other"), "hint_after": hinted(after)}
            log(f"undo observation: {facts['undo']}")
            check("undo observation: the key replaced the suggestion", with_x == "x", with_x)
            check("undo observation: after Backspace the box reads empty or the same suggestion",
                  not box_text(after) or box_text(after) == before, box_text(after))
            done_undo = True
        exit_claude()
        if done_two and done_undo:
            break
    if not done_two:
        check(f"two-line suggestion appeared in {len(ELICIT_FRESH)} fresh sessions", False, facts.get("fresh"))


def draft_case(mid):
    label = "draft, cursor mid-line" if mid else "draft, cursor at the end"
    text = "my own draft for the probe"
    keys(text)
    if mid:
        keys("\x1b[D" * 9)          # left arrow nine times: the cursor before "the probe"
    time.sleep(1.0)
    raw0 = screen(f"{'mid' if mid else 'end'}-before")
    b0 = box(raw0)
    check(f"{label}: set up", b0 and box_text(b0) == text, box_text(b0))
    mark = hostlog_mark()
    m = n_prompts()
    t0 = c2.hook(log, "code-say", {"session": ref(), "text": "Reply with exactly: MUST NOT GO"}, wait=False)
    r = c2.wait_result(log, "code-say", t0, 20)
    check(f"{label}: the reply waits (waitingDraft)", "waitingDraft" in json.dumps(r), r)
    time.sleep(5)                    # several gate loops on the same reading
    raw1 = screen(f"{'mid' if mid else 'end'}-waiting")
    b1 = box(raw1)
    check(f"{label}: the draft byte-for-byte unchanged while waiting", b0 and b1 and b0[0] == b1[0], [b0 and b0[0], b1 and b1[0]])
    pl = probe_lines(mark)
    check(f"{label}: one probe only, read as the owner's draft", len(pl) == 1 and "the owner's draft; waits" in pl[0], pl)
    check(f"{label}: nothing reached the transcript", not prompts_after(m))
    c2.hook(log, "code-iterm", {"session": ref(), "kind": "cancelReply"})
    time.sleep(2.5)
    b2 = box(screen(f"{'mid' if mid else 'end'}-after-cancel"))
    check(f"{label}: after Cancel the draft still byte-for-byte unchanged, nothing sent", b2 and b2[0] == b0[0] and not prompts_after(m),
          b2 and b2[0])
    check(f"{label}: still one probe after Cancel", len(probe_lines(mark)) == 1, probe_lines(mark))
    # The cursor is where the owner left it: a test key lands there.
    keys("Z")
    time.sleep(0.8)
    want = "my own draft for Zthe probe" if mid else "my own draft for the probeZ"
    check(f"{label}: the cursor is where it was", box_text(box()) == want, box_text(box()))
    keys("\x05" + "\x7f" * 40)      # the harness clears its own test text
    time.sleep(1.0)


def main():
    WS.mkdir(parents=True, exist_ok=True)
    (WS / ".claude").mkdir(exist_ok=True)
    hooks = json.loads((HERE.parent / "code-c1" / "ferry-hooks-session.json").read_text())
    (WS / ".claude" / "settings.local.json").write_text(json.dumps(hooks, indent=2))
    S.uid, S.tty, S.front = tw.open_window(log)

    def over_time():
        log(f"CAP {CAP_SECONDS} s reached: closing the test window and stopping")
        try:
            tw.close(S.uid, S.front)
        finally:
            os._exit(3)
    timer = threading.Timer(CAP_SECONDS, over_time)
    timer.daemon = True
    timer.start()
    try:
        if RUN3:
            facts["claude"] = subprocess.run(["claude", "--version"], env=tw.ENV, capture_output=True, text=True).stdout.strip()
            fresh_tries()
            return
        set_columns(150)
        row = tw.start_claude(S.uid, S.tty, WS, log, extra="--permission-mode auto")
        if not row:
            check("the test claude started", False, tw.contents(S.uid)[-400:])
            return
        S.pid, S.sid = row["pid"], row["sessionId"]
        time.sleep(4)
        facts["claude"] = subprocess.run(["claude", "--version"], env=tw.ENV, capture_output=True, text=True).stdout.strip()
        check("auto mode in the footer", "auto mode on" in screen("start").lower())
        run = (("two-line suggestion", lambda: suggestion_case(2, 80)),
               ("undo observation", undo_observation),
               ("auto blank box", auto_blank_case)) if RUN2 else \
              (("auto empty", lambda: empty_case("auto")),
               ("one-line suggestion", lambda: suggestion_case(1, 150)),
               ("two-line suggestion", lambda: suggestion_case(2, 46)),
               ("draft end", lambda: draft_case(False)),
               ("draft mid", lambda: draft_case(True)))
        for name, fn in run:
            try:
                fn()
            except Exception as e:  # noqa: BLE001
                check(f"{name}: no exception", False, repr(e))
        if RUN2:
            return
        r = c2.hook(log, "code-control", {"session": ref(), "mode": "plan"})
        check("plan mode read from the footer", "plan" in json.dumps(r) and "plan mode on" in screen().lower(), r)
        empty_case("plan")
        r = c2.hook(log, "code-control", {"session": ref(), "mode": "default"})
        check("default mode read from the footer", "default" in json.dumps(r) and "manual mode on" in screen().lower(), r)
        empty_case("default")
    finally:
        timer.cancel()
        try:
            if S.pid and subprocess.run(["ps", "-p", str(S.pid)], capture_output=True).returncode == 0:
                keys("\x05" + "\x7f" * 80)
                keys("\x1b[200~/exit\x1b[201~")
                time.sleep(0.5)
                keys("\r")
                time.sleep(2)
        finally:
            tw.close(S.uid, S.front)
        res = {"checks": checks, "passed": sum(c["ok"] for c in checks.values()), "total": len(checks),
               "facts": facts, "session": {"sid": S.sid, "pid": S.pid}}
        (OUT / "result.json").write_text(json.dumps(res, indent=2, ensure_ascii=False))
        log(f"RESULT {res['passed']} of {res['total']}")


if __name__ == "__main__":
    main()
