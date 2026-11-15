"""Lane tty-ferry-2, review F7: does iTerm's AppleScript `write text` (the call Ferry Host's channel makes) honour
Broadcast Input? A test window this script opens (after 10 idle minutes), split into two shell panes; broadcast turned
on with iTerm's own shortcut (Cmd+Opt+I, Broadcast Input to All Panes in Current Tab) while iTerm is front and the
test window's pane is current (both checked right before every keystroke); a real key confirms broadcast is on; then
`write text` to pane A only, and pane B read. Broadcast off again, both shells exited, the window closed, the front
app put back. iTerm's AppleScript has no broadcast property, so Ferry Host cannot detect the mode; this decides.
Run: python3 -I spikes/code-term/bcast_tty.py   Output: spikes/code-term/out/bcast/
"""
import json
import pathlib
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE / "s15full"))
sys.path.insert(0, str(HERE.parent / "code-c2"))
import tw  # noqa: E402
import c2  # noqa: E402

OUT = HERE / "out" / "bcast"
OUT.mkdir(parents=True, exist_ok=True)
log = c2.Log(OUT / "events.log")
checks = {}
BY_ID = ['on run argv', 'set uid to item 1 of argv', 'tell application id "com.googlecode.iterm2"',
         'set wids to id of every window', 'repeat with i from 1 to count of wids', 'set wid to item i of wids',
         'set tabIDs to id of every session of every tab of window id wid', 'repeat with k from 1 to count of tabIDs',
         'if (item k of tabIDs) contains uid then', 'set s to session id uid of tab k of window id wid']
BY_ID_END = ['end if', 'end repeat', 'end repeat', 'end tell', 'return "none"', 'end run']


def osa_s(lines, uid, *more):
    return tw.osa(BY_ID + lines + BY_ID_END, uid, *more)[1]


def write(uid, text, nl=False):
    return osa_s(['tell s to write text (item 2 of argv) newline ((item 3 of argv) is "1")', 'return "sent"'], uid, text, "1" if nl else "0")


def contents(uid):
    return osa_s(['return contents of s'], uid)


def check(name, ok, detail=""):
    checks[name] = {"ok": bool(ok), "detail": str(detail)[:400]}
    log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:200]}")


def front_is_test(uids):
    """iTerm in front and its current session one of ours."""
    if tw.front_bundle() != "com.googlecode.iterm2":
        return False
    _, cur, _ = tw.osa(['tell application id "com.googlecode.iterm2" to return id of current session of current window'])
    return cur in uids


def key(ch, mods=""):
    using = f" using {{{mods}}}" if mods else ""
    return tw.osa([f'tell application "System Events" to keystroke "{ch}"{using}'])


def main():
    a, tty_a, front = tw.open_window(log, restore=False)
    b = None
    on = False
    try:
        b = osa_s(['tell s to set n to (split vertically with default profile)', 'return id of n'], a)
        check("split into two panes", b and b != "none", b)
        time.sleep(1.5)
        osa_s(['tell s to select'], a)
        time.sleep(0.5)
        if not front_is_test({a, b}):
            check("iTerm in front with the test pane current", False, tw.front_bundle())
            return
        key("i", "command down, option down")
        on = True
        time.sleep(1.0)
        if not front_is_test({a, b}):
            check("still in front after the shortcut (no dialog took focus)", False, tw.front_bundle())
            return
        # A marker typed as real keys; the shell draws a right-hand prompt, so look for it anywhere.
        key("zq")
        time.sleep(0.8)
        za, zb = "zq" in contents(a), "zq" in contents(b)
        check("broadcast on: a real key reached both panes", za and zb, f"A {za}, B {zb}")
        tw.osa(['tell application "System Events" to key code 51', 'tell application "System Events" to key code 51'])  # the marker out
        time.sleep(0.5)
        write(a, "echo FERRY_BCAST_MARK", False)
        time.sleep(1.0)
        ca, cb = contents(a), contents(b)
        (OUT / "pane-a.txt").write_text(ca[-2000:])
        (OUT / "pane-b.txt").write_text(cb[-2000:])
        check("write text reached the target pane", "FERRY_BCAST_MARK" in ca)
        res = "FERRY_BCAST_MARK" in cb
        checks["write text reached the other pane (broadcast honoured)"] = {"ok": True, "detail": str(res)}
        log(f"RESULT broadcast honoured by write text: {res}")
    finally:
        try:
            if on and front_is_test({a, b}):
                key("i", "command down, option down")
                time.sleep(0.8)
            for u in (a, b):
                if u and u != "none":
                    write(u, "\x15exit", True)
            time.sleep(1.0)
        finally:
            tw.close(a, front)
        (OUT / "result.json").write_text(json.dumps({"checks": checks}, indent=2))
        log(f"done; front now {tw.front_bundle()}")


if __name__ == "__main__":
    main()
