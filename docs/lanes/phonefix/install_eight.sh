#!/bin/bash
# Lane phonefix: tries to install the built Ferry on the iPhone "Eight" every 2 minutes for up to 30 minutes.
# Each try is one devicectl install; the result of every try goes to build/phonefix/install-eight.txt.
set -u
APP=/Users/hatim/Desktop/ferry/build/DerivedData/Build/Products/Debug-iphoneos/Ferry.app
OUT=/Users/hatim/Desktop/ferry/build/phonefix/install-eight.txt
: > "$OUT"
for i in $(seq 16); do
    echo "$(date +%H:%M:%S) try $i" >> "$OUT"
    if xcrun devicectl device install app --device 00008130-000E719C2E3A001C "$APP" >> "$OUT" 2>&1; then
        echo "$(date +%H:%M:%S) INSTALLED" >> "$OUT"
        exit 0
    fi
    [ "$i" -lt 16 ] && sleep 120
done
echo "$(date +%H:%M:%S) Eight stayed unreachable for 30 minutes; not installed" >> "$OUT"
exit 1
