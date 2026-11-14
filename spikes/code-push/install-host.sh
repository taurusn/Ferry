#!/bin/bash
# Puts the built Ferry Host (Debug, no test hooks) into /Applications and opens it. Stops any running copy by its
# exact PID first (one Ferry Host per user, BUILD.md).
ROOT=/Users/hatim/Desktop/ferry
BUILT="$ROOT/build/DerivedData/Build/Products/Debug/Ferry Host.app"
for pid in $(pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host"); do echo "stopping Ferry Host pid $pid"; kill "$pid"; done
for i in $(seq 50); do pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break; sleep 0.1; done
rm -rf "/Applications/Ferry Host.app" && cp -R "$BUILT" "/Applications/Ferry Host.app"
open "/Applications/Ferry Host.app"
sleep 3
echo "running: $(pgrep -f '/Applications/Ferry Host.app/Contents/MacOS/Ferry Host')"
grep -E "push key|start host" "$HOME/Library/Logs/Ferry Host.log" | tail -2
