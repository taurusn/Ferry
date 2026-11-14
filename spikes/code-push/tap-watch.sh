#!/bin/bash
# Lane push, tap test on the device: watches Ferry Host's log until the phone follows the ask's session
# (`code follow <session> on`) or the ask leaves, for up to 4 minutes, then prints the phone's lines since the alert.
# Usage: tap-watch.sh <ask id prefix> <session id prefix> <since, like 2026-11-11T19:30>
set -u
LOG="/Users/hatim/Library/Logs/Ferry Host.log"
ASK="$1"; SESSION="$2"; SINCE="$3"
for i in $(seq 120); do
    if grep -q -E "code follow $SESSION[0-9a-f]* on|code ask $ASK (answered|withdrawn)" "$LOG"; then break; fi
    sleep 2
done
sleep 3
awk -v s="$SINCE" '$0 >= s' "$LOG" | grep -E "$ASK|session (hello|end) phone=iPhone |code follow|code iPhone|answered by iPhone" | cut -c1-170
date +%H:%M:%S
