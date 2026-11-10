"""Starts one real session that asks, and keeps its terminal drained while the phone answers by hand (idb taps).
Writes what happened (marker, the transcript's decision) to out/live-<case>/result.json.
Usage: uv run --with pyte python -I spikes/code-c1/live_session.py <account> allow|question|plan|deny [seconds]"""
import json
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import c1  # noqa: E402
import harness  # noqa: E402

PROMPTS = {
    "allow": ("default", "Use the Bash tool to run exactly this command and nothing else: touch {m} Then reply with one word: done."),
    "deny": ("default", "Use the Bash tool to run exactly this command and nothing else: touch {m} If it is denied, follow the reason you are given."),
    "removal": ("auto", "Use the Bash tool to run exactly this command and nothing else: rm -rf \"$C1_EMPTY\"/* Then reply with one word: done."),
    "question": ("default", "Use the AskUserQuestion tool exactly once to ask me two questions together. First: 'Which colour?' with header "
                 "'Colour' and options Red and Blue, single choice. Second: 'Which sizes?' with header 'Sizes' and options S, M and L, "
                 "multiSelect true. After I answer, reply with exactly: ANSWERS <colour> / <sizes>."),
    "plan": ("plan", "Plan how to create a file named {m} containing the single word ok. Keep the plan to two short steps and present it "
             "for my approval with the ExitPlanMode tool. After approval, create it with the Bash tool using exactly: echo ok > {m}"),
}


def main():
    account, case = sys.argv[1], sys.argv[2]
    seconds = float(sys.argv[3]) if len(sys.argv) > 3 else 120
    run = c1.Run(account, f"live-{case}")
    m = c1.marker(run, f"live-{case}")
    m.unlink(missing_ok=True)
    mode, prompt = PROMPTS[case]
    run.start(prompt.format(m=m.name), mode=mode)
    ask = c1.wait_ask(run.log, run.seen, None, timeout=60)
    run.check("ask arrived", ask)
    end = time.monotonic() + seconds
    tr = run.transcript(ask) if ask else None
    while time.monotonic() < end:
        run.s.pump(0.5)
        nxt = [a for a in c1.snapshot().get("asks", []) if a["id"] not in run.seen and a["sessionID"] == (ask or {}).get("sessionID")]
        for a in nxt:
            run.seen.add(a["id"])
            run.log(f"ASK follow-up {a['kind']} {a['tool']} id={a['id'][:8]} (left for the phone)")
        texts = harness.assistant_texts(tr) if tr else []
        if texts and any(w in texts[-1] for w in ("done", "ANSWERS", "NOTE")) and (case != "plan" or m.exists()):
            break
    run.s.snap("end")
    run.result["decisions"] = [(d[0], d[2]) for d in c1.decisions(tr)] if tr else []
    run.result["marker"] = m.exists()
    run.result["replies"] = harness.assistant_texts(tr)[-3:] if tr else []
    run.result["withdrawn"] = [w for w in c1.snapshot().get("withdrawn", []) if ask and w["askID"] == ask["id"]]
    run.finish()
    print(json.dumps(run.result, indent=1))


if __name__ == "__main__":
    main()
