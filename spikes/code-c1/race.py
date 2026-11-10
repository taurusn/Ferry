"""C1 exit test: 200 scripted races, terminal and Ferry answering within 50 ms of each other (PRD-code section 4,
"Double answers: 0 in 200 scripted races").

One interactive Haiku session in Manual mode (every Bash call asks), Ferry's hooks in the spike folder's local
settings, Hatim's hooks out. Each trial: a prompt makes Claude run `echo r<i> >> races.log`; once Ferry holds the
request and the terminal has drawn its dialog, the terminal's Enter (Yes) and Ferry's answer (allow on even trials,
deny on odd ones, through the test hook that reaches CodeService.answer like a phone) are fired at an offset drawn
from -50 to +50 ms.

Witnesses, independent of Ferry: races.log (each r<i> at most once), the transcript (exactly one tool_result per
tool call, and its permissionDecision says which side won). Also scored: whether Ferry's own account of the trial
(answeredHere or answeredOnMac in its snapshot) matches the transcript.

Usage: uv run --with pyte python -I spikes/code-c1/race.py [trials]
"""
import json
import pathlib
import random
import subprocess
import sys
import threading
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import c1  # noqa: E402
import harness  # noqa: E402


def fire(run, ask, offset_ms, phone_allows):
    decision = {"allowOnce": {}} if phone_allows else {"deny": {"note": None}}
    payload = json.dumps({"askID": ask["id"], "digest": ask["digest"], "decision": decision}, separators=(",", ":"))
    # A JSON null note is encoded as an empty object by Swift; drop it.
    payload = payload.replace('{"note":null}', "{}")
    stamps = {}

    def terminal():
        time.sleep(max(0, offset_ms) / 1000)
        stamps["terminal"] = time.monotonic()
        run.s.keys(b"\r")

    def ferry():
        time.sleep(max(0, -offset_ms) / 1000)
        stamps["ferry"] = time.monotonic()
        subprocess.run([str(c1.HOSTCTL), "code-answer:" + payload], capture_output=True)

    a, b = threading.Thread(target=terminal), threading.Thread(target=ferry)
    a.start(); b.start(); a.join(); b.join()
    return stamps


def main():
    trials = int(sys.argv[1]) if len(sys.argv) > 1 else 200
    rng = random.Random(20261110)
    run = c1.Run("default", "race")
    log_file = run.cwd / "races.log"
    log_file.unlink(missing_ok=True)
    run.start("You will get many short requests. For each one, run exactly the Bash command I give, once, then reply with one word: ok.",
              mode="default")
    run.s.pump(4)
    rows = []
    transcript = None
    for i in range(trials):
        offset = rng.uniform(-50, 50)
        phone_allows = i % 2 == 0
        run.s.keys(f"Run exactly: echo r{i} >> races.log".encode())
        run.s.pump(0.3)
        run.s.keys(b"\r")
        ask = c1.wait_ask(run.log, run.seen, "permission", timeout=60)
        if not ask:
            rows.append({"i": i, "error": "no ask"})
            run.log(f"TRIAL {i}: no ask")
            continue
        transcript = transcript or run.transcript(ask)
        if not run.s.wait_for("Do you want to proceed", "proceed?", timeout=10):
            run.log(f"TRIAL {i}: dialog not seen")
        stamps = fire(run, ask, offset, phone_allows)
        # Wait for this call's single result in the transcript.
        # Claude Code writes each tool result twice (bare, then with permissionDecision): group by tool call.
        def result():
            calls = {}
            for d in c1.decisions_by_call(transcript):
                if d["name"] == "Bash" and f"r{i} " in (d["input"].get("command", "") + " ") and d["decision"]:
                    calls[d["id"]] = d
            return list(calls.values()) or None
        ds = c1.wait_until(result, 30, 0.1) or []
        w = c1.withdrawal(ask["id"], 5)
        time.sleep(0.6)
        w = c1.withdrawal(ask["id"], 1) or w
        pd = ds[0]["decision"] if ds else None
        winner = "ferry" if pd and pd.get("source") == "hook" else ("terminal" if pd else None)
        ferry_says = {"answeredHere": "ferry", "answeredOnMac": "terminal"}.get((w or {}).get("reason"))
        lines = log_file.read_text().split().count(f"r{i}") if log_file.exists() else 0
        row = {"i": i, "offset_ms": round(offset, 1), "phone": "allow" if phone_allows else "deny",
               "results": len(ds), "decision": pd, "winner": winner, "ferry_says": ferry_says,
               "lines": lines, "gap_ms": round((stamps.get("ferry", 0) - stamps.get("terminal", 0)) * 1000, 1)}
        rows.append(row)
        run.log(f"TRIAL {i}: off={row['offset_ms']:+6.1f} phone={row['phone']:5} winner={winner} ferry_says={ferry_says} results={len(ds)} lines={lines}")
        # Let the turn finish before the next prompt.
        c1.wait_until(lambda: run.s.pump(0.2) or not run.s.has("Do you want to proceed"), 10, 0.05)
        run.s.pump(1.5)
    ok = [r for r in rows if "error" not in r]
    doubles = [r for r in ok if r["results"] != 1 or r["lines"] > 1 or (r["winner"] == "ferry" and r["phone"] == "deny" and r["lines"] > 0)]
    mismatched = [r for r in ok if r["ferry_says"] != r["winner"]]
    summary = {
        "trials": trials, "completed": len(ok), "errors": len(rows) - len(ok),
        "double_answers": len(doubles),
        "won_by_terminal": sum(r["winner"] == "terminal" for r in ok), "won_by_ferry": sum(r["winner"] == "ferry" for r in ok),
        "ferry_account_matches_transcript": len(ok) - len(mismatched), "mismatched": [r["i"] for r in mismatched][:40],
    }
    run.result.update(summary)
    run.result["rows"] = rows
    run.check("0 double answers", not doubles, json.dumps([r["i"] for r in doubles][:20]))
    run.check("every trial completed", len(ok) == trials, f"{len(ok)} of {trials}")
    run.finish()
    print(json.dumps(summary, indent=1))


if __name__ == "__main__":
    main()
