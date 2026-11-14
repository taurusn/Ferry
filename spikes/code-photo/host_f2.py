"""Lane threads-ferry-2, review F2 on the Mac side: a photo that cannot attach sends nothing.

A real Haiku session (HUMAIN, ~/Desktop/.ferry-photo) starts with a `Read` deny rule on Ferry Host's photo folder, so
Claude Code keeps a pasted photo path as text. The Debug Ferry Host's reply path must then clear the line, press
nothing, and answer "The photo did not attach in the session, so nothing was sent. ..." Witnesses: the hook's reply,
the session's transcript (no new prompt at all), and the photo file gone from the folder. A plain reply afterwards
still arrives (the line was left clean).

The deny rule rides in the support folder's `test-claude-args.json`, which the Debug host reads at each start; the
file is removed in `finally`, so the regular test arguments (FERRY_TEST_CLAUDE_ARGS) apply again.
Run (Debug host with test hooks running): python3 -I spikes/code-photo/host_f2.py
"""
import json
import pathlib
import subprocess
import sys
import time
import uuid

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "code-c2"))
sys.path.insert(0, str(HERE))
import c2  # noqa: E402
import host_photo  # noqa: E402

OUT = HERE / "out" / "f2"
OUT.mkdir(parents=True, exist_ok=True)
WS = c2.HOME / "Desktop/.ferry-photo"
PHOTOS = c2.SUPPORT / "photos"
FOLDER = str(PHOTOS)
DENY = {"permissions": {"deny": [f"Read(/{FOLDER}/**)", "Read(~/Library/Application Support/Ferry Host/photos/**)"]},
        "skipDangerousModePermissionPrompt": True}


def main():
    WS.mkdir(exist_ok=True)
    log = c2.Log(OUT / "events.log")
    checks = {}

    def check(name, ok, detail=""):
        checks[name] = {"ok": bool(ok), "detail": str(detail)[:600]}
        log(f"CHECK {name}: {'PASS' if ok else 'FAIL'} {str(detail)[:300]}")

    if c2.ARGS.exists():
        log(f"{c2.ARGS} already exists; not overwriting it")
        return
    if not c2.wait_host(log):
        log("the test host does not answer hooks")
        return
    c2.ARGS.write_text(json.dumps(["--setting-sources", "local", "--settings", json.dumps(DENY)]))
    sid = bg = None
    try:
        r = c2.hook(log, "code-new", {"account": c2.HUMAIN, "folder": str(WS), "prompt": "Reply with the single word ready. Use no tools in this session.",
                                     "name": "ferry-photo-f2", "model": "haiku", "care": "askFirst"}, timeout=70)
        st = (r or {}).get("value", {}).get("codeStarted", {}).get("_0") or {}
        sid = (st.get("session") or {}).get("sessionID")
        bg = st.get("backgroundID")
        check("a Haiku session started with the deny rule", sid and bg, json.dumps(r)[:200])
        if not sid:
            return
        ref = c2.ref(c2.HUMAIN, sid)
        c2.wait_until(lambda: (c2.agent(c2.HUMAIN, sid) or {}).get("status") == "idle", 60, 1.5)
        tp = c2.transcript(c2.HUMAIN, sid)

        pic = host_photo.render("TEAL MOTH 64", "f2")
        pid = str(uuid.uuid4()).upper()
        r = c2.hook(log, "code-photo", {"id": pid, "file": str(pic)}, timeout=20)
        check("the Mac keeps the photo", "done" in json.dumps(r), json.dumps(r))
        mark = tp.stat().st_size
        t0 = time.monotonic()
        r = c2.hook(log, "code-say", {"session": ref, "text": "What words are written large in this picture? Use no tools.", "photos": [pid]}, timeout=60)
        took = time.monotonic() - t0
        check("the reply fails closed with the attach message", "did not attach in the session, so nothing was sent" in json.dumps(r), f"{json.dumps(r)} in {took:.1f} s")
        time.sleep(4)
        u = host_photo.user_lines_after(tp, mark)
        check("no prompt reached the transcript", not u, u)
        check("the photo is gone from the folder", not (PHOTOS / f"{pid.lower()}.jpg").exists())

        # The line was cleared: a plain reply afterwards arrives alone, with no path in front of it.
        mark = tp.stat().st_size
        r = c2.hook(log, "code-say", {"session": ref, "text": "Reply with the single word blue. Use no tools."}, timeout=60)
        check("a plain reply afterwards is delivered", "delivered" in json.dumps(r), json.dumps(r))
        u = host_photo.user_lines_after(tp, mark)
        check("its prompt holds only its words", any(x["text"].strip() == "Reply with the single word blue. Use no tools." and x["images"] == 0 for x in u), u)
    finally:
        try:
            c2.ARGS.unlink()
            log(f"removed {c2.ARGS}")
        except FileNotFoundError:
            pass
        if bg:
            env = c2.clean_env(c2.CONFIG[c2.HUMAIN])
            subprocess.run(["claude", "stop", bg], env=env, capture_output=True, timeout=30)
            rm = subprocess.run(["claude", "rm", bg], env=env, capture_output=True, text=True, timeout=30)
            log(f"CLEANUP stop+rm {bg} rm={rm.returncode}")
        passed = bool(checks) and all(c["ok"] for c in checks.values())
        (OUT / "result.json").write_text(json.dumps({"session": sid, "checks": checks, "passed": passed}, indent=2))
        log(f"RESULT {'PASS' if passed else 'FAIL'} {sum(c['ok'] for c in checks.values())}/{len(checks)}")


if __name__ == "__main__":
    main()
