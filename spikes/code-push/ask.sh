#!/bin/bash
# Lane push: one real HUMAIN Haiku ask that always waits (a removal), for the push path (spike S13).
# Headless (`claude -p`, no trust dialog); Ferry's hooks only, from the test folder's local settings
# (--setting-sources local keeps Hatim's own hooks and allow rules out). Usage: ask.sh <name>
set -u
NAME="${1:-k}"
DIR="$HOME/Desktop/.ferry-push"
OUT=/Users/hatim/Desktop/ferry/spikes/code-push/out
mkdir -p "$DIR/.claude" "$DIR/$NAME" "$OUT"
cp /Users/hatim/Desktop/ferry/spikes/code-c1/ferry-hooks-session.json "$DIR/.claude/settings.local.json"
cd "$DIR" || exit 1
env -u CLAUDECODE -u CLAUDE_CODE_ENTRYPOINT -u CLAUDE_CONFIG_DIR CLAUDE_CONFIG_DIR="$HOME/.claude-humain" \
    claude -p --setting-sources local --model haiku --permission-mode default \
    "Use the Bash tool to run exactly this command and nothing else: rm -rf $DIR/$NAME Then reply with one word: done." \
    > "$OUT/session-$NAME.txt" 2>&1 &
echo "started pid $! at $(date +%H:%M:%S)"
