"""Spike S15: type into a Claude Code session that lives in an iTerm window, from outside, without
bringing the window forward and without moving the session to the background.

Every write goes to one iTerm session found by its unique id (the test window this script opens),
and only after checking that the test `claude` is still the foreground process of that terminal.
Nothing is ever written to any other iTerm session.

Questions (each answered from the transcript or the screen, never from what was sent):
  Q1  a bracketed paste written with `write text ... newline NO`, then Enter, arrives as one prompt
  Q2  a multi-line reply stays one prompt (no early send at the first line break)
  Q3  an image path pasted alone attaches as [Image #n], then the words, then Enter
  Q4  Esc written to the session interrupts a running turn
  Q5  Ctrl+U cuts a half-typed draft and Ctrl+Y puts it back after the reply is sent
  Q6  Shift+Tab (ESC [ Z) cycles the permission mode
  Q7  none of the writes changes the frontmost app on the Mac
  Q8  the foreground check: the test claude is the terminal's foreground process while it runs,
      and is not once it has exited (so nothing would be typed into the shell)

Run: python3 -I spikes/code-term/s15.py
"""
import glob
import json
import os
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
WS = HERE.parent / "code-ws"
OUT = HERE / "out"
OUT.mkdir(parents=True, exist_ok=True)
PHOTO = pathlib.Path.home() / ".lanes" / "ferry-media" / "cedar.jpg"
T0 = time.monotonic()
LOG = []
RESULT = {}

ESC = "\x1b"
PASTE_ON, PASTE_OFF = ESC + "[200~", ESC + "[201~"


def log(m):
    line = f"{time.monotonic() - T0:7.2f}s  {m}"
    LOG.append(line)
    print(line, flush=True)


def osa(lines, *argv, timeout=20):
    args = ["osascript"]
    for l in lines:
        args += ["-e", l]
    p = subprocess.run(args + list(argv), capture_output=True, text=True, timeout=timeout)
    return p.returncode, p.stdout.strip(), p.stderr.strip()


ENV = {k: v for k, v in os.environ.items()
       if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}


def agents():
    p = subprocess.run(["claude", "agents", "--json", "--all"], cwd=WS, env=ENV, capture_output=True, text=True, timeout=30)
    try:
        return json.loads(p.stdout)
    except Exception:  # noqa: BLE001
        return []


def frontmost():
    _, out, _ = osa(['tell application "System Events" to get name of first process whose frontmost is true'])
    return out


FIND = ['on run argv',
        'tell application id "com.googlecode.iterm2"',
        'repeat with w in windows', 'repeat with t in tabs of w', 'repeat with s in sessions of t',
        'if unique id of s is (item 1 of argv) then']
FIND_END = ['end if', 'end repeat', 'end repeat', 'end repeat', 'end tell', 'return "none"', 'end run']


def write(uid, text, newline):
    code, out, err = osa(FIND + ['tell s to write text (item 2 of argv) newline ((item 3 of argv) is "1")', 'return "sent"'] + FIND_END,
                         uid, text, "1" if newline else "0")
    return out == "sent", err


def contents(uid):
    _, out, _ = osa(FIND + ['return contents of s'] + FIND_END, uid)
    return out


def foreground_is(pid, tty):
    """True when `pid` leads the foreground process group of `tty` (what Ferry Host would check)."""
    p = subprocess.run(["ps", "-o", "pid=,pgid=,tpgid=,stat=", "-p", str(pid)], capture_output=True, text=True)
    parts = p.stdout.split()
    if len(parts) < 4:
        return False
    _, pgid, tpgid, stat = parts[:4]
    return pgid == tpgid and "+" in stat


def transcript(sid):
    hits = glob.glob(str(pathlib.Path.home() / ".claude" / "projects" / "*" / f"{sid}.jsonl"))
    return pathlib.Path(hits[0]) if hits else None


def entries(path):
    out = []
    if not path or not path.exists():
        return out
    for line in path.read_text(errors="replace").splitlines():
        try:
            out.append(json.loads(line))
        except Exception:  # noqa: BLE001
            pass
    return out


