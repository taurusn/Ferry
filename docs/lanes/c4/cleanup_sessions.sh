#!/bin/bash
# Lane c4: stops and removes every HUMAIN background session started in ~/Desktop/.ferry-c4, then lists what is left.
set -u
export CLAUDE_CONFIG_DIR="$HOME/.claude-humain"
unset CLAUDECODE CLAUDE_CODE_ENTRYPOINT
cd "$HOME" || exit 1
ids=$(claude agents --json --all 2>/dev/null | python3 -c '
import json, sys
for a in json.load(sys.stdin):
    if (a.get("cwd") or "").endswith("/Desktop/.ferry-c4"):
        print(a["id"])')
for id in $ids; do
    claude stop "$id" > /dev/null 2>&1
    claude rm "$id" > /dev/null 2>&1
    echo "stopped and removed $id"
done
echo "left under HUMAIN in .ferry-c4:"
claude agents --json --all 2>/dev/null | python3 -c '
import json, sys
print([a["id"] for a in json.load(sys.stdin) if (a.get("cwd") or "").endswith("/Desktop/.ferry-c4")])'
