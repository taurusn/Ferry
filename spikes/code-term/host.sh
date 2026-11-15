#!/bin/bash
# Lane tty: starts the Debug Ferry Host with test hooks and typing into iTerm turned on (FERRY_TTY_ON=1), after
# stopping any running Ferry Host by its exact PID. Prints whether the installed Ferry Host was running, so the
# caller can put it back (open -g -j "/Applications/Ferry Host.app") when done.
ROOT=/Users/hatim/Desktop/ferry
APP="$ROOT/build/DerivedData/Build/Products/Debug/Ferry Host.app/Contents/MacOS/Ferry Host"
was=""
for pid in $(pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host"); do
    cmd=$(ps -o command= -p "$pid")
    case "$cmd" in /Applications/*) was="installed";; esac
    echo "stopping Ferry Host pid $pid ($cmd)"
    kill "$pid"
done
for i in $(seq 50); do pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break; sleep 0.1; done
echo "installed was running: ${was:-no}" | tee "$ROOT/build/tty/installed-was-running.txt"
mkdir -p "$ROOT/build/logs"
FERRY_TEST_HOOKS=1 FERRY_TTY_ON=1 "$APP" > "$ROOT/build/logs/host-stdout.log" 2>&1 &
echo "started Debug Ferry Host pid $!" | tee "$ROOT/build/tty/debug-host.pid"
sleep 3
grep -E "code (claude|hook socket)|test hooks on|start host" "$HOME/Library/Logs/Ferry Host.log" | tail -4
