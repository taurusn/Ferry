#!/bin/bash
# Lane phonefix (copied from lane rest): launches Ferry on the shared simulator with the Code fixture and takes one screenshot.
# Usage: shot.sh <name> [lang=en|ar] [appearance=light|dark] [wait=<s>] [nolaunch=1] [KEY=value ...]
# Every other KEY=value is passed to the app as FERRY_CODE_<KEY> (fixture switches in Ferry/Modes/Code/CodeFixture.swift),
# for example SESSION=s-tests OPEN=first NEW=new MODE=pad ARRIVE=2 SETTINGS=settings GRANT=answer COMPOSER=queued.
# Never raises the Simulator app; points the app at 127.0.0.1:9 so it cannot take over a real phone session.
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
OUT=/Users/hatim/Desktop/ferry/build/phonefix/shots
name="$1"; shift
appearance=light; wait=3; nolaunch=""; lang=en
export SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo
for kv in "$@"; do
    k="${kv%%=*}"; v="${kv#*=}"
    case "$k" in
        lang) lang="$v" ;;
        appearance) appearance="$v" ;;
        wait) wait="$v" ;;
        nolaunch) nolaunch="$v" ;;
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
xcrun simctl io "$SIM" screenshot "$OUT/$name.png" 2>/dev/null
echo "$OUT/$name.png"
