#!/bin/bash
# Lane c4: the phone's Settings scrolled to its Claude Code and Bottom bar sections, then the pin flow on the bar
# page (Pin to bar on Layouts, Media moves to More), from the fixture. Usage: settings_shots.sh <en|ar> <light|dark>
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
IDB="$HOME/.local/bin/idb"
SHOT=/Users/hatim/Desktop/ferry/docs/lanes/c4/shot.sh
TAP="python3 -I /Users/hatim/Desktop/ferry/docs/lanes/c4/tap.py"
OUT=/Users/hatim/Desktop/ferry/build/code-c4/shots
lang="$1"; app="$2"
"$SHOT" "21-settings-top-$lang-$app" lang="$lang" appearance="$app" wait=3 SETTINGS=settings MODE=pad > /dev/null
"$IDB" ui swipe --udid "$SIM" 200 700 200 150 --duration 0.4
sleep 1
"$IDB" ui swipe --udid "$SIM" 200 700 200 300 --duration 0.4
sleep 1.5
xcrun simctl io "$SIM" screenshot "$OUT/22-settings-code-$lang-$app.png" > /dev/null 2>&1
if [ "$lang" = "en" ]; then
    "$SHOT" "23-bar-before-$lang-$app" lang="$lang" appearance="$app" wait=3 SETTINGS=bar MODE=pad > /dev/null
    $TAP "Pin to bar" contains
    sleep 1.5
    xcrun simctl io "$SIM" screenshot "$OUT/24-bar-pin-ask-$lang-$app.png" > /dev/null 2>&1
    $TAP "Media"
    sleep 1.5
    xcrun simctl io "$SIM" screenshot "$OUT/25-bar-pinned-$lang-$app.png" > /dev/null 2>&1
fi
echo "$lang-$app done"
