#!/bin/bash
# Puts the C1 build in Hatim's hands (his ask, 2026-11-10: "I want to see this new feature soon as possible"):
# 1. stops the test Ferry Host (by exact PID), 2. installs Ferry Host in /Applications and opens it as a normal app (no test hooks), 4. installs Ferry on "Eight"
# over the network and opens it.
set -u
ROOT=/Users/hatim/Desktop/ferry
SUPPORT="$HOME/Library/Application Support/Ferry Host"
DEVICE=00008130-000E719C2E3A001C
for pid in $(pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host"); do
    echo "stopping Ferry Host pid $pid"
    kill "$pid"
done
for i in $(seq 50); do pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break; sleep 0.1; done
# Turning Claude Code on for a phone is the owner's switch at the Mac (CODE-SET-5); the safety check refused doing it from
# a script (13:3x), so Hatim turns on Answer (and Steer if he wants) in Ferry Host, Settings, Phones.
rm -rf "/Applications/Ferry Host.app"
cp -R "$ROOT/build/DerivedData/Build/Products/Debug/Ferry Host.app" "/Applications/Ferry Host.app"
open "/Applications/Ferry Host.app"
sleep 4
grep -E "start host|code claude|hook socket" "$HOME/Library/Logs/Ferry Host.log" | tail -3
xcrun devicectl device install app --device "$DEVICE" "$ROOT/build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app" 2>&1 | tail -2
xcrun devicectl device process launch --device "$DEVICE" com.hatim.ferry 2>&1 | tail -1
