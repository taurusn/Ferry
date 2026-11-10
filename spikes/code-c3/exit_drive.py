"""Ferry Code C3 exit test on the simulator phone (PRD-code section 12, C3): "The phone shows the attached session,
types into it, rotates, leaves without stopping it." Drives Ferry on simulator 0D2AF19A with idb and simctl only (the
Simulator app is never raised), against the Debug Ferry Host with test hooks, on a running Haiku background session.

Safety: a screenshot before every tap; if Ferry's Mac keyboard is open (Follow focus, when iTerm is in front on the
Mac) it is closed first with its own Close button; text is typed only while the phone's terminal holds the keyboard
and Ferry's Mac keyboard is closed, so no key can reach the Mac's front app.

Run: python3 -I spikes/code-c3/exit_drive.py <session name> <background id> <word>
"""
import json
import os
import pathlib
import subprocess
import sys
import time

SIM = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
IDB = str(pathlib.Path.home() / ".local/bin/idb")
HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE / "out" / (os.environ.get("C3_RUN") or "final")
OUT.mkdir(parents=True, exist_ok=True)
HOSTLOG = pathlib.Path.home() / "Library/Logs/Ferry Host.log"
T0 = time.monotonic()
LOG = open(OUT / "events.log", "w")
RESULT = {"checks": {}}
shot_n = [0]


def log(m):
    line = f"{time.monotonic() - T0:7.2f}s  {m}"
    LOG.write(line + "\n")
    LOG.flush()
    print(line, flush=True)


def check(name, ok, detail=""):
    RESULT["checks"][name] = {"ok": bool(ok), "detail": str(detail)[:600]}
    log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:200]}")


def shot(name):
    shot_n[0] += 1
    p = OUT / f"{shot_n[0]:02d}-{name}.png"
    p.unlink(missing_ok=True)
    subprocess.run(["xcrun", "simctl", "io", SIM, "screenshot", str(p)], capture_output=True)
    return p


def elements():
    q = subprocess.run([IDB, "ui", "describe-all", "--udid", SIM], capture_output=True, text=True, timeout=60)
    try:
        return json.loads(q.stdout)
    except Exception:  # noqa: BLE001
        return []


def find(label, prefix=False, min_h=0):
    for e in elements():
        l = e.get("AXLabel") or ""
        f = e.get("frame") or {}
        if (l.startswith(label) if prefix else l == label) and f.get("height", 0) >= min_h:
            return e
    return None


def mac_keyboard_open():
    return any((e.get("AXLabel") or "") in ("Close the keyboard",) or (e.get("AXLabel") or "").startswith("Typing into") for e in elements())


def tap(label, prefix=False, min_h=0, name=None):
    shot(f"before-{name or label}")
    if mac_keyboard_open():
        close_mac_keyboard()
    e = find(label, prefix, min_h)
    if not e:
        raise SystemExit(f"no element {label!r}")
    f = e["frame"]
    x, y = f["x"] + f["width"] / 2, f["y"] + f["height"] / 2
    subprocess.run([IDB, "ui", "tap", "--udid", SIM, str(int(x)), str(int(y))], check=True, capture_output=True)
    log(f"TAP {label} at {int(x)},{int(y)}")


def close_mac_keyboard():
    e = find("Close the keyboard")
    if e:
        f = e["frame"]
        subprocess.run([IDB, "ui", "tap", "--udid", SIM, str(int(f["x"] + f["width"] / 2)), str(int(f["y"] + f["height"] / 2))],
                       check=True, capture_output=True)
        log("Ferry's Mac keyboard was open (Follow focus): closed with its Close button, nothing typed")
        time.sleep(1.5)
    if mac_keyboard_open():
        raise SystemExit("Ferry's Mac keyboard is still open: stopping before any key")


def term_text():
    for e in elements():
        if e.get("AXLabel") == "Terminal" and (e.get("frame") or {}).get("height", 0) > 100:
            return e.get("AXValue") or ""
    return ""


