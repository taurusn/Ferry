"""Lane tty-ferry-2: Night screenshots of an iTerm session on the simulator, English and Arabic, through the Debug Ferry
Host (spikes/code-term/host.sh).

Ferry's own appearance setting decides Paper or Night (the system switch does not, when it is set to Paper), so this
sets it to Night in the app's defaults while Ferry is stopped, and puts the value it found back at the end. The system
appearance stays light, so the shots show Ferry's own setting at work. Nothing is tapped unless Code is on screen (on
the Pad a tap is a click on the Mac). One reply is sent from the phone so the Night shot shows it arriving.

Needs: the Debug host up, the simulator lock held by the caller, Ferry installed. Opens one iTerm test window after the
Mac has been idle 10 minutes and closes it. Run: python3 -I spikes/code-term/sim_night.py   Output: out/sim-night/
"""
import json
import os
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE / "s15full"))
sys.path.insert(0, str(HERE.parent / "code-c2"))
import tw  # noqa: E402
import c2  # noqa: E402

# Standalone on purpose: probe_tty and sim_tty open their own events.log for writing when imported.
SIM = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
OUT = HERE / "out" / "sim-night"
OUT.mkdir(parents=True, exist_ok=True)
WS = HERE / "ws-host"
NAME = "ferry-tty-night"
log = c2.Log(OUT / "events.log")
checks = {}

# The test window by unique id: `session id <uid> of tab k of window id w`, never a loop item re-resolved by index.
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


tw.write = safe_write
tw.contents = safe_contents


class st:
    """The few simulator helpers sim_tty.py has, by accessibility label with idb."""

    @staticmethod
    def check(name, ok, detail=""):
        checks[name] = {"ok": bool(ok), "detail": str(detail)[:600]}
        log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")

    @staticmethod
    def shot(name):
        p = OUT / f"{name}.png"
        subprocess.run(["xcrun", "simctl", "io", SIM, "screenshot", str(p)], capture_output=True)
        log(f"SHOT {p.name}")

    @staticmethod
    def elements():
        r = subprocess.run(["idb", "ui", "describe-all", "--udid", SIM], capture_output=True, text=True, timeout=30)
        try:
            return json.loads(r.stdout)
        except Exception:  # noqa: BLE001
            return []

    @staticmethod
    def find(label, contains=False):
        for e in st.elements():
            t = (e.get("AXLabel") or "") + " " + (e.get("AXValue") or "") + " " + (e.get("title") or "")
            if (label in t) if contains else (e.get("AXLabel") == label):
                return e
        return None

    @staticmethod
    def tap_el(e):
        f = e["frame"]
        subprocess.run(["idb", "ui", "tap", "--udid", SIM, str(round(f["x"] + f["width"] / 2)), str(round(f["y"] + f["height"] / 2))],
                       capture_output=True, text=True)

    @staticmethod
    def tap(label, contains=False, wait=8.0):
        end = time.monotonic() + wait
        while time.monotonic() < end:
            e = st.find(label, contains)
            if e:
                st.tap_el(e)
                log(f"TAP {label}")
                return True
            time.sleep(0.5)
        log(f"TAP {label}: not found")
        return False


# Ferry reads its settings from the plist in its own data container; `defaults` with the bare bundle id would write the
# device-wide domain instead (the first try at 05:41 did that, and the shots came out in Paper). The domain is the
# container plist's path, through the simulator's own `defaults`, so its preferences daemon stays consistent.
DOMAIN = None


def container_domain():
    r = subprocess.run(["xcrun", "simctl", "get_app_container", SIM, "com.hatim.ferry", "data"], capture_output=True, text=True)
    path = r.stdout.strip()
    return f"{path}/Library/Preferences/com.hatim.ferry" if path.startswith("/") else None


def defaults_hex():
    r = subprocess.run(["xcrun", "simctl", "spawn", SIM, "defaults", "export", DOMAIN, "-"], capture_output=True)
    import plistlib
    try:
        d = plistlib.loads(r.stdout).get("inputSettings")
    except Exception:  # noqa: BLE001
        d = None
    return d


def write_settings(data):
    subprocess.run(["xcrun", "simctl", "spawn", SIM, "defaults", "write", DOMAIN, "inputSettings", "-data", data.hex()],
                   capture_output=True)


def ground(png):
    """The page ground's brightness (0 to 255) at the middle of an empty part of the screen, read from the
    screenshot's own pixels (converted to BMP by sips): the witness for Night, not the setting."""
    bmp = OUT / (png.stem + ".bmp")
    subprocess.run(["sips", "-s", "format", "bmp", str(png), "--out", str(bmp)], capture_output=True)
    b = bmp.read_bytes()
    bmp.unlink(missing_ok=True)
    off = int.from_bytes(b[10:14], "little")
    w = int.from_bytes(b[18:22], "little", signed=True)
    h = int.from_bytes(b[22:26], "little", signed=True)
    bpp = int.from_bytes(b[28:30], "little") // 8
    row = (w * bpp + 3) & ~3
    x, y = w // 2, int(abs(h) * 0.62)
    yy = abs(h) - 1 - y if h > 0 else y
    i = off + yy * row + x * bpp
    blue, green, red = b[i], b[i + 1], b[i + 2]
    return round(0.299 * red + 0.587 * green + 0.114 * blue)


