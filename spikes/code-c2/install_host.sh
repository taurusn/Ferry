#!/bin/bash
# Puts the C2 Ferry Host in Hatim's hands, the host half of spikes/code-c1/install_daily.sh: stops the test Ferry Host
# by its exact PID, copies the Debug build to /Applications and opens it as a normal app (no test hooks). The phone
# app belongs to the phone lane and is not touched here; phones.json is not touched.
set -u
ROOT=/Users/hatim/Desktop/ferry
for pid in $(pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host"); do
    echo "stopping Ferry Host pid $pid"
    kill "$pid"
done
for i in $(seq 50); do pgrep -f "Ferry Host.app/Contents/MacOS/Ferry Host" > /dev/null || break; sleep 0.1; done
rm -rf "/Applications/Ferry Host.app"
cp -R "$ROOT/build/DerivedData/Build/Products/Debug/Ferry Host.app" "/Applications/Ferry Host.app"
open "/Applications/Ferry Host.app"
sleep 4
pgrep -fl "Ferry Host.app/Contents/MacOS/Ferry Host"
grep -E "start host|code claude|hook socket|test hooks on" "$HOME/Library/Logs/Ferry Host.log" | tail -4
