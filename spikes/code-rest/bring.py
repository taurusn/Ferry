"""Lane rest: Bring here (CODE-SAY-4) on a real session living in an iTerm window.

Opens a new iTerm window (by AppleScript, as spike S4 did), starts an interactive Haiku session there under HUMAIN in
~/Desktop/.ferry-rest, then asks the Debug test host to bring it here (`code-bring`). Witnesses: the old transcript's
`continued-in` entry, `claude agents --json` (a background session under the new id), the iTerm window's own text.
Stops and removes the session and closes the window at the end.
Run: python3 -I spikes/code-rest/bring.py
"""
import json
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "code-c2"))
import c2  # noqa: E402

OUT = HERE / "out" / "bring"
OUT.mkdir(parents=True, exist_ok=True)
WS = pathlib.Path.home() / "Desktop/.ferry-rest"


def osa(script, timeout=20):
    p = subprocess.run(["osascript", "-e", script], capture_output=True, text=True, timeout=timeout)
    return p.stdout.strip(), p.stderr.strip()


def in_session(sid, body):
    return osa('tell application "iTerm2"\nrepeat with w in windows\nrepeat with t in tabs of w\nrepeat with s in sessions of t\n'
               f'if unique id of s is "{sid}" then\n{body}\nend if\nend repeat\nend repeat\nend repeat\nend tell')


def main():
    WS.mkdir(exist_ok=True)
    log = c2.Log(OUT / "events.log")
    result = {"checks": {}}

    def check(name, ok, detail=""):
        result["checks"][name] = {"ok": bool(ok), "detail": str(detail)[:500]}
        log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:240]}")

    term, _ = osa('tell application "iTerm2"\nset w to (create window with default profile)\nreturn unique id of current session of w\nend tell')
    tty, _ = in_session(term, "return tty of s")
    log(f"iTerm test session {term} on {tty}")
    bg_new = None
    try:
        cmd = f"cd {WS} && CLAUDE_CONFIG_DIR=$HOME/.claude-humain claude --setting-sources local --model haiku 'Reply with the single word ready.'"
        in_session(term, f'tell s to write text "{cmd}"')
        mine = None
        for _ in range(30):
            time.sleep(1.5)
            for a in c2.agents(c2.HUMAIN):
                if a.get("cwd") == str(WS) and a.get("kind") == "interactive":
                    t = subprocess.run(["ps", "-o", "tty=", "-p", str(a.get("pid"))], capture_output=True, text=True).stdout.strip()
                    if t and tty.endswith(t):
                        mine = a
            if mine and mine.get("status") == "idle":
                break
        check("the iTerm session is in Claude Code's list, idle", mine and mine.get("status") == "idle", json.dumps(mine)[:200])
        if not mine:
            return
        old = mine["sessionId"]
        time.sleep(1.5)
        t0 = time.monotonic()
        r = c2.hook(log, "code-bring", {"account": c2.HUMAIN, "sessionID": old}, timeout=60)
        st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0") or {}
        result["seconds"] = round(time.monotonic() - t0, 2)
        new = (st.get("session") or {}).get("sessionID")
        bg_new = st.get("backgroundID")
        check("Bring here answered with the session it continues as", new and new != old and bg_new, f"{json.dumps(r)[:200]} in {result['seconds']} s")
        tp = c2.transcript(c2.HUMAIN, old)
        cont = [l.get("continuedInSessionId") for l in c2.lines(tp) if l.get("type") == "continued-in"]
        check("the old transcript names the new id (continued-in)", cont and cont[-1] == new, cont)
        a = c2.agent(c2.HUMAIN, new) if new else None
        check("claude agents lists it as a background session", a and a.get("kind") == "background" and a.get("id") == bg_new, json.dumps(a)[:200])
        text, _ = in_session(term, "return contents of s")
        tail = [l for l in text.splitlines() if l.strip()][-6:]
        result["iterm_tail"] = tail
        check("the iTerm window shows Claude Code backgrounding it", any("background" in l.lower() for l in tail), tail)
        if new:
            rs = c2.hook(log, "code-say", {"session": {"account": c2.HUMAIN, "sessionID": new}, "text": "Reply with the single word here."}, timeout=40)
            check("a reply from Ferry reaches it in the background", (rs or {}).get("value", {}).get("codeSaid", {}).get("_0") == "delivered", json.dumps(rs)[:200])
    finally:
        env = c2.clean_env(c2.CONFIG[c2.HUMAIN])
        for a in c2.agents(c2.HUMAIN):
            if a.get("cwd") == str(WS) and a.get("id"):
                subprocess.run(["claude", "stop", a["id"]], env=env, capture_output=True, timeout=30)
                rm = subprocess.run(["claude", "rm", a["id"]], env=env, capture_output=True, text=True, timeout=30)
                log(f"CLEANUP {a['id']} rm={rm.returncode}")
        in_session(term, "close w")
        log("closed the test window")
        result["passed"] = bool(result["checks"]) and all(c["ok"] for c in result["checks"].values())
        (OUT / "result.json").write_text(json.dumps(result, indent=2))
        log(f"RESULT {'PASS' if result['passed'] else 'FAIL'}")


if __name__ == "__main__":
    main()
