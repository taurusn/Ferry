#!/bin/bash
# Starts the C3 exit-test session: one Haiku background session under HUMAIN in ~/Desktop/.ferry-c3, only the test
# folder's local settings (Hatim's hooks stay out). Prints Claude Code's own line with the background id.
mkdir -p "$HOME/Desktop/.ferry-c3"
cd "$HOME/Desktop/.ferry-c3" || exit 1
env -u CLAUDECODE -u CLAUDE_CODE_ENTRYPOINT -u CLAUDE_CODE_SSE_PORT CLAUDE_CONFIG_DIR="$HOME/.claude-humain" \
    claude --bg --setting-sources local --permission-mode auto --model haiku --name ferry-c3-exit \
    "Reply with the single word ready." < /dev/null 2>&1 | head -1
