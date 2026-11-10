"""Which commands does Claude Code offer an allow rule for? Prints Ferry's Allow always label per command.
Usage: uv run --with pyte python -I spikes/code-c1/probe_suggestions.py"""
import pathlib
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import c1  # noqa: E402

COMMANDS = ["git init c1-probe-repo", "npm --version", "python3 -c 'print(1)'", "cp c1-default-allow.txt c1-copy.txt"]


def main():
    run = c1.Run("default", "probe")
    run.start("Run each of these with the Bash tool, one call per command, in order, nothing else: "
              + " ; ".join(COMMANDS) + " Then reply with one word: done.")
    for _ in COMMANDS:
        ask = c1.wait_ask(run.log, run.seen, "permission", timeout=40)
        if not ask:
            break
        print(f"{ask['input']['text']!r:45} -> {ask.get('allowAlways')!r}", flush=True)
        c1.answer(run.log, ask, {"allowOnce": {}})
        time.sleep(0.5)
    run.finish()


if __name__ == "__main__":
    sys.exit(main())
