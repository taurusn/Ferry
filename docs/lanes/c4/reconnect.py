"""Lane c4: a reply sent while the phone is reconnecting waits for the session to come back (C2 build log, 14:59).

With the composer already holding text on the simulator phone, this stops the Debug Ferry Host by its exact PID, taps
Send while the phone has lost the link, starts the same Ferry Host again, and reads what happened from the phone's
journal and the session's transcript (the witness: one prompt entry with the text).
Usage: python3 -I docs/lanes/c4/reconnect.py <session id> <text> <send x> <send y>
"""
import json
import os
import pathlib
import subprocess
import sys
import time

ROOT = pathlib.Path("/Users/hatim/Desktop/ferry")
SIM = "0D2AF19A-F817-4291-A412-58FBC04C1EA7"
IDB = str(pathlib.Path.home() / ".local/bin/idb")
APP = ROOT / "build/DerivedData/Build/Products/Debug/Ferry Host.app/Contents/MacOS/Ferry Host"
OUT = ROOT / "build/code-c4/reconnect"
OUT.mkdir(parents=True, exist_ok=True)


def host_pids():
    q = subprocess.run(["pgrep", "-f", "Ferry Host.app/Contents/MacOS/Ferry Host"], capture_output=True, text=True)
    return [int(p) for p in q.stdout.split()]


def simlog():
    q = subprocess.run(["xcrun", "simctl", "get_app_container", SIM, "com.hatim.ferry", "data"], capture_output=True, text=True)
    return pathlib.Path(q.stdout.strip()) / "Library/Application Support/connection.log"


def main():
    sid, text, x, y = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
    log = simlog()
    start = log.stat().st_size
    pids = host_pids()
    assert len(pids) == 1, pids
    t0 = time.time()
    os.kill(pids[0], 15)
    while host_pids() and time.time() - t0 < 5:
        time.sleep(0.05)
    t_gone = time.time()
    time.sleep(0.4)  # the phone notices the closed link
    subprocess.run(["xcrun", "simctl", "io", SIM, "screenshot", str(OUT / "1-before-send.png")], capture_output=True)
    t_send = time.time()
    subprocess.run([IDB, "ui", "tap", "--udid", SIM, x, y], check=True)
    time.sleep(0.8)
    env = dict(os.environ, FERRY_TEST_HOOKS="1")
    with open(ROOT / "build/logs/host-stdout.log", "a") as f:
        p = subprocess.Popen([str(APP)], env=env, stdout=f, stderr=f, start_new_session=True)
    t_up = time.time()
    time.sleep(12)
    subprocess.run(["xcrun", "simctl", "io", SIM, "screenshot", str(OUT / "2-after.png")], capture_output=True)
    lines = log.read_bytes()[start:].decode("utf-8", "replace").splitlines()
    hits = list(pathlib.Path.home().joinpath(".claude/projects").glob(f"*/{sid}.jsonl"))
    prompts = []
    for line in hits[0].read_text().splitlines() if hits else []:
        d = json.loads(line)
        if d.get("type") == "user" and isinstance((d.get("message") or {}).get("content"), str):
            prompts.append(d["message"]["content"])
        if d.get("type") == "attachment" and (d.get("attachment") or {}).get("type") == "queued_command":
            prompts.append(d["attachment"].get("prompt"))
    result = {
        "host_stopped_after_s": round(t_gone - t0, 2), "send_tapped_after_stop_s": round(t_send - t_gone, 2),
        "host_started_after_send_s": round(t_up - t_send, 2), "new_host_pid": p.pid,
        "phone_journal": [l for l in lines if any(k in l for k in ("code command", "closed", "welcome", "retry", "secure", "open gen"))],
        "transcript_prompts_with_text": sum(1 for t in prompts if t and t.strip() == text.strip()),
    }
    (OUT / "result.json").write_text(json.dumps(result, indent=2, ensure_ascii=False))
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
