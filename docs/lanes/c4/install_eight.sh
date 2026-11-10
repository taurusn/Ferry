#!/bin/bash
# Lane c4: waits up to 20 minutes for the iPhone "Eight" to be reachable, then installs the built Ferry on it.
# Writes what happened to build/code-c4/install-eight.txt.
set -u
APP=/Users/hatim/Desktop/ferry/build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app
OUT=/Users/hatim/Desktop/ferry/build/code-c4/install-eight.txt
for i in $(seq 120); do
    if xcrun devicectl list devices 2>/dev/null | grep -E "^Eight " | grep -qv unavailable; then
        echo "$(date +%H:%M:%S) Eight reachable, installing" > "$OUT"
        xcrun devicectl device install app --device 00008130-000E719C2E3A001C "$APP" >> "$OUT" 2>&1
        echo "$(date +%H:%M:%S) exit $?" >> "$OUT"
        exit 0
    fi
    sleep 10
done
echo "$(date +%H:%M:%S) Eight stayed unavailable for 20 minutes; not installed" > "$OUT"
