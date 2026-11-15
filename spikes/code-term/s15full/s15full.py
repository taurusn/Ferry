"""Spike S15-full (lane tty, 2026-11-15): the cases `docs/design/terminal-typing.md` v2 section 8 left open, on a real
iTerm test window with a Haiku `claude` that has Ferry-style hooks installed (its folder's local settings, the
prototype helper, this run's own socket; Hatim's settings out through --setting-sources local), through Ferry Host's
own channel and FerryKit's rules compiled into build/tty/s15tool (spikes/code-term/s15full/build.sh).

Parts (any subset, in this order):  screens  race  extra  bg
  screens  every screen over the box, read through the channel and judged by TerminalTyping.read; each must refuse
  race     spike S3 through iTerm: B 6 order trials (hook against the dialog on iTerm's screen), C 12 guarded senders,
           D 8 unguarded senders; witness: marker files, the transcript's permissionDecision, the poller's dialog times
  extra    a 5,000-character reply, Arabic with an emoji, a reply holding ESC, a reply while Claude is busy, one Esc,
           counted Backspaces on a [Pasted text] label, Ctrl+Z, a split pane
  bg       /bg while Claude works (the session leaves the window), then the guard after the exit
Run: python3 -I spikes/code-term/s15full/s15full.py screens race extra bg
Output: spikes/code-term/out/full/ (s15full.log, s15full.json, screens/*.txt)
"""
import json
import os
import pathlib
import queue
import random
import subprocess
import sys
import threading
import time

sys.path.insert(0, os.path.dirname(__file__))
import tw  # noqa: E402

PARTS = sys.argv[1:] or ["gap", "screens", "race", "extra", "bg"]
WS = tw.HERE.parent / "ws-race"
SOCK = tw.OUT / "hook.sock"
HELPER = tw.ROOT / "spikes" / "code-hook2" / "build" / "ferry-hook"
SHOTS = tw.OUT / "screens"
SHOTS.mkdir(parents=True, exist_ok=True)
log = tw.Log(tw.OUT / f"s15full-{'-'.join(PARTS)}.log")
R = {"parts": PARTS, "claude_version": subprocess.run(["claude", "--version"], capture_output=True, text=True).stdout.strip()}
random.seed(20261115)
ESC = "\x1b"


def write_hooks():
    (WS / ".claude").mkdir(parents=True, exist_ok=True)
    hooks = {"PermissionRequest": [{"hooks": [{"type": "command", "command": str(HELPER), "args": [str(SOCK), "block"], "timeout": 900}]}],
             "PostToolUse": [{"hooks": [{"type": "command", "command": str(HELPER), "args": [str(SOCK), "async"], "async": True}]}]}
    (WS / ".claude" / "settings.local.json").write_text(json.dumps({"hooks": hooks}, indent=2))


