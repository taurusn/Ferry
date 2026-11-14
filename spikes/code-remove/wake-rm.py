"""Spike: remove a background session whose account's background service has exited (2026-11-11 20:35, `claude rm`
said "the background service may be restarting"). Attaches for a few seconds in a pseudo-terminal (Claude Code's
supported way back into a background session, which starts the service), leaves without typing anything, then runs
`claude rm`. Usage: python3 -I wake-rm.py <config dir> <background id>"""
import os
import pty
import select
import signal
import subprocess
import sys
import time

config, bg = sys.argv[1], sys.argv[2]
env = dict(os.environ, CLAUDE_CONFIG_DIR=config)
for k in ("CLAUDECODE", "CLAUDE_CODE_ENTRYPOINT"):
    env.pop(k, None)
sock_before = os.path.exists(f"/tmp/cc-daemon-{os.getuid()}")
t0 = time.time()
pid, fd = pty.fork()
if pid == 0:
    os.execvpe("claude", ["claude", "attach", bg], env)
seen = b""
while time.time() - t0 < 6:
    r, _, _ = select.select([fd], [], [], 0.2)
    if r:
        try:
            seen += os.read(fd, 4096)
        except OSError:
            break
os.kill(pid, signal.SIGHUP)
time.sleep(0.5)
try:
    os.waitpid(pid, os.WNOHANG)
except ChildProcessError:
    pass
print(f"attach ran {time.time() - t0:.1f}s, {len(seen)} bytes drawn")
log = open(os.path.join(config, "daemon.log")).read().splitlines()[-4:]
print("daemon log:", *[l[:160] for l in log], sep="\n  ")
r = subprocess.run(["claude", "rm", bg], env=env, capture_output=True, text=True, timeout=30)
print(f"rm exit={r.returncode}: {(r.stdout + r.stderr).strip()[:200]}")
