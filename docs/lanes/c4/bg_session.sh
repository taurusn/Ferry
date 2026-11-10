#!/bin/bash
# Lane c4: starts one Haiku background session under HUMAIN in ~/Desktop/.ferry-c4 with only the test folder's local
# settings (Ferry's hooks; Hatim's stay out), in Manual so its tool calls ask. Prints Claude Code's line with the id.
# Usage: bg_session.sh <name> <prompt>
mkdir -p "$HOME/Desktop/.ferry-c4"
cd "$HOME/Desktop/.ferry-c4" || exit 1
env -u CLAUDECODE -u CLAUDE_CODE_ENTRYPOINT -u CLAUDE_CODE_SSE_PORT CLAUDE_CONFIG_DIR="$HOME/.claude-humain" \
    claude --bg --setting-sources local --permission-mode default --model haiku --name "$1" "$2" < /dev/null 2>&1 | head -1
