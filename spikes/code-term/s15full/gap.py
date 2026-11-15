"""S15-full part 1: the in-process channel's check-to-Enter gap (CODE-TTY-3; target under 10 ms, limit well under
S3's 64 ms). A test window runs rawstamp.py, which stamps each byte the terminal delivers; s15tool does what Ferry
Host's writer does before Enter (a screen read, the current-session read, then the in-memory check and Enter in one
exclusive slot) n times. Run: python3 -I spikes/code-term/s15full/gap.py [n]"""
import json
import sys
import time

sys.path.insert(0, __import__("os").path.dirname(__file__))
import tw  # noqa: E402

n = int(sys.argv[1]) if len(sys.argv) > 1 else 200
log = tw.Log(tw.OUT / "gap.log")
stamp = tw.OUT / "gap-stamps.txt"
stamp.unlink(missing_ok=True)
uid, tty, front = tw.open_window(log)
try:
    tw.write(uid, f"python3 -I {tw.HERE / 'rawstamp.py'} {stamp}", True)
    ok = tw.wait_for(lambda: "RAWSTAMP READY" in tw.contents(uid), 10, 0.3)
    log(f"stamper ready: {bool(ok)}")
    p = tw.subprocess.run([str(tw.TOOL), "gap", tty, str(n), str(stamp)], capture_output=True, text=True, timeout=600)
    res = json.loads(p.stdout.strip().splitlines()[-1])
    res["front_app_during"] = tw.front_bundle()
    res["front_app_before"] = front
    (tw.OUT / "gap.json").write_text(json.dumps(res, indent=2))
    log(json.dumps({k: v for k, v in res.items() if k != "gaps_ms"}))
finally:
    tw.close(uid, front)
    log(f"closed; front now {tw.front_bundle()}")
