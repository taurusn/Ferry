#!/bin/bash
# Lane tty: S15-full in one go once the Mac is idle (each test window still waits for 60 s of idle first).
cd /Users/hatim/Desktop/ferry
export TTY_IDLE_GIVEUP=10800
python3 -I spikes/code-term/s15full/gap.py 200 > spikes/code-term/out/full/run-gap.txt 2>&1
python3 -I spikes/code-term/s15full/s15full.py screens race extra bg > spikes/code-term/out/full/run-s15full.txt 2>&1
echo "run.sh done $(date +%H:%M:%S)"
