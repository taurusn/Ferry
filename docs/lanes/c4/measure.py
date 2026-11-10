"""Lane c4: the PRD-code section 4 measures that the simulator can take against the real Mac.

  prompt to card   Claude Code's hook reaches Ferry Host (host log `code ask <id> ...`) -> the phone has the ask on
                   screen (phone journal `code ask shown <id>`, written when the snapshot is applied to the open list)
  tap to answer    Allow once tapped on the phone (phone journal `code answer tap <id>`) -> Ferry Host has written the
                   hook's reply (host log `code ask <id> answered by ... reached=true`, logged right after the write)
  withdraw         Enter pressed in the session's terminal (this script's own clock, the pty write) -> the phone knows
                   it was answered on the Mac (phone journal `code ask gone <id> reason=answeredOnMac`)

Both clocks are the Mac's: the simulator runs on it. Witness of the answers: the transcript's permissionDecision.
Ferry Host is the Debug build with test hooks (spikes/code-c1/host.sh); the simulator's Ferry is connected to it with
the Claude Code grant and shows the Code list. Sessions: HUMAIN, Haiku, `--setting-sources local`, in
~/Desktop/.ferry-c4 with Ferry's hooks in its local settings, so Hatim's own hooks stay out.
Safety: a screenshot before every tap; Ferry's Mac keyboard (Follow focus) is closed before any tap.

Usage: uv run --with pyte python -I docs/lanes/c4/measure.py <trials per measure>
"""
import datetime
import json
import pathlib
import shutil
import statistics
import subprocess
import sys
import time

ROOT = pathlib.Path("/Users/hatim/Desktop/ferry")
sys.path.insert(0, str(ROOT / "spikes/code-c1"))
sys.path.insert(0, str(ROOT / "spikes/code-hook2"))
import c1  # noqa: E402
import harness  # noqa: E402

HOME = pathlib.Path.home()
SIM = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
IDB = str(HOME / ".local/bin/idb")
HOSTLOG = HOME / "Library/Logs/Ferry Host.log"
WS = HOME / "Desktop/.ferry-c4"
OUT = ROOT / "build/code-c4/measure"
OUT.mkdir(parents=True, exist_ok=True)
c1.ACCOUNTS["humain"] = (HOME / ".claude-humain", WS)
c1.OUT = OUT
LOG = harness.Log(OUT / "events.log")
shot_n = [0]


def sim_log_path():
    q = subprocess.run(["xcrun", "simctl", "get_app_container", SIM, "com.hatim.ferry", "data"], capture_output=True, text=True)
    return pathlib.Path(q.stdout.strip()) / "Library/Application Support/connection.log"


SIMLOG = sim_log_path()


def stamp(line):
    try:
        return datetime.datetime.fromisoformat(line.split(" ", 1)[0]).timestamp()
    except Exception:  # noqa: BLE001
        return None


def find_line(path, needle, after_size=0, timeout=10.0):
    """The first line containing `needle` written after byte `after_size`; (wall time, line)."""
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        try:
            with open(path, "rb") as f:
                f.seek(after_size)
                for raw in f.read().decode("utf-8", "replace").splitlines():
                    if needle in raw:
                        return stamp(raw), raw
        except FileNotFoundError:
            pass
        time.sleep(0.05)
    return None, None


def size(path):
    try:
        return path.stat().st_size
    except FileNotFoundError:
        return 0


def shot(name):
    shot_n[0] += 1
    p = OUT / f"{shot_n[0]:02d}-{name}.png"
    subprocess.run(["xcrun", "simctl", "io", SIM, "screenshot", str(p)], capture_output=True)
    return p


def elements():
    q = subprocess.run([IDB, "ui", "describe-all", "--udid", SIM], capture_output=True, text=True, timeout=60)
    try:
        return json.loads(q.stdout)
    except Exception:  # noqa: BLE001
        return []


def find(pred):
    for e in elements():
        if pred(e.get("AXLabel") or ""):
            return e
    return None


def mac_keyboard_open():
    return any((e.get("AXLabel") or "") == "Close the keyboard" or (e.get("AXLabel") or "").startswith("Typing into") for e in elements())


