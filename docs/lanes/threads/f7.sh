#!/bin/bash
# Lane threads-ferry-2: the review's F7 list on the shared simulator, with the Code fixture and no Mac connection
# (endpoint 127.0.0.1:9). The caller holds the simulator lock. Shots go to build/threads/shots/f7-<run>-*.png.
# Usage: f7.sh banner-session | banner-pad | banner-list | chip-pad | alert-session | palette | swipe | live
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
ROOT=/Users/hatim/Desktop/ferry
OUT=$ROOT/build/threads/shots
mkdir -p "$OUT"
shot() { rm -f "$OUT/$1.png"; xcrun simctl io "$SIM" screenshot "$OUT/$1.png" >/dev/null 2>&1 && echo "$OUT/$1.png"; }
launch() {
    # launch KEY=value ...: every pair goes to the app as FERRY_CODE_<KEY>.
    local kv
    for kv in "$@"; do export "SIMCTL_CHILD_FERRY_CODE_${kv%%=*}=${kv#*=}"; done
    export SIMCTL_CHILD_FERRY_CODE_FIXTURE=demo
    xcrun simctl ui "$SIM" appearance light
    xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry -FerryTestEndpoint 127.0.0.1:9 \
        -AppleLanguages "(en)" -AppleLocale en_US > /dev/null
}
# tap <label prefix>: taps the first element whose accessibility label starts with it (whole points); prints where.
tap() {
    local xy
    xy=$(idb ui describe-all --udid "$SIM" | python3 -c "
import json,sys
want=sys.argv[1]
for e in json.load(sys.stdin):
    if (e.get('AXLabel') or '').startswith(want):
        f=e['frame']; print(round(f['x']+f['width']/2), round(f['y']+f['height']/2)); break
" "$1")
    if [ -n "$xy" ]; then idb ui tap --udid "$SIM" $xy; echo "tapped '$1' at $xy"; else echo "no element '$1'"; fi
}
labels() { idb ui describe-all --udid "$SIM" | python3 -c "
import json,sys
print(' | '.join((e.get('AXLabel') or '') for e in json.load(sys.stdin) if e.get('AXLabel')))"; }

case "${1:-}" in
banner-session)
    # Inside session A with a draft, an approval for session B arrives; its banner is tapped.
    launch SESSION=s-tests COMPOSER=draft ARRIVE=4
    sleep 5.5; shot f7-2a-banner
    tap "Runner fleet rollout needs you"; sleep 2; shot f7-2a-tapped
    labels ;;
banner-pad)
    launch MODE=pad ARRIVE=4
    sleep 5.5; shot f7-2b-banner
    tap "Runner fleet rollout needs you"; sleep 2; shot f7-2b-tapped
    labels ;;
banner-list)
    launch ARRIVE=4
    sleep 5.5; shot f7-2c-banner
    tap "Runner fleet rollout needs you"; sleep 2; shot f7-2c-tapped ;;
chip-pad)
    launch MODE=pad
    sleep 4; tap "3 sessions need you"; sleep 2; shot f7-2d-chip
    labels ;;
alert-session)
    # Inside session A with a draft, Ferry in the background, the lock-screen style alert for ask-rm is tapped.
    launch SESSION=s-tests COMPOSER=draft
    sleep 4; shot f7-3-before
    xcrun simctl launch "$SIM" com.apple.Preferences > /dev/null
    sleep 3
    xcrun simctl push "$SIM" com.hatim.ferry "$ROOT/spikes/code-push/tap-rm.apns" > /dev/null
    # SpringBoard's banner is not in idb's element list; it shows at the top about 1.5 s after the push.
    sleep 1.5; shot f7-3-alert
    idb ui tap --udid "$SIM" 180 100
    sleep 2.5; shot f7-3-tapped
    labels ;;
palette)
    launch SESSION=s-tests COMPOSER=draft PALETTE=rename
    sleep 4; shot f7-4-palette
    tap "/rename"; sleep 1.5; shot f7-4-pushed
    labels
    tap "Commands"; sleep 1.5; shot f7-4-back
    labels ;;
live)
    # The Live Activity's link (ferry://code) while on Pad, with a session and its draft open in Code.
    launch SESSION=s-tests COMPOSER=draft
    sleep 4; tap "Pad"; sleep 1.5
    xcrun simctl openurl "$SIM" ferry://code
    sleep 2; shot f7-6-live
    labels ;;
swipe)
    # A swipe back from the left edge that is let go early (cancelled), then the same page.
    launch SESSION=s-tests COMPOSER=draft
    sleep 4
    idb ui swipe --udid "$SIM" --duration 0.6 2 450 90 450 > /dev/null 2>&1
    sleep 1.5; shot f7-5-cancelled
    labels ;;
queuedfail)
    # Review F3: a photo-only reply that Ferry Host queues and then gives up on comes back as the photo, never as the
    # word "Photo" in the field. The library picker runs out of idb's sight: its first cell and its done mark by place.
    launch SESSION=s-tests SAY=queuedfail
    sleep 4
    tap "Add a photo"; sleep 1.2
    tap "Choose from Library"; sleep 3
    idb ui tap --udid "$SIM" 67 413; sleep 1
    tap "Add" | grep -q tapped || idb ui tap --udid "$SIM" 364 144
    sleep 3; shot f7-f3-strip
    labels
    tap "Send to Claude"; sleep 1.2; shot f7-f3-queued
    labels
    sleep 4; shot f7-f3-back
    labels ;;
*) echo "usage: f7.sh banner-session|banner-pad|banner-list|chip-pad|alert-session|palette|swipe" >&2; exit 2 ;;
esac
