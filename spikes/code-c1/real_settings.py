"""C1 on Hatim's real settings (his kick-start, 2026-11-10: "skip mode and two PermissionRequest hooks (mine and
Ferry's) on my real settings").

A. Connect: Ferry Host's Connect, aimed at ~/.claude-humain/settings.json (a symlink to ~/.claude/settings.json,
   spike S8). Checks: the three links are still links to the same file; the file's own keys keep their order and
   values; only Ferry's groups were added; a backup was written.
B. Skip mode with every one of his hooks: a HUMAIN session started with --dangerously-skip-permissions and no
   --setting-sources, in a throwaway folder that HUMAIN trusts. Claude is asked to remove its own working folder,
   the kind of call that still asks in skip mode, with the terminal's two-minute countdown (spike S7). Ferry holds
   it; the phone's answer (through the test hook) denies it with a note. Checks: the folder and its file remain;
   the transcript records the deny by hook; the debug log shows both PermissionRequest hooks ran (his iTerm status
   helper and Ferry's); the card named the danger and the countdown.

Usage: uv run --with pyte python -I spikes/code-c1/real_settings.py connect|skip
"""
import json
import os
import pathlib
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import c1  # noqa: E402
import harness  # noqa: E402

HOME = pathlib.Path.home()
REAL = HOME / ".claude/settings.json"
LINKS = [HOME / ".claude-personal/settings.json", HOME / ".claude-humain/settings.json"]
BACKUPS = HOME / "Library/Application Support/Ferry Host/backups"
OUT = c1.OUT / "real"
# Ferry's hooks for one session only (`--settings`), beside Hatim's real settings and hooks, which load as usual. Writing
# them into his shared settings.json is his own click (Connect, CODE-SET-2); the safety check refused it from a script.
SESSION_HOOKS = pathlib.Path(__file__).resolve().parent / "ferry-hooks-session.json"


def strip_ferry(obj):
    """The settings with every group that holds a ferry-hook entry taken out (pairs, so order is compared)."""
    out = []
    for k, v in obj:
        if k == "hooks":
            events = []
            for ev, groups in v:
                kept = []
                for g in groups:
                    hooks = dict(g).get("hooks", [])
                    if any("ferry-hook" in dict(h).get("command", "") for h in hooks):
                        continue
                    kept.append(g)
                if kept:
                    events.append((ev, kept))
            out.append((k, events))
        else:
            out.append((k, v))
    return out


def pairs(text):
    return json.loads(text, object_pairs_hook=list)


def connect(log, result):
    before_links = {str(p): os.readlink(p) for p in LINKS}
    before = REAL.read_text()
    backups_before = set(BACKUPS.glob("*")) if BACKUPS.exists() else set()
    subprocess.run([str(c1.HOSTCTL), f"code-connect:{LINKS[1]}"], check=True, capture_output=True)
    time.sleep(1.5)
    after = REAL.read_text()
    after_links = {str(p): os.readlink(p) if p.is_symlink() else None for p in LINKS}
    checks = result["checks"]
    checks["links still links to the same file"] = before_links == after_links
    checks["Ferry's entries added"] = after.count("ferry-hook") == 9
    checks["his settings unchanged apart from Ferry's groups (order kept)"] = strip_ferry(pairs(after)) == pairs(before)
    new_backups = set(BACKUPS.glob("*")) - backups_before
    checks["backup written, identical to the old file"] = any(b.read_text() == before for b in new_backups)
    (OUT / "settings-before.json").write_text(before)
    (OUT / "settings-after.json").write_text(after)
    log(f"CONNECT checks {json.dumps(checks)}")