def tap_el(e, name):
    shot(f"before-{name}")
    if mac_keyboard_open():
        k = find(lambda l: l == "Close the keyboard")
        if k:
            f = k["frame"]
            subprocess.run([IDB, "ui", "tap", "--udid", SIM, str(int(f["x"] + f["width"] / 2)), str(int(f["y"] + f["height"] / 2))], check=True)
            LOG("Ferry's Mac keyboard was open (Follow focus): closed with its own Close button")
            time.sleep(1.2)
        if mac_keyboard_open():
            raise SystemExit("Ferry's Mac keyboard is still open: stopping before any tap")
    f = e["frame"]
    x, y = int(f["x"] + f["width"] / 2), int(f["y"] + f["height"] / 2)
    subprocess.run([IDB, "ui", "tap", "--udid", SIM, str(x), str(y)], check=True, capture_output=True)
    LOG(f"TAP {name} at {x},{y}")


def pump_until(run, fn, timeout):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        run.s.pump(0.1)
        v = fn()
        if v:
            return v
    return None


def setup():
    (WS / ".claude").mkdir(parents=True, exist_ok=True)
    shutil.copy(ROOT / "spikes/code-ws/.claude/settings.local.json", WS / ".claude/settings.local.json")


def prompt_for(names):
    cmds = " Then ".join(f"run exactly `touch {n}` with its own Bash tool call and wait for the result." for n in names)
    return f"Use the Bash tool once per command, never combining them. First {cmds[0].lower() + cmds[1:]} Then reply with one word: done."


def card_measures(n, results):
    """Prompt to card and tap to answer, n asks in one session, each answered by tapping Allow once on the phone."""
    run = c1.Run("humain", "c4-tap")
    names = [f"c4-tap-{i + 1}.txt" for i in range(n)]
    for m in names:
        (WS / m).unlink(missing_ok=True)
    run.start(prompt_for(names))
    for i, m in enumerate(names):
        h0, p0 = size(HOSTLOG), size(SIMLOG)
        ask = pump_until(run, lambda: next((a for a in c1.snapshot().get("asks", []) if a["id"] not in run.seen
                                            and m in json.dumps(a.get("input"))), None), 90)
        if not ask:
            run.check(f"ask {i + 1} arrived", False)
            break
        run.seen.add(ask["id"])
        id8 = ask["id"][:8]
        # Ids are unique, so each line is looked up in the whole file (an ask can arrive before this loop starts).
        t_hook, _ = find_line(HOSTLOG, f"code ask {id8} permission", 0, 5)
        t_card, _ = find_line(SIMLOG, f"code ask shown {id8}", 0, 5)
        if t_hook and t_card:
            results["prompt_to_card_ms"].append(round((t_card - t_hook) * 1000, 1))
        LOG(f"ASK {i + 1} {id8} hook={t_hook} card={t_card}")
        # The card may already show this ask (it moves on to the next waiting one after an answer); else the row opens it.
        allow, row = None, None
        end = time.monotonic() + 6
        while time.monotonic() < end and not allow and not row:
            run.s.pump(0.3)
            els = elements()
            def card_cmd(label):
                bare = label.replace("\u2066", "").replace("\u2069", "")
                return f"touch {m}" in bare and len(bare) < 60 and not bare.startswith(("Ran ", "You ", "Approval"))
            on_card = any(card_cmd(e.get("AXLabel") or "") for e in els)
            allow = next((e for e in els if (e.get("AXLabel") or "") == "Allow once"), None) if on_card else None
            # The list row, or the banner (CODE-NOTE-1) when another screen of Ferry is open: either opens the card.
            row = None if allow else next((e for e in els if m in (e.get("AXLabel") or "")
                                           and ("Approval ·" in (e.get("AXLabel") or "") or "needs you" in (e.get("AXLabel") or ""))), None)
            if row and "needs you" in (row.get("AXLabel") or ""):
                results.setdefault("opened_from_banner", []).append(i + 1)
        if row:
            tap_el(row, f"row-{i + 1}")
            run.s.pump(1.4)  # the card arms its buttons a moment after it shows (CODE-ASK-10)
            allow = find(lambda l: l == "Allow once")
        else:
            run.s.pump(1.0)
        if not allow:
            shot(f"no-allow-{i + 1}")
            (OUT / f"no-allow-{i + 1}.json").write_text(json.dumps([(e.get("AXLabel"), e.get("frame")) for e in elements()], indent=1, ensure_ascii=False))
            run.check(f"Allow once {i + 1} on the card", False)
            break
        h1, p1 = size(HOSTLOG), size(SIMLOG)
        tap_el(allow, f"allow-{i + 1}")
        t_tap, _ = find_line(SIMLOG, f"code answer tap {id8}", 0, 5)
        t_ans, line = find_line(HOSTLOG, f"code ask {id8} answered by", 0, 5)
        if t_tap and t_ans:
            results["tap_to_answer_ms"].append(round((t_ans - t_tap) * 1000, 1))
        LOG(f"ANSWERED {id8} tap={t_tap} host={t_ans} {line}")
        pump_until(run, lambda: (WS / m).exists(), 30)
        run.check(f"file {i + 1} written", (WS / m).exists())
        run.s.pump(1.0)
    tr = run.transcript(ask) if ask else None
    ds = [d for d in c1.decisions(tr) if d[0] == "Bash"] if tr else []
    run.result["decisions"] = [(json.dumps(d[1])[:80], d[2]) for d in ds]
    run.check("every touch accepted from the hook", sum(1 for d in ds if (d[2] or {}).get("decision") == "accept"
                                                         or d[2] == "accept" or "accept" in json.dumps(d[2] or "")) >= len(names),
              json.dumps(run.result["decisions"])[:400])
    run.result["session"] = ask["sessionID"] if ask else None
    run.finish()
    return run.result


