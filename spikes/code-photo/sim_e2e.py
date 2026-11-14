"""Lane threads, T1 on the real apps: Ferry on the simulator, against the Debug Ferry Host and a real Haiku session.

The phone's own path end to end: Code, the session, the photo menu, Apple's library picker, the words, Send. Witnesses:
the session's transcript (an image block and the words), Claude's answer naming a phrase only the picture holds, and
the phone's screen afterwards (the prompt with its "Photo" line). Steps are driven with idb by accessibility label;
each step screenshots to out/sim/.

Needs: the Debug host with test hooks (spikes/code-c2/host.sh), the simulator lock held by the caller, Ferry installed.
Run: python3 -I spikes/code-photo/sim_e2e.py
"""
import json
import os
import pathlib
import shutil
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "code-c2"))
import c2  # noqa: E402

SIM = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
OUT = HERE / "out" / "sim"
OUT.mkdir(parents=True, exist_ok=True)
WS = c2.HOME / "Desktop/.ferry-photo"
PHRASE = "BIRCH WREN 58"
log = c2.Log(OUT / "events.log")
checks = {}


def check(name, ok, detail=""):
    checks[name] = {"ok": bool(ok), "detail": str(detail)[:600]}
    log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")


def shot(name):
    p = OUT / f"{name}.png"
    p.unlink(missing_ok=True)
    subprocess.run(["xcrun", "simctl", "io", SIM, "screenshot", str(p)], capture_output=True)


def elements():
    r = subprocess.run(["idb", "ui", "describe-all", "--udid", SIM], capture_output=True, text=True, timeout=30)
    try:
        return json.loads(r.stdout)
    except Exception:  # noqa: BLE001
        return []


def find(label, contains=False):
    for e in elements():
        for l in (e.get("AXLabel") or "", e.get("AXValue") or "", e.get("AXPlaceholderValue") or ""):
            if (contains and label.lower() in l.lower()) or l == label:
                return e
    return None


def tap_el(e):
    f = e["frame"]
    x, y = f["x"] + f["width"] / 2, f["y"] + f["height"] / 2
    # idb takes whole points only; "201.0" is refused (silently, under capture_output).
    r = subprocess.run(["idb", "ui", "tap", "--udid", SIM, str(round(x)), str(round(y))], capture_output=True, text=True)
    if r.returncode != 0:
        log(f"tap refused: {r.stderr.strip()[:120]}")
    return round(x), round(y)


def tap(label, contains=False, wait=8.0):
    end = time.monotonic() + wait
    while time.monotonic() < end:
        e = find(label, contains)
        if e:
            xy = tap_el(e)
            log(f"tap {label!r} at {xy}")
            return True
        time.sleep(0.5)
    log(f"no element {label!r}")
    return False


