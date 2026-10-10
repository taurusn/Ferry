#!/bin/bash
# Launches Ferry Probe fresh and waits until its log shows "ready" for this launch.
# Prints the ready line. Exit 0 when ready, 1 on timeout or crash.
# Usage: FerryProbe/run.sh            (PROBE_READY_TIMEOUT=20 by default)
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
APP="$ROOT/build/FerryProbe.app"
EXE="$APP/Contents/MacOS/FerryProbe"
LOG="$ROOT/build/logs/probe.jsonl"
TIMEOUT="${PROBE_READY_TIMEOUT:-20}"

if [ ! -x "$EXE" ]; then
  echo "Ferry Probe is not built. Run FerryProbe/build.sh first." >&2
  exit 1
fi

# A running copy would only be brought forward by `open`, so stop it first (it logs quit on SIGTERM).
if pgrep -f "^$EXE" >/dev/null 2>&1; then
  pkill -TERM -f "^$EXE" || true
  for _ in $(seq 1 50); do
    pgrep -f "^$EXE" >/dev/null 2>&1 || break
    sleep 0.1
  done
  if pgrep -f "^$EXE" >/dev/null 2>&1; then
    echo "an earlier Ferry Probe did not quit" >&2
    exit 1
  fi
fi

RUN_ID="run-$(date +%Y%m%d-%H%M%S)-$$"
open -a "$APP" --args --run-id "$RUN_ID"

DEADLINE=$(( $(date +%s) + TIMEOUT ))
while :; do
  if [ -f "$LOG" ]; then
    LINE="$(grep -F '"type":"ready"' "$LOG" 2>/dev/null | grep -F "\"run_id\":\"$RUN_ID\"" | tail -n 1 || true)"
    if [ -n "$LINE" ]; then
      echo "$LINE"
      echo "Ferry Probe ready (run $RUN_ID), log $LOG" >&2
      exit 0
    fi
  fi
  if [ "$(date +%s)" -ge "$DEADLINE" ]; then
    echo "timed out after ${TIMEOUT}s waiting for ready (run $RUN_ID)" >&2
    exit 1
  fi
  sleep 0.1
done
