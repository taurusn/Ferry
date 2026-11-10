#!/bin/bash
# Lane c4: live Code screens against the real Mac (the Debug test host), in one language and appearance:
# the list, a session's conversation and its terminal. Follow focus is off on the test phone; tap.py also closes
# Ferry's Mac keyboard before any tap.
# Usage: live_shots.sh <en|ar> <light|dark> <session title>
set -u
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
TAP="python3 -I /Users/hatim/Desktop/ferry/docs/lanes/c4/tap.py"
OUT=/Users/hatim/Desktop/ferry/build/code-c4/live
lang="$1"; app="$2"; title="$3"
if [ "$lang" = "ar" ]; then CODE="الكود"; TERM_TAB="الطرفية"; CONV="المحادثة"; LOC=ar_SA; else CODE="Code"; TERM_TAB="Terminal"; CONV="Conversation"; LOC=en_US; fi
xcrun simctl ui "$SIM" appearance "$app"
xcrun simctl launch --terminate-running-process "$SIM" com.hatim.ferry -AppleLanguages "($lang)" -AppleLocale "$LOC" > /dev/null
sleep 5
$TAP "$CODE"
sleep 2.5
xcrun simctl io "$SIM" screenshot "$OUT/10-list-$lang-$app.png" > /dev/null 2>&1
$TAP "$title" contains
sleep 3
xcrun simctl io "$SIM" screenshot "$OUT/11-session-$lang-$app.png" > /dev/null 2>&1
$TAP "$TERM_TAB"
sleep 5
xcrun simctl io "$SIM" screenshot "$OUT/12-terminal-$lang-$app.png" > /dev/null 2>&1
$TAP "$CONV"
sleep 1
echo "$lang-$app done"
