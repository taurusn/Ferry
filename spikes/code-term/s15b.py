"""Spike S15b: recheck Q4 (Esc interrupts a running turn) and Q8 (the foreground guard after Claude exits),
and record what Claude Code's prompt looks like in iTerm's text so Ferry can see a draft and [Image #n].
Same rules as s15.py: one test window, every write by its unique id, guarded.
Run: python3 -I spikes/code-term/s15b.py
"""
import json, pathlib, subprocess, sys, time
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import s15 as S

def main():
    out = {}
    code, o, err = S.osa(['tell application id "com.googlecode.iterm2"', 'set w to (create window with default profile)',
                          'tell current session of w to return (unique id) & " " & (tty)', 'end tell'])
    uid, tty = o.split(" ", 1)
    S.write(uid, f"cd {S.WS} && env -u CLAUDE_CONFIG_DIR claude --setting-sources local --model haiku", True)
    row = S.wait_for(lambda: next((a for a in S.agents() if a.get("cwd") == str(S.WS) and a.get("kind") == "interactive"
        and subprocess.run(["ps","-o","tty=","-p",str(a.get("pid",0))],capture_output=True,text=True).stdout.strip() in tty), None), 40, 1.0)
    pid, sid = row["pid"], row["sessionId"]
    S.log(f"pid {pid} sid {sid}")
    time.sleep(3)
    status = lambda: next((a for a in S.agents() if a.get("sessionId") == sid), {}).get("status")
    # The empty prompt as iTerm shows it
    out["empty_prompt_tail"] = S.contents(uid).rstrip().splitlines()[-8:]
    S.write(uid, "half typed draft here", False); time.sleep(0.6)
    out["draft_prompt_tail"] = S.contents(uid).rstrip().splitlines()[-8:]
    S.write(uid, "\x15", False); time.sleep(0.4)
    # Q4: a long turn, Esc while busy
    S.write(uid, S.PASTE_ON + "Write a 2000-word story about a lighthouse keeper, in full, with no headings." + S.PASTE_OFF, False)
    time.sleep(0.4); S.write(uid, "", True)
    busy = S.wait_for(lambda: status() == "busy", 20, 0.25)
    time.sleep(2.0)
    out["status_before_esc"] = status()
    S.write(uid, S.ESC, False)
    time.sleep(4)
    raw = S.transcript(sid).read_text(errors="replace")
    out["Q4_interrupted_in_transcript"] = "interrupted" in raw[-6000:].lower()
    out["Q4_status_after"] = status()
    out["Q4_screen_tail"] = S.contents(uid).rstrip().splitlines()[-6:]
    S.log(f"Q4 {out['Q4_interrupted_in_transcript']} before={out['status_before_esc']} after={out['Q4_status_after']}")
    # Q8: exit by a bracketed /exit then Enter
    S.write(uid, S.PASTE_ON + "/exit" + S.PASTE_OFF, False); time.sleep(0.5); S.write(uid, "", True)
    gone = S.wait_for(lambda: subprocess.run(["ps","-p",str(pid)],capture_output=True).returncode != 0, 20, 0.5)
    out["Q8_process_gone"] = bool(gone)
    out["Q8_foreground_after_exit"] = S.foreground_is(pid, tty)
    out["Q8_screen_tail"] = S.contents(uid).rstrip().splitlines()[-4:]
    S.log(f"Q8 gone={out['Q8_process_gone']} fg={out['Q8_foreground_after_exit']}")
    S.osa(S.FIND + ['close w', 'return "closed"'] + S.FIND_END, uid)
    (S.OUT / "result-b.json").write_text(json.dumps(out, indent=2, ensure_ascii=False))
    print(json.dumps(out, indent=2, ensure_ascii=False))

main()
