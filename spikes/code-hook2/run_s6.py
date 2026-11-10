"""Spike S6: read a session's slash commands and models without sending a prompt.

For each account, start `claude -p --input-format stream-json --output-format stream-json` in the
spike workspace with Hatim's hooks off (--settings '{"disableAllHooks": true}'), send only the
`initialize` control request, read the control response, close stdin. No user message is sent, so
no model call is made. Records: time to the response, how many commands by kind, a sample of
names with aliases and argument hints, the models, and whether a transcript was written.

Run: python3 -I spikes/code-hook2/run_s6.py
Output: spikes/code-hook2/out/s6/<account>.json and summary.json
"""
import json
import os
import pathlib
import select
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import harness as h  # noqa: E402

OUT = h.HERE / "out" / "s6"
OUT.mkdir(parents=True, exist_ok=True)
HOME = pathlib.Path.home()
ACCOUNTS = {"Personal": HOME / ".claude-personal", "HUMAIN": HOME / ".claude-humain", "Default": None}
summary = {}
for account, config in ACCOUNTS.items():
    env = h.clean_env(config)
    before = set((pathlib.Path(config or HOME / ".claude") / "projects").glob("*code-ws*/*.jsonl"))
    t0 = time.monotonic()
    p = subprocess.Popen(["claude", "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                          "--model", "haiku", "--settings", json.dumps({"disableAllHooks": True})],
                         cwd=h.WS, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    p.stdin.write((json.dumps({"type": "control_request", "request_id": "ferry-s6-1",
                               "request": {"subtype": "initialize"}}) + "\n").encode())
    p.stdin.flush()
    resp, lines, buf = None, [], b""
    end = time.monotonic() + 60
    while time.monotonic() < end and resp is None:
        r, _, _ = select.select([p.stdout], [], [], 0.2)
        if not r:
            continue
        chunk = os.read(p.stdout.fileno(), 1 << 20)
        if not chunk:
            break
        buf += chunk
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            try:
                d = json.loads(line)
            except Exception:  # noqa: BLE001
                continue
            lines.append(d.get("type"))
            if d.get("type") == "control_response":
                resp = d
    seconds = round(time.monotonic() - t0, 2)
    p.stdin.close()
    try:
        p.wait(timeout=15)
    except subprocess.TimeoutExpired:
        p.kill()
    err = p.stderr.read().decode(errors="replace")[:400]
    after = set((pathlib.Path(config or HOME / ".claude") / "projects").glob("*code-ws*/*.jsonl"))
    payload = ((resp or {}).get("response") or {}).get("response") or (resp or {}).get("response") or {}
    cmds = payload.get("commands") or []
    models = payload.get("models") or []
    kinds = {}
    for c in cmds:
        k = "builtin" if c.get("builtin") else (c.get("source") or c.get("kind") or "other")
        kinds[k] = kinds.get(k, 0) + 1
    rec = {"seconds_to_response": seconds, "message_types_seen": lines[:10], "exit": p.returncode, "stderr": err,
           "commands": len(cmds), "by_kind": kinds,
           "sample": [{k: c.get(k) for k in ("name", "aliases", "argumentHint", "builtin", "description")} for c in cmds[:6]],
           "has_obsidian_world": any(c.get("name") == "obsidian-world" for c in cmds),
           "has_model": any(c.get("name") == "model" for c in cmds),
           "models": [m.get("value") or m.get("id") or m.get("displayName") for m in models],
           "response_keys": sorted(payload.keys()) if isinstance(payload, dict) else None,
           "new_transcripts": len(after - before)}
    (OUT / f"{account}.json").write_text(json.dumps({"summary": rec, "raw_response": resp}, indent=2)[:400000])
    summary[account] = rec
    print(account, json.dumps(rec)[:700], flush=True)
(OUT / "summary.json").write_text(json.dumps(summary, indent=2))
