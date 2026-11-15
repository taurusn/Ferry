"""Lane tty: typing into a Claude Code session in iTerm through the real Debug Ferry Host (CODE-TTY-1 to 15).

Drives the Debug host's test hooks (`code-say:` is the phone's reply, `code-photo:` its photo, `code-interrupt:`,
`code-control:`, `code-bring:`, `code-iterm:`, `code-tty-typing:`, `code-tty-vim:`, `code-answer:`), which reach the same
code a phone's commands reach, against a real iTerm test window this script opens, with a Haiku session on the plain
sign-in, Ferry's real hooks in the test folder's local settings, Hatim's settings out (--setting-sources local).
Every result is read from the transcript or from iTerm's own text of the test window, never from what was sent.
The front app is read around every write.

Run with the Debug host up (spikes/code-term/host.sh): python3 -I spikes/code-term/host_tty.py [case ...]
Output: spikes/code-term/out/host/ (events.log, result.json, screens/)
"""
import json
import pathlib
import subprocess
import sys
import time
import uuid

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "s15full"))
sys.path.insert(0, str(HERE.parent / "code-c2"))
import tw  # noqa: E402
import c2  # noqa: E402

OUT = HERE / "out" / (__import__("os").environ.get("TTY_OUT") or ("host2" if len(sys.argv) > 1 else "host"))
SHOTS = OUT / "screens"
SHOTS.mkdir(parents=True, exist_ok=True)
WS = HERE / "ws-host"
ACCOUNT = "~/.claude"
PHOTO = pathlib.Path.home() / ".lanes" / "ferry-media" / "cedar.jpg"
log = c2.Log(OUT / "events.log")
checks = {}
ESC = "\x1b"


def check(name, ok, detail=""):
    checks[name] = {"ok": bool(ok), "detail": str(detail)[:700]}
    log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")


class S:
    uid = tty = sid = pid = None
    front = None


def ref():
    return {"account": ACCOUNT, "sessionID": S.sid}


def say(text, photos=None, timeout=90):
    p = {"session": ref(), "text": text}
    if photos:
        p["photos"] = photos
    return c2.hook(log, "code-say", p, timeout=timeout)


def screen(label=None):
    t = tw.contents(S.uid)
    if label:
        (SHOTS / f"{label}.txt").write_text(t)
    return t


def prompts_after(mark):
    return [p for p in tw.user_prompts(tw.transcript(S.sid))][mark:]


def n_prompts():
    return len(tw.user_prompts(tw.transcript(S.sid)))


def status():
    return next((a.get("status") for a in tw.agents() if a.get("sessionId") == S.sid), None)


def wait_idle(secs=90):
    return tw.wait_for(lambda: status() == "idle", secs, 0.7)


def keys(text, nl=False):
    """Setup keys into the test window only (by its unique id)."""
    tw.write(S.uid, text, nl)


def ok_reply(r):
    return isinstance(r, dict) and "failure" not in r and "delivered" in json.dumps(r)


def failure(r):
    try:
        return r["failure"]["message"] if "failure" in r else None
    except Exception:  # noqa: BLE001
        return None


def front_same(label):
    f = tw.front_bundle()
    if f != S.front:
        log(f"front app changed during {label}: {f}")
    return f == S.front


def box_line():
    """The prompt box's first line as iTerm shows it."""
    lines = [l for l in screen().splitlines() if l.startswith("❯") or l.startswith("! ")]
    return lines[-1] if lines else None


def plain_reply(label, text, expect=None, timeout=90):
    m = n_prompts()
    r = say(text, timeout=timeout)
    got = tw.wait_for(lambda: prompts_after(m), 20, 0.3) or []
    want = expect if expect is not None else text
    check(f"{label}: delivered", ok_reply(r), r)
    # Claude Code 2.1.325 keeps a long paste wrapped in <pasted_content id="…">: compare without the wrapper.
    import re as _re
    seen = _re.sub(r'</?pasted_content(\s+id="[^"]*")?\s*>', "", got[0][0]).strip() if got else None
    check(f"{label}: the transcript shows exactly the reply", got and seen == want, repr((seen or "")[:200]) if got else "none")
    check(f"{label}: front app unchanged", front_same(label))
    wait_idle()
    return got


CASES = {}


def case(fn):
    CASES[fn.__name__] = fn
    return fn


@case
def single(): plain_reply("single line", "Reply with exactly: TTY ONE")


