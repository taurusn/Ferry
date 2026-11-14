#!/bin/bash
# Lane threads (from lane rest's shot.sh): launches Ferry on the shared simulator with the Code fixture and takes one
# screenshot. The caller holds the simulator lock (scripts/lanes/threads/sim.sh take).
# Usage: shot.sh <name> [lang=en|ar] [appearance=light|dark] [wait=<s>] [nolaunch=1] [up=<n>] [app=<path>] [KEY=value ...]
# up=<n> swipes the conversation down n times (toward earlier entries), down=<n> the other way, dy=<points> per swipe. Every other KEY=value goes to
# the app as FERRY_CODE_<KEY>, e.g. SESSION=s-read OPENTOOLS=1. Never raises the Simulator app; points the app at
# 127.0.0.1:9 so it cannot take over a real phone session.
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
OUT=/Users/hatim/Desktop/ferry/build/threads/shots
name="$1"; shift
appearance=light; wait=3; nolaunch=""; lang=en; up=0; dy=430; down=0
export SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo
for kv in "$@"; do
    k="${kv%%=*}"; v="${kv#*=}"
    case "$k" in
        lang) lang="$v" ;;
        appearance) appearance="$v" ;;
        wait) wait="$v" ;;
        nolaunch) nolaunch="$v" ;;
        up) up="$v" ;;
        dy) dy="$v" ;;
        down) down="$v" ;;
        *) export "SIMCTL_CHILD_FERRY_CODE_$k=$v" ;;
    esac
done
mkdir -p "$OUT"
if [ -z "$nolaunch" ]; then
    xcrun simctl ui "$SIM" appearance "$appearance"
    if [ "$lang" = "ar" ]; then
        xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry -FerryTestEndpoint 127.0.0.1:9 -AppleLanguages "(ar)" -AppleLocale ar_SA > /dev/null
    else
        xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry -FerryTestEndpoint 127.0.0.1:9 -AppleLanguages "(en)" -AppleLocale en_US > /dev/null
    fi
fi
sleep "$wait"
i=0
while [ "$i" -lt "$up" ]; do
    idb ui swipe --udid "$SIM" --duration 0.3 200 330 200 $((330 + dy)) > /dev/null 2>&1
    sleep 0.9
    i=$((i + 1))
done
i=0
while [ "$i" -lt "$down" ]; do
    idb ui swipe --udid "$SIM" --duration 0.3 200 $((330 + dy)) 200 330 > /dev/null 2>&1
    sleep 0.9
    i=$((i + 1))
done
rm -f "$OUT/$name.png"
xcrun simctl io "$SIM" screenshot "$OUT/$name.png" 2>/dev/null
echo "$OUT/$name.png"
