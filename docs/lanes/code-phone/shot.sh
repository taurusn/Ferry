#!/bin/bash
# Launches Ferry on the shared simulator with the Code fixture and takes one screenshot.
# Usage: shot.sh <name> [open=<askID|first|none>] [appearance=light|dark] [wait=<s>] [withdraw=<s>] [grant=answer]
# Never raises the Simulator app; points the app at 127.0.0.1:9 so it cannot take over Hatim's phone session.
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
OUT=/Users/hatim/Desktop/ferry/build/code-c1/phone
name="$1"; shift
open=none; appearance=light; wait=3; withdraw=""; grant=""
for kv in "$@"; do
    case "$kv" in
        open=*) open="${kv#open=}" ;;
        appearance=*) appearance="${kv#appearance=}" ;;
        wait=*) wait="${kv#wait=}" ;;
        withdraw=*) withdraw="${kv#withdraw=}" ;;
        grant=*) grant="${kv#grant=}" ;;
    esac
done
mkdir -p "$OUT"
xcrun simctl ui "$SIM" appearance "$appearance"
export SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo
if [ "$open" != none ]; then export SIMCTL_CHILD_FERRY_CODE_OPEN="$open"; fi
if [ -n "$withdraw" ]; then export SIMCTL_CHILD_FERRY_CODE_WITHDRAW="$withdraw"; fi
if [ -n "$grant" ]; then export SIMCTL_CHILD_FERRY_CODE_GRANT="$grant"; fi
xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry -FerryTestEndpoint 127.0.0.1:9 > /dev/null
sleep "$wait"
xcrun simctl io "$SIM" screenshot "$OUT/$name.png" 2>/dev/null
echo "$OUT/$name.png"
