"""The independent witness for the C3 screenshots: after the phone has left, `claude attach` the same session in a plain
pseudo-terminal at the phone's sizes (from Ferry Host's log), draw it with pyte, and compare line by line with the
text the phone's terminal showed (its accessibility value, saved by the exit run).

Run: uv run --with pyte python -I spikes/code-c3/ref_attach.py <bg id> <cols>x<rows>=<phone text file> ...
"""
import fcntl
import json
import os
import pathlib
import pty
import re
import select
import signal
import struct
import sys
import termios
import time

import pyte

HOME = pathlib.Path.home()
OUT = pathlib.Path(__file__).resolve().parent / "out" / (os.environ.get("C3_RUN") or "exit")


class Screen(pyte.Screen):
    def report_device_status(self, *a, **k):
        return None


def norm(text):
    lines = [l.replace("\xa0", " ").rstrip() for l in text.splitlines()]
    while lines and not lines[0]:
        lines.pop(0)
    while lines and not lines[-1]:
        lines.pop()
    return lines


def main():
    bg = sys.argv[1]
    cases = [(tuple(int(n) for n in a.split("=")[0].split("x")), pathlib.Path(a.split("=", 1)[1])) for a in sys.argv[2:]]
    (cols, rows), _ = cases[0]
    env = {k: v for k, v in os.environ.items()
           if not (k.startswith("CLAUDE_CODE_") or k in ("CLAUDECODE", "CLAUDE_PID", "CLAUDE_CONFIG_DIR", "TERM_PROGRAM", "ITERM_SESSION_ID"))}
    env.update(CLAUDE_CONFIG_DIR=str(HOME / ".claude-humain"), TERM="xterm-256color", COLORTERM="truecolor")
    pid, fd = pty.fork()
    if pid == 0:
        os.chdir(HOME)
        os.environ.clear()
        os.environ.update(env)
        os.execvp("claude", ["claude", "attach", bg])
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
    screen = Screen(cols, rows)
    stream = pyte.ByteStream(screen)

    def pump(sec):
        end = time.monotonic() + sec
        while time.monotonic() < end:
            r, _, _ = select.select([fd], [], [], 0.05)
            if not r:
                continue
            try:
                data = os.read(fd, 65536)
            except OSError:
                return
            stream.feed(data)
            # The same answers Ferry's emulator gives.
            if re.search(rb"\x1b\[0?c", data):
                os.write(fd, b"\x1b[?62;22c")
            if re.search(rb"\x1b\[>0?q", data):
                os.write(fd, b"\x1bP>|Ferry\x1b\\")

    report = []
    for (c, r), phone_file in cases:
        if (c, r) != (screen.columns, screen.lines):
            screen.resize(r, c)
            fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", r, c, 0, 0))
        pump(5)
        ref = norm("\n".join(screen.display))
        phone = norm(phone_file.read_text())
        same = sum(1 for i in range(max(len(ref), len(phone))) if i < len(ref) and i < len(phone) and ref[i] == phone[i])
        diffs = [(i, ref[i] if i < len(ref) else None, phone[i] if i < len(phone) else None)
                 for i in range(max(len(ref), len(phone))) if (ref[i] if i < len(ref) else None) != (phone[i] if i < len(phone) else None)]
        (OUT / f"attach-{c}x{r}.txt").write_text("\n".join(ref) + "\n")
        report.append({"size": f"{c}x{r}", "phone": str(phone_file.name), "lines": max(len(ref), len(phone)), "identical": same, "diffs": diffs[:10]})
        print(f"{c}x{r}: {same} of {max(len(ref), len(phone))} lines identical")
        for d in diffs[:10]:
            print(f"  row {d[0]}\n    attach: {d[1]!r}\n    phone:  {d[2]!r}")
    os.kill(pid, signal.SIGHUP)
    for _ in range(40):
        if os.waitpid(pid, os.WNOHANG)[0]:
            break
        time.sleep(0.05)
    (OUT / "compare.json").write_text(json.dumps(report, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
