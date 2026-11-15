#!/bin/bash
# Lane tty-ferry-3: the Broadcast Input guard live (review F7). Waits until the Mac has been idle 10 minutes (before
# touching any app; gives up after 90 minutes), swaps the Debug Ferry Host in for the running one (exact PIDs, host.sh),
# runs bcast_live.py (its own 20-minute cap; it opens one test window and closes it), then stops the Debug host by its
# exact PID and puts the installed Ferry Host back with open -g -j, whatever happened.
cd /Users/hatim/Desktop/ferry
idle() { ioreg -c IOHIDSystem | awk '/HIDIdleTime/ {print int($NF/1000000000); exit}'; }
end=$(( $(date +%s) + 90 * 60 ))
while [ "$(idle)" -lt 600 ]; do
    [ "$(date +%s)" -ge "$end" ] && { echo "the Mac was not idle 10 minutes within 90 minutes; nothing run"; exit 2; }
    sleep 30
done
echo "idle $(idle) s at $(date +%H:%M:%S)"
restore() {
    PID=$(sed -n 's/^started Debug Ferry Host pid \([0-9]*\).*/\1/p' build/tty/debug-host.pid 2>/dev/null)
    if [ -n "$PID" ] && ps -p "$PID" -o command= | grep -q "DerivedData"; then kill "$PID"; echo "stopped Debug Ferry Host pid $PID"; fi
    for i in $(seq 50); do ps -p "$PID" > /dev/null 2>&1 || break; sleep 0.1; done
    open -g -j "/Applications/Ferry Host.app"
    sleep 2
    echo "installed Ferry Host: $(pgrep -f '/Applications/Ferry Host.app/Contents/MacOS/Ferry Host') at $(date +%H:%M:%S)"
}
trap restore EXIT
spikes/code-term/host.sh
TTY_IDLE_SECS=600 TTY_IDLE_GIVEUP=120 python3 -I spikes/code-term/bcast_live.py > spikes/code-term/out/bcast-live-run.txt 2>&1
echo "bcast_live.py exit $? at $(date +%H:%M:%S)"
