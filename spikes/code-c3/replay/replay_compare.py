"""Replays the recorded attach bytes through pyte (a reference emulator) with the same chunks and sizes as
main.swift, and compares the two screens at every checkpoint, line by line.
Run: uv run --with pyte python -I spikes/code-c3/replay/replay_compare.py spikes/code-c3/out/capture build-output.txt
"""
import json
import pathlib
import sys

import pyte


class Screen(pyte.Screen):
    def report_device_status(self, *a, **k):
        return None


d = pathlib.Path(sys.argv[1])
raw = (d / "raw.bin").read_bytes()
chunks = json.loads((d / "chunks.json").read_text())
ours = pathlib.Path(sys.argv[2]).read_text().split("===== ")
ours = {p.split("\n", 1)[0]: p.split("\n", 1)[1] if "\n" in p else "" for p in ours if p}
screen = None
off = 0
lines_total = lines_same = checks = 0
diffs = []
for i, c in enumerate(chunks):
    if screen is None:
        screen = Screen(c["cols"], c["rows"])
        stream = pyte.ByteStream(screen)
    if (screen.columns, screen.lines) != (c["cols"], c["rows"]):
        screen.resize(c["rows"], c["cols"])
    stream.feed(raw[off:off + c["n"]])
    off += c["n"]
    if i % 3 == 2 or i == len(chunks) - 1:
        ref = [l.replace("\xa0", " ").rstrip() for l in screen.display]
        mine = [l.replace("\xa0", " ").rstrip() for l in ours.get(str(i), "").rstrip("\n").split("\n")]
        checks += 1
        for k, r in enumerate(ref):
            m = mine[k] if k < len(mine) else ""
            lines_total += 1
            if r == m:
                lines_same += 1
            else:
                diffs.append((i, k, r, m))
print(f"checkpoints {checks}, lines {lines_total}, identical {lines_same} ({100 * lines_same / max(1, lines_total):.1f}%)")
for i, k, r, m in diffs[:20]:
    print(f"chunk {i} row {k}\n  pyte: {r!r}\n  ours: {m!r}")
