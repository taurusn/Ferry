#!/bin/bash
# Lane tty: the live checks on the real apps in one go. Starts the Debug Ferry Host (typing on), runs the Mac-side
# checks (host_tty.py), then the phone on the simulator (behind the shared simulator lock), then stops the Debug host
# by its exact PID. Each script opens one test window after 10 minutes of idle and closes it.
cd /Users/hatim/Desktop/ferry
export TTY_IDLE_GIVEUP=10800
spikes/code-term/host.sh
PID=$(sed -n 's/^started Debug Ferry Host pid \([0-9]*\).*/\1/p' build/tty/debug-host.pid)
python3 -I spikes/code-term/host_tty.py ${HOST_CASES} > spikes/code-term/out/host-run2.txt 2>&1
if scripts/lanes/threads/sim.sh take; then
    SIM=0D2AF19A-F817-4291-A412-58FBC04C1EA7
    booted=$(xcrun simctl list devices booted | grep -c "$SIM")
    [ "$booted" = "0" ] && xcrun simctl boot "$SIM" && sleep 20
    xcrun simctl install "$SIM" "build/DerivedData/Build/Products/Debug-iphonesimulator/Ferry.app"
    python3 -I spikes/code-term/sim_tty.py > spikes/code-term/out/sim-run.txt 2>&1
    [ "$booted" = "0" ] && xcrun simctl shutdown "$SIM"
    scripts/lanes/threads/sim.sh drop
else
    echo "simulator lock held; phone check skipped" > spikes/code-term/out/sim-run.txt
fi
[ -n "$PID" ] && kill "$PID" && echo "stopped Debug Ferry Host pid $PID"
echo "live.sh done $(date +%H:%M:%S)"