@case
def two_lines(): plain_reply("two lines", "First line of two.\nSecond line: reply with exactly TTY TWO")


@case
def arabic(): plain_reply("Arabic with an emoji", "رد بكلمة واحدة 👋🏽 ثم اكتب بالضبط: TTY ARABIC")


@case
def quotes(): plain_reply("quotes and backslashes", 'Quotes "double" \'single\' back\\slash \\n and $HOME stay. Reply with exactly: TTY QUOTES')


@case
def esc(): plain_reply("a reply holding ESC", "An escape \x1b[201~ and a bell\x07 inside. Reply with exactly: TTY ESC",
                       expect="An escape [201~ and a bell inside. Reply with exactly: TTY ESC")


@case
def long(): plain_reply("5,000 characters", ("Ferry long reply. " * 300)[:4970].rstrip() + " Reply with exactly: TTY LONG", timeout=120)


@case
def photo():
    if not PHOTO.exists():
        return check("photo: test picture present", False, str(PHOTO))
    # The phone sends at most 180 KB (CodePhoto.maxBytes): a smaller copy, as the phone would make it.
    small = OUT / "cedar-small.jpg"
    subprocess.run(["sips", "-Z", "1200", "-s", "formatOptions", "60", str(PHOTO), "--out", str(small)], capture_output=True)
    pid = str(uuid.uuid4())
    r0 = c2.hook(log, "code-photo", {"id": pid, "file": str(small)})
    check("photo: the Mac kept it", r0 and "failure" not in r0, r0)
    m = n_prompts()
    r = say("What single word is written in this picture? Answer with the word only.", photos=[pid])
    got = tw.wait_for(lambda: prompts_after(m), 20, 0.3) or []
    check("photo: delivered", ok_reply(r), r)
    check("photo: one image block with the words", got and got[0][1] == 1 and "single word" in got[0][0], got[:1])
    wait_idle()
    ans = tw.assistant_texts(tw.transcript(S.sid))[-1:]
    check("photo: Claude read the picture", ans and ans[0].strip(), ans)
    check("photo: front app unchanged", front_same("photo"))


@case
def draft():
    keys("my own draft here")
    time.sleep(0.8)
    before = box_line()
    m = n_prompts()
    r = say("Reply with exactly: TTY DRAFT", timeout=20)
    check("draft: the reply waits (waitingDraft)", "waitingDraft" in json.dumps(r), r)
    time.sleep(3)
    after = box_line()
    check("draft: the owner's draft untouched, nothing typed", before == after and "my own draft here" in (after or ""), f"{before!r} -> {after!r}")
    check("draft: nothing reached the transcript", not prompts_after(m))
    # Cancel: the reply ends; the draft stays.
    c2.hook(log, "code-iterm", {"session": ref(), "kind": "cancelReply"})
    time.sleep(2.5)
    check("draft: after Cancel still nothing typed", box_line() == before and not prompts_after(m), box_line())
    # The harness clears its own draft (Ctrl+E then Backspaces) for the next case.
    keys("\x05" + "\x7f" * 30)
    time.sleep(0.6)
    # Wait path: a draft, then the owner clears it, then the reply goes by itself.
    keys("draft two")
    time.sleep(0.6)
    before2 = c2.hook(log, "code-say", {"session": ref(), "text": "Reply with exactly: TTY AFTER DRAFT"}, wait=False)
    time.sleep(3)
    keys("\x05" + "\x7f" * 12)
    got = tw.wait_for(lambda: [p for p in prompts_after(m) if "AFTER DRAFT" in p[0]], 20, 0.4)
    check("draft: the reply goes once the box is empty", got, got)
    wait_idle()


@case
def busy_wait():
    """Gate 0: a reply sent while Claude works waits in Ferry Host and goes once the turn ends."""
    before = c2.hook(log, "code-say", {"session": ref(), "text": "Count from 1 to 150, one number per line, then say DONE."}, wait=False)
    c2.wait_result(log, "code-say", before, 30)   # its own result first, so the next one is the reply's
    tw.wait_for(lambda: status() == "busy", 20, 0.2)
    m = n_prompts()
    t0 = time.monotonic()
    r = say("Reply with exactly: TTY AFTER TURN", timeout=30)
    check("busy: the reply waits (queued)", "queued" in json.dumps(r), r)
    typed_during = [p for p in prompts_after(m) if "AFTER TURN" in p[0]] if status() == "busy" else []
    check("busy: nothing typed while Claude works", not typed_during, typed_during)
    got = tw.wait_for(lambda: [p for p in prompts_after(m) if "AFTER TURN" in p[0]], 120, 0.5)
    check("busy: it goes after the turn", got, f"after {time.monotonic() - t0:.1f} s")
    check("busy: front app unchanged", front_same("busy"))
    wait_idle()