def withdraw_measures(n, results):
    """n asks answered at the terminal with Enter; the phone must learn each was answered on the Mac."""
    run = c1.Run("humain", "c4-withdraw")
    names = [f"c4-wd-{i + 1}.txt" for i in range(n)]
    for m in names:
        (WS / m).unlink(missing_ok=True)
    run.start(prompt_for(names))
    ask = None
    for i, m in enumerate(names):
        p0 = size(SIMLOG)
        ask = pump_until(run, lambda: next((a for a in c1.snapshot().get("asks", []) if a["id"] not in run.seen
                                            and m in json.dumps(a.get("input"))), None), 90)
        if not ask:
            run.check(f"ask {i + 1} arrived", False)
            break
        run.seen.add(ask["id"])
        id8 = ask["id"][:8]
        find_line(SIMLOG, f"code ask shown {id8}", p0, 5)
        run.s.wait_for("Do you want to proceed", "proceed?", timeout=15)
        run.s.pump(0.5)
        p1 = size(SIMLOG)
        t0 = time.time()
        run.s.keys(b"\r", f"terminal answers ask {i + 1} with Enter")
        gone = None
        end = time.monotonic() + 5
        while time.monotonic() < end and not gone:
            run.s.pump(0.05)
            t, line = find_line(SIMLOG, f"code ask gone {id8}", p1, 0.01)
            if t:
                gone = (t, line)
        if gone:
            results["withdraw_ms"].append(round((gone[0] - t0) * 1000, 1))
            run.check(f"withdraw {i + 1} names the Mac", "answeredOnMac" in gone[1], gone[1])
        else:
            run.check(f"withdraw {i + 1} reached the phone", False)
        LOG(f"WITHDRAWN {id8} key={t0} phone={gone}")
        pump_until(run, lambda: (WS / m).exists(), 30)
        run.s.pump(1.0)
    run.result["session"] = ask["sessionID"] if ask else None
    run.finish()
    return run.result


def summary(xs):
    if not xs:
        return None
    s = sorted(xs)
    p95 = s[min(len(s) - 1, int(round(0.95 * (len(s) - 1))))]
    return {"n": len(s), "min": s[0], "median": statistics.median(s), "p95": p95, "max": s[-1], "all": xs}


def main():
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 5
    setup()
    results = {"prompt_to_card_ms": [], "tap_to_answer_ms": [], "withdraw_ms": []}
    runs = {"tap": card_measures(n, results), "withdraw": withdraw_measures(n, results)}
    out = {k: summary(v) for k, v in results.items()}
    out["targets"] = {"prompt_to_card_ms": "p95 <= 500", "tap_to_answer_ms": "p95 <= 300", "withdraw_ms": "<= 1500"}
    out["runs"] = runs
    (OUT / "result.json").write_text(json.dumps(out, indent=2))
    print(json.dumps({k: v for k, v in out.items() if k != "runs"}, indent=2))


if __name__ == "__main__":
    main()
