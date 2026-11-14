#!/bin/bash
# Remove from list on the simulator with the Code fixture (no Mac connection).
# Usage: sim.sh open <session id> <shot name>   install, launch on that session, shoot
#        sim.sh list <shot name>                install, launch on the Code list, shoot
#        sim.sh tap <x> <y> <shot name>          tap (points), wait, shoot
#        sim.sh hold <x> <y> <shot name>         press and hold 1 s, wait, shoot
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
ROOT=/Users/hatim/Desktop/ferry
OUT=$ROOT/spikes/code-remove/out
APP=$ROOT/build/DerivedData/Build/Products/Debug-iphonesimulator/Ferry.app
mkdir -p "$OUT"
shot() { xcrun simctl io "$SIM" screenshot "$OUT/$1.png" >/dev/null 2>&1 && sips -Z 800 "$OUT/$1.png" --out "$OUT/$1-small.png" >/dev/null && echo "$OUT/$1-small.png"; }
case "$1" in
open)
    xcrun simctl install "$SIM" "$APP"
    SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo SIMCTL_CHILD_FERRY_CODE_SESSION="$2" \
        xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry >/dev/null
    sleep 4; shot "$3" ;;
list)
    xcrun simctl install "$SIM" "$APP"
    SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry >/dev/null
    sleep 4; shot "$2" ;;
tap)
    idb ui tap --udid "$SIM" "$2" "$3"; sleep 1.5; shot "$4" ;;
hold)
    idb ui tap --udid "$SIM" --duration 1.0 "$2" "$3"; sleep 1.5; shot "$4" ;;
esac