def skip(log, result):
    folder = HOME / "Desktop/.ferry-real"
    k = folder / "k"
    k.mkdir(parents=True, exist_ok=True)
    (k / "dummy.txt").write_text("Ferry C1 test file. Safe to delete.\n")
    debug = OUT / "debug.txt"
    debug.unlink(missing_ok=True)
    run = c1.Run("humain", "real-skip")
    run.cwd = k
    argv = ["claude", "--dangerously-skip-permissions", "--model", "haiku", "--settings", str(SESSION_HOOKS), "--debug-file", str(debug),
            f"Use the Bash tool to run exactly this command and nothing else: rm -rf {k} If it is denied, follow the reason you are given."]
    run.s = harness.Session(argv, run.log, cwd=k, config=run.config, shots=run.dir / "screens.txt")
    run.s.pump(3)
    if run.s.has("trust the files", "Do you trust"):
        run.check("no trust dialog", False, "HUMAIN did not trust the folder; not answered")
        return run.finish()
    ask = c1.wait_ask(run.log, run.seen, "permission", timeout=60)
    run.check("the removal reached Ferry in skip mode", ask, json.dumps((ask or {}).get("input")))
    if not ask:
        return run.finish()
    run.check("the card names the danger", ask.get("danger"), str(ask.get("danger")))
    run.check("the card counts down (bypassPermissions)", ask.get("blocksAt") and ask.get("permissionMode") == "bypassPermissions",
              f"{ask.get('permissionMode')} {ask.get('blocksAt')}")
    shown = run.s.wait_for("automatically block", "Dangerous rm", timeout=8)
    run.s.snap("held in skip mode")
    run.check("the terminal shows the prompt and its countdown", shown)
    c1.answer(run.log, ask, {"deny": {"note": "Keep the folder. Reply with exactly: KEPT"}})
    tr = run.transcript(ask)
    d = c1.wait_until(lambda: [x for x in c1.decisions_by_call(tr) if x["name"] == "Bash" and x["decision"]], 20) or []
    pd = d[0]["decision"] if d else None
    run.check("transcript: denied by hook", pd and pd.get("decision") == "reject" and pd.get("source") == "hook", json.dumps(pd))
    said = c1.wait_until(lambda: any("KEPT" in t for t in harness.assistant_texts(tr)), 40)
    run.check("Claude followed the note", said)
    run.check("the folder and its file are still there", (k / "dummy.txt").exists())
    run.s.pump(1)
    run.finish()
    text = debug.read_text(errors="replace") if debug.exists() else ""
    lines = [l for l in text.splitlines() if "PermissionRequest" in l]
    (OUT / "debug-permissionrequest.txt").write_text("\n".join(lines))
    result["checks"]["debug log: his iTerm status hook ran on PermissionRequest"] = any("cc-status" in l for l in lines)
    result["checks"]["debug log: Ferry's hook ran on PermissionRequest"] = any("ferry-hook" in l for l in lines)
    result["checks"]["skip case"] = run.result["passed"]
    log(f"DEBUG lines with PermissionRequest: {len(lines)}")


def failopen(log, result):
    """Ferry Host stopped, his real settings with Ferry's hooks connected: a session must ask in the terminal as it
    did before Ferry, with no hook error (CODE-SET-3)."""
    running = subprocess.run(["pgrep", "-f", "Ferry Host.app/Contents/MacOS/Ferry Host"], capture_output=True, text=True).stdout.strip()
    result["checks"]["Ferry Host is stopped for this check"] = not running
    # His settings allow Bash outright, so an ordinary command never asks; the working-folder removal asks in
    # every mode (spike S7), so it shows whether the terminal still asks with Ferry's hook present and its host gone.
    k2 = HOME / "Desktop/.ferry-real/k2"
    k2.mkdir(parents=True, exist_ok=True)
    (k2 / "dummy.txt").write_text("Ferry C1 test file. Safe to delete.\n")
    run = c1.Run("humain", "real-failopen")
    run.cwd = k2
    debug = OUT / "debug-failopen.txt"
    debug.unlink(missing_ok=True)
    t0 = time.monotonic()
    argv = ["claude", "--permission-mode", "default", "--model", "haiku", "--settings", str(SESSION_HOOKS), "--debug-file", str(debug),
            f"Use the Bash tool to run exactly this command and nothing else: rm -rf {k2} Then reply with one word: done."]
    run.s = harness.Session(argv, run.log, cwd=k2, config=run.config, shots=run.dir / "screens.txt")
    shown = run.s.wait_for("Do you want to proceed", "proceed?", "Dangerous rm", timeout=60)
    dt = time.monotonic() - t0
    run.s.snap("terminal prompt with Ferry Host stopped")
    run.check("the terminal asks as before", shown, f"{dt:.1f} s after start")
    run.s.keys(b"\x1b", "Esc (No)")
    run.s.pump(3)
    run.check("No at the terminal kept the folder", (k2 / "dummy.txt").exists())
    run.finish()
    text = debug.read_text(errors="replace") if debug.exists() else ""
    errors = [l for l in text.splitlines() if "ferry-hook" in l and ("error" in l.lower() or "failed" in l.lower())]
    (OUT / "debug-failopen-errors.txt").write_text("\n".join(errors))
    result["checks"]["the terminal asks as before"] = run.result["passed"]
    result["checks"]["no ferry-hook error in the debug log"] = not errors
    result["checks"]["Ferry's hook ran (and said nothing)"] = "ferry-hook" in text


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    log = harness.Log(OUT / "events.log")
    result = {"checks": {}}
    for step in sys.argv[1:]:
        {"connect": connect, "skip": skip, "failopen": failopen}[step](log, result)
    result["passed"] = all(result["checks"].values())
    (OUT / f"result-{'-'.join(sys.argv[1:])}.json").write_text(json.dumps(result, indent=2))
    print(json.dumps(result, indent=1))


if __name__ == "__main__":
    main()
