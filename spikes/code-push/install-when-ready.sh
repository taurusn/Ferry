#!/bin/bash
# Lane push, tap fix: waits up to 30 minutes for Hatim's iPhone "Eight" to be reachable (cable, or the same Wi-Fi
# as the Mac), then installs the Ferry build in build/DerivedData (Debug-iphoneos). Prints the times.
set -u
DEVICE=00008130-000E719C2E3A001C
APP=/Users/hatim/Desktop/ferry/build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app
echo "waiting for Eight from $(date +%H:%M:%S)"
for i in $(seq 360); do
    if xcrun devicectl list devices 2>/dev/null | grep "^Eight " | grep -qv unavailable; then
        echo "Eight reachable at $(date +%H:%M:%S)"
        xcrun devicectl device install app --device "$DEVICE" "$APP" 2>&1 | tail -3
        echo "install finished at $(date +%H:%M:%S)"
        exit 0
    fi
    sleep 5
done
echo "Eight not reachable by $(date +%H:%M:%S)"
exit 1
