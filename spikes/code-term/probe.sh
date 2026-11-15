#!/bin/bash
# Lane tty-ferry-2: the live probe run. Waits until the Mac has been idle 10 minutes (before touching any app), swaps
# the Debug Ferry Host in for the running one (exact PIDs, host.sh), runs probe_tty.py (its own 20-minute cap; it
# opens one test window and closes it), then stops the Debug host by its exact PID and puts the installed Ferry Host
# back with open -g -j, whatever happened. Any argument runs the second set (out/probe2/).
cd /Users/hatim/Desktop/ferry
idle() { ioreg -c IOHIDSystem | awk '/HIDIdleTime/ {print int($NF/1000000000); exit}'; }
end=$(( $(date +%s) + 3 * 3600 ))
while [ "$(idle)" -lt 600 ]; do
    [ "$(date +%s)" -ge "$end" ] && { echo "the Mac was not idle 10 minutes within 3 hours; nothing run"; exit 2; }
    sleep 30
done
echo "idle $(idle) s at $(date +%H:%M:%S)"
restore() {
    PID=$(sed -n 's/^started Debug Ferry Host pid \([0-9]*\).*/\1/p' build/tty/debug-host.pid 2>/dev/null)
    if [ -n "$PID" ] && ps -p "$PID" -o command= | grep -q "DerivedData"; then kill "$PID"; echo "stopped Debug Ferry Host pid $PID"; fi
    for i in $(seq 50); do ps -p "$PID" > /dev/null 2>&1 || break; sleep 0.1; done
    open -g -j "/Applications/Ferry Host.app"
    sleep 2
    echo "installed Ferry Host: $(pgrep -f '/Applications/Ferry Host.app/Contents/MacOS/Ferry Host')"
}
trap restore EXIT
spikes/code-term/host.sh
TTY_IDLE_SECS=600 TTY_IDLE_GIVEUP=120 python3 -I spikes/code-term/probe_tty.py "$@" > "spikes/code-term/out/probe${1:+-$1}-run.txt" 2>&1
echo "probe_tty.py exit $? at $(date +%H:%M:%S)"
