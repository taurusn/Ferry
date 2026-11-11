"""Lane rest: the command list and the quick controls on a real Haiku background session (CODE-CMD-1, 4, CODE-SAY-3).

Needs the Debug Ferry Host with FERRY_TEST_HOOKS=1 (spikes/code-c1/host.sh). Drives code-new, code-commands and
code-control through build/hostctl and checks each against independent witnesses: the session's transcript, the
screen through an independent `claude attach` is not needed because Claude Code prints its own confirmation into the
transcript, and the hash of the owner's shared settings.json, which a session-only switch must never change.

Run: python3 -I spikes/code-rest/controls.py [effort]
"""
import hashlib
import json
import pathlib
import subprocess
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
sys.path.insert(0, str(ROOT / "spikes/code-c2"))
import c2  # noqa: E402

OUT = HERE / "out" / "controls"
OUT.mkdir(parents=True, exist_ok=True)
SETTINGS = pathlib.Path.home() / ".claude/settings.json"
WS = pathlib.Path.home() / "Desktop/.ferry-rest"


def digest():
    return hashlib.sha256(SETTINGS.read_bytes()).hexdigest()[:12]


def main():
    WS.mkdir(exist_ok=True)
    log = c2.Log(OUT / "events.log")
    result = {"checks": {}}

    def check(name, ok, detail=""):
        result["checks"][name] = {"ok": bool(ok), "detail": str(detail)[:500]}
        log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:240]}")

    c2.ARGS.write_text(json.dumps(c2.LOCAL_ONLY))
    before = digest()
    log(f"settings.json sha256 {before}")
    r = c2.hook(log, "code-new", {"account": c2.HUMAIN, "folder": "~/Desktop/.ferry-rest", "prompt": "Reply with one word: hi",
                                  "model": "haiku", "care": "askFirst", "name": "ferry-rest-controls"}, timeout=90)
    st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0")
    check("started", st, json.dumps(r)[:200])
    if not st:
        return
    sid, bg = st["session"]["sessionID"], st.get("backgroundID")
    ref = {"account": c2.HUMAIN, "sessionID": sid}
    try:
        c2.wait_until(lambda: (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle", 60, 1)
        t0 = time.monotonic()
        rc = c2.hook(log, "code-commands", ref, timeout=40)
        lst = (rc or {}).get("value", {}).get("codeCommands", {}).get("_0") or {}
        names = {c["name"] for c in lst.get("commands", [])}
        result["commands_seconds"] = round(time.monotonic() - t0, 2)
        check("command list read from the session (trusted folder)", lst.get("fromSession") and len(names) > 100,
              f"{len(names)} commands, fromSession={lst.get('fromSession')}, {result['commands_seconds']} s")
        check("built-ins, skills and the reference's terminal-only commands are there",
              {"model", "compact", "clear", "resume", "exit"} <= names and any(c["source"] == "user" for c in lst["commands"]),
              sorted(n for n in names if n in ("model", "compact", "clear", "resume", "exit")))
        check("models from Claude Code", any(m["value"] == "haiku" for m in lst.get("models", [])), [m["value"] for m in lst.get("models", [])])
        tp = c2.transcript(c2.HUMAIN, sid)

        # Mode: Shift+Tab until the footer says plan, then back to Manual.
        rm = c2.hook(log, "code-control", {"session": ref, "mode": "plan"}, timeout=40)
        got = (rm or {}).get("value", {}).get("codeControlled", {}).get("_0") or {}
        check("mode switched to plan", got.get("mode") == "plan", json.dumps(rm)[:200])
        # Claude Code writes the mode with the next prompt, so a prompt is the witness.
        c2.hook(log, "code-say", {"session": ref, "text": "Reply with one word: planned"}, timeout=40)
        pm = c2.wait_until(lambda: [l.get("permissionMode") for l in c2.lines(tp) if l.get("type") == "user"
                                    and isinstance((l.get("message") or {}).get("content"), str) and "planned" in l["message"]["content"]], 20)
        check("the next prompt ran in plan mode (transcript)", pm and pm[-1] == "plan", pm)
        c2.wait_until(lambda: (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle", 60, 1)
        rb = c2.hook(log, "code-control", {"session": ref, "mode": "default"}, timeout=40)
        check("mode back to Manual", ((rb or {}).get("value", {}).get("codeControlled", {}).get("_0") or {}).get("mode") == "default", json.dumps(rb)[:200])

        # Model for this session only.
        rs = c2.hook(log, "code-control", {"session": ref, "model": "sonnet"}, timeout=60)
        said = (((rs or {}).get("value", {}).get("codeControlled", {}).get("_0")) or {}).get("said") or ""
        check("model switched for this session only", "for this session only" in said and "Sonnet" in said, json.dumps(rs)[:240])
        check("the owner's settings.json is unchanged", digest() == before, f"{before} -> {digest()}")
        if "effort" in sys.argv:
            re_ = c2.hook(log, "code-control", {"session": ref, "model": "sonnet", "effort": "xhigh"}, timeout=60)
            said = (((re_ or {}).get("value", {}).get("codeControlled", {}).get("_0")) or {}).get("said") or ""
            check("effort set through the picker, this session only", "session" in said, json.dumps(re_)[:240])
            check("the owner's settings.json is unchanged after effort", digest() == before, f"{before} -> {digest()}")
        # The next turn runs on the new model.
        c2.hook(log, "code-say", {"session": ref, "text": "Reply with one word: model"}, timeout=40)
        models = c2.wait_until(lambda: [l["message"].get("model") for l in c2.lines(tp)
                                        if l.get("type") == "assistant" and "sonnet" in (l["message"].get("model") or "")], 40)
        check("the next reply came from Sonnet", models, models)
        cmdlines = [l for l in c2.lines(tp) if l.get("type") == "user" and "for this session only" in json.dumps(l)]
        check("transcript holds Claude Code's own confirmation", cmdlines, len(cmdlines))
    finally:
        env = c2.clean_env(c2.CONFIG[c2.HUMAIN])
        if bg:
            subprocess.run(["claude", "stop", bg], env=env, capture_output=True, timeout=30)
            rmv = subprocess.run(["claude", "rm", bg], env=env, capture_output=True, text=True, timeout=30)
            log(f"CLEANUP {bg} rm={rmv.returncode}")
        c2.ARGS.unlink(missing_ok=True)
        tp = c2.transcript(c2.HUMAIN, sid)
        if tp:
            (OUT / f"transcript-{sid[:8]}.jsonl").write_text(tp.read_text())
        result["passed"] = all(c["ok"] for c in result["checks"].values())
        (OUT / "result.json").write_text(json.dumps(result, indent=2))
        log(f"RESULT {'PASS' if result['passed'] else 'FAIL'}")


if __name__ == "__main__":
    main()
