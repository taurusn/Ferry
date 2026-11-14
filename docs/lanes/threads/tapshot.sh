#!/bin/bash
# Lane threads: tap the element whose accessibility label starts with $2 (whole points), wait, screenshot as $1.
# The caller holds the simulator lock and has Ferry open in a fixture (never against a real Mac).
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
OUT=/Users/hatim/Desktop/ferry/build/threads/shots
xy=$(idb ui describe-all --udid "$SIM" | python3 -c "
import json,sys
want=sys.argv[1]
for e in json.load(sys.stdin):
    if (e.get('AXLabel') or '').startswith(want):
        f=e['frame']; print(round(f['x']+f['width']/2), round(f['y']+f['height']/2)); break
" "$2")
[ -n "$xy" ] && idb ui tap --udid "$SIM" $xy
sleep "${3:-1.2}"
rm -f "$OUT/$1.png"; xcrun simctl io "$SIM" screenshot "$OUT/$1.png" 2>/dev/null
echo "$1 tapped '$2' at ${xy:-nowhere}"