def env_humain():
    e = {k: v for k, v in os.environ.items() if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_CONFIG_DIR"))}
    e["CLAUDE_CONFIG_DIR"] = str(pathlib.Path.home() / ".claude-humain")
    return e


def agent(bg):
    q = subprocess.run(["claude", "agents", "--json", "--all"], env=env_humain(), capture_output=True, text=True, timeout=30)
    try:
        return next((a for a in json.loads(q.stdout) if a.get("id") == bg), None)
    except Exception:  # noqa: BLE001
        return None


def prompts(sid):
    hits = list(pathlib.Path.home().joinpath(".claude/projects").glob(f"*/{sid}.jsonl"))
    out = []
    for line in hits[0].read_text().splitlines() if hits else []:
        d = json.loads(line)
        if d.get("type") == "user" and not d.get("isMeta") and isinstance((d.get("message") or {}).get("content"), str):
            out.append(d["message"]["content"])
        if d.get("type") == "attachment" and (d.get("attachment") or {}).get("type") == "queued_command":
            out.append(d["attachment"].get("prompt"))
    return out, (hits[0] if hits else None)


def main():
    name, bg, word = sys.argv[1], sys.argv[2], sys.argv[3]
    a = agent(bg)
    sid = a and a.get("sessionId")
    log(f"session {name} bg {bg} sid {sid} state {a and a.get('state')}/{a and a.get('status')}")
    mark = HOSTLOG.stat().st_size
    subprocess.run(["xcrun", "simctl", "launch", "--terminate-running-process", SIM, "com.hatim.ferry"], capture_output=True)
    time.sleep(6)
    shot("launched")
    if mac_keyboard_open():
        close_mac_keyboard()
    tap("Code")
    time.sleep(2.5)
    tap(name, prefix=True, name="row")
    time.sleep(3)
    tap("Terminal", min_h=30, name="terminal-tab")
    time.sleep(6)
    p = shot("portrait")
    (OUT / "phone-portrait.txt").write_text(term_text())
    check("portrait: the phone shows the attached session", "❯" in term_text() and "ready" in term_text(), p.name)
    tap("Show the keyboard")
    time.sleep(1.5)
    if mac_keyboard_open() or not find("Hide the keyboard"):
        raise SystemExit("the terminal does not hold the keyboard (or Ferry's Mac keyboard is open): stopping before typing")
    text = f"Reply with the single word {word}."
    subprocess.run([IDB, "ui", "text", "--udid", SIM, text], check=True, capture_output=True)
    log(f"TYPED {text!r} into the phone's terminal")
    time.sleep(1.5)
    shot("typed")
    (OUT / "phone-typed.txt").write_text(term_text())
    check("the typed text is on Claude's prompt line", any(l.replace("\xa0", " ").startswith("❯ " + text) for l in term_text().splitlines()), "")
    tap("Return")
    ok = False
    for _ in range(30):
        time.sleep(0.5)
        ps, tp = prompts(sid)
        if text in ps:
            ok = True
            break
    time.sleep(6)
    shot("sent")
    ps, tp = prompts(sid)
    check("the transcript shows the prompt typed in the phone's terminal once", ok and ps.count(text) == 1, ps)
    tap("Hide the keyboard")
    time.sleep(1.5)
    shot("portrait-after")
    (OUT / "phone-portrait-after.txt").write_text(term_text())
    subprocess.run([IDB, "rotation", "--udid", SIM, "LANDSCAPE_LEFT"], check=True, capture_output=True)
    log("ROTATED landscape left")
    time.sleep(3.5)
    shot("landscape")
    lt = term_text()
    (OUT / "phone-landscape.txt").write_text(lt)
    wide = max((len(l) for l in lt.splitlines()), default=0)
    check("landscape: the terminal follows the wider phone", wide > 70 and word in lt, f"widest line {wide}")
    subprocess.run([IDB, "rotation", "--udid", SIM, "PORTRAIT"], check=True, capture_output=True)
    log("ROTATED portrait")
    time.sleep(3)
    tap("Conversation")
    time.sleep(4)
    shot("left")
    hl = HOSTLOG.read_bytes()[mark:].decode("utf-8", "replace")
    lines = [l for l in hl.splitlines() if "term" in l]
    (OUT / "hostlog-term.txt").write_text("\n".join(lines) + "\n")
    check("the host attached, followed every size and detached when the phone left",
          "code term" in hl and " open " in hl and "resize" in hl and "detached" in hl, lines[-8:])
    a = agent(bg)
    check("claude agents shows the session alive after the phone left", a and a.get("pid") and a.get("state") not in ("stopped", "failed"),
          a and {k: a.get(k) for k in ("state", "status", "pid")})
    if tp:
        (OUT / f"transcript-{sid[:8]}.jsonl").write_text(tp.read_text())
    RESULT["passed"] = all(c["ok"] for c in RESULT["checks"].values())
    (OUT / "result.json").write_text(json.dumps(RESULT, indent=2, ensure_ascii=False))
    log(f"RESULT {'PASS' if RESULT['passed'] else 'FAIL'}")


if __name__ == "__main__":
    main()
