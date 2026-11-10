"""Spike S4: Bring here. Turn a session living in an iTerm window into a background session by
sending `/bg` to that exact iTerm session, found by its terminal device (tty).

Steps: open a new iTerm window; in it start `claude` (Haiku, the plain sign-in, Hatim's settings out)
in the spike workspace; find the session in `claude agents --json` and its process's tty; find the
iTerm session with that tty; `write text "/bg"` to that session by its id (never to whatever is in
front); check that the same conversation is now a background session. Then stop and remove it and
close the window.

Run: python3 -I spikes/code-hook2/run_s4.py
"""
import json
import pathlib
import subprocess
import time

HERE = pathlib.Path(__file__).resolve().parent
WS = HERE.parent / "code-ws"
OUT = HERE / "out" / "s4"
OUT.mkdir(parents=True, exist_ok=True)
log_lines = []
T0 = time.monotonic()


def log(m):
    line = f"{time.monotonic() - T0:7.2f}s  {m}"
    log_lines.append(line)
    print(line, flush=True)


def osa(script, timeout=15):
    p = subprocess.run(["osascript", "-e", script], capture_output=True, text=True, timeout=timeout)
    return p.stdout.strip(), p.stderr.strip()


env = {k: v for k, v in __import__("os").environ.items()
       if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_EFFORT", "CLAUDE_CONFIG_DIR"))}


def agents():
    p = subprocess.run(["claude", "agents", "--json", "--all"], cwd=WS, env=env, capture_output=True, text=True, timeout=30)
    try:
        return json.loads(p.stdout)
    except Exception:  # noqa: BLE001
        return []


result = {}
sid_iterm, _ = osa('tell application "iTerm2"\nset w to (create window with default profile)\n'
                   'return unique id of current session of w\nend tell')
tty_iterm, _ = osa(f'tell application "iTerm2"\nrepeat with w in windows\nrepeat with t in tabs of w\n'
                   f'repeat with s in sessions of t\nif unique id of s is "{sid_iterm}" then return tty of s\n'
                   f'end repeat\nend repeat\nend repeat\nend tell')
log(f"iTerm test session {sid_iterm} on {tty_iterm}")
cmd = (f"cd {WS} && env -u CLAUDE_CONFIG_DIR claude --setting-sources local --model haiku "
       f"'Reply with the single word ready.'")
osa(f'tell application "iTerm2"\nrepeat with w in windows\nrepeat with t in tabs of w\nrepeat with s in sessions of t\n'
    f'if unique id of s is "{sid_iterm}" then tell s to write text "{cmd}"\nend repeat\nend repeat\nend repeat\nend tell')
log("started claude in the test window")
mine = None
for _ in range(30):
    time.sleep(1.5)
    for a in agents():
        if a.get("cwd") == str(WS) and a.get("kind") == "interactive":
            tty = subprocess.run(["ps", "-o", "tty=", "-p", str(a.get("pid"))], capture_output=True, text=True).stdout.strip()
            if tty and tty_iterm.endswith(tty):
                mine = dict(a, tty=tty)
    if mine and mine.get("status") == "idle":
        break
result["before"] = mine
log(f"found by tty: {mine}")
if mine:
    time.sleep(2)
    osa(f'tell application "iTerm2"\nrepeat with w in windows\nrepeat with t in tabs of w\nrepeat with s in sessions of t\n'
        f'if unique id of s is "{sid_iterm}" then tell s to write text "/bg"\nend repeat\nend repeat\nend repeat\nend tell')
    log("sent /bg to that iTerm session")
    after = None
    for _ in range(20):
        time.sleep(1.5)
        hits = [a for a in agents() if a.get("sessionId") == mine.get("sessionId") or (a.get("cwd") == str(WS) and a.get("kind") == "background")]
        if hits and any(h.get("kind") == "background" for h in hits):
            after = hits
            break
    result["after"] = after
    log(f"after /bg: {after}")
    screen, _ = osa(f'tell application "iTerm2"\nrepeat with w in windows\nrepeat with t in tabs of w\nrepeat with s in sessions of t\n'
                    f'if unique id of s is "{sid_iterm}" then return contents of s\nend repeat\nend repeat\nend repeat\nend tell')
    result["iterm_tail"] = [l for l in screen.splitlines() if l.strip()][-8:]
    for a in after or []:
        if a.get("id"):
            subprocess.run(["claude", "stop", a["id"]], cwd=WS, env=env, capture_output=True)
            subprocess.run(["claude", "rm", a["id"]], cwd=WS, env=env, capture_output=True)
osa(f'tell application "iTerm2"\nrepeat with w in windows\nrepeat with t in tabs of w\nrepeat with s in sessions of t\n'
    f'if unique id of s is "{sid_iterm}" then close w\nend repeat\nend repeat\nend repeat\nend tell')
log("closed the test window")
(OUT / "result.json").write_text(json.dumps(result, indent=2))
(OUT / "events.log").write_text("\n".join(log_lines) + "\n")