def night_shot(name):
    st.shot(name)
    g = ground(OUT / f"{name}.png")
    st.check(f"{name}: the ground is Night (dark) in the screenshot", g < 90, f"brightness {g}")


def launch(lang):
    subprocess.run(["xcrun", "simctl", "ui", SIM, "appearance", "light"], capture_output=True)
    env = dict(os.environ, SIMCTL_CHILD_FERRY_START_MODE="code")
    loc = {"en": ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"], "ar": ["-AppleLanguages", "(ar)", "-AppleLocale", "ar_SA"]}[lang]
    subprocess.run(["xcrun", "simctl", "launch", "--terminate-running-process", SIM, "com.hatim.ferry"] + loc, capture_output=True, env=env)
    time.sleep(6)


def on_code():
    return st.find("Sessions") is not None or st.find("الجلسات", contains=True) is not None


def main():
    WS.mkdir(parents=True, exist_ok=True)
    (WS / ".claude").mkdir(exist_ok=True)
    (WS / ".claude" / "settings.local.json").write_text((HERE.parent / "code-c1" / "ferry-hooks-session.json").read_text())
    global DOMAIN
    subprocess.run(["xcrun", "simctl", "terminate", SIM, "com.hatim.ferry"], capture_output=True)
    DOMAIN = container_domain()
    if not DOMAIN:
        st.check("Ferry's data container found", False)
        return
    log(f"settings domain: ...{DOMAIN[-60:]}")
    original = defaults_hex()
    log(f"Ferry's settings before: {json.loads(original).get('appearance') if original else 'none saved'}")
    uid, tty, front = tw.open_window(log)
    sid = pid = None
    try:
        row = tw.start_claude(uid, tty, WS, log, extra=f"--permission-mode default --name {NAME}")
        st.check("a Haiku session runs in the iTerm test window", row, row and row.get("sessionId"))
        if not row:
            return
        sid, pid = row["sessionId"], row["pid"]
        time.sleep(4)
        subprocess.run([str(c2.HOSTCTL), "code-grant:iPhone 17 Pro:answer,steer"], capture_output=True)
        s = json.loads(original) if original else {}
        s["appearance"] = "night"
        write_settings(json.dumps(s, separators=(",", ":")).encode())
        after = defaults_hex()
        st.check("Ferry's own appearance set to Night", after and json.loads(after).get("appearance") == "night", after and json.loads(after).get("appearance"))
        launch("en")
        st.check("English: Ferry opened on Code", on_code())
        if not on_code():
            return
        st.check("English: the iTerm session in the list", st.tap(NAME, contains=True, wait=25))
        time.sleep(3)
        night_shot("01-session-night-en")
        field = st.find("Reply in iTerm on the Mac", contains=True)
        st.check("English: the composer says Reply in iTerm on the Mac", field)
        if field:
            st.tap_el(field)
            time.sleep(1)
            subprocess.run(["idb", "ui", "text", "--udid", SIM, "Reply with exactly: NIGHT TTY OK"], capture_output=True)
            time.sleep(1)
            before = len(tw.user_prompts(tw.transcript(sid)))
            st.tap("Send to Claude")
            got = tw.wait_for(lambda: [p for p in tw.user_prompts(tw.transcript(sid))[before:] if "NIGHT TTY OK" in p[0]], 60, 0.2)
            st.check("English: the reply reached the iTerm session exactly", got and got[0][0] == "Reply with exactly: NIGHT TTY OK", got)
            said = tw.wait_for(lambda: [t for t in tw.assistant_texts(tw.transcript(sid)) if "NIGHT TTY OK" in t], 60, 0.5)
            st.check("English: Claude answered", said, said)
            time.sleep(3)
            night_shot("02-after-reply-night-en")
        launch("ar")
        st.check("Arabic: Ferry opened on Code", on_code())
        if not on_code():
            return
        st.check("Arabic: the iTerm session in the list", st.tap(NAME, contains=True, wait=25))
        time.sleep(3)
        night_shot("03-session-night-ar")
    finally:
        subprocess.run([str(c2.HOSTCTL), "code-grant:iPhone 17 Pro:none"], capture_output=True)
        subprocess.run(["xcrun", "simctl", "terminate", SIM, "com.hatim.ferry"], capture_output=True)
        if original:
            write_settings(original)
            back = defaults_hex()
            log(f"Ferry's settings put back: {json.loads(back).get('appearance') if back else 'none'}")
            checks["settings put back"] = {"ok": back == original, "detail": ""}
        subprocess.run(["xcrun", "simctl", "ui", SIM, "appearance", "light"], capture_output=True)
        if pid and subprocess.run(["ps", "-p", str(pid)], capture_output=True).returncode == 0:
            tw.write(uid, "\x05" + "\x7f" * 60, False)
            tw.write(uid, "\x1b[200~/exit\x1b[201~", False)
            time.sleep(0.5)
            tw.write(uid, "", True)
            time.sleep(2)
        tw.close(uid, front)
        passed = bool(checks) and all(c["ok"] for c in checks.values())
        (OUT / "result.json").write_text(json.dumps({"session": sid, "checks": checks, "passed": passed}, indent=2, ensure_ascii=False))
        log(f"RESULT {'PASS' if passed else 'FAIL'} {sum(c['ok'] for c in checks.values())}/{len(checks)}")


if __name__ == "__main__":
    main()
