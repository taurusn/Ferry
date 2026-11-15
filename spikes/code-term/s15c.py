"""Spike S15c: Esc during a running turn, then the prompt cleared (Ctrl+U), then /exit; the foreground guard
must refuse once Claude has exited. Run: python3 -I spikes/code-term/s15c.py"""
import json, pathlib, subprocess, sys, time
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import s15 as S
out = {}
code, o, err = S.osa(['tell application id "com.googlecode.iterm2"', 'set w to (create window with default profile)',
                      'tell current session of w to return (unique id) & " " & (tty)', 'end tell'])
uid, tty = o.split(" ", 1)
S.write(uid, f"cd {S.WS} && env -u CLAUDE_CONFIG_DIR claude --setting-sources local --model haiku", True)
row = S.wait_for(lambda: next((a for a in S.agents() if a.get("cwd") == str(S.WS) and a.get("kind") == "interactive"
    and subprocess.run(["ps","-o","tty=","-p",str(a.get("pid",0))],capture_output=True,text=True).stdout.strip() in tty), None), 40, 1.0)
pid, sid = row["pid"], row["sessionId"]
time.sleep(3)
status = lambda: next((a for a in S.agents() if a.get("sessionId") == sid), {}).get("status")
# A first short turn so the next one has output to interrupt mid-stream
S.write(uid, S.PASTE_ON + "Reply with exactly: READY" + S.PASTE_OFF, False); time.sleep(0.4); S.write(uid, "", True)
S.wait_for(lambda: status() == "idle" and "READY" in S.transcript(sid).read_text(errors="replace"), 40, 0.5)
S.write(uid, S.PASTE_ON + "Write a 2000-word story about a lighthouse keeper, in full, with no headings." + S.PASTE_OFF, False)
time.sleep(0.4); S.write(uid, "", True)
S.wait_for(lambda: status() == "busy", 20, 0.25)
time.sleep(6.0)   # well into the streamed answer
out["status_before_esc"] = status()
S.write(uid, S.ESC, False); time.sleep(4)
raw = S.transcript(sid).read_text(errors="replace")
out["Q4_interrupted_in_transcript"] = "interrupted" in raw[-8000:].lower()
out["Q4_status_after"] = status()
out["Q4_prompt_line"] = [l for l in S.contents(uid).splitlines() if l.startswith("❯")][-1:]
S.write(uid, "\x15", False); time.sleep(0.4)
out["prompt_after_ctrl_u"] = [l for l in S.contents(uid).splitlines() if l.startswith("❯")][-1:]
S.write(uid, S.PASTE_ON + "/exit" + S.PASTE_OFF, False); time.sleep(0.6); S.write(uid, "", True)
gone = S.wait_for(lambda: subprocess.run(["ps","-p",str(pid)],capture_output=True).returncode != 0, 20, 0.5)
out["Q8_process_gone"] = bool(gone)
out["Q8_foreground_after_exit"] = S.foreground_is(pid, tty)
# what the guard sees for the shell now in front
fg = subprocess.run(["ps","-t",tty.replace("/dev/",""),"-o","pid=,stat=,comm="],capture_output=True,text=True).stdout
out["tty_processes_after"] = fg.strip().splitlines()
S.osa(S.FIND + ['close w', 'return "closed"'] + S.FIND_END, uid)
(S.OUT / "result-c.json").write_text(json.dumps(out, indent=2, ensure_ascii=False))
print(json.dumps(out, indent=2, ensure_ascii=False))
