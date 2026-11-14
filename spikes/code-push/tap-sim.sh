#!/bin/bash
# Lane push, tap fix: simulator check with the Code fixture (no Mac connection, nothing reaches a real phone).
# Usage: tap-sim.sh warm   install, launch on Pad with the demo fixture, background Ferry, push the ask-rm alert, shoot
#        tap-sim.sh late   same, but the alert names ask-push, which the fixture only brings 25 s after launch
#        tap-sim.sh shot <name>   one screenshot into out/tap/<name>.png
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
ROOT=/Users/hatim/Desktop/ferry
OUT=$ROOT/spikes/code-push/out/tap
APP=$ROOT/build/DerivedData/Build/Products/Debug-iphonesimulator/Ferry.app
mkdir -p "$OUT"
shot() { xcrun simctl io "$SIM" screenshot "$OUT/$1.png" >/dev/null 2>&1 && echo "$OUT/$1.png"; }

case "${1:-}" in
warm|late)
    xcrun simctl install "$SIM" "$APP"
    if [ "$1" = warm ]; then
        SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo SIMCTL_CHILD_FERRY_CODE_MODE=pad \
            xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry
        PAYLOAD=$ROOT/spikes/code-push/tap-rm.apns
    else
        SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo SIMCTL_CHILD_FERRY_CODE_MODE=pad SIMCTL_CHILD_FERRY_CODE_ARRIVE=25 \
            xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry
        PAYLOAD=$ROOT/spikes/code-push/tap-push.apns
    fi
    sleep 4
    shot "$1-01-launched"
    # Put Ferry in the background so the alert shows as a banner.
    xcrun simctl launch "$SIM" com.apple.Preferences >/dev/null
    sleep 2
    xcrun simctl push "$SIM" com.hatim.ferry "$PAYLOAD"
    date +%H:%M:%S
    sleep 0.8
    shot "$1-02-alert"
    # The banner lasts about 5 s: tap it at once (the shot above shows what was under the tap).
    idb ui tap --udid "$SIM" 180 100
    date +%H:%M:%S
    sleep 2.5
    shot "$1-03-tapped"
    if [ "$1" = late ]; then
        sleep 22
        shot "$1-04-arrived"
        date +%H:%M:%S
    fi
    ;;
shot)
    shot "$2"
    ;;
*)
    echo "usage: tap-sim.sh warm|late|shot <name>" >&2
    exit 64
    ;;
esac