@case
def menu_commands():
    r = say("/config", timeout=20)
    check("menu command refused", failure(r) == "Opens a menu in iTerm. Type at the Mac to use it.", r)
    r = say("/model sonnet", timeout=20)
    check("model command refused", failure(r) == "A session in iTerm keeps its model and effort. Bring it here to change them.", r)


@case
def mode():
    r = c2.hook(log, "code-control", {"session": ref(), "mode": "plan"})
    check("mode: plan read from the footer", "plan" in json.dumps(r), r)
    check("mode: the footer says plan", "plan mode on" in screen("mode-plan").lower())
    r = c2.hook(log, "code-control", {"session": ref(), "mode": "default"})
    check("mode: back to manual", "default" in json.dumps(r) and "manual mode on" in screen().lower(), r)
    check("mode: front app unchanged", front_same("mode"))


@case
def typing_gate():
    """Gate 4 through the test hook: the owner reads as typing for 8 s while the session is iTerm's current one."""
    # Gate 4 applies only when iTerm is in front with this session current: bring it forward for this case.
    c2.hook(log, "code-iterm", {"session": ref(), "kind": "select"})
    time.sleep(0.6)
    check("Type at the Mac: iTerm in front", tw.front_bundle() == "com.googlecode.iterm2", tw.front_bundle())
    c2.hook(log, "code-tty-typing", "8")
    m = n_prompts()
    t0 = time.monotonic()
    r = say("Reply with exactly: TTY AFTER TYPING", timeout=60)
    first = time.monotonic() - t0
    check("typing: the reply waits (waitingTyping)", "waitingTyping" in json.dumps(r), r)
    got = tw.wait_for(lambda: [p for p in prompts_after(m) if "AFTER TYPING" in p[0]], 40, 0.4)
    took = time.monotonic() - t0
    check("typing: it goes after 5 quiet seconds", got and took >= 8, f"answered {first:.1f} s, typed after {took:.1f} s")
    wait_idle()
    c2.hook(log, "code-tty-typing", "0")
    tw.restore_front(S.front)


@case
def dialog():
    """A permission dialog: the reply waits (CODE-SAY-1), nothing goes into the dialog, then it goes once answered."""
    marker = WS / "tty-dialog.txt"
    marker.unlink(missing_ok=True)
    seen0 = {a["id"] for a in c2.snapshot().get("asks", [])}
    say("Use the Bash tool to run exactly this command and nothing else: touch tty-dialog.txt", timeout=30)
    ask = tw.wait_for(lambda: next((a for a in c2.snapshot().get("asks", []) if a["id"] not in seen0), None), 40, 0.2)
    check("dialog: Ferry holds the ask", ask, ask and ask.get("tool"))
    if not ask:
        return
    time.sleep(1.0)
    m = n_prompts()
    r = say("Reply with exactly: TTY AFTER DIALOG", timeout=20)
    check("dialog: the reply waits (queued)", "queued" in json.dumps(r), r)
    time.sleep(2)
    check("dialog: no marker, the dialog untouched", not marker.exists() and "Do you want to proceed" in screen("dialog-open"))
    c2.hook(log, "code-answer", {"askID": ask["id"], "digest": ask["digest"], "decision": {"deny": {}}}, wait=False)
    got = tw.wait_for(lambda: [p for p in prompts_after(m) if "AFTER DIALOG" in p[0]], 60, 0.4)
    check("dialog: the reply goes once the dialog closed", got, got)
    check("dialog: no marker after", not marker.exists())
    wait_idle()