def user_prompts(path):
    """User turns as (text, image_count), skipping tool results and meta lines."""
    res = []
    for e in entries(path):
        if e.get("type") != "user" or e.get("isMeta"):
            continue
        c = e.get("message", {}).get("content")
        if isinstance(c, str):
            res.append((c, 0))
        elif isinstance(c, list):
            if any(b.get("type") == "tool_result" for b in c if isinstance(b, dict)):
                continue
            text = "\n".join(b.get("text", "") for b in c if isinstance(b, dict) and b.get("type") == "text")
            imgs = sum(1 for b in c if isinstance(b, dict) and b.get("type") == "image")
            res.append((text, imgs))
    return res


def assistant_texts(path):
    res = []
    for e in entries(path):
        if e.get("type") != "assistant":
            continue
        for b in e.get("message", {}).get("content", []) or []:
            if isinstance(b, dict) and b.get("type") == "text":
                res.append(b.get("text", ""))
    return res


def wait_for(cond, secs, step=0.4):
    end = time.monotonic() + secs
    while time.monotonic() < end:
        v = cond()
        if v:
            return v
        time.sleep(step)
    return None


def main():
    front0 = frontmost()
    log(f"frontmost before: {front0}")
    code, out, err = osa(['tell application id "com.googlecode.iterm2"', 'set w to (create window with default profile)',
                          'tell current session of w to return (unique id) & " " & (tty)', 'end tell'])
    if code != 0 or " " not in out:
        log(f"could not open a test window: {err}")
        return
    uid, tty = out.split(" ", 1)
    log(f"test window: session {uid} on {tty}; frontmost now {frontmost()}")
    RESULT["window"] = {"uid": uid, "tty": tty}
    cmd = f"cd {WS} && env -u CLAUDE_CONFIG_DIR claude --setting-sources local --model haiku"
    write(uid, cmd, True)
    row = wait_for(lambda: next((a for a in agents() if a.get("cwd") == str(WS) and a.get("kind") == "interactive"
                                 and a.get("pid") and subprocess.run(["ps", "-o", "tty=", "-p", str(a["pid"])], capture_output=True, text=True).stdout.strip() in tty), None), 40, 1.0)
    if not row:
        log("the test claude did not show in claude agents")
        log(contents(uid)[-800:])
        return finish(uid)
    pid, sid = row["pid"], row["sessionId"]
    log(f"test claude pid {pid} session {sid}")
    time.sleep(3)
    path = transcript(sid)

    def guarded_write(text, newline):
        if not foreground_is(pid, tty):
            log("guard: test claude is not in the foreground; nothing written")
            return False
        ok, err = write(uid, text, newline)
        if not ok:
            log(f"write failed: {err}")
        return ok

    def send(text):
        guarded_write(PASTE_ON + text + PASTE_OFF, False)
        time.sleep(0.4)
        return guarded_write("", True)

    def turn_done(n_before):
        return lambda: len(assistant_texts(transcript(sid))) > n_before and agents_status() != "busy"

    def agents_status():
        r = next((a for a in agents() if a.get("sessionId") == sid), {})
        return r.get("status")

    # Q8 (first half)
    RESULT["Q8_foreground_while_running"] = foreground_is(pid, tty)
    log(f"Q8 foreground while running: {RESULT['Q8_foreground_while_running']}")

    # Q1
    fronts = []
    n = len(assistant_texts(transcript(sid)))
    send("Reply with exactly: ALPHA 41")
    fronts.append(frontmost())
    wait_for(turn_done(n), 60)
    path = transcript(sid)
    ups, ans = user_prompts(path), assistant_texts(path)
    RESULT["Q1"] = {"prompt": ups[-1][0] if ups else None, "answer": ans[-1] if ans else None,
                    "pass": bool(ups and ups[-1][0].strip() == "Reply with exactly: ALPHA 41" and ans and "ALPHA 41" in ans[-1])}
    log(f"Q1 {RESULT['Q1']}")

    # Q2
    n = len(assistant_texts(path))
    send("First line of a two-line reply.\nSecond line: reply with exactly BETA 52")
    fronts.append(frontmost())
    wait_for(turn_done(n), 60)
    path = transcript(sid)
    ups, ans = user_prompts(path), assistant_texts(path)
    two = ups[-1][0] if ups else ""
    RESULT["Q2"] = {"prompt": two, "answer": ans[-1] if ans else None,
                    "pass": "First line" in two and "BETA 52" in two and ans and "BETA 52" in ans[-1]}
    log(f"Q2 {RESULT['Q2']}")

    # Q3
    n = len(assistant_texts(path))
    guarded_write(PASTE_ON + str(PHOTO) + PASTE_OFF, False)
    time.sleep(1.5)
    screen = contents(uid)
    marker = "[Image #1]" in screen
    guarded_write(PASTE_ON + " What single word is written in this picture? Answer with the word only." + PASTE_OFF, False)
    time.sleep(0.4)
    guarded_write("", True)
    fronts.append(frontmost())
    wait_for(turn_done(n), 90)
    path = transcript(sid)
    ups, ans = user_prompts(path), assistant_texts(path)
    RESULT["Q3"] = {"marker_on_screen": marker, "images_in_prompt": ups[-1][1] if ups else 0,
                    "answer": ans[-1] if ans else None, "pass": bool(ups and ups[-1][1] >= 1)}
    log(f"Q3 {RESULT['Q3']}")

    # Q5: a draft typed at the prompt (unbracketed, like keys), then Ctrl+U, the reply, Enter, Ctrl+Y
    guarded_write("DRAFT KEEP 77", False)
    time.sleep(0.6)
    before = contents(uid)
    n = len(assistant_texts(path))
    guarded_write("\x15", False)
    time.sleep(0.3)
    cleared = "DRAFT KEEP 77" not in contents(uid)[-600:]
    send("Reply with exactly: GAMMA 63")
    wait_for(turn_done(n), 60)
    guarded_write("\x19", False)
    time.sleep(0.8)
    after = contents(uid)
    path = transcript(sid)
    ups = user_prompts(path)
    RESULT["Q5"] = {"draft_seen": "DRAFT KEEP 77" in before[-600:], "cleared_by_ctrl_u": cleared,
                    "sent_prompt": ups[-1][0] if ups else None,
                    "draft_restored_by_ctrl_y": "DRAFT KEEP 77" in after[-600:]}
    log(f"Q5 {RESULT['Q5']}")
    # clear whatever Ctrl+Y put back
    guarded_write("\x15", False)
    time.sleep(0.3)

    # Q6
    s1 = contents(uid)[-400:]
    guarded_write(ESC + "[Z", False)
    time.sleep(1.0)
    s2 = contents(uid)[-400:]
    RESULT["Q6"] = {"footer_before": s1.strip().splitlines()[-1:] if s1.strip() else [],
                    "footer_after": s2.strip().splitlines()[-1:] if s2.strip() else [], "changed": s1 != s2}
    log(f"Q6 {RESULT['Q6']}")
    guarded_write(ESC + "[Z", False)  # cycle on
    time.sleep(0.6)
    guarded_write(ESC + "[Z", False)
    time.sleep(0.6)

    # Q4
    n_prompts = len(user_prompts(path))
    send("Write the numbers from 1 to 600, each on its own line, with no other text.")
    wait_for(lambda: agents_status() == "busy", 20, 0.3)
    time.sleep(1.5)
    guarded_write(ESC, False)
    time.sleep(3)
    path = transcript(sid)
    raw = path.read_text(errors="replace") if path else ""
    RESULT["Q4"] = {"interrupted_marker": "Request interrupted by user" in raw[-4000:], "status_after": agents_status()}
    log(f"Q4 {RESULT['Q4']}")

    # Q7
    fronts.append(frontmost())
    RESULT["Q7"] = {"before": front0, "during": fronts, "pass": all(f == front0 for f in fronts)}
    log(f"Q7 {RESULT['Q7']}")

    # Q8 (second half): exit claude, then the guard must refuse
    guarded_write("/exit", True)
    wait_for(lambda: not any(a.get("sessionId") == sid and a.get("kind") == "interactive" for a in agents()), 20, 1.0)
    time.sleep(1)
    RESULT["Q8_foreground_after_exit"] = foreground_is(pid, tty)
    RESULT["Q8_pass"] = RESULT["Q8_foreground_while_running"] and not RESULT["Q8_foreground_after_exit"]
    log(f"Q8 after exit: {RESULT['Q8_foreground_after_exit']}")
    finish(uid)


def finish(uid):
    osa(FIND + ['close w', 'return "closed"'] + FIND_END, uid)
    (OUT / "result.json").write_text(json.dumps(RESULT, indent=2, ensure_ascii=False))
    (OUT / "log.txt").write_text("\n".join(LOG) + "\n")
    log(f"wrote {OUT / 'result.json'}")


if __name__ == "__main__":
    if not PHOTO.exists():
        sys.exit(f"missing test picture {PHOTO}")
    main()
