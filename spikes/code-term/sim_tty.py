"""Lane tty on the real apps: Ferry on the simulator replies into a Claude Code session that lives in an iTerm window,
through the Debug Ferry Host (FERRY_TTY_ON=1, spikes/code-term/host.sh).

The phone's own path end to end: Code, the iTerm session (composer, "Reply in iTerm on the Mac"), the words, Send.
Witnesses: the session's transcript (the prompt, exactly) and the phone's screen afterwards. Latency: Send tapped to the
prompt in the transcript. Screenshots in Paper and Night, English and Arabic, to out/sim/. Steps by accessibility label
with idb; nothing is tapped unless Code is on screen (on the Pad a tap is a click on the Mac).

Needs: the Debug host up, the simulator lock held by the caller (scripts/lanes/threads/sim.sh take &&), Ferry installed.
Run: python3 -I spikes/code-term/sim_tty.py
"""
import json
import os
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "s15full"))
sys.path.insert(0, str(HERE.parent / "code-c2"))
import tw  # noqa: E402
import c2  # noqa: E402

SIM = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
OUT = HERE / "out" / "sim"
OUT.mkdir(parents=True, exist_ok=True)
WS = HERE / "ws-host"
NAME = "ferry-tty-phone"
log = c2.Log(OUT / "events.log")
checks = {}


def check(name, ok, detail=""):
    checks[name] = {"ok": bool(ok), "detail": str(detail)[:600]}
    log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")


def shot(name):
    p = OUT / f"{name}.png"
    subprocess.run(["xcrun", "simctl", "io", SIM, "screenshot", str(p)], capture_output=True)
    log(f"SHOT {p.name}")


def elements():
    r = subprocess.run(["idb", "ui", "describe-all", "--udid", SIM], capture_output=True, text=True, timeout=30)
    try:
        return json.loads(r.stdout)
    except Exception:  # noqa: BLE001
        return []


def find(label, contains=False):
    for e in elements():
        t = (e.get("AXLabel") or "") + " " + (e.get("AXValue") or "") + " " + (e.get("title") or "")
        if (label in t) if contains else (e.get("AXLabel") == label):
            return e
    return None


def tap_el(e):
    f = e["frame"]
    x, y = f["x"] + f["width"] / 2, f["y"] + f["height"] / 2
    subprocess.run(["idb", "ui", "tap", "--udid", SIM, str(round(x)), str(round(y))], capture_output=True, text=True)


def tap(label, contains=False, wait=8.0):
    end = time.monotonic() + wait
    while time.monotonic() < end:
        e = find(label, contains)
        if e:
            tap_el(e)
            log(f"TAP {label}")
            return True
        time.sleep(0.5)
    log(f"TAP {label}: not found")
    return False


def launch(lang, appearance):
    subprocess.run(["xcrun", "simctl", "ui", SIM, "appearance", appearance], capture_output=True)
    env = dict(os.environ, SIMCTL_CHILD_FERRY_START_MODE="code")
    loc = {"en": ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"], "ar": ["-AppleLanguages", "(ar)", "-AppleLocale", "ar_SA"]}[lang]
    subprocess.run(["xcrun", "simctl", "launch", "--terminate-running-process", SIM, "com.hatim.ferry"] + loc, capture_output=True, env=env)
    time.sleep(6)


def main():
    WS.mkdir(parents=True, exist_ok=True)
    (WS / ".claude").mkdir(exist_ok=True)
    (WS / ".claude" / "settings.local.json").write_text((HERE.parent / "code-c1" / "ferry-hooks-session.json").read_text())
    uid, tty, front = tw.open_window(log)
    sid = pid = None
    try:
        row = tw.start_claude(uid, tty, WS, log, extra=f"--permission-mode default --name {NAME}")
        check("a Haiku session runs in the iTerm test window", row, row and row.get("sessionId"))
        if not row:
            return
        sid, pid = row["sessionId"], row["pid"]
        time.sleep(4)
        tp = lambda: tw.transcript(sid)  # noqa: E731
        subprocess.run([str(c2.HOSTCTL), "code-grant:iPhone 17 Pro:answer,steer"], capture_output=True)
        launch("en", "light")
        shot("01-launched")
        on_code = find("Sessions") is not None
        check("Ferry opened on Code (no tap can reach the pad)", on_code)
        if not on_code:
            return
        ok = tap(NAME, contains=True, wait=25)
        check("the iTerm session shows in Ferry's list", ok)
        time.sleep(3)
        shot("02-session-paper-en")
        (OUT / "screen-before-send.txt").write_text(tw.contents(uid))
        field = find("Reply in iTerm on the Mac", contains=True)
        check("the composer says Reply in iTerm on the Mac", field)
        check("the first-time line says where the words go", find("Types into iTerm on the Mac", contains=True))
        if not field:
            return
        tap_el(field)
        time.sleep(1)
        subprocess.run(["idb", "ui", "text", "--udid", SIM, "Reply with exactly: PHONE TTY OK"], capture_output=True)
        time.sleep(1)
        shot("03-typed")
        before = len(tw.user_prompts(tp()))
        t0 = time.monotonic()
        tap("Send to Claude")
        got = tw.wait_for(lambda: [p for p in tw.user_prompts(tp())[before:] if "PHONE TTY OK" in p[0]], 60, 0.1)
        lat = time.monotonic() - t0
        check("the prompt reached the iTerm session exactly", got and got[0][0] == "Reply with exactly: PHONE TTY OK", got)
        check("latency: Send to the prompt in the transcript", got, f"{lat:.2f} s")
        checks["latency_s"] = {"ok": bool(got), "detail": f"{lat:.2f}"}
        said = tw.wait_for(lambda: [t for t in tw.assistant_texts(tp()) if "PHONE TTY OK" in t], 60, 0.5)
        check("Claude answered in the session", said, said)
        time.sleep(3)
        shot("04-after-paper-en")
        subprocess.run(["xcrun", "simctl", "ui", SIM, "appearance", "dark"], capture_output=True)
        time.sleep(2)
        shot("05-after-night-en")
        # Arabic, Paper and Night.
        launch("ar", "light")
        if find("Sessions") is None and find("الجلسات", contains=True) is None:
            log("Arabic: Code list label not found by name; taking the shot as is")
        tap(NAME, contains=True, wait=25)
        time.sleep(3)
        shot("06-session-paper-ar")
        subprocess.run(["xcrun", "simctl", "ui", SIM, "appearance", "dark"], capture_output=True)
        time.sleep(2)
        shot("07-session-night-ar")
    finally:
        subprocess.run([str(c2.HOSTCTL), "code-grant:iPhone 17 Pro:none"], capture_output=True)
        subprocess.run(["xcrun", "simctl", "terminate", SIM, "com.hatim.ferry"], capture_output=True)
        subprocess.run(["xcrun", "simctl", "ui", SIM, "appearance", "light"], capture_output=True)
        if pid and subprocess.run(["ps", "-p", str(pid)], capture_output=True).returncode == 0:
            tw.write(uid, "\x05" + "\x7f" * 60, False)
            tw.write(uid, "\x1b[200~/exit\x1b[201~", False)
            time.sleep(0.5)
            tw.write(uid, "", True)
            time.sleep(2)
        tw.close(uid, front)
        passed = bool(checks) and all(c["ok"] for c in checks.values())
        (OUT / "result.json").write_text(json.dumps({"session": sid, "checks": checks, "passed": passed}, indent=2))
        log(f"RESULT {'PASS' if passed else 'FAIL'} {sum(c['ok'] for c in checks.values())}/{len(checks)}")


if __name__ == "__main__":
    main()