@case
def screens():
    # An editor at rest: refused at once.
    keys("\x07")
    time.sleep(1.5)
    screen("refuse-editor")
    m = n_prompts()
    r = say("must not be typed", timeout=20)
    check("editor over the box: refused", failure(r) == "An editor is open in that window. Close it at the Mac, then try again.", r)
    keys(ESC + ":q!\r")
    time.sleep(2.0)
    check("editor: nothing reached the transcript", not prompts_after(m))
    # A menu open: Claude Code reports the session waiting, so the reply waits (lead decision on review F4), nothing goes
    # into the menu, and it goes once the menu is closed at the Mac.
    keys("\x1b[200~/model\x1b[201~")
    time.sleep(0.4)
    keys("\r")
    time.sleep(1.5)
    screen("menu-open")
    m = n_prompts()
    t0 = c2.hook(log, "code-say", {"session": ref(), "text": "Reply with exactly: TTY AFTER MENU"}, wait=False)
    r = c2.wait_result(log, "code-say", t0, 20)
    check("menu over the box: the reply waits", "queued" in json.dumps(r) or "failure" in json.dumps(r), r)
    time.sleep(3)
    check("menu: nothing typed while the menu is open", not prompts_after(m) and "Select model" in screen())
    keys(ESC)
    got = tw.wait_for(lambda: [p for p in prompts_after(m) if "AFTER MENU" in p[0]], 30, 0.4)
    check("menu: after it closed the reply went, exactly", got and got[0][0] == "Reply with exactly: TTY AFTER MENU", got)
    wait_idle()


@case
def vim():
    c2.hook(log, "code-tty-vim", ACCOUNT)
    r = say("must not be typed", timeout=20)
    check("vim account: refused", failure(r) == "Typing is off for this account: Claude Code uses vim keys in it. Type at the Mac.", r)
    c2.hook(log, "code-tty-vim", "")


@case
def interrupt_putback():
    """Esc before Claude's answer starts: Claude Code puts the prompt back; Ferry takes it out (CODE-TTY-11)."""
    m = n_prompts()
    c2.hook(log, "code-say", {"session": ref(), "text": "Write a 600-word story about a lighthouse keeper."}, wait=False)
    tw.wait_for(lambda: status() == "busy", 20, 0.2)
    r = c2.hook(log, "code-interrupt", ref())
    time.sleep(1.0)
    b = box_line()
    check("interrupt early: answered putBack or done", r and ("putBack" in json.dumps(r) or "done" in json.dumps(r)), r)
    if "putBack" in json.dumps(r):
        check("interrupt early: the box is empty again", b is not None and b.strip() in ("❯", "") or (b or "").startswith("❯ Try"), repr(b))
    wait_idle(30)
    keys("\x05" + "\x7f" * 60)


@case
def interrupt_mid():
    c2.hook(log, "code-say", {"session": ref(), "text": "Write a 1500-word story about a lighthouse keeper, in full, with no headings."}, wait=False)
    tw.wait_for(lambda: status() == "busy", 20, 0.2)
    time.sleep(6)
    mark = tw.transcript(S.sid).stat().st_size
    r = c2.hook(log, "code-interrupt", ref())
    raw = tw.transcript(S.sid).read_bytes()[mark:].decode(errors="replace")
    check("interrupt mid-answer: done", r and "done" in json.dumps(r), r)
    check("interrupt mid-answer: the transcript says interrupted", "interrupted" in raw.lower())
    check("interrupt mid-answer: idle after", wait_idle(15))
    check("interrupt: front app unchanged", front_same("interrupt"))


@case
def suspended():
    keys("\x1a")
    time.sleep(1.5)
    r = say("must not be typed", timeout=20)
    check("suspended: refused", failure(r) == "Claude is suspended in that window (Ctrl+Z).", r)
    keys("fg", True)
    time.sleep(2.5)


@case
def bring():
    """Bring here needs Claude at rest (lead decision on review F2): during a turn it fails at once; at rest the session
    moves to the background through the writer."""
    c2.hook(log, "code-say", {"session": ref(), "text": "Count slowly from 1 to 30, one number per line."}, wait=False)
    tw.wait_for(lambda: status() == "busy", 20, 0.3)
    t0 = time.monotonic()
    r = c2.hook(log, "code-bring", ref(), timeout=30)
    took = time.monotonic() - t0
    check("bring here during a turn: fails at once", failure(r) == "Claude is working. Bring here when it finishes, or Interrupt first." and took < 10,
          f"{took:.1f} s {r}")
    wait_idle()
    r = c2.hook(log, "code-bring", ref(), timeout=60)
    check("bring here at rest: the session continues in the background", r and "codeStarted" in json.dumps(r), r)
    check("bring here: front app unchanged", front_same("bring"))
    st = ((r or {}).get("value") or {}).get("codeStarted") or {}
    S.bg = (st.get("_0") or st).get("backgroundID") if isinstance(st, dict) else None


