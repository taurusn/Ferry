#!/bin/bash
# Lane tty-ferry-2, after the code review: the host suite on the restructured writer (host_tty.py, out/host3/), then the
# Broadcast Input test (bcast_tty.py, out/bcast/; last, because its real keystrokes reset the Mac's idle clock). Waits
# for 10 idle minutes first; the Debug Ferry Host is swapped in by exact PID and the installed one put back by trap.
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
    if ! pgrep -f '/Applications/Ferry Host.app/Contents/MacOS/Ferry Host' > /dev/null; then open -g -j "/Applications/Ferry Host.app"; sleep 2; fi
    echo "installed Ferry Host: $(pgrep -f '/Applications/Ferry Host.app/Contents/MacOS/Ferry Host')"
}
trap restore EXIT
spikes/code-term/host.sh
TTY_OUT=${TTY_OUT:-host3} TTY_IDLE_SECS=600 TTY_IDLE_GIVEUP=120 python3 -I spikes/code-term/host_tty.py ${HOST_CASES} > spikes/code-term/out/${TTY_OUT:-host3}-run.txt 2>&1
echo "host_tty.py exit $? at $(date +%H:%M:%S)"
restore
[ -n "$PROBE_AFTER" ] && { spikes/code-term/host.sh; TTY_PROBE_OUT=$PROBE_AFTER TTY_IDLE_SECS=600 TTY_IDLE_GIVEUP=120 python3 -I spikes/code-term/probe_tty.py final > spikes/code-term/out/$PROBE_AFTER-run.txt 2>&1; echo "probe_tty.py exit $? at $(date +%H:%M:%S)"; restore; }
[ -n "$SKIP_BCAST" ] && exit 0
TTY_IDLE_SECS=600 TTY_IDLE_GIVEUP=300 python3 -I spikes/code-term/bcast_tty.py > spikes/code-term/out/bcast-run2.txt 2>&1
echo "bcast_tty.py exit $? at $(date +%H:%M:%S)"
