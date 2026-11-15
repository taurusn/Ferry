#!/bin/bash
# Lane tty-ferry-2: Night screenshots on the simulator. Takes the shared simulator lock (or does nothing), waits for the
# Mac to have been idle 10 minutes, boots the simulator only if it was off, installs the current Ferry build, swaps the
# Debug Ferry Host in by exact PID (host.sh), runs sim_night.py (one iTerm test window, closed at the end), then stops
# the Debug host by its exact PID, puts the installed Ferry Host back, shuts the simulator down if this booted it, and
# drops the lock, whatever happened.
cd /Users/hatim/Desktop/ferry
SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
scripts/lanes/threads/sim.sh take || exit 3
booted=$(xcrun simctl list devices booted | grep -c "$SIM")
restore() {
    PID=$(sed -n 's/^started Debug Ferry Host pid \([0-9]*\).*/\1/p' build/tty/debug-host.pid 2>/dev/null)
    if [ -n "$PID" ] && ps -p "$PID" -o command= | grep -q "DerivedData"; then kill "$PID"; echo "stopped Debug Ferry Host pid $PID"; fi
    for i in $(seq 50); do ps -p "$PID" > /dev/null 2>&1 || break; sleep 0.1; done
    open -g -j "/Applications/Ferry Host.app"
    sleep 2
    echo "installed Ferry Host: $(pgrep -f '/Applications/Ferry Host.app/Contents/MacOS/Ferry Host')"
    [ "$booted" = "0" ] && xcrun simctl shutdown "$SIM" && echo "simulator shut down"
    scripts/lanes/threads/sim.sh drop
}
trap restore EXIT
idle() { ioreg -c IOHIDSystem | awk '/HIDIdleTime/ {print int($NF/1000000000); exit}'; }
end=$(( $(date +%s) + 3600 ))
while [ "$(idle)" -lt 600 ]; do
    [ "$(date +%s)" -ge "$end" ] && { echo "the Mac was not idle 10 minutes within an hour; nothing run"; exit 2; }
    sleep 30
done
echo "idle $(idle) s at $(date +%H:%M:%S)"
if [ "$booted" = "0" ]; then xcrun simctl boot "$SIM" && sleep 20; fi
xcrun simctl install "$SIM" "build/DerivedData/Build/Products/Debug-iphonesimulator/Ferry.app"
spikes/code-term/host.sh
TTY_IDLE_SECS=600 TTY_IDLE_GIVEUP=120 python3 -I spikes/code-term/sim_night.py > spikes/code-term/out/sim-night-run.txt 2>&1
echo "sim_night.py exit $? at $(date +%H:%M:%S)"
