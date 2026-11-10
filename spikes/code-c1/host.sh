#!/bin/bash
# Restarts the Debug Ferry Host with test hooks (FERRY_TEST_HOOKS=1) for the C1 runs.
# Stops any running Ferry Host by its exact PID first (one Ferry Host per user, BUILD.md).
ROOT=/Users/hatim/Desktop/ferry
APP="$ROOT/build/DerivedData/Build/Products/Debug/Ferry Host.app/Contents/MacOS/Ferry Host"
for pid in $(pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host"); do
    echo "stopping Ferry Host pid $pid"
    kill "$pid"
done
for i in $(seq 50); do
    pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break
    sleep 0.1
done
mkdir -p "$ROOT/build/logs"
FERRY_TEST_HOOKS=1 "$APP" > "$ROOT/build/logs/host-stdout.log" 2>&1 &
echo "started Ferry Host pid $!"
sleep 3
grep -E "code (claude|hook socket)|test hooks on|start host" "$HOME/Library/Logs/Ferry Host.log" | tail -4
