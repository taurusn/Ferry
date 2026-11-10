#!/bin/bash
# Pairs the simulator's Ferry with the test Ferry Host: opens the saved invite link on the simulator, waits for the
# Allow sheet, allows with the usual grants, then turns on Claude Code (Answer and Steer) for "iPhone 17 Pro".
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
ROOT=/Users/hatim/Desktop/ferry
URL=$(cat "$ROOT/build/code-c1/live/invite.txt")
xcrun simctl openurl "$SIM" "$URL"
for i in $(seq 40); do
    grep -q "allow requested by" "$HOME/Library/Logs/Ferry Host.log" && tail -5 "$HOME/Library/Logs/Ferry Host.log" | grep -q "allow requested by" && break
    sleep 0.5
done
"$ROOT/build/hostctl" allow-all
sleep 3
"$ROOT/build/hostctl" "code-grant:iPhone 17 Pro:answer,steer"
sleep 4
grep -E "allow requested|paired|session hello|code grant" "$HOME/Library/Logs/Ferry Host.log" | tail -5
