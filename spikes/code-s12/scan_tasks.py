"""Spike S12, part 1 (read-only): how often do Hatim's real sessions keep a task list, and does the
transcript show each task's state? Scans transcripts in ~/.claude*/projects modified since
2026-10-20, main sessions only (subagent files excluded), for the task tools and TodoWrite.
Prints counts only, never transcript text beyond tool names and status values.

Run: python3 -I spikes/code-s12/scan_tasks.py
"""
import collections
import json
import pathlib
import re
import time

HOME = pathlib.Path.home()
SINCE = time.mktime(time.strptime("2026-10-20", "%Y-%m-%d"))
roots = [HOME / ".claude-personal" / "projects", HOME / ".claude-humain" / "projects", HOME / ".claude" / "projects"]
TOOL = re.compile(rb'"type":"tool_use","id":"[^"]+","name":"(Task[A-Za-z]+|TodoWrite)"')
sessions, with_tasks, tool_counts, statuses, long_sessions, long_with = 0, 0, collections.Counter(), collections.Counter(), 0, 0
seen = set()
for root in roots:
    if not root.exists():
        continue
    for f in root.glob("*/*.jsonl"):
        real = f.resolve()
        if real in seen or f.stat().st_mtime < SINCE or "subagents" in f.parts:
            continue
        seen.add(real)
        data = f.read_bytes()
        users = data.count(b'"type":"user"')
        if users < 3:
            continue
        sessions += 1
        is_long = users >= 40
        long_sessions += is_long
        names = TOOL.findall(data)
        if names:
            with_tasks += 1
            long_with += is_long
            tool_counts.update(n.decode() for n in names)
            for m in re.finditer(rb'"status":"(pending|in_progress|completed|deleted)"', data):
                statuses[m.group(1).decode()] += 1
print(json.dumps({"main_sessions_since_10_20_with_3plus_prompts": sessions,
                  "sessions_with_a_task_tool": with_tasks,
                  "long_sessions_40plus_prompts": long_sessions, "long_sessions_with_task_tool": long_with,
                  "task_tool_calls": dict(tool_counts), "status_values_seen": dict(statuses)}, indent=1))