@case
def interrupt_waiting():
    """Review F1: a reply waits for the turn; Interrupt is not queued behind it: it stops the turn at once, and the
    waiting reply is cancelled, never typed."""
    c2.hook(log, "code-say", {"session": ref(), "text": "Write a 1500-word story about a lighthouse keeper, in full, with no headings."}, wait=False)
    tw.wait_for(lambda: status() == "busy", 20, 0.2)
    m = n_prompts()
    r = say("Reply with exactly: MUST NOT GO AFTER INTERRUPT", timeout=20)
    check("interrupt over a waiting reply: the reply waits (queued)", "queued" in json.dumps(r), r)
    mark = c2.HOSTLOG.stat().st_size
    t0 = time.monotonic()
    ri = c2.hook(log, "code-interrupt", ref(), timeout=45)
    took = time.monotonic() - t0
    check("interrupt over a waiting reply: answered within 15 s", ri and "failure" not in ri and took < 15, f"{took:.1f} s {ri}")
    check("interrupt over a waiting reply: idle after", wait_idle(20))
    time.sleep(4)
    check("interrupt over a waiting reply: the waiting reply never typed", not [p for p in prompts_after(m) if "MUST NOT GO" in p[0]])
    hl = c2.hostlog_since(mark)
    check("interrupt over a waiting reply: the reply ended as interrupted", "Interrupted, so this reply was not sent." in hl, hl[-300:])
    keys("\x05" + "\x7f" * 60)


@case
def exit_refused():
    r = say("/exit", timeout=20)
    check("/exit refused", failure(r) == "Ferry does not end a session in an iTerm window. Type at the Mac to do it there.", r)
    r = say("/bg", timeout=20)
    check("/bg typed by hand refused with Bring here", failure(r) == "Use Bring here in the session's menu to move it to the background.", r)


@case
def exited():
    """After the session left the window (or exited), a reply must never reach the shell."""
    before = screen("exited-before")
    r = say("must not be typed into the shell", timeout=20)
    time.sleep(1)
    after = screen("exited-after")
    check("exited: refused", failure(r) is not None, r)
    check("exited: the shell got nothing", "into the shell" not in after, after[-200:])


ORDER = ["single", "two_lines", "arabic", "quotes", "esc", "long", "photo", "draft", "busy_wait", "menu_commands", "exit_refused", "mode",
         "screens", "vim", "dialog", "typing_gate", "interrupt_putback", "interrupt_mid", "interrupt_waiting", "suspended", "bring", "exited"]


def main():
    names = sys.argv[1:] or ORDER
    WS.mkdir(parents=True, exist_ok=True)
    (WS / ".claude").mkdir(exist_ok=True)
    hooks = json.loads((HERE.parent / "code-c1" / "ferry-hooks-session.json").read_text())
    (WS / ".claude" / "settings.local.json").write_text(json.dumps(hooks, indent=2))
    S.uid, S.tty, S.front = tw.open_window(log)
    try:
        row = tw.start_claude(S.uid, S.tty, WS, log, extra="--permission-mode default")
        if not row:
            check("the test claude started", False, tw.contents(S.uid)[-400:])
            return
        S.pid, S.sid = row["pid"], row["sessionId"]
        time.sleep(4)
        say("Reply with exactly: READY")
        wait_idle()
        for n in names:
            try:
                CASES[n]()
            except Exception as e:  # noqa: BLE001
                check(f"{n}: no exception", False, repr(e))
    finally:
        if getattr(S, "bg", None):
            subprocess.run(["claude", "stop", S.bg], env=tw.ENV, capture_output=True, timeout=30)
            subprocess.run(["claude", "rm", S.bg], env=tw.ENV, capture_output=True, timeout=30)
        try:
            if S.pid and tw.subprocess.run(["ps", "-p", str(S.pid)], capture_output=True).returncode == 0:
                keys("\x05" + "\x7f" * 80)
                keys("\x1b[200~/exit\x1b[201~")
                time.sleep(0.5)
                keys("\r")
                time.sleep(2)
        finally:
            tw.close(S.uid, S.front)
        res = {"checks": checks, "passed": sum(c["ok"] for c in checks.values()), "total": len(checks),
               "session": {"sid": S.sid, "pid": S.pid}}
        (OUT / "result.json").write_text(json.dumps(res, indent=2, ensure_ascii=False))
        log(f"RESULT {res['passed']} of {res['total']}")


if __name__ == "__main__":
    main()
