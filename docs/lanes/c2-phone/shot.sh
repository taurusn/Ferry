#!/bin/bash
# Launches Ferry on the shared simulator with the Code fixture (C2 states) and takes one screenshot.
# Usage: shot.sh <name> [session=<id>] [composer=queued|failed|draft] [say=delivered|queued|fail] [new=new|filled|folders|untrusted|trust|resume]
#                [page=<n>] [opentools=1|<ids>] [open=<askID|first>] [grant=answer] [appearance=light|dark] [wait=<s>] [nolaunch=1]
# Never raises the Simulator app; points the app at 127.0.0.1:9 so it cannot take over Hatim's phone session.
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
OUT=/Users/hatim/Desktop/ferry/build/code-c2/phone
name="$1"; shift
appearance=light; wait=3; nolaunch=""
export SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo
for kv in "$@"; do
    v="${kv#*=}"
    case "$kv" in
        session=*) export SIMCTL_CHILD_FERRY_CODE_SESSION="$v" ;;
        composer=*) export SIMCTL_CHILD_FERRY_CODE_COMPOSER="$v" ;;
        say=*) export SIMCTL_CHILD_FERRY_CODE_SAY="$v" ;;
        new=*) export SIMCTL_CHILD_FERRY_CODE_NEW="$v" ;;
        page=*) export SIMCTL_CHILD_FERRY_CODE_PAGE="$v" ;;
        opentools=*) export SIMCTL_CHILD_FERRY_CODE_OPENTOOLS="$v" ;;
        open=*) export SIMCTL_CHILD_FERRY_CODE_OPEN="$v" ;;
        grant=*) export SIMCTL_CHILD_FERRY_CODE_GRANT="$v" ;;
        appearance=*) appearance="$v" ;;
        wait=*) wait="$v" ;;
        nolaunch=*) nolaunch="$v" ;;
    esac
done
mkdir -p "$OUT"
if [ -z "$nolaunch" ]; then
    xcrun simctl ui "$SIM" appearance "$appearance"
    xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry -FerryTestEndpoint 127.0.0.1:9 > /dev/null
fi
sleep "$wait"
xcrun simctl io "$SIM" screenshot "$OUT/$name.png" 2>/dev/null
echo "$OUT/$name.png"