def main():
    WS.mkdir(exist_ok=True)
    # The simulator reads media from outside ~/Desktop: a Desktop path makes macOS ask Hatim for Desktop access
    # (SimulatorTrampoline, 2026-11-14 20:18).
    media = c2.HOME / ".lanes/ferry-media"
    media.mkdir(parents=True, exist_ok=True)
    pic = media / "birch.jpg"
    if not pic.exists():
        subprocess.run(["swift", str(HERE / "render.swift"), PHRASE, str(pic), "3024", "4032"], capture_output=True, timeout=180)
    subprocess.run(["xcrun", "simctl", "addmedia", SIM, str(pic)], capture_output=True, timeout=60)
    log(f"added {pic} ({pic.stat().st_size} bytes, 3024x4032) to the simulator's library")
    r = c2.hook(log, "code-new", {"account": c2.HUMAIN, "folder": str(WS), "prompt": "Reply with the single word ready. Use no tools in this session.",
                                 "name": "ferry-photo-phone", "model": "haiku", "care": "askFirst"}, timeout=70)
    st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0") or {}
    sid, bg = (st.get("session") or {}).get("sessionID"), st.get("backgroundID")
    check("a Haiku session started", sid, json.dumps(r)[:200])
    if not sid:
        return
    try:
        c2.wait_until(lambda: (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle", 60, 1.5)
        tp = c2.transcript(c2.HUMAIN, sid)
        subprocess.run([str(c2.HOSTCTL), "code-grant:iPhone 17 Pro:answer,steer"], capture_output=True)
        subprocess.run(["xcrun", "simctl", "ui", SIM, "appearance", "light"], capture_output=True)
        env = dict(os.environ, SIMCTL_CHILD_FERRY_START_MODE="code")
        subprocess.run(["xcrun", "simctl", "launch", "--terminate-running-process", SIM, "com.hatim.ferry", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"],
                       capture_output=True, env=env)
        time.sleep(6)
        shot("01-launched")
        # Never tap unless Code is on screen: on the Pad a tap is a click on the Mac.
        on_code = find("Sessions") is not None
        check("Ferry opened on Code (no tap can reach the pad)", on_code)
        if not on_code:
            return
        shot("02-code")
        ok = tap("ferry-photo-phone", contains=True, wait=20)
        check("the session shows in Ferry's list on the phone", ok)
        time.sleep(3)
        shot("03-session")
        tap("Add a photo")
        time.sleep(1.2)
        shot("04-menu")
        tap("Choose from Library")
        time.sleep(3)
        shot("05-picker")
        # The newest photo is the first cell in Apple's picker; then Add (or the picker closes itself on one tap).
        els = elements()
        cells = [e for e in els if (e.get("AXLabel") or "").lower().startswith("photo") and e["frame"]["width"] > 60]
        log(f"picker cells: {[(e.get('AXLabel'), e['frame']) for e in cells[:4]]}")
        if cells:
            tap_el(sorted(cells, key=lambda e: (e["frame"]["y"], e["frame"]["x"]))[0])
        else:
            # Apple's picker runs in its own process, out of idb's sight: its first cell (the newest photo) and its
            # done mark at their places on the iPhone 17 Pro (read off 05-picker.png).
            subprocess.run(["idb", "ui", "tap", "--udid", SIM, "67", "413"], capture_output=True)
            log("tap the picker's first cell at (67, 413)")
        time.sleep(1)
        shot("06-picked")
        if not tap("Add", wait=2):
            subprocess.run(["idb", "ui", "tap", "--udid", SIM, "364", "144"], capture_output=True)
            log("tap the picker's done mark at (364, 144)")
        time.sleep(4)
        shot("07-strip")
        check("one photo waits in the composer", find("Photo 1") is not None or find("Remove photo 1") is not None)
        if not tap("Reply to Claude", contains=True, wait=4):
            fields = [e for e in elements() if e.get("type") in ("TextField", "TextArea", "TextView")]
            log(f"text fields: {[(e.get('type'), e['frame']) for e in fields]}")
            if fields:
                tap_el(fields[-1])
        time.sleep(1)
        subprocess.run(["idb", "ui", "text", "--udid", SIM, "What words are written large in this picture? Answer with just those words. Use no tools."], capture_output=True)
        time.sleep(1)
        shot("08-typed")
        mark = tp.stat().st_size
        t0 = time.monotonic()
        tap("Send to Claude")
        said = c2.wait_until(lambda: [s for s in c2.assistant_texts(tp) if PHRASE.lower() in s.lower()], 60, 1.5)
        log(f"answer after {time.monotonic() - t0:.1f} s")
        users = []
        with open(tp, "rb") as f:
            f.seek(mark)
            for line in f.read().splitlines():
                d = json.loads(line)
                if d.get("type") == "user" and not d.get("isMeta") and isinstance((d.get("message") or {}).get("content"), list):
                    c = d["message"]["content"]
                    users.append({"text": " ".join(x.get("text", "") for x in c if x.get("type") == "text"),
                                  "images": [((x.get("source") or {}).get("media_type"), len((x.get("source") or {}).get("data") or "") * 3 // 4)
                                             for x in c if x.get("type") == "image"]})
        check("the transcript's prompt holds the photo from the phone and the words",
              any(u["images"] and "What words are written large" in u["text"] for u in users), users)
        check("the photo went small: under 180 KB", all(b <= 180 * 1024 for u in users for _, b in u["images"]), users)
        check("Claude names the phrase only the picture holds", said, said)
        time.sleep(3)
        shot("09-after")
        check("the phone shows the prompt with its Photo line", find("Photo", contains=True) is not None)
    finally:
        env = c2.clean_env(c2.CONFIG[c2.HUMAIN])
        subprocess.run(["claude", "stop", bg], env=env, capture_output=True, timeout=30)
        rm = subprocess.run(["claude", "rm", bg], env=env, capture_output=True, text=True, timeout=30)
        log(f"CLEANUP stop+rm {bg} rm={rm.returncode}")
        subprocess.run([str(c2.HOSTCTL), "code-grant:iPhone 17 Pro:none"], capture_output=True)
        subprocess.run(["xcrun", "simctl", "terminate", SIM, "com.hatim.ferry"], capture_output=True)
        passed = bool(checks) and all(c["ok"] for c in checks.values())
        (OUT / "result.json").write_text(json.dumps({"session": sid, "checks": checks, "passed": passed}, indent=2))
        log(f"RESULT {'PASS' if passed else 'FAIL'} {sum(c['ok'] for c in checks.values())}/{len(checks)}")


if __name__ == "__main__":
    main()