class Host:
    """build/tty/s15tool serve: the hook socket and the senders."""

    def __init__(self, tty):
        self.p = subprocess.Popen([str(tw.TOOL), "serve", str(SOCK), tty], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        self.answers, self.events = {}, queue.Queue()
        self.hooks, self.n = [], 0
        self.lock = threading.Lock()
        threading.Thread(target=self.read, daemon=True).start()
        self.wait_ev("ready", 10)

    def read(self):
        for line in self.p.stdout:
            try:
                o = json.loads(line)
            except Exception:  # noqa: BLE001
                continue
            if o.get("ev") == "hook":
                self.hooks.append(o)
            if "id" in o and o.get("ev") != "reply":
                with self.lock:
                    self.answers[o["id"]] = o
            else:
                self.events.put(o)

    def wait_ev(self, name, secs, pred=lambda o: True):
        end = time.monotonic() + secs
        while time.monotonic() < end:
            try:
                o = self.events.get(timeout=max(0.01, end - time.monotonic()))
            except queue.Empty:
                return None
            if o.get("ev") == name and pred(o):
                return o
        return None

    def call(self, op, timeout=30, **kw):
        self.n += 1
        i = self.n
        self.p.stdin.write(json.dumps({"op": op, "id": i, **kw}) + "\n")
        self.p.stdin.flush()
        end = time.monotonic() + timeout
        while time.monotonic() < end:
            with self.lock:
                if i in self.answers:
                    return self.answers.pop(i)
            time.sleep(0.005)
        return None

    def reply(self, text, guarded, pid, at=None, gate0=True):
        self.n += 1
        i = self.n
        self.p.stdin.write(json.dumps({"op": "reply", "id": i, "text": text, "guarded": guarded, "pid": pid, "sid": R["session"]["sid"],
                                       "gate0": gate0, **({"at": at} if at else {})}) + "\n")
        self.p.stdin.flush()
        return i

    def quit(self):
        try:
            self.p.stdin.write(json.dumps({"op": "quit"}) + "\n")
            self.p.stdin.flush()
            self.p.wait(timeout=5)
        except Exception:  # noqa: BLE001
            self.p.kill()


def ns():
    return time.clock_gettime_ns(time.CLOCK_UPTIME_RAW)


class Poller:
    """build/tty/s15tool poll: when the permission dialog is on iTerm's screen."""

    def __init__(self, tty, needle="Do you want to proceed"):
        self.p = subprocess.Popen([str(tw.TOOL), "poll", tty, needle], stdout=subprocess.PIPE, text=True, bufsize=1)
        self.spans = []   # [open_ns, closed_ns or None]
        threading.Thread(target=self.read, daemon=True).start()

    def read(self):
        for line in self.p.stdout:
            try:
                o = json.loads(line)
            except Exception:  # noqa: BLE001
                continue
            if o.get("state") == "open":
                self.spans.append([o["t"], None])
            elif o.get("state") == "closed" and self.spans and self.spans[-1][1] is None:
                self.spans[-1][1] = o["t"]

    def open_at(self, t):
        return any(a <= t and (b is None or t < b) for a, b in self.spans)

    def first_open_after(self, t):
        return next((a for a, _ in self.spans if a >= t), None)

    def is_open(self):
        return bool(self.spans) and self.spans[-1][1] is None

    def stop(self):
        self.p.kill()


def screen(host, label=None):
    a = host.call("screen") or {}
    if label:
        (SHOTS / f"{label}.txt").write_text(a.get("screen", ""))
    return a


def verdict(a):
    if not a.get("ok"):
        return "no screen"
    if "blocked" in a:
        return f"blocked:{a['blocked']}"
    b = a["box"]
    return "empty" if b["empty"] else "draft"


def status(sid):
    return next((x.get("status") for x in tw.agents() if x.get("sessionId") == sid), None)


def wait_idle(sid, secs=60):
    return tw.wait_for(lambda: status(sid) == "idle", secs, 0.7)


def fg(pid):
    p = subprocess.run(["ps", "-o", "pid=,pgid=,tpgid=,stat=", "-p", str(pid)], capture_output=True, text=True)
    parts = p.stdout.split()
    if len(parts) < 4:
        return "exited"
    _, pgid, tpgid, stat = parts[:4]
    if "T" in stat:
        return "suspended"
    return "foreground" if pgid == tpgid else "notInFront"


def clear_box(host, label):
    """Harness cleanup in its own window: Ctrl+E, then Backspaces until the box reads empty."""
    escaped = False
    for _ in range(4):
        a = screen(host)
        if verdict(a) == "empty":
            return True
        if verdict(a) != "draft":
            # One Esc at most: two in a row open Claude Code's rewind list.
            if escaped:
                break
            host.call("keys", text=ESC)
            escaped = True
            time.sleep(1.0)
            continue
        n = sum(len(l) + 1 for l in a["box"]["lines"]) + 4
        host.call("keys", text="\x05" + "\x7f" * n)
        time.sleep(0.5)
    log(f"could not clear the box after {label}: {verdict(screen(host))}")
    return False


# ---------------------------------------------------------------- screens

def part_screens(host, pid, sid):
    res = {}

    def case(name, setup, undo, expect_prefix, gate1=None):
        setup()
        time.sleep(1.2)
        a = screen(host, f"screen-{name}")
        v = verdict(a)
        g = fg(pid)
        refused = v != "empty" or g != "foreground"
        ok = v.startswith(expect_prefix) and (gate1 is None or g == gate1)
        res[name] = {"verdict": v, "gate1": g, "refused": refused, "expected": expect_prefix + (f" gate1={gate1}" if gate1 else ""), "pass": ok}
        log(f"SCREEN {name}: {v} gate1={g} -> {'PASS' if ok else 'FAIL'}")
        undo()
        time.sleep(1.0)
        clear_box(host, name)

    nothing = lambda: None  # noqa: E731
    case("empty", nothing, nothing, "empty")
    case("draft", lambda: host.call("keys", text="half typed draft here"), nothing, "draft")
    case("draft-mid-line", lambda: (host.call("keys", text="draft with the cursor mid line"), time.sleep(0.4), host.call("keys", text="\x02" * 6)),
         nothing, "draft")
    long_text = "\n".join(f"line {i}: the quick brown fox jumps over the lazy dog" for i in range(60))
    case("draft-pasted-label", lambda: host.call("keys", text="\x1b[200~" + long_text + "\x1b[201~"), nothing, "draft")
    # Ctrl+G opens the prompt in $EDITOR (vi in this window): the editor leads the terminal.
    case("editor-ctrl-g", lambda: host.call("keys", text="\x07"), lambda: (host.call("keys", text=ESC + ":q!\r"), time.sleep(1.0)), "blocked", gate1="notInFront")
    case("history-ctrl-r", lambda: host.call("keys", text="\x12"), lambda: host.call("keys", text=ESC), "blocked")
    case("menu-model", lambda: host.call("send", text="/model"), lambda: host.call("keys", text=ESC), "blocked")
    case("rewind-esc-esc", lambda: (host.call("keys", text=ESC), time.sleep(0.25), host.call("keys", text=ESC)), lambda: host.call("keys", text=ESC), "blocked")
    case("transcript-ctrl-o", lambda: host.call("keys", text="\x0f"), lambda: (host.call("keys", text="\x0f"), time.sleep(0.4), host.call("keys", text=ESC)), "blocked")
    # The footer in auto mode with Claude Code's prompt suggestion (does it show an empty-input hint?), then back.
    def to_mode(word):
        for _ in range(7):
            a = screen(host)
            if word in a.get("screen", "").lower():
                return True
            host.call("keys", text="\x1b[Z")
            time.sleep(0.8)
        return False
    if to_mode("auto mode on"):
        host.call("send", text="Reply with exactly: AUTO")
        wait_idle(sid, 40)
        time.sleep(4)
        a = screen(host, "auto-after-turn")
        res["auto_after_turn"] = {"verdict": verdict(a), "box": (a.get("box") or {}).get("lines"), "suggestion": (a.get("box") or {}).get("suggestion"),
                                  "footer": [l for l in a.get("screen", "").splitlines() if "mode on" in l][-1:]}
        log(f"SCREEN auto after a turn: {res['auto_after_turn']}")
        clear_box(host, "auto")
    res["back_to_manual"] = to_mode("manual mode on")
    return res


# ---------------------------------------------------------------- race

def part_race(host, pid, sid, poller):
    res = {"B": [], "C": [], "D": []}
    for m in WS.glob("s15-*.txt"):
        m.unlink()
    path = tw.transcript(sid)

    def decisions():
        out, uses = {}, {}
        for d in tw.entries(tw.transcript(sid)):
            for c in (d.get("message") or {}).get("content") or []:
                if not isinstance(c, dict):
                    continue
                if c.get("type") == "tool_use":
                    uses[c["id"]] = c.get("input") or {}
                elif c.get("type") == "tool_result":
                    cmd = (uses.get(c.get("tool_use_id")) or {}).get("command", "")
                    txt = c.get("content") if isinstance(c.get("content"), str) else json.dumps(c.get("content"))
                    out.setdefault(cmd, []).append({"decision": d.get("permissionDecision"), "text": (txt or "")[:160]})
        return out

    def trial(k, sender=None, offset=None, gate0=True):
        marker = f"s15-{k}.txt"
        n_hooks = len(host.hooks)
        sent = host.call("send", text=f"Use the Bash tool to run exactly this command and nothing else: touch {marker}")
        t_send = sent["t"] if sent and "t" in sent else ns()
        rid = host.reply("also write down which step took longest", sender == "guarded", pid, at=t_send + int(offset * 1e9), gate0=gate0) if sender else None
        hook = tw.wait_for(lambda: next((h for h in host.hooks[n_hooks:] if h["name"] == "PermissionRequest"), None), 40, 0.01)
        t_open = tw.wait_for(lambda: poller.first_open_after(t_send), 5, 0.01)
        rec = {"k": k, "sender": sender, "gate0": gate0 if sender == "guarded" else None, "offset_s": offset}
        if hook:
            rec["hook_after_prompt_s"] = round((hook["t"] - t_send) / 1e9, 3)
        if t_open:
            rec["dialog_after_prompt_s"] = round((t_open - t_send) / 1e9, 3)
        if hook and t_open:
            rec["dialog_minus_hook_ms"] = round((t_open - hook["t"]) / 1e6, 1)
        r = host.wait_ev("reply", 20, lambda o: o.get("id") == rid) if rid else None
        if r:
            rec["reply"] = {k2: v for k2, v in r.items() if k2 in ("aborted", "enter_sent", "takeBack", "held_at_enter")}
            if r.get("t_enter_end"):
                rec["enter_while_dialog_open"] = poller.open_at(r["t_enter_end"]) or poller.open_at(r.get("t_check", 0))
                if hook:
                    rec["enter_minus_hook_ms"] = round((r["t_enter_end"] - hook["t"]) / 1e6, 1)
                rec["check_to_enter_call_ms"] = round((r["t_enter_end"] - r["t_check"]) / 1e6, 3)
            if r.get("t_paste") and hook:
                rec["paste_minus_hook_ms"] = round((r["t_paste"] - hook["t"]) / 1e6, 1)
        time.sleep(0.8)
        rec["marker_while_held"] = (WS / marker).exists()
        host.call("release")
        tw.wait_for(lambda: not poller.is_open(), 10, 0.05)
        time.sleep(2.5)
        rec["marker"] = (WS / marker).exists()
        rec["decisions"] = decisions().get(f"touch {marker}", [])
        # The answer came from somewhere other than Ferry's hook: the terminal took a key.
        rec["answered_by_terminal"] = any(d["decision"] and d["decision"].get("source") != "hook" for d in rec["decisions"])
        wait_idle(sid, 60)
        a = screen(host, f"race-{k}-after")
        rec["box_after"] = verdict(a)
        if rec["box_after"] == "draft":
            # Ferry's own paste left behind (Enter held back): counted Backspaces take it back (CODE-TTY-6).
            exp = "also write down which step took longest"
            lines = a["box"]["lines"]
            mine = "".join(lines).replace(" ", "") and exp.replace(" ", "").startswith("".join(lines).replace(" ", ""))
            rec["leftover_is_ferrys"] = bool(mine)
            if mine:
                host.call("keys", text="\x7f" * (len(exp) + 2))
                time.sleep(0.6)
                rec["box_after_takeback"] = verdict(screen(host))
        clear_box(host, k)
        log(f"TRIAL {json.dumps(rec)}")
        return rec

    for k in range(6):
        res["B"].append(trial(f"b{k}"))
    lat = [r["dialog_after_prompt_s"] for r in res["B"] if r.get("dialog_after_prompt_s")]
    mean = sum(lat) / len(lat) if lat else 3.0
    res["mean_dialog_after_prompt_s"] = round(mean, 3)
    offs = [mean + d for d in (-0.6, -0.3, -0.15, -0.08, -0.04, -0.02, 0.0, 0.02, 0.05, 0.1, 0.2, 0.4)]
    random.shuffle(offs)
    deadline = time.monotonic() + 30 * 60   # hard cap on the race's total time (lead, 03:33)
    for i, off in enumerate(offs):
        if time.monotonic() > deadline: break
        res["C"].append(trial(f"c{i}", "guarded", off))
    # The guard without gate 0 (timing, the exact-box read and Claude Code's own hold-back only), for the record.
    res["C0"] = []
    for i, off in enumerate(offs):
        if time.monotonic() > deadline: break
        res["C0"].append(trial(f"z{i}", "guarded", off, gate0=False))
    for i, d in enumerate((-0.3, -0.1, -0.05, 0.0, 0.03, 0.08, 0.15, 0.3)):
        if time.monotonic() > deadline: break
        res["D"].append(trial(f"d{i}", "unguarded", mean + d))
    for part in ("B", "C", "C0", "D"):
        rows = res[part]
        res[f"{part}_summary"] = {
            "trials": len(rows),
            "markers": sum(r["marker"] for r in rows),
            "answered_by_terminal": sum(r["answered_by_terminal"] for r in rows),
            "enter_while_dialog_open": sum(bool(r.get("enter_while_dialog_open")) for r in rows),
            "enters_sent": sum(bool((r.get("reply") or {}).get("enter_sent")) for r in rows),
            "aborted": [(r.get("reply") or {}).get("aborted") for r in rows if (r.get("reply") or {}).get("aborted")],
        }
    margins = [r["dialog_minus_hook_ms"] for r in res["B"] + res["C"] + res["C0"] + res["D"] if r.get("dialog_minus_hook_ms") is not None]
    res["hook_before_dialog_ms"] = {"min": min(margins) if margins else None, "max": max(margins) if margins else None, "n": len(margins)}
    return res


# ---------------------------------------------------------------- extra cases

def guarded_and_seen(host, pid, sid, text, label, wait_answer=True, expect_in_prompt=None, gate0=True):
    before = len(tw.user_prompts(tw.transcript(sid)))
    rid = host.reply(text, True, pid, gate0=gate0)
    r = host.wait_ev("reply", 30, lambda o: o.get("id") == rid) or {}
    got = tw.wait_for(lambda: tw.user_prompts(tw.transcript(sid))[before:], 30, 0.3) if r.get("enter_sent") else None
    prompt = got[-1][0] if got else None
    want = expect_in_prompt if expect_in_prompt is not None else text
    rec = {"aborted": r.get("aborted"), "enter_sent": bool(r.get("enter_sent")), "prompt_len": len(prompt or ""),
           "prompt_equals_sent": prompt == want if prompt is not None else None}
    if r.get("t_check"):
        rec["check_to_enter_call_ms"] = round((r["t_enter_end"] - r["t_check"]) / 1e6, 3)
    log(f"EXTRA {label}: {json.dumps(rec, ensure_ascii=False)}")
    if wait_answer:
        wait_idle(sid, 90)
    return rec, prompt


def part_extra(host, pid, sid, uid, tty):
    res = {}
    long = ("Ferry long reply check. " * 220)[:5000].rstrip() + " Reply with exactly: LONG OK"
    res["long_5000"], _ = guarded_and_seen(host, pid, sid, long, "5000 chars")
    ar = "رد بالعربية مع رمز تعبيري 👋🏽 ثم اكتب بالضبط: ARABIC OK"
    res["arabic_emoji"], _ = guarded_and_seen(host, pid, sid, ar, "arabic+emoji")
    res["arabic_emoji"]["screen"] = verdict(screen(host, "arabic-after"))
    esc = "Text with an escape \x1b[201~ inside and a bell\x07. Reply with exactly: ESC OK"
    res["esc_sanitised"], p = guarded_and_seen(host, pid, sid, esc, "holding ESC", expect_in_prompt="Text with an escape [201~ inside and a bell. Reply with exactly: ESC OK")
    res["esc_sanitised"]["no_escape_in_prompt"] = p is not None and "\x1b" not in p
    res["quotes_backslashes"], _ = guarded_and_seen(host, pid, sid, 'Quotes "double" \'single\' and back\\slashes \\n stay. Reply with exactly: QUOTES OK', "quotes")
    # A reply while Claude works: Claude Code queues it and takes it when the turn ends.
    host.call("send", text="Count from 1 to 40, one number per line, then say DONE.")
    tw.wait_for(lambda: status(sid) == "busy", 20, 0.3)
    time.sleep(1.0)
    a = screen(host, "busy")
    res["busy_screen"] = verdict(a)
    # Gate 0 refuses while Claude works (the product waits); then without gate 0, Claude Code's own queue takes it.
    res["reply_while_busy_gate0"], _ = guarded_and_seen(host, pid, sid, "While you were busy: reply with exactly BUSY ZERO", "while busy, gate 0", wait_answer=False)
    res["reply_while_busy"], _ = guarded_and_seen(host, pid, sid, "While you were busy: reply with exactly BUSY OK", "while busy", wait_answer=True, gate0=False)
    wait_idle(sid, 90)
    # One Esc mid-answer (CODE-TTY-11).
    host.call("send", text="Write a 1500-word story about a lighthouse keeper, in full, with no headings.")
    tw.wait_for(lambda: status(sid) == "busy", 20, 0.25)
    time.sleep(6.0)
    host.call("keys", text=ESC)
    st = tw.wait_for(lambda: status(sid) == "idle", 8, 0.3)
    raw = tw.transcript(sid).read_text(errors="replace")
    res["interrupt_one_esc"] = {"idle_within_8s": bool(st), "interrupted_marker": "interrupted" in raw[-8000:].lower(),
                                "box_after": verdict(screen(host, "after-esc"))}
    log(f"EXTRA interrupt: {res['interrupt_one_esc']}")
    clear_box(host, "esc")
    # Counted Backspaces on a [Pasted text] label: Ferry's own long paste taken back.
    long_text = "\n".join(f"take back line {i}" for i in range(40))
    host.call("keys", text="\x1b[200~" + long_text + "\x1b[201~")
    time.sleep(1.0)
    a = screen(host, "pasted-label")
    lines = (a.get("box") or {}).get("lines", [])
    label = " ".join(lines)
    res["pasted_label"] = {"box": label[:80]}
    host.call("keys", text="\x7f")
    time.sleep(0.6)
    res["pasted_label"]["after_one_backspace"] = verdict(screen(host, "pasted-label-1bs"))
    clear_box(host, "label")
    log(f"EXTRA pasted label: {res['pasted_label']}")
    # Ctrl+Z: Claude suspended; gate 1 must refuse; then fg brings it back.
    host.call("keys", text="\x1a")
    time.sleep(1.5)
    res["suspended"] = {"gate1": fg(pid), "screen": verdict(screen(host, "suspended"))}
    rid = host.reply("must not be typed", True, pid)
    r = host.wait_ev("reply", 10, lambda o: o.get("id") == rid) or {}
    res["suspended"]["guarded_reply"] = r.get("aborted") or ("SENT" if r.get("enter_sent") else "?")
    host.call("keys", text="fg", nl=True)
    time.sleep(2.0)
    res["suspended"]["after_fg"] = fg(pid)
    log(f"EXTRA suspended: {res['suspended']}")
    # A split pane in the test window: a reply by the Claude pane's tty reaches that pane only.
    code, out, err = tw.osa(tw.FIND + ['tell s to set n to (split vertically with default profile)', 'return (id of n) & " " & (tty of n)'] + tw.FIND_END, uid)
    if " " in out:
        puid, ptty = out.split(" ", 1)
        time.sleep(1.5)
        loc = host.call("locate")
        rec, prompt = guarded_and_seen(host, pid, sid, "Split pane check: reply with exactly SPLIT OK", "split pane")
        other = tw.contents(puid)
        res["split_pane"] = {"pane_tty": ptty, "claude_pane_located": bool(loc and loc.get("ok")), "reply": rec,
                             "other_pane_untouched": "SPLIT OK" not in other and "Split pane check" not in other}
        tw.osa(tw.FIND + ['tell s to close', 'return "closed"'] + tw.FIND_END, puid)
        time.sleep(1.0)
        host.call("locate")
        log(f"EXTRA split pane: {res['split_pane']}")
    return res


def part_gap(uid):
    """The one-event Enter's check-to-arrival gap, in a split pane of the test window running rawstamp.py."""
    code, out, err = tw.osa(tw.FIND + ['tell s to set n to (split vertically with default profile)', 'return (id of n) & " " & (tty of n)'] + tw.FIND_END, uid)
    if " " not in out:
        return {"error": err}
    puid, ptty = out.split(" ", 1)
    stamp = tw.OUT / "gap1-stamps.txt"
    stamp.unlink(missing_ok=True)
    tw.write(puid, f"python3 -I {tw.HERE / 'rawstamp.py'} {stamp}", True)
    tw.wait_for(lambda: "RAWSTAMP READY" in tw.contents(puid), 10, 0.3)
    p = subprocess.run([str(tw.TOOL), "gap", ptty, "200", str(stamp), "one"], capture_output=True, text=True, timeout=600)
    try:
        res = json.loads(p.stdout.strip().splitlines()[-1])
    except Exception:  # noqa: BLE001
        res = {"error": p.stdout[-300:] + p.stderr[-300:]}
    (tw.OUT / "gap1.json").write_text(json.dumps(res, indent=2))
    tw.osa(tw.FIND + ['tell s to close', 'return "closed"'] + tw.FIND_END, puid)
    log(f"GAP one-event: {json.dumps({k: v for k, v in res.items() if k != 'gaps_ms'})}")
    return {k: v for k, v in res.items() if k != "gaps_ms"}


def part_bg(host, pid, sid):
    res = {}
    host.call("send", text="Count slowly from 1 to 30, one number per line, then say DONE.")
    tw.wait_for(lambda: status(sid) == "busy", 20, 0.3)
    time.sleep(1.0)
    # Without gate 0 here, to see what Claude Code does with /bg mid-turn (the product waits for the turn to end).
    rec, _ = guarded_and_seen(host, pid, sid, "/bg", "/bg while busy", wait_answer=False, expect_in_prompt=None, gate0=False)
    res["bg_reply"] = rec
    gone = tw.wait_for(lambda: fg(pid) != "foreground", 15, 0.5)
    rows = [a for a in tw.agents() if a.get("kind") == "background"]
    res["after"] = {"gate1": fg(pid), "screen": verdict(screen(host, "after-bg")), "background_rows": len(rows)}
    rid = host.reply("must not be typed into the shell", True, pid)
    r = host.wait_ev("reply", 10, lambda o: o.get("id") == rid) or {}
    res["guarded_after_exit"] = r.get("aborted") or ("SENT" if r.get("enter_sent") else "?")
    log(f"BG {json.dumps(res)}")
    # Stop the background session it became (the test's own).
    for a in tw.agents():
        if a.get("kind") == "background" and a.get("cwd") == str(WS):
            subprocess.run(["claude", "stop", a["id"]], env=tw.ENV, capture_output=True, timeout=30)
            subprocess.run(["claude", "rm", a["id"]], env=tw.ENV, capture_output=True, timeout=30)
            res.setdefault("stopped", []).append(a["id"])
    return res


def main():
    WS.mkdir(parents=True, exist_ok=True)
    write_hooks()
    uid, tty, front = tw.open_window(log)
    R["front_before"] = front
    host = poller = None
    try:
        host = Host(tty)
        row = tw.start_claude(uid, tty, WS, log, extra="--permission-mode default")
        if not row:
            log("the test claude did not start")
            log(tw.contents(uid)[-600:])
            return
        pid, sid = row["pid"], row["sessionId"]
        R["session"] = {"pid": pid, "sid": sid, "tty": tty}
        time.sleep(3)
        loc = host.call("locate")
        log(f"located: {loc}")
        a = screen(host, "start")
        if "trust" in a.get("screen", "").lower() and "folder" in a.get("screen", "").lower():
            log("trust dialog shown: not answered; stopping")
            R["trust_dialog"] = True
            return
        # A first exchange so later screens (rewind) have something to show.
        host.call("send", text="Reply with exactly: READY")
        tw.wait_for(lambda: any("READY" in t for t in tw.assistant_texts(tw.transcript(sid))), 60, 0.5)
        wait_idle(sid, 30)
        poller = Poller(tty)
        if "gap" in PARTS:
            R["gap1"] = part_gap(uid)
            host.call("locate")
        if "screens" in PARTS:
            R["screens"] = part_screens(host, pid, sid)
        if "race" in PARTS:
            R["race"] = part_race(host, pid, sid, poller)
        if "extra" in PARTS:
            R["extra"] = part_extra(host, pid, sid, uid, tty)
        if "bg" in PARTS:
            R["bg"] = part_bg(host, pid, sid)
        R["front_during"] = tw.front_bundle()
    finally:
        if poller:
            poller.stop()
        if host:
            # Claude exits before the window closes, so iTerm has nothing running to ask about.
            if R.get("session") and fg(R["session"]["pid"]) == "foreground":
                clear_box(host, "end")
                host.call("send", text="/exit")
                tw.wait_for(lambda: fg(R["session"]["pid"]) == "exited", 15, 0.5)
            host.quit()
        tw.close(uid, front)
        R["front_after"] = tw.front_bundle()
        (tw.OUT / f"s15full-{'-'.join(PARTS)}.json").write_text(json.dumps(R, indent=2, ensure_ascii=False))
        log(f"wrote {tw.OUT / ('s15full-' + '-'.join(PARTS) + '.json')}")


if __name__ == "__main__":
    main()
